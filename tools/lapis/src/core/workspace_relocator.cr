require "file_utils"
require "json"
require "yaml"
require "./env"
require "./logger"
require "./archive_security"

module Lapis
  module Core
    # Detects and self-heals broken/host-specific symlinks, NTFS junctions, stale editor
    # metadata, and relocated build caches when a Lapis project is accessed across
    # different mount points or machines (e.g. `C:/Users/.../proj` vs SMB `Z:/.../proj`).
    module WorkspaceRelocator
      {% if flag?(:win32) %}
        IO_REPARSE_TAG_MOUNT_POINT_CONST = 0xA0000003_u32
      {% end %}

      WORKSPACE_STAMP_REL = ".godot/.lapis_workspace.json"

      record LinkIssue,
        path : Path,
        kind : Symbol, # :dead_link, :recursive_shard_lib, :foreign_target, :unportable_shard_symlink
        target : String?

      struct AuditReport
        property project_dir : Path
        property normalized_root : String
        property previous_root : String?
        property relocated : Bool
        property link_issues : Array(LinkIssue)
        property stale_build_manifests : Array(Path)
        property stale_metadata_files : Array(Path)
        property stale_ide_files : Array(Path)
        property stale_cross_caches : Array(Path)

        def initialize(
          @project_dir : Path,
          @normalized_root : String,
          @previous_root : String? = nil,
          @relocated : Bool = false,
          @link_issues : Array(LinkIssue) = [] of LinkIssue,
          @stale_build_manifests : Array(Path) = [] of Path,
          @stale_metadata_files : Array(Path) = [] of Path,
          @stale_ide_files : Array(Path) = [] of Path,
          @stale_cross_caches : Array(Path) = [] of Path,
        )
        end

        def clean? : Bool
          !@relocated &&
            @link_issues.empty? &&
            @stale_build_manifests.empty? &&
            @stale_metadata_files.empty? &&
            @stale_ide_files.empty? &&
            @stale_cross_caches.empty?
        end

        def needs_rebuild? : Bool
          @relocated || !@stale_build_manifests.empty? || @link_issues.any? { |i| i.kind == :dead_link || i.kind == :foreign_target }
        end
      end

      struct HealResult
        property relocated : Bool
        property needs_rebuild : Bool
        property previous_root : String?
        property normalized_root : String
        property links_removed : Int32
        property shards_materialized : Int32
        property manifests_invalidated : Int32
        property metadata_repaired : Int32
        property caches_purged : Int32

        def initialize(
          @relocated : Bool = false,
          @needs_rebuild : Bool = false,
          @previous_root : String? = nil,
          @normalized_root : String = "",
          @links_removed : Int32 = 0,
          @shards_materialized : Int32 = 0,
          @manifests_invalidated : Int32 = 0,
          @metadata_repaired : Int32 = 0,
          @caches_purged : Int32 = 0,
        )
        end

        def changed? : Bool
          @links_removed > 0 || @shards_materialized > 0 || @manifests_invalidated > 0 || @metadata_repaired > 0 || @caches_purged > 0
        end
      end

      # Canonicalizes a filesystem root path for host-agnostic comparisons.
      # Normalizes backslashes to `/`, trims trailing `/`, and lowercases on Windows.
      def self.normalize_root(path : Path | String) : String
        raw = path.to_s.gsub('\\', '/').strip
        while raw.size > 1 && raw.ends_with?('/')
          raw = raw.rchop('/')
        end
        {% if flag?(:windows) %}
          raw.downcase
        {% else %}
          raw
        {% end %}
      end

      # Looks like an absolute Windows drive path (`C:/...`), UNC path (`//server/...`), or POSIX root (`/Users/...`).
      def self.looks_absolute_path?(path_str : String) : Bool
        s = path_str.gsub('\\', '/')
        return true if s.starts_with?('/')
        return true if s.size >= 2 && s[0].ascii_letter? && s[1] == ':'
        false
      end

      # Returns true if `path` is a symlink or Windows NTFS reparse point (`<SYMLINKD>` or `<JUNCTION>`)
      # without following the link target. Safe on dangling/dead links over SMB.
      def self.reparse_point_or_symlink?(path : Path | String) : Bool
        p_str = path.to_s
        if info = File.info?(p_str, follow_symlinks: false)
          return true if info.symlink?
        end
        {% if flag?(:win32) %}
          attrs = LibC.GetFileAttributesW(Crystal::System.to_wstr(p_str))
          attrs != LibC::INVALID_FILE_ATTRIBUTES && (attrs & LibC::FILE_ATTRIBUTE_REPARSE_POINT) != 0
        {% else %}
          false
        {% end %}
      rescue
        false
      end

      # Reads the raw target of a symlink or Windows NTFS junction (`{target, is_relative}`),
      # even when the target drive or folder does not exist on the current machine.
      def self.read_link_target?(path : Path | String) : Tuple(String, Bool)?
        p_str = path.to_s
        {% if flag?(:win32) %}
          handle = LibC.CreateFileW(
            Crystal::System.to_wstr(p_str),
            LibC::FILE_READ_ATTRIBUTES,
            LibC::DEFAULT_SHARE_MODE,
            nil,
            LibC::OPEN_EXISTING,
            LibC::FILE_FLAG_BACKUP_SEMANTICS | LibC::FILE_FLAG_OPEN_REPARSE_POINT,
            LibC::HANDLE.null
          )
          return nil if handle == LibC::INVALID_HANDLE_VALUE
          begin
            size = 1024
            buf = Pointer(UInt8).malloc(size)
            while true
              if LibC.DeviceIoControl(handle, LibC::FSCTL_GET_REPARSE_POINT, nil, 0, buf, size, out _, nil) != 0
                reparse_data = buf.as(LibC::REPARSE_DATA_BUFFER*)
                tag = reparse_data.value.reparseTag
                if tag == LibC::IO_REPARSE_TAG_SYMLINK
                  sym = reparse_data.value.dummyUnionName.symbolicLinkReparseBuffer
                  pbuf = reparse_data.value.dummyUnionName.symbolicLinkReparseBuffer.pathBuffer.to_unsafe.as(UInt8*)
                  is_rel = (sym.flags & LibC::SYMLINK_FLAG_RELATIVE) != 0
                  raw_name = if sym.printNameLength > 0
                               String.from_utf16(Slice.new(pbuf + sym.printNameOffset, sym.printNameLength).unsafe_slice_of(UInt16))
                             else
                               String.from_utf16(Slice.new(pbuf + sym.substituteNameOffset, sym.substituteNameLength).unsafe_slice_of(UInt16))
                             end
                  return {strip_nt_prefix(raw_name), is_rel}
                elsif tag == IO_REPARSE_TAG_MOUNT_POINT_CONST
                  mnt = reparse_data.value.dummyUnionName.mountPointReparseBuffer
                  pbuf = reparse_data.value.dummyUnionName.mountPointReparseBuffer.pathBuffer.to_unsafe.as(UInt8*)
                  raw_name = if mnt.printNameLength > 0
                               String.from_utf16(Slice.new(pbuf + mnt.printNameOffset, mnt.printNameLength).unsafe_slice_of(UInt16))
                             else
                               String.from_utf16(Slice.new(pbuf + mnt.substituteNameOffset, mnt.substituteNameLength).unsafe_slice_of(UInt16))
                             end
                  return {strip_nt_prefix(raw_name), false}
                else
                  return nil
                end
              end
              return nil if WinError.value != WinError::ERROR_MORE_DATA || size >= LibC::MAXIMUM_REPARSE_DATA_BUFFER_SIZE
              size *= 2
              buf = buf.realloc(size)
            end
          ensure
            LibC.CloseHandle(handle)
          end
        {% else %}
          if target = File.readlink?(p_str)
            return {target, !target.starts_with?('/')}
          end
          nil
        {% end %}
      rescue
        nil
      end

      private def self.strip_nt_prefix(raw : String) : String
        if raw.starts_with?("\\??\\UNC\\")
          "\\\\" + raw[8..]
        elsif raw.starts_with?("\\??\\")
          raw[4..]
        else
          raw
        end
      end

      # Safely removes a symlink or NTFS junction without recursing into or modifying its target.
      def self.unlink_reparse_point!(path : Path | String) : Bool
        return false unless reparse_point_or_symlink?(path)
        p_str = path.to_s
        begin
          File.delete(p_str)
          return true
        rescue
          {% if flag?(:win32) %}
            w = Crystal::System.to_wstr(p_str)
            return true if LibC.RemoveDirectoryW(w) != 0
            return true if LibC.DeleteFileW(w) != 0
          {% end %}
          false
        end
      end

      # Returns true if `path` is a reparse point whose target does not exist or points outside `project_dir`.
      def self.broken_or_foreign_link?(path : Path, project_dir : Path) : Bool
        return false unless reparse_point_or_symlink?(path)
        return true if File.info?(path.to_s, follow_symlinks: true).nil?
        if info = read_link_target?(path)
          target_raw, is_rel = info
          norm_root = normalize_root(project_dir)
          resolved = if is_rel
                       normalize_root(Path.new(target_raw).expand(path.parent))
                     else
                       normalize_root(target_raw)
                     end
          if !is_rel || looks_absolute_path?(target_raw)
            return true unless resolved == norm_root || resolved.starts_with?(norm_root + "/")
          end
        end
        false
      end

      # Reads the persisted normalized workspace root from `.godot/.lapis_workspace.json`, if present.
      def self.read_workspace_stamp(project_dir : Path) : String?
        stamp_path = project_dir.join(WORKSPACE_STAMP_REL)
        return nil unless File.exists?(stamp_path)
        data = ::JSON.parse(File.read(stamp_path))
        root = data["workspace_root"]?.try(&.as_s?)
        (root && !root.empty?) ? normalize_root(root) : nil
      rescue
        nil
      end

      # Persists the active normalized workspace root into `.godot/.lapis_workspace.json`.
      def self.write_workspace_stamp!(project_dir : Path) : Nil
        return unless Dir.exists?(project_dir)
        return unless File.exists?(project_dir.join("project.godot")) || File.exists?(project_dir.join("shard.yml"))
        godot_dir = project_dir.join(".godot")
        FileUtils.mkdir_p(godot_dir) unless Dir.exists?(godot_dir)
        gdignore = godot_dir.join(".gdignore")
        File.write(gdignore, "") unless File.exists?(gdignore)
        payload = {
          "version"        => 1,
          "workspace_root" => normalize_root(project_dir),
          "updated_at"     => Time.utc.to_unix,
        }.to_json
        File.write(project_dir.join(WORKSPACE_STAMP_REL), payload)
      rescue
      end

      # Computes Crystal's cache directory basename for `entry_file` (matching Crystal::CacheDir#directory_for).
      private def self.crystal_cache_slug(path_str : String) : String
        path_str.gsub('\\', '/').gsub(/[^a-zA-Z0-9._-]/, "-")
      end

      # Returns true if `link_path` resolves to itself or one of its own ancestor directories (infinite directory cycle).
      def self.ancestor_cycle_link?(link_path : Path, target_info : Tuple(String, Bool)? = read_link_target?(link_path)) : Bool
        return true if link_path.basename == "lib" && link_path.parent.parent.basename == "lib"
        if info = target_info
          target_raw, is_rel = info
          resolved = if is_rel
                       normalize_root(Path.new(target_raw).expand(link_path.parent))
                     else
                       normalize_root(target_raw)
                     end
          norm_link = normalize_root(link_path)
          return true if norm_link == resolved || norm_link.starts_with?(resolved + "/")
        end
        if real_t = (File.realpath(link_path.to_s) rescue nil)
          norm_real = normalize_root(real_t)
          norm_link = normalize_root(link_path)
          return true if norm_link == norm_real || norm_link.starts_with?(norm_real + "/")
        end
        false
      rescue
        false
      end

      # Infers a previous host workspace root from an absolute foreign path containing `/<project_basename>/`.
      def self.infer_previous_root_from_path(raw_path : String?, project_dir : Path) : String?
        return nil unless raw_path && !raw_path.empty?
        return nil unless looks_absolute_path?(raw_path)
        norm_t = normalize_root(raw_path)
        norm_proj = normalize_root(project_dir)
        return nil if norm_t == norm_proj || norm_t.starts_with?(norm_proj + "/")
        needle = "/#{project_dir.basename.downcase}/"
        if idx = norm_t.downcase.rindex(needle)
          cand = norm_t[0...(idx + needle.size - 1)]
          return cand if !cand.empty? && cand != norm_proj
        end
        nil
      end

      # Maps a dead or foreign host link target (e.g. `C:/Users/laptop/github/my_game/addons/succ_cr`)
      # to the corresponding existing path inside the active `project_dir` (`Z:/.../my_game/addons/succ_cr`).
      def self.remap_foreign_target_to_workspace(
        raw_target : String?,
        link_path : Path,
        project_dir : Path,
        previous_root : String? = nil,
      ) : Path?
        return nil unless raw_target && !raw_target.empty?
        norm_t = normalize_root(raw_target)
        rel_sub : String? = nil

        if (prev = previous_root) && !prev.empty?
          norm_prev = normalize_root(prev)
          if norm_t.downcase.starts_with?(norm_prev.downcase + "/")
            rel_sub = raw_target.gsub('\\', '/').strip[(norm_prev.size + 1)..]?
          end
        end

        if rel_sub.nil? || rel_sub.empty?
          needle = "/#{project_dir.basename.downcase}/"
          clean_slashes = raw_target.gsub('\\', '/').strip
          if idx = clean_slashes.downcase.rindex(needle)
            rel_sub = clean_slashes[(idx + needle.size)..]?
          end
        end

        return nil unless rel_sub && !rel_sub.empty?
        safe_dest = ArchiveSecurity.resolve_safe_destination(project_dir, rel_sub)
        return nil unless safe_dest
        return nil if reparse_point_or_symlink?(safe_dest)

        norm_dest = normalize_root(safe_dest)
        norm_link = normalize_root(link_path)
        return nil if norm_dest == norm_link || norm_link.starts_with?(norm_dest + "/")

        (Dir.exists?(safe_dest) || File.exists?(safe_dest)) ? safe_dest : nil
      rescue
        nil
      end

      private def self.classify_reparse_point(path : Path, proj : Path, in_lib_tree : Bool, is_monorepo : Bool) : LinkIssue?
        return nil unless reparse_point_or_symlink?(path)
        t_info = read_link_target?(path)
        t_raw = t_info.try(&.[0])

        if File.info?(path.to_s, follow_symlinks: true).nil?
          return LinkIssue.new(path, :dead_link, t_raw)
        end

        if ancestor_cycle_link?(path, t_info)
          return LinkIssue.new(path, :recursive_shard_lib, t_raw)
        end

        if broken_or_foreign_link?(path, proj)
          return LinkIssue.new(path, :foreign_target, t_raw)
        end

        if !is_monorepo
          if in_lib_tree
            return LinkIssue.new(path, :unportable_shard_symlink, t_raw)
          elsif t_info && (!t_info[1] || looks_absolute_path?(t_info[0]))
            return LinkIssue.new(path, :unportable_shard_symlink, t_raw)
          end
        end

        nil
      end

      private def self.scan_lib_root_links(lib_root : Path, proj : Path, is_monorepo : Bool, issues : Array(LinkIssue), seen : Set(String)) : Nil
        key_root = normalize_root(lib_root)
        if reparse_point_or_symlink?(lib_root)
          if !seen.includes?(key_root)
            seen << key_root
            if iss = classify_reparse_point(lib_root, proj, true, is_monorepo)
              issues << iss
            end
          end
          return
        end
        return unless Dir.exists?(lib_root)

        Dir.each_child(lib_root) do |shard_name|
          shard_path = lib_root.join(shard_name)
          s_key = normalize_root(shard_path)
          if reparse_point_or_symlink?(shard_path)
            unless seen.includes?(s_key)
              seen << s_key
              if iss = classify_reparse_point(shard_path, proj, true, is_monorepo)
                issues << iss
              end
            end
            next
          end

          next unless Dir.exists?(shard_path)
          Dir.each_child(shard_path) do |sub_entry|
            sub_p = shard_path.join(sub_entry)
            next unless reparse_point_or_symlink?(sub_p)
            sub_key = normalize_root(sub_p)
            next if seen.includes?(sub_key)
            seen << sub_key
            if sub_entry == "lib"
              issues << LinkIssue.new(sub_p, :recursive_shard_lib, read_link_target?(sub_p).try(&.[0]))
            elsif iss = classify_reparse_point(sub_p, proj, true, is_monorepo)
              issues << iss
            end
          end
        end
      end

      private def self.scan_project_tree_links(
        dir : Path,
        proj : Path,
        is_monorepo : Bool,
        issues : Array(LinkIssue),
        seen : Set(String),
        depth : Int32 = 0,
        max_depth : Int32 = 8,
      ) : Nil
        return if depth > max_depth
        return unless Dir.exists?(dir) && !reparse_point_or_symlink?(dir)

        Dir.each_child(dir) do |entry|
          next if entry == ".git"
          child_p = dir.join(entry)

          # Delegate `lib/` and `addons/<addon>/lib` to bounded `scan_lib_root_links`
          if entry == "lib" && (depth == 0 || (depth == 2 && dir.parent.basename == "addons"))
            scan_lib_root_links(child_p, proj, is_monorepo, issues, seen)
            next
          end

          if reparse_point_or_symlink?(child_p)
            c_key = normalize_root(child_p)
            unless seen.includes?(c_key)
              seen << c_key
              if iss = classify_reparse_point(child_p, proj, false, is_monorepo)
                issues << iss
              end
            end
            next
          end

          info = File.info?(child_p.to_s, follow_symlinks: false)
          if info && info.directory?
            scan_project_tree_links(child_p, proj, is_monorepo, issues, seen, depth + 1, max_depth)
          end
        end
      rescue
      end

      # Audits `project_dir` for dead/unportable links, workspace relocation, stale build manifests,
      # stale Godot/IDE metadata paths, and host-bound cross-compilation caches.
      def self.audit(project_dir : Path) : AuditReport
        proj = project_dir.expand
        norm_root = normalize_root(proj)
        is_monorepo = Env.is_libgodot_repo?(proj)

        link_issues = [] of LinkIssue
        stale_manifests = [] of Path
        stale_metadata = [] of Path
        stale_ide = [] of Path
        stale_caches = [] of Path
        seen_links = Set(String).new
        addons_dir = proj.join("addons")

        # 1. Scan entire project tree (lib/, addons/*/lib/, root files, addons/**, src/**, bin/**, .godot/**, assets/**)
        # without following reparse points so dangling SMB links and directory cycles are caught safely.
        if is_monorepo
          scan_lib_root_links(proj.join("lib"), proj, true, link_issues, seen_links)
          if Dir.exists?(addons_dir) && !reparse_point_or_symlink?(addons_dir)
            Dir.each_child(addons_dir) do |addon_name|
              addon_lib = addons_dir.join(addon_name, "lib")
              scan_lib_root_links(addon_lib, proj, true, link_issues, seen_links) if reparse_point_or_symlink?(addon_lib) || Dir.exists?(addon_lib)
            end
          end
          return AuditReport.new(proj, norm_root, nil, false, link_issues, stale_manifests, stale_metadata, stale_ide, stale_caches)
        end

        scan_project_tree_links(proj, proj, false, link_issues, seen_links)

        # 2. Check workspace stamp & build manifests
        previous_root : String? = nil
        relocated = false

        if saved_root = read_workspace_stamp(proj)
          if saved_root != norm_root
            previous_root = saved_root
            relocated = true
          end
        end

        link_issues.each do |iss|
          if inferred = infer_previous_root_from_path(iss.target, proj)
            previous_root ||= inferred
          end
        end

        manifest_candidates = [] of Path
        [proj.join("bin"), proj.join("addons/crystal_integration/bin"), proj.join("addons/crystal_integration/bin/web"),
         proj.join("addons/crystal_integration/bin/android/arm64-v8a"), proj.join("addons/crystal_integration/bin/android/x86_64")].each do |bdir|
          next unless Dir.exists?(bdir) && !reparse_point_or_symlink?(bdir)
          Dir.each_child(bdir) do |f|
            manifest_candidates << bdir.join(f) if f.starts_with?(".lapis_build_") && f.ends_with?(".json")
          end
        end
        if Dir.exists?(addons_dir) && !reparse_point_or_symlink?(addons_dir)
          Dir.each_child(addons_dir) do |addon_name|
            next if addon_name == "crystal_integration"
            ab = addons_dir.join(addon_name, "bin")
            next unless Dir.exists?(ab) && !reparse_point_or_symlink?(ab)
            Dir.each_child(ab) do |f|
              manifest_candidates << ab.join(f) if f.starts_with?(".lapis_build_") && f.ends_with?(".json")
            end
          end
        end

        manifest_candidates.each do |mf|
          begin
            data = ::JSON.parse(File.read(mf))
            m_root = data["workspace_root"]?.try(&.as_s?)
            if m_root.nil? || m_root.empty?
              stale_manifests << mf
            elsif normalize_root(m_root) != norm_root
              previous_root ||= normalize_root(m_root)
              relocated = true
              stale_manifests << mf
            elsif relocated
              stale_manifests << mf
            end
          rescue
            stale_manifests << mf
          end
        end

        # 3. Check .godot/editor/project_metadata.cfg for dead or foreign executable_path
        proj_meta = proj.join(".godot/editor/project_metadata.cfg")
        if File.exists?(proj_meta)
          content = File.read(proj_meta) rescue ""
          if m = content.match(/^executable_path\s*=\s*"([^"]+)"/m)
            exec_p = m[1].strip
            if !exec_p.empty?
              norm_exec = normalize_root(exec_p)
              local_godot = proj.join("godot#{Env.exe_ext}")
              exec_missing = !File.exists?(exec_p)
              exec_foreign_local = File.exists?(local_godot) && norm_exec.ends_with?("/godot#{Env.exe_ext}".downcase) && !norm_exec.starts_with?(norm_root + "/")
              if exec_missing || exec_foreign_local
                stale_metadata << proj_meta
                if exec_missing && norm_exec.includes?("/#{proj.basename.downcase}/")
                  relocated = true
                  if idx = norm_exec.rindex("/godot")
                    previous_root ||= norm_exec[0...idx]
                  end
                end
              end
            end
          end
        end

        # 4. Check .vscode/settings.json and .vscode/tasks.json for dead host-specific tool paths
        vscode_settings = proj.join(".vscode/settings.json")
        if File.exists?(vscode_settings)
          if s_json = (::JSON.parse(File.read(vscode_settings)) rescue nil)
            if srv = s_json["crystal-lang.server"]?.try(&.as_s?)
              if looks_absolute_path?(srv) && !File.exists?(srv)
                stale_ide << vscode_settings
              end
            end
          end
        end

        vscode_tasks = proj.join(".vscode/tasks.json")
        if File.exists?(vscode_tasks)
          t_raw = File.read(vscode_tasks) rescue ""
          if m = t_raw.match(/"command"\s*:\s*"([^"\r\n]+)"/)
            cmd_tok = m[1].strip.split(/\s+/, 2).first
            if looks_absolute_path?(cmd_tok) && !File.exists?(cmd_tok)
              stale_ide << vscode_tasks
            end
          end
        end

        # 5. Check .godot/lapis_android and .godot/lapis_web for relocated host object caches
        lapis_android = proj.join(".godot/lapis_android")
        if Dir.exists?(lapis_android)
          expected_slug_win = crystal_cache_slug(proj.join("src/main.cr").to_s).downcase
          expected_slug_pos = crystal_cache_slug(proj.join("src/main.cr").to_s.gsub('\\', '/')).downcase
          Dir.each_child(lapis_android) do |abi_dir_name|
            cache_sub = lapis_android.join(abi_dir_name, "cache")
            next unless Dir.exists?(cache_sub)
            Dir.each_child(cache_sub) do |entry|
              next if entry == "stdlib_vfs"
              low = entry.downcase
              if low.ends_with?("-src-main.cr") && low != expected_slug_win && low != expected_slug_pos
                stale_caches << cache_sub.join(entry)
                relocated = true
              elsif relocated
                stale_caches << cache_sub.join(entry)
              end
            end
            if relocated
              abi_game_o = lapis_android.join(abi_dir_name, "game.o")
              stale_caches << abi_game_o if File.exists?(abi_game_o)
            end
          end
        end

        if relocated
          lapis_web = proj.join(".godot/lapis_web")
          if Dir.exists?(lapis_web)
            ["game.o", "game.raw.wasm", "game.fast.wasm"].each do |wf|
              wp = lapis_web.join(wf)
              stale_caches << wp if File.exists?(wp)
            end
          end
        end

        if link_issues.any? { |i| i.kind == :dead_link || i.kind == :foreign_target }
          relocated = true
        end

        if relocated
          manifest_candidates.each do |mf|
            stale_manifests << mf unless stale_manifests.includes?(mf)
          end
        end

        AuditReport.new(
          project_dir: proj,
          normalized_root: norm_root,
          previous_root: previous_root,
          relocated: relocated,
          link_issues: link_issues,
          stale_build_manifests: stale_manifests,
          stale_metadata_files: stale_metadata,
          stale_ide_files: stale_ide,
          stale_cross_caches: stale_caches
        )
      end

      # Syncs a local shard source directory (`src/` + `shard.yml` + `LICENSE`) into a real
      # symlink-free directory `dst_dep_dir` (`lib/<name>`), keeping edited files up to date.
      def self.sync_local_shard_dir!(src_dep_dir : Path, dst_dep_dir : Path, dep_name : String) : Bool
        return false unless Dir.exists?(src_dep_dir)
        return false if normalize_root(src_dep_dir) == normalize_root(dst_dep_dir)

        if reparse_point_or_symlink?(dst_dep_dir)
          unlink_reparse_point!(dst_dep_dir)
        end

        changed = !Dir.exists?(dst_dep_dir)
        FileUtils.mkdir_p(dst_dep_dir)

        src_sub = src_dep_dir.join("src")
        dst_sub = dst_dep_dir.join("src")
        if Dir.exists?(src_sub)
          changed = true if sync_tree_incremental!(src_sub, dst_sub)

          dst_main = dst_sub.join("main.cr")
          dst_entry = dst_sub.join("#{dep_name}.cr")
          if File.exists?(dst_main)
            if !Dir.exists?(dst_dep_dir.join("spec/editor"))
              content = File.read(dst_main) rescue ""
              if content =~ /^\s*require\s+"\.\.\/spec\/editor\/\*\*"/m
                sanitized = content.gsub(/^(\s*)require\s+"\.\.\/spec\/editor\/\*\*"/m, "\\1# require \"../spec/editor/**\" # omitted when installed as addon without spec/editor")
                if sanitized != content
                  File.write(dst_main, sanitized)
                  changed = true
                end
              end
            end
            if !File.exists?(dst_entry) && ArchiveSecurity.valid_single_name?(dep_name)
              File.write(dst_entry, "require \"./main\"\n")
              changed = true
            end
          end
        end

        ["shard.yml", "LICENSE"].each do |meta_name|
          s_meta = src_dep_dir.join(meta_name)
          d_meta = dst_dep_dir.join(meta_name)
          if File.file?(s_meta)
            s_info = File.info?(s_meta.to_s)
            d_info = File.info?(d_meta.to_s)
            if d_info.nil? || !File.same_content?(s_meta.to_s, d_meta.to_s)
              FileUtils.cp(s_meta.to_s, d_meta.to_s)
              changed = true
            end
          end
        end

        gdignore = dst_dep_dir.join(".gdignore")
        File.write(gdignore, "") unless File.exists?(gdignore)
        changed
      rescue
        false
      end

      private def self.sync_tree_incremental!(src_dir : Path, dst_dir : Path) : Bool
        changed = false
        if reparse_point_or_symlink?(dst_dir)
          unlink_reparse_point!(dst_dir)
          changed = true
        end
        unless Dir.exists?(dst_dir)
          FileUtils.mkdir_p(dst_dir)
          changed = true
        end

        src_children = Set(String).new
        Dir.each_child(src_dir) do |entry|
          src_children << entry
          s_child = src_dir.join(entry)
          next if reparse_point_or_symlink?(s_child)
          d_child = dst_dir.join(entry)
          s_info = File.info?(s_child.to_s, follow_symlinks: false)
          next unless s_info

          if s_info.directory?
            changed = true if sync_tree_incremental!(s_child, d_child)
          elsif s_info.file?
            d_info = File.info?(d_child.to_s, follow_symlinks: false)
            if d_info.nil? || !File.same_content?(s_child.to_s, d_child.to_s)
              FileUtils.cp(s_child.to_s, d_child.to_s)
              changed = true
            end
          end
        end

        # Prune stale files in dst_dir that were removed from src_dir (preserving generated <dep>.cr if main.cr exists)
        Dir.each_child(dst_dir) do |entry|
          next if src_children.includes?(entry)
          next if entry == ".gdignore"
          if entry.ends_with?(".cr") && File.exists?(src_dir.join("main.cr")) && entry == "#{dst_dir.parent.basename}.cr"
            next
          end
          d_child = dst_dir.join(entry)
          FileUtils.rm_rf(d_child) rescue nil
          changed = true
        end

        changed
      end

      # Materializes all `path:` dependencies declared in `shard.yml` (and `shard.override.yml`)
      # into symlink-free `lib/<name>` directories so `lib/` works identically across local and network drives.
      def self.materialize_path_shards!(project_dir : Path, dry_run : Bool = false) : Int32
        proj = project_dir.expand
        return 0 if Env.is_libgodot_repo?(proj)

        manifest_bases = [proj]
        addons_dir = proj.join("addons")
        if Dir.exists?(addons_dir) && !reparse_point_or_symlink?(addons_dir)
          Dir.each_child(addons_dir) do |addon_name|
            next if addon_name == "crystal_integration"
            ap = addons_dir.join(addon_name)
            next unless Dir.exists?(ap) && !reparse_point_or_symlink?(ap)
            manifest_bases << ap if File.exists?(ap.join("shard.yml")) || File.exists?(ap.join("shard.override.yml"))
          end
        end

        count = 0
        manifest_bases.each do |base_dir|
          ["shard.yml", "shard.override.yml"].each do |manifest_name|
            manifest_path = base_dir.join(manifest_name)
            next unless File.exists?(manifest_path)
            parsed = YAML.parse(File.read(manifest_path)) rescue nil
            next unless parsed

            ["dependencies", "development_dependencies"].each do |sec|
              deps_map = parsed[sec]?.try(&.as_h?)
              next unless deps_map
              deps_map.each do |k_node, v_node|
                dep_name = k_node.as_s? || k_node.to_s
                v_hash = v_node.as_h?
                next unless v_hash
                raw_path = v_hash["path"]?.try(&.as_s?)
                next unless raw_path && !raw_path.empty?

                norm_rel = raw_path.gsub('\\', '/').sub(/^\.\//, "").rchop('/')
                next if norm_rel == "lib/#{dep_name}"

                src_dep_dir = Path.new(raw_path).expand(base_dir)
                next unless Dir.exists?(src_dep_dir)
                dst_dep_dir = base_dir.join("lib", dep_name)

                if dry_run
                  if reparse_point_or_symlink?(dst_dep_dir) || !Dir.exists?(dst_dep_dir)
                    count += 1
                  end
                else
                  if sync_local_shard_dir!(src_dep_dir, dst_dep_dir, dep_name)
                    count += 1
                  end
                end
              end
            end
          end

          if !dry_run && Dir.exists?(base_dir.join("lib"))
            gdignore = base_dir.join("lib/.gdignore")
            File.write(gdignore, "") unless File.exists?(gdignore)
          end
        end

        count
      end

      # Repairs `.godot/editor/project_metadata.cfg` if `executable_path` points to a dead or foreign-drive path.
      def self.repair_project_metadata!(project_dir : Path, dry_run : Bool = false) : Bool
        proj_meta = project_dir.join(".godot/editor/project_metadata.cfg")
        return false unless File.exists?(proj_meta)
        content = File.read(proj_meta) rescue ""
        return false if content.empty?

        norm_root = normalize_root(project_dir)
        local_godot = project_dir.join("godot#{Env.exe_ext}")

        updated = content.gsub(/^executable_path\s*=\s*"([^"]+)"/m) do |full_match|
          exec_p = $1.strip
          norm_exec = normalize_root(exec_p)
          exec_missing = !File.exists?(exec_p)
          exec_foreign_local = File.exists?(local_godot) && norm_exec.ends_with?("/godot#{Env.exe_ext}".downcase) && !norm_exec.starts_with?(norm_root + "/")
          if exec_missing || exec_foreign_local
            if File.exists?(local_godot)
              "executable_path=\"#{local_godot.to_s.gsub('\\', '/')}\""
            else
              ""
            end
          else
            full_match
          end
        end

        return false if updated == content
        File.write(proj_meta, updated) unless dry_run
        true
      rescue
        false
      end

      # Repairs dead host-specific paths in `.vscode/settings.json` and `.vscode/tasks.json`.
      def self.repair_ide_configs!(project_dir : Path, dry_run : Bool = false) : Int32
        repaired = 0

        settings_file = project_dir.join(".vscode/settings.json")
        if File.exists?(settings_file)
          begin
            parsed = ::JSON.parse(File.read(settings_file)).as_h
            if srv = parsed["crystal-lang.server"]?.try(&.as_s?)
              if (looks_absolute_path?(srv) && !File.exists?(srv)) || srv.downcase.includes?("crystalline")
                replacement = Process.find_executable("lapis") || "lapis"
                parsed["crystal-lang.server"] = ::JSON::Any.new(replacement.gsub('\\', '/'))
                parsed["crystal-lang.serverArguments"] = ::JSON::Any.new([::JSON::Any.new("lsp"), ::JSON::Any.new("--stdio")])
                File.write(settings_file, parsed.to_pretty_json) unless dry_run
                repaired += 1
              end
            end
          rescue
          end
        end

        tasks_file = project_dir.join(".vscode/tasks.json")
        if File.exists?(tasks_file)
          begin
            raw = File.read(tasks_file)
            updated = raw.gsub(/"command"\s*:\s*"([^"\r\n]+)"/) do |full_match|
              cmd_str = $1.strip
              parts = cmd_str.split(/\s+/, 2)
              bin_part = parts[0]
              if looks_absolute_path?(bin_part) && !File.exists?(bin_part) && bin_part.downcase.includes?("lapis")
                rest = parts.size > 1 ? " #{parts[1]}" : ""
                "\"command\": \"lapis#{rest}\""
              else
                full_match
              end
            end
            if updated != raw
              File.write(tasks_file, updated) unless dry_run
              repaired += 1
            end
          rescue
          end
        end

        repaired
      end

      # Sweeps unlocked `*_loaded_*` Windows shadow DLLs/PDBs in `bin/` and `addons/*/bin/`.
      private def self.purge_shadow_binaries!(project_dir : Path, dry_run : Bool = false) : Int32
        purged = 0
        dirs = [project_dir.join("bin"), project_dir.join("addons/crystal_integration/bin")]
        addons_dir = project_dir.join("addons")
        if Dir.exists?(addons_dir) && !reparse_point_or_symlink?(addons_dir)
          Dir.each_child(addons_dir) do |a|
            ab = addons_dir.join(a, "bin")
            dirs << ab if Dir.exists?(ab) && !reparse_point_or_symlink?(ab)
          end
        end

        dirs.uniq.each do |d|
          next unless Dir.exists?(d) && !reparse_point_or_symlink?(d)
          Dir.each_child(d) do |child|
            next unless child.includes?("_loaded_")
            fp = d.join(child)
            next unless File.file?(fp)
            if dry_run
              purged += 1
            else
              begin
                File.delete(fp)
                purged += 1
              rescue
              end
            end
          end
        end
        purged
      end

      # Executes full audit and atomic self-healing on `project_dir`.
      def self.heal!(project_dir : Path, dry_run : Bool = false, write_stamp : Bool = false) : HealResult
        report = audit(project_dir)
        proj = report.project_dir

        if Env.is_libgodot_repo?(proj)
          removed = 0
          report.link_issues.each do |iss|
            next unless iss.kind == :recursive_shard_lib || iss.kind == :dead_link
            if dry_run
              removed += 1
            elsif unlink_reparse_point!(iss.path)
              removed += 1
            end
          end
          return HealResult.new(
            relocated: false,
            needs_rebuild: false,
            normalized_root: report.normalized_root,
            links_removed: removed
          )
        end

        links_removed = 0
        shards_materialized = 0
        manifests_invalidated = 0
        metadata_repaired = 0
        caches_purged = 0

        # 1. Remove dead/recursive/foreign/unportable reparse points; resolve live or remapped in-workspace sources
        # first so broken `C:/.../<proj>/<subpath>` links can be rematerialized directly from `<proj>/<subpath>` on `Z:/`.
        shard_rematerializations = [] of Tuple(Path, Path, String)
        node_rematerializations = [] of Tuple(Path, Path)

        report.link_issues.each do |iss|
          in_lib_slot = iss.path.parent.basename == "lib"
          resolved_src : Path? = nil

          if iss.kind != :recursive_shard_lib
            if iss.kind == :dead_link || iss.kind == :foreign_target
              resolved_src = remap_foreign_target_to_workspace(iss.target, iss.path, proj, report.previous_root)
            end
            if resolved_src.nil? && iss.kind != :dead_link
              if real_target = (File.realpath(iss.path.to_s) rescue nil)
                cand_p = Path.new(real_target)
                norm_c = normalize_root(cand_p)
                norm_i = normalize_root(iss.path)
                unless norm_c == norm_i || norm_i.starts_with?(norm_c + "/")
                  if in_lib_slot || norm_c.starts_with?(report.normalized_root + "/")
                    resolved_src = cand_p
                  end
                end
              end
            end
          end

          if rsrc = resolved_src
            if in_lib_slot && Dir.exists?(rsrc) && (Dir.exists?(rsrc.join("src")) || File.exists?(rsrc.join("shard.yml")))
              shard_rematerializations << {rsrc, iss.path, iss.path.basename}
            elsif !in_lib_slot && (Dir.exists?(rsrc) || File.file?(rsrc))
              node_rematerializations << {rsrc, iss.path}
            end
          end

          if dry_run
            Logger.info("[Dry Run] Would unlink #{iss.kind} reparse point: #{iss.path}")
            links_removed += 1
          else
            if unlink_reparse_point!(iss.path)
              Logger.debug("Unlinked #{iss.kind} reparse point: #{iss.path}")
              links_removed += 1
            end
          end
        end

        # 2. Materialize resolved shard/project link targets & all `path:` shards from shard.yml + addons/*/shard.yml
        unless dry_run
          shard_rematerializations.each do |(src_p, dst_p, dep_name)|
            shards_materialized += 1 if sync_local_shard_dir!(src_p, dst_p, dep_name)
          end
          node_rematerializations.each do |(src_p, dst_p)|
            begin
              FileUtils.mkdir_p(dst_p.parent) unless Dir.exists?(dst_p.parent)
              if Dir.exists?(src_p)
                shards_materialized += 1 if sync_tree_incremental!(src_p, dst_p)
              elsif File.file?(src_p)
                FileUtils.cp(src_p.to_s, dst_p.to_s)
                shards_materialized += 1
              end
            rescue
            end
          end
        end
        shards_materialized += materialize_path_shards!(proj, dry_run: dry_run)

        # 3. Repair stale Godot project_metadata.cfg & .vscode configs
        if !report.stale_metadata_files.empty? && repair_project_metadata!(proj, dry_run: dry_run)
          metadata_repaired += 1
        end
        if !report.stale_ide_files.empty?
          metadata_repaired += repair_ide_configs!(proj, dry_run: dry_run)
        end

        # 4. Invalidate stale build manifests, cross-compile caches, and shadow DLLs when relocated or stale
        report.stale_build_manifests.each do |mf|
          if dry_run
            manifests_invalidated += 1
          else
            File.delete(mf) if File.exists?(mf) rescue nil
            manifests_invalidated += 1
          end
        end

        report.stale_cross_caches.each do |cp|
          if dry_run
            caches_purged += 1
          else
            FileUtils.rm_rf(cp) rescue nil
            caches_purged += 1
          end
        end

        if report.relocated || links_removed > 0
          caches_purged += purge_shadow_binaries!(proj, dry_run: dry_run)
        end

        if write_stamp && !dry_run
          write_workspace_stamp!(proj)
        end

        HealResult.new(
          relocated: report.relocated,
          needs_rebuild: report.needs_rebuild?,
          previous_root: report.previous_root,
          normalized_root: report.normalized_root,
          links_removed: links_removed,
          shards_materialized: shards_materialized,
          manifests_invalidated: manifests_invalidated,
          metadata_repaired: metadata_repaired,
          caches_purged: caches_purged
        )
      end
    end
  end
end
