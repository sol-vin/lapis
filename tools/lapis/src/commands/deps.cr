require "../core/env"
require "../core/logger"
require "../core/baked_file_system"
require "../core/process_runner"
require "../core/godot_finder"
require "../core/archive_security"
require "../core/workspace_relocator"
require "file_utils"
require "option_parser"
require "compress/zip"
require "http/client"
require "uri"

module Lapis
  module Commands
    module Deps
      private def self.download_file_following_redirects(url : String, dest : Path, redirects_left : Int32 = 5) : Bool
        return false if redirects_left <= 0
        uri = URI.parse(url)
        client = HTTP::Client.new(uri)
        client.connect_timeout = 15.seconds
        client.read_timeout = 120.seconds
        begin
          req_target = uri.request_target
          client.get(req_target.empty? ? "/" : req_target) do |response|
            if {301, 302, 303, 307, 308}.includes?(response.status_code)
              if loc = response.headers["Location"]?
                next_url = URI.parse(loc).host ? loc : uri.resolve(URI.parse(loc)).to_s
                return download_file_following_redirects(next_url, dest, redirects_left - 1)
              end
              return false
            end
            return false unless response.status_code == 200
            FileUtils.mkdir_p(dest.parent) unless Dir.exists?(dest.parent)
            File.open(dest.to_s, "wb") do |io|
              IO.copy(response.body_io, io)
            end
            true
          end
        ensure
          client.close rescue nil
        end
      rescue
        false
      end

      private def self.fetch_prebuilt_addon_binaries(expected_ver : String, cache_dir : Path) : Bool
        plat_suffix = if Core::Env.windows?
                        "windows-x86_64"
                      elsif Core::Env.macos?
                        "macos"
                      else
                        "linux-x86_64"
                      end
        asset_name = "godot-crystal-addon-#{plat_suffix}.zip"
        urls = [
          "https://github.com/sol-vin/lapis/releases/download/#{expected_ver}/#{asset_name}",
          "https://github.com/sol-vin/lapis/releases/latest/download/#{asset_name}",
        ].uniq

        FileUtils.mkdir_p(cache_dir) unless Dir.exists?(cache_dir)
        tmp_zip = cache_dir.join("addon_dl_#{Process.pid}_#{Time.utc.to_unix_ms}.zip")
        stage_dir = cache_dir.join("addon_stage_#{Process.pid}_#{Time.utc.to_unix_ms}")
        begin
          urls.each do |u|
            File.delete(tmp_zip) if File.exists?(tmp_zip)
            FileUtils.rm_rf(stage_dir) if Dir.exists?(stage_dir)
            Core::Logger.step("Deps", "Downloading prebuilt GDExtension runtime (#{asset_name})...")
            next unless download_file_following_redirects(u, tmp_zip) && File.exists?(tmp_zip) && File.size(tmp_zip) > 10_000

            FileUtils.mkdir_p(stage_dir)
            extracted = 0
            valid_zip = true
            File.open(tmp_zip.to_s, "rb") do |f|
              Compress::Zip::Reader.open(f) do |zip|
                zip.each_entry do |entry|
                  val = Core::ArchiveSecurity.validate_entry_path(entry.filename, entry.dir?)
                  unless val.valid?
                    valid_zip = false
                    break
                  end
                  next if val.skip? || val.is_dir?
                  norm = val.clean_path
                  if norm.includes?("crystal_integration/bin/")
                    sub = norm.split("crystal_integration/bin/", 2)[1]
                    next if sub.empty? || sub.includes?('/')
                    next unless Core::ArchiveSecurity.valid_single_name?(sub)
                    dest_f = stage_dir.join(sub)
                    File.open(dest_f.to_s, "wb") do |out_io|
                      IO.copy(entry.io, out_io)
                    end
                    File.chmod(dest_f.to_s, 0o755) unless Core::Env.windows?
                    extracted += 1
                  elsif norm.includes?("crystal_integration/lib/windows/")
                    sub = norm.split("crystal_integration/lib/windows/", 2)[1]
                    next if sub.empty? || sub.includes?('/') || !sub.ends_with?(".lib")
                    next unless Core::ArchiveSecurity.valid_single_name?(sub)
                    win_lib_dir = stage_dir.join("lib/windows")
                    FileUtils.mkdir_p(win_lib_dir) unless Dir.exists?(win_lib_dir)
                    dest_f = win_lib_dir.join(sub)
                    File.open(dest_f.to_s, "wb") do |out_io|
                      IO.copy(entry.io, out_io)
                    end
                  end
                end
              end
            end
            next unless valid_zip && extracted > 0

            # Reject archives from /releases/latest whose bridge binary targets a different Godot milestone
            staged_bridge = stage_dir.join(Core::Env.bridge_file)
            if !expected_ver.empty? && File.exists?(staged_bridge) &&
               !Core::GodotFinder.binary_matches_godot_version?(staged_bridge, expected_ver)
              next
            end

            Dir.each_child(stage_dir) do |item|
              src_item = stage_dir.join(item)
              dst_item = cache_dir.join(item)
              if Dir.exists?(src_item)
                FileUtils.mkdir_p(dst_item) unless Dir.exists?(dst_item)
                Dir.glob(src_item.join("**/*").to_s.gsub('\\', '/')).each do |sub_f|
                  next if Dir.exists?(sub_f)
                  rel = Path.new(sub_f).relative_to(src_item)
                  target_sub = dst_item.join(rel)
                  FileUtils.mkdir_p(target_sub.parent) unless Dir.exists?(target_sub.parent)
                  FileUtils.cp(sub_f, target_sub.to_s)
                end
              else
                FileUtils.cp(src_item.to_s, dst_item.to_s)
                File.chmod(dst_item.to_s, 0o755) unless Core::Env.windows?
              end
            end
            return true
          end
          false
        rescue
          false
        ensure
          File.delete(tmp_zip) if File.exists?(tmp_zip)
          FileUtils.rm_rf(stage_dir) if Dir.exists?(stage_dir)
        end
      end

      private def self.compile_bridge_fallback(proj_dir : Path, dest_bridge : Path) : Bool
        # Ensure embedded engine headers/sources (including rsrc/gdextension_interface.h) are extracted if missing
        if !File.exists?(proj_dir.join("lib/lapis/src/bridge/crystal_bridge.cpp")) &&
           !File.exists?(Core::Env::ROOT_DIR.join("src/bridge/crystal_bridge.cpp")) &&
           Core::BakedFileSystem.files_with_prefix("src").size > 0
          Core::BakedFileSystem.extract_engine_lib(proj_dir.join("lib/lapis"), overwrite: false)
        end

        bridge_cpp = [
          proj_dir.join("lib/lapis/src/bridge/crystal_bridge.cpp"),
          Core::Env::ROOT_DIR.join("src/bridge/crystal_bridge.cpp"),
        ].find { |p| File.exists?(p) }
        return false unless bridge_cpp

        bridge_dir = bridge_cpp.parent
        lapis_base = bridge_dir.parent.parent
        rsrc_dir = [
          lapis_base.join("rsrc"),
          Core::Env::ROOT_DIR.join("rsrc"),
        ].find { |p| Dir.exists?(p) } || lapis_base.join("rsrc")

        if !File.exists?(rsrc_dir.join("gdextension_interface.h")) && Core::BakedFileSystem.has_file?("rsrc/gdextension_interface.h")
          FileUtils.mkdir_p(rsrc_dir) unless Dir.exists?(rsrc_dir)
          Core::BakedFileSystem.extract_file("rsrc/gdextension_interface.h", rsrc_dir.join("gdextension_interface.h"))
        end

        FileUtils.mkdir_p(dest_bridge.parent) unless Dir.exists?(dest_bridge.parent)
        if cxx = (Process.find_executable("g++") || Process.find_executable("clang++"))
          Core::Logger.step("Deps", "Compiling GDExtension bridge (#{dest_bridge.basename}) from embedded C++ source...")
          inc_flags = ["-I", rsrc_dir.to_s, "-I", bridge_dir.to_s]
          args = if Core::Env.macos?
                   ["-dynamiclib", "-std=c++17", "-O2", "-fPIC"] + inc_flags + [bridge_cpp.to_s, "-o", dest_bridge.to_s]
                 elsif Core::Env.windows?
                   ["-shared", "-std=c++17", "-O2", "-static", "-static-libgcc", "-static-libstdc++"] + inc_flags + [bridge_cpp.to_s, "-o", dest_bridge.to_s]
                 else
                   ["-shared", "-fPIC", "-std=c++17", "-O2"] + inc_flags + [bridge_cpp.to_s, "-o", dest_bridge.to_s]
                 end
          status = Core::ProcessRunner.run(cxx, args)
          return status.success? && File.exists?(dest_bridge) && File.size(dest_bridge) > 0
        elsif Core::Env.windows? && (cl = (Process.find_executable("cl.exe") || Process.find_executable("cl")))
          Core::Logger.step("Deps", "Compiling GDExtension bridge (#{dest_bridge.basename}) via MSVC...")
          status = Core::ProcessRunner.run(cl, ["/nologo", "/std:c++17", "/O2", "/EHsc", "/LD", "/I#{rsrc_dir}", "/I#{bridge_dir}", bridge_cpp.to_s, "/Fe:#{dest_bridge}"], chdir: dest_bridge.parent.to_s)
          return status.success? && File.exists?(dest_bridge) && File.size(dest_bridge) > 0
        end
        false
      rescue
        false
      end

      private def self.compile_plugin_fallback(proj_dir : Path, dest_plugin : Path) : Bool
        plugin_cr = [
          proj_dir.join("lib/lapis/src/editor/plugin.cr"),
          Core::Env::ROOT_DIR.join("src/editor/plugin.cr"),
        ].find { |p| File.exists?(p) }
        return false unless plugin_cr
        return false unless Process.find_executable("crystal")

        lapis_src = plugin_cr.parent.parent
        lib_dir = proj_dir.join("lib")
        std_cpath = Core::ProcessRunner.capture("crystal", ["env", "CRYSTAL_PATH"])[:output].strip
        cpath = [lapis_src.to_s, lib_dir.to_s, std_cpath].reject(&.empty?).uniq.join(Core::Env.path_sep)

        FileUtils.mkdir_p(dest_plugin.parent) unless Dir.exists?(dest_plugin.parent)
        Core::Logger.step("Deps", "Compiling Godot editor integration plugin (#{dest_plugin.basename})...")
        cmd_args = ["build", plugin_cr.to_s, "-o", dest_plugin.to_s, "--link-flags", Core::Env.link_flags, "-Dlibgodot_addon", "-Deditor"]
        cmd_args << "--single-module" if Core::Env.linux?
        status = Core::ProcessRunner.run("crystal", cmd_args, env: {"CRYSTAL_PATH" => cpath}, chdir: proj_dir.to_s)
        status.success? && File.exists?(dest_plugin) && File.size(dest_plugin) > 0
      rescue
        false
      end

      # Purges any existing crystal_bridge or plugin binary inside a standalone project whose embedded
      # target Godot version does not match `expected_ver` (e.g. a leftover 4.8-rc1 bridge in a 4.8-stable project).
      def self.purge_mismatched_project_binaries(proj : Path, expected_ver : String) : Bool
        bridge_file = Core::Env.bridge_file
        plugin_file = Core::Env.plugin_file
        purged = false

        targets = [
          proj.join("bin", bridge_file),
          proj.join("bin", plugin_file),
          proj.join("addons/crystal_integration/bin", bridge_file),
          proj.join("addons/crystal_integration/bin", plugin_file),
        ]

        addons_parent = proj.join("addons")
        if Dir.exists?(addons_parent)
          Dir.each_child(addons_parent) do |sub_name|
            next if sub_name == "crystal_integration"
            sub_bridge = addons_parent.join(sub_name, "bin", bridge_file)
            targets << sub_bridge if File.exists?(sub_bridge)
          end
        end

        targets.uniq.each do |bin_path|
          next unless File.exists?(bin_path)
          unless Core::GodotFinder.binary_matches_godot_version?(bin_path, expected_ver)
            begin
              File.delete(bin_path)
              purged = true
              Core::Logger.step("Deps", "Purged outdated #{bin_path.relative_to(proj)} (expected Godot #{expected_ver})")
            rescue ex
              Core::Logger.debug("Could not delete outdated binary #{bin_path}: #{ex.message}")
            end
          end
        end

        purged
      end

      # Ensures crystal_bridge.<ext> and (when need_plugin is true) plugin.<ext> plus CRT DLLs
      # matching the project's expected Godot version are available on the host and staged into
      # the standalone project's bin/ and addons/ directories. Returns true if stale binaries were purged.
      def self.ensure_bridge_and_plugin(project_dir : Path, need_plugin : Bool = true, force : Bool = false) : Bool
        proj = project_dir.expand
        return false if Core::Env.is_libgodot_repo?(proj)

        bridge_file = Core::Env.bridge_file
        plugin_file = Core::Env.plugin_file
        has_ci_addon = Dir.exists?(proj.join("addons/crystal_integration"))
        effective_need_plugin = need_plugin && has_ci_addon

        expected_ver = Core::GodotFinder.expected_version(proj.to_s)
        purged_stale = purge_mismatched_project_binaries(proj, expected_ver)
        effective_force = force || purged_stale

        cand_dirs = Core::Env.candidate_runtime_dirs(proj)
        bridge_src = cand_dirs.compact_map do |d|
          cand = d.join(bridge_file)
          cand if File.exists?(cand) && Core::GodotFinder.binary_matches_godot_version?(cand, expected_ver)
        end.first?
        plugin_src = cand_dirs.compact_map do |d|
          cand = d.join(plugin_file)
          cand if File.exists?(cand) && Core::GodotFinder.binary_matches_godot_version?(cand, expected_ver)
        end.first?

        cache_dir = Core::Env.user_runtime_cache_dir(expected_ver)
        allow_auto = ENV["LAPIS_NO_AUTO_GODOT"]? != "1" && ENV["LAPIS_OFFLINE"]? != "1"

        if (bridge_src.nil? || (effective_need_plugin && plugin_src.nil?)) && allow_auto
          if fetch_prebuilt_addon_binaries(expected_ver, cache_dir)
            cand_dirs = Core::Env.candidate_runtime_dirs(proj)
            bridge_src ||= cand_dirs.compact_map do |d|
              cand = d.join(bridge_file)
              cand if File.exists?(cand) && Core::GodotFinder.binary_matches_godot_version?(cand, expected_ver)
            end.first?
            plugin_src ||= cand_dirs.compact_map do |d|
              cand = d.join(plugin_file)
              cand if File.exists?(cand) && Core::GodotFinder.binary_matches_godot_version?(cand, expected_ver)
            end.first?
          end
        end

        if bridge_src.nil? && ENV["LAPIS_NO_AUTO_GODOT"]? != "1"
          cached_bridge = cache_dir.join(bridge_file)
          if compile_bridge_fallback(proj, cached_bridge) && Core::GodotFinder.binary_matches_godot_version?(cached_bridge, expected_ver)
            bridge_src = cached_bridge
          end
        end

        if effective_need_plugin && plugin_src.nil? && ENV["LAPIS_NO_AUTO_GODOT"]? != "1"
          cached_plugin = cache_dir.join(plugin_file)
          if compile_plugin_fallback(proj, cached_plugin) && Core::GodotFinder.binary_matches_godot_version?(cached_plugin, expected_ver)
            plugin_src = cached_plugin
          end
        end

        proj_bin = proj.join("bin")
        FileUtils.mkdir_p(proj_bin) unless Dir.exists?(proj_bin)
        File.write(proj_bin.join(".gdignore"), "") unless File.exists?(proj_bin.join(".gdignore"))

        if bs = bridge_src
          copy_versioned_binary(bs, proj_bin.join(bridge_file), expected_ver, force: effective_force)
          if has_ci_addon
            ci_bin = proj.join("addons/crystal_integration/bin")
            FileUtils.mkdir_p(ci_bin) unless Dir.exists?(ci_bin)
            copy_versioned_binary(bs, ci_bin.join(bridge_file), expected_ver, force: effective_force)
          end

          addons_parent = proj.join("addons")
          if Dir.exists?(addons_parent)
            Dir.each_child(addons_parent) do |sub_name|
              next if sub_name == "crystal_integration"
              sub_dir = addons_parent.join(sub_name)
              next unless Dir.exists?(sub_dir)
              gdexts = Dir.glob(sub_dir.join("**/*.gdextension").to_s.gsub('\\', '/'))
              if gdexts.any? { |gf| (File.read(gf) rescue "").includes?("crystal_bridge") }
                sub_bin = sub_dir.join("bin")
                FileUtils.mkdir_p(sub_bin) unless Dir.exists?(sub_bin)
                copy_versioned_binary(bs, sub_bin.join(bridge_file), expected_ver, force: effective_force)
              end
            end
          end
        end

        if effective_need_plugin && (ps = plugin_src)
          ci_bin = proj.join("addons/crystal_integration/bin")
          FileUtils.mkdir_p(ci_bin) unless Dir.exists?(ci_bin)
          copy_versioned_binary(ps, ci_bin.join(plugin_file), expected_ver, force: effective_force)
          copy_versioned_binary(ps, proj_bin.join(plugin_file), expected_ver, force: effective_force)
        end

        # Also stage embedded compiler & companion runtime shared/static libs when present in candidate_runtime_dirs
        emb_name = Core::ToolChecker.embedded_compiler_filename
        companion_names = [emb_name] + if Core::Env.linux?
          ["libgc.so", "libgc.so.1", "libpcre2-8.so", "libpcre2-8.so.0"]
        elsif Core::Env.windows?
          ["gc.dll", "pcre2-8.dll", "iconv-2.dll", "libz.dll", "yaml.dll", "libffi-8.dll", "libcrypto-4-x64.dll", "libssl-4-x64.dll"]
        else
          ["libgc.1.dylib", "libgc.dylib", "libpcre2-8.a"]
        end

        emb_src_dir : Path? = nil
        companion_names.each do |cname|
          if csrc = cand_dirs.compact_map { |d| p = d.join(cname); p if File.exists?(p) }.first?
            emb_src_dir = csrc.parent if cname == emb_name
            safe_copy(csrc, proj_bin.join(cname)) if cname != emb_name
            if has_ci_addon
              ci_bin = proj.join("addons/crystal_integration/bin")
              FileUtils.mkdir_p(ci_bin) unless Dir.exists?(ci_bin)
              safe_copy(csrc, ci_bin.join(cname))
            end
          end
        end

        # Copy all companion LLVM/LLD/GC/PCRE2 libraries bundled alongside liblapis_compiler
        # (such as liblld*.dylib, libLLVM*.dylib, libzstd*.dylib, libz3*.dylib on macOS) so
        # @rpath / @loader_path dlopen succeeds in isolated standalone projects.
        if (esrc_dir = emb_src_dir) && Dir.exists?(esrc_dir)
          if Core::Env.macos?
            Dir.each_child(esrc_dir) do |fn|
              next unless fn.starts_with?("lib") && (fn.ends_with?(".dylib") || fn.ends_with?(".a"))
              next if fn.in?("libgodot.dylib", "libgame.dylib", "game.dylib", "crystal_bridge.dylib", "plugin.dylib")
              src_f = esrc_dir.join(fn)
              next unless File.file?(src_f)
              if has_ci_addon
                ci_bin = proj.join("addons/crystal_integration/bin")
                FileUtils.mkdir_p(ci_bin) unless Dir.exists?(ci_bin)
                safe_copy(src_f, ci_bin.join(fn))
              else
                safe_copy(src_f, proj_bin.join(fn))
              end
            end
          elsif Core::Env.linux?
            Dir.each_child(esrc_dir) do |fn|
              next unless fn.starts_with?("lib") && (fn.ends_with?(".so") || fn.includes?(".so.") || fn.ends_with?(".a"))
              next if fn.in?("libgodot.so", "libgame.so", "game.so", "crystal_bridge.so", "plugin.so")
              src_f = esrc_dir.join(fn)
              next unless File.file?(src_f)
              if has_ci_addon
                ci_bin = proj.join("addons/crystal_integration/bin")
                FileUtils.mkdir_p(ci_bin) unless Dir.exists?(ci_bin)
                safe_copy(src_f, ci_bin.join(fn))
              else
                safe_copy(src_f, proj_bin.join(fn))
              end
            end
          elsif Core::Env.windows?
            win_libs_src = [esrc_dir.join("lib/windows"), esrc_dir.parent.join("lib/windows"), esrc_dir.join("lib"), esrc_dir.parent.join("lib")].find do |d|
              Dir.exists?(d) && File.exists?(d.join("gc.lib"))
            end
            if wsrc = win_libs_src
              target_wlib = has_ci_addon ? proj.join("addons/crystal_integration/lib/windows") : proj_bin.join("lib")
              FileUtils.mkdir_p(target_wlib) unless Dir.exists?(target_wlib)
              Dir.each_child(wsrc) do |lf|
                next unless lf.ends_with?(".lib")
                safe_copy(wsrc.join(lf), target_wlib.join(lf))
              end
            end
          end
        end

        purged_stale
      end

      def self.copy_versioned_binary(src : Path | String, dst : Path | String, expected_ver : String, force : Bool = false) : Bool
        return false unless File.exists?(src)
        return true if File.expand_path(src.to_s) == File.expand_path(dst.to_s)

        if Core::WorkspaceRelocator.reparse_point_or_symlink?(dst)
          Core::WorkspaceRelocator.unlink_reparse_point!(dst)
        end

        if !force && File.exists?(dst) && Core::GodotFinder.binary_matches_godot_version?(dst, expected_ver)
          return safe_copy(src, dst)
        end

        begin
          dst_path = dst.to_s
          dst_dir = File.dirname(dst_path)
          FileUtils.mkdir_p(dst_dir) unless Dir.exists?(dst_dir)
          src_mtime = File.info?(src.to_s).try(&.modification_time)
          FileUtils.cp(src.to_s, dst_path)
          File.touch(dst_path, src_mtime) if src_mtime rescue nil
          File.chmod(dst_path, 0o755) unless Core::Env.windows?
          Core::Logger.debug("Copied version-verified #{src} -> #{dst}")
          true
        rescue ex
          Core::Logger.debug("Skipped copy to #{dst} (possibly file-locked): #{ex.message}")
          false
        end
      end

      def self.safe_copy(src : Path | String, dst : Path | String) : Bool
        return false unless File.exists?(src)
        return true if File.expand_path(src.to_s) == File.expand_path(dst.to_s)

        begin
          dst_path = dst.to_s
          if Core::WorkspaceRelocator.reparse_point_or_symlink?(dst_path)
            Core::WorkspaceRelocator.unlink_reparse_point!(dst_path)
          end
          src_info = File.info(src)
          # Only skip copy if dst exists with identical size and modification_time
          if File.exists?(dst_path)
            dst_info = File.info(dst_path)
            if src_info.size == dst_info.size && src_info.modification_time == dst_info.modification_time
              return true
            end
          end

          dst_dir = File.dirname(dst_path)
          FileUtils.mkdir_p(dst_dir) unless Dir.exists?(dst_dir)
          FileUtils.cp(src.to_s, dst_path)
          File.touch(dst_path, src_info.modification_time) rescue nil
          Core::Logger.debug("Copied #{src} -> #{dst}")
          true
        rescue ex
          Core::Logger.debug("Skipped copy to #{dst} (possibly file-locked): #{ex.message}")
          false
        end
      end

      def self.print_help
        puts <<-HELP
\e[35m=== Lapis: Runtime Dependencies Manager ===\e[0m

Usage: lapis deps [options]

Options:
  -t, --target-bin=DIR  Explicit target bin directory to synchronize dependencies to
  --addon               Stage only GDExtension addon dependencies (crystal_bridge & CRT, excluding libgodot)
  -h, --help            Show this help screen

Examples:
  lapis deps
  lapis deps -t custom/game/bin
  lapis deps -t addons/my_addon/bin --addon
HELP
      end

      def self.run(args : Array(String)) : Int32
        if args.includes?("-h") || args.includes?("--help")
          print_help
          return 0
        end

        target_bin : String? = nil
        addon_only = false
        skip_engine_extract = false
        OptionParser.parse(args) do |parser|
          parser.banner = "Usage: lapis deps [options]"
          parser.on("-t DIR", "--target-bin=DIR", "Explicit target bin directory") { |dir| target_bin = dir }
          parser.on("--addon", "Stage only GDExtension addon dependencies (crystal_bridge & CRT, excluding libgodot)") { addon_only = true }
          parser.on("--skip-engine-extract", "Do not extract embedded lib/lapis when absent") { skip_engine_extract = true }
          parser.on("-h", "--help", "Show help") { print_help; exit 0 }
        end

        if target_bin.try { |tb| tb.includes?("addons/") || tb.includes?("addons\\") }
          addon_only = true
        end

        root = Core::Env::ROOT_DIR
        proj_dir = Core::Env.find_project_dir((tb = target_bin) ? Path.new(tb).expand : root) || root
        host_proj_dir : Path? = if proj_dir.parent.basename == "addons" &&
                                   (File.exists?(proj_dir.parent.parent.join("project.godot")) || File.exists?(proj_dir.parent.parent.join("shard.yml")))
          proj_dir.parent.parent
        else
          nil
        end
        is_nested_addon = !host_proj_dir.nil?
        ver_proj = (!File.exists?(proj_dir.join("godot-version.yml")) && (hp = host_proj_dir)) ? hp : proj_dir
        bin_dirs = Core::Env.collect_target_bin_dirs(root, target_bin)
        raw_cands = Core::Env.candidate_runtime_dirs(proj_dir)
        if hp = host_proj_dir
          raw_cands = Core::Env.candidate_runtime_dirs(hp) + raw_cands
        end
        candidate_dirs = (raw_cands + Core::Env.candidate_runtime_dirs(root)).uniq
        is_repo = Core::Env.is_libgodot_repo?(root)

        root_bin = root.join("bin")
        if target_bin.nil? && is_repo
          FileUtils.mkdir_p(root_bin) unless Dir.exists?(root_bin)
        end

        if Core::Env.windows?
          # 1. Locate Crystal runtime DLLs (gc.dll, iconv-2.dll, pcre2-8.dll) & companion stdlib DLLs (libz, yaml, libffi, OpenSSL)
          runtime_dlls = [
            "gc.dll",
            "iconv-2.dll",
            "pcre2-8.dll",
            "libz.dll",
            "zlib1.dll",
            "yaml.dll",
            "libffi-8.dll",
            "libcrypto-4-x64.dll",
            "libssl-4-x64.dll",
            "libcrypto-3-x64.dll",
            "libssl-3-x64.dll",
          ]
          candidate_dirs.each do |c_dir|
            next unless Dir.exists?(c_dir)
            Dir.each_child(c_dir) do |fn|
              lc = fn.downcase
              if (lc.starts_with?("libcrypto-") || lc.starts_with?("libssl-") || lc.starts_with?("zlib") || lc == "libz.dll") && lc.ends_with?(".dll")
                runtime_dlls << fn unless runtime_dlls.includes?(fn)
              end
            end
          end

          runtime_dlls.each do |dll|
            src = candidate_dirs.compact_map { |d| d.join(dll) if File.exists?(d.join(dll)) }.first?

            if src
              if target_bin.nil? && is_repo
                safe_copy(src, root_bin.join(dll))
              end

              bin_dirs.each do |d|
                FileUtils.mkdir_p(d) unless Dir.exists?(d)
                safe_copy(src, d.join(dll))
              end
            end
          end

          # 1b. Stage LibVLC runtime DLLs (libvlc.dll, libvlccore.dll) when project uses Emerald
          uses_emerald = Dir.exists?(proj_dir.join("addons/emerald")) ||
                         Dir.exists?(proj_dir.join("lib/emerald")) ||
                         (File.exists?(proj_dir.join("shard.yml")) && (File.read(proj_dir.join("shard.yml")) rescue "").includes?("emerald"))
          if uses_emerald
            vlc_dirs = [] of Path
            if (env_vlc = ENV["VLC_PATH"]?) && !env_vlc.empty?
              vlc_dirs << Path.new(env_vlc)
            end
            vlc_dirs << Path.new("C:\\Program Files\\VideoLAN\\VLC")
            vlc_dirs << Path.new("C:\\Program Files (x86)\\VideoLAN\\VLC")
            vlc_dirs.concat(candidate_dirs)

            ["libvlc.dll", "libvlccore.dll"].each do |vlc_dll|
              if vlc_src = vlc_dirs.compact_map { |vd| vd.join(vlc_dll) if File.exists?(vd.join(vlc_dll)) }.first?
                bin_dirs.each do |d|
                  FileUtils.mkdir_p(d) unless Dir.exists?(d)
                  safe_copy(vlc_src, d.join(vlc_dll))
                end
              end
            end
          end

          # 2. Locate libgodot.dll (skipped for GDExtension addons)
          unless addon_only
            libgodot_src = candidate_dirs.compact_map { |d| d.join("libgodot.dll") if File.exists?(d.join("libgodot.dll")) }.first?
            unless libgodot_src
              godot_src_dll = root.join("godot-src/bin/godot.windows.template_debug.x86_64.dll")
              libgodot_src = godot_src_dll if File.exists?(godot_src_dll)
            end

            if libgodot_src
              if target_bin.nil? && is_repo
                safe_copy(libgodot_src, root_bin.join("libgodot.dll"))
              end

              bin_dirs.each do |d|
                FileUtils.mkdir_p(d) unless Dir.exists?(d)
                safe_copy(libgodot_src, d.join("libgodot.dll"))
              end
            end
          end

          # 3. Locate crystal_bridge.dll matching expected Godot version
          expected_ver = Core::GodotFinder.expected_version(ver_proj.to_s)
          bridge_src = candidate_dirs.compact_map do |d|
            cand = d.join(Core::Env.bridge_file)
            cand if File.exists?(cand) && Core::GodotFinder.binary_matches_godot_version?(cand, expected_ver)
          end.first?
          if bridge_src
            if target_bin.nil? && is_repo
              copy_versioned_binary(bridge_src, root_bin.join(Core::Env.bridge_file), expected_ver)
            end

            bin_dirs.each do |d|
              FileUtils.mkdir_p(d) unless Dir.exists?(d)
              copy_versioned_binary(bridge_src, d.join(Core::Env.bridge_file), expected_ver)
            end
          end

          # 4. Also libgodot.lib if present (skipped for GDExtension addons)
          unless addon_only
            libgodot_lib = candidate_dirs.compact_map { |d| d.join("libgodot.lib") if File.exists?(d.join("libgodot.lib")) }.first?
            if libgodot_lib
              if target_bin.nil? && is_repo
                safe_copy(libgodot_lib, root_bin.join("libgodot.lib"))
              end

              bin_dirs.each do |d|
                FileUtils.mkdir_p(d) unless Dir.exists?(d)
                safe_copy(libgodot_lib, d.join("libgodot.lib"))
              end
            end
          end
        else
          # Linux / macOS
          posix_runtime_libs = Core::Env.macos? ? ["libgc.1.dylib", "libgc.dylib", "libpcre2-8.a"] : ["libgc.so", "libgc.so.1", "libpcre2-8.so", "libpcre2-8.so.0"]
          posix_runtime_libs.each do |rlib|
            if rsrc = candidate_dirs.compact_map { |d| d.join(rlib) if File.exists?(d.join(rlib)) }.first?
              if target_bin.nil? && is_repo
                safe_copy(rsrc, root_bin.join(rlib))
              end
              bin_dirs.each do |d|
                FileUtils.mkdir_p(d) unless Dir.exists?(d)
                safe_copy(rsrc, d.join(rlib))
              end
            end
          end

          unless addon_only
            lib_file = "libgodot.#{Core::Env.dll_ext}"
            libgodot_src = candidate_dirs.compact_map { |d| d.join(lib_file) if File.exists?(d.join(lib_file)) }.first?
            if libgodot_src
              if target_bin.nil? && is_repo
                safe_copy(libgodot_src, root_bin.join(lib_file))
              end

              bin_dirs.each do |d|
                FileUtils.mkdir_p(d) unless Dir.exists?(d)
                safe_copy(libgodot_src, d.join(lib_file))
              end
            end
          end

          expected_ver = Core::GodotFinder.expected_version(ver_proj.to_s)
          bridge_file = Core::Env.bridge_file
          bridge_src = candidate_dirs.compact_map do |d|
            cand = d.join(bridge_file)
            cand if File.exists?(cand) && Core::GodotFinder.binary_matches_godot_version?(cand, expected_ver)
          end.first?
          if bridge_src
            if target_bin.nil? && is_repo
              copy_versioned_binary(bridge_src, root_bin.join(bridge_file), expected_ver)
            end

            bin_dirs.each do |d|
              FileUtils.mkdir_p(d) unless Dir.exists?(d)
              copy_versioned_binary(bridge_src, d.join(bridge_file), expected_ver)
            end
          end
        end

        # Ensure lib/lapis engine bindings exist for root standalone projects (never extract into nested addons/*/lib/lapis)
        if !addon_only && !is_nested_addon && !skip_engine_extract &&
           File.exists?(proj_dir.join("shard.yml")) &&
           !Dir.exists?(proj_dir.join("lib/lapis/src")) &&
           !Core::Env.is_libgodot_repo?(proj_dir)
          if Core::BakedFileSystem.files_with_prefix("src").size > 0
            Core::Logger.step("Deps", "Extracting embedded Lapis engine library into #{proj_dir.basename}/lib/lapis...")
            Core::BakedFileSystem.extract_engine_lib(proj_dir.join("lib/lapis"))
          end
        end

        Core::Logger.step("Deps", "Runtime libraries verified and synced across #{bin_dirs.size} destinations")
        0
      end
    end
  end
end
