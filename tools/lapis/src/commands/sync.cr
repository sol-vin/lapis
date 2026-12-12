require "../core/env"
require "../core/logger"
require "../core/baked_file_system"
require "../core/workspace_relocator"
require "./deps"
require "./shard_manager"
require "file_utils"
require "option_parser"

module Lapis
  module Commands
    module Sync
      def self.safe_copy(src : Path | String, dst : Path | String, dry_run : Bool = false) : Bool
        return false unless File.exists?(src)
        return false if Core::Env.is_foreign_binary?(src)
        return true if File.expand_path(src.to_s) == File.expand_path(dst.to_s)

        if dry_run
          Core::Logger.info("[Dry Run] Would sync #{src} -> #{dst}")
          return true
        end

        begin
          dst_path = dst.to_s
          if Core::WorkspaceRelocator.reparse_point_or_symlink?(dst_path)
            Core::WorkspaceRelocator.unlink_reparse_point!(dst_path)
          end
          src_info = File.info(src)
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
          Core::Logger.debug("Synced #{src} -> #{dst}")
          true
        rescue ex
          Core::Logger.debug("Skipped sync to #{dst} (file locked): #{ex.message}")
          false
        end
      end

      # Sync addons directory tree recursively, preserving structure while skipping build/dependency dirs
      def self.sync_addon_directory(src_addon : Path, dst_addon : Path, dry_run : Bool = false)
        return unless Dir.exists?(src_addon)
        FileUtils.mkdir_p(dst_addon) unless dry_run || Dir.exists?(dst_addon)
        sync_addon_tree_step(src_addon, src_addon, dst_addon, dry_run)
      end

      private def self.sync_addon_tree_step(root_addon : Path, current_src : Path, dst_addon : Path, dry_run : Bool) : Nil
        Dir.each_child(current_src) do |entry|
          full_src = current_src.join(entry)
          rel = full_src.relative_to(root_addon)
          rel_str = rel.to_s.gsub('\\', '/')
          top_seg = rel_str.split('/').first
          next if {"bin", "rsrc", "lib", ".shards", ".crystal", ".git", ".godot"}.includes?(top_seg)

          if reparse_point_or_symlink?(full_src)
            next if Dir.exists?(full_src)
          end

          if Dir.exists?(full_src)
            sync_addon_tree_step(root_addon, full_src, dst_addon, dry_run)
          else
            next if rel_str.ends_with?(".uid") || rel_str.ends_with?(".import")
            safe_copy(full_src, dst_addon.join(rel), dry_run: dry_run)
          end
        end
      end

      # Remove stray monorepo addon-sync shell directories (template, template-addon, performance, bin/addons)
      # from standalone consumer projects where they do not belong.
      def self.purge_stray_monorepo_dirs(project_dir : Path, dry_run : Bool = false) : Int32
        return 0 if Core::Env.is_libgodot_repo?(project_dir)

        purged = 0
        ["template", "template-addon", "performance"].each do |dir_name|
          sub = project_dir.join(dir_name)
          next unless Dir.exists?(sub)
          # Only purge if it is an accidental addon-sync shell (no project.godot or shard.yml)
          if !File.exists?(sub.join("project.godot")) && !File.exists?(sub.join("shard.yml"))
            if dry_run
              Core::Logger.info("[Dry Run] Would remove stray directory: #{sub}")
            else
              FileUtils.rm_rf(sub) rescue nil
              Core::Logger.debug("Removed stray directory: #{sub}")
            end
            purged += 1
          end
        end

        bin_addons = project_dir.join("bin/addons")
        if Dir.exists?(bin_addons)
          if dry_run
            Core::Logger.info("[Dry Run] Would remove stray directory: #{bin_addons}")
          else
            FileUtils.rm_rf(bin_addons) rescue nil
            Core::Logger.debug("Removed stray directory: #{bin_addons}")
          end
          purged += 1
        end

        orphan_libgodot = project_dir.join("src/libgodot")
        if Dir.exists?(orphan_libgodot) && !File.exists?(project_dir.join("src/libgodot.cr")) &&
           (Dir.children(orphan_libgodot) rescue [] of String) == ["generated"]
          if dry_run
            Core::Logger.info("[Dry Run] Would remove stray generated engine bindings: #{orphan_libgodot}")
          else
            FileUtils.rm_rf(orphan_libgodot) rescue nil
            Core::Logger.debug("Removed stray generated engine bindings: #{orphan_libgodot}")
          end
          purged += 1
        end

        poisoned_uid_found = false
        uid_pattern = project_dir.to_s.gsub('\\', '/') + "/**/*.uid"
        Dir.glob(uid_pattern).each do |uid_file|
          rel_uid = Path.new(uid_file).relative_to(project_dir).to_s.gsub('\\', '/')
          next if rel_uid.starts_with?(".git/") || rel_uid.starts_with?("lib/")
          uid_text = (File.read(uid_file) rescue "").strip
          if uid_text == "uid://a"
            poisoned_uid_found = true
            if dry_run
              Core::Logger.info("[Dry Run] Would remove poisoned UID sidecar: #{uid_file}")
            else
              File.delete(uid_file) rescue nil
              Core::Logger.debug("Removed poisoned UID sidecar: #{uid_file}")
            end
            purged += 1
          end
        end

        fs_cache = project_dir.join(".godot/editor/filesystem_cache10")
        cache_poisoned = poisoned_uid_found
        if File.exists?(fs_cache)
          content = File.read(fs_cache) rescue ""
          cache_poisoned = true if content.includes?("::uid://a::")
        end

        if cache_poisoned
          unless dry_run
            File.delete(fs_cache) if File.exists?(fs_cache)
            uid_bin = project_dir.join(".godot/uid_cache.bin")
            File.delete(uid_bin) if File.exists?(uid_bin)
          end
          purged += 1 unless poisoned_uid_found
        end

        purged
      end

      # Returns true if `path` is a symlink or Windows NTFS reparse point (both `<SYMLINKD>` and `<JUNCTION>`),
      # without following the link target. Real directories always return false.
      def self.reparse_point_or_symlink?(path : Path) : Bool
        Core::WorkspaceRelocator.reparse_point_or_symlink?(path)
      end

      # Remove recursive Crystal shard symlinks (lib/<shard>/lib -> .. and addons/<addon>/lib/<shard>/lib -> ..)
      # created by `shards install` / `shards update`. On Windows, `<SYMLINKD> lib [..]` and `<JUNCTION> lib [..]` create an infinite
      # directory cycle (`lib/x/lib/x/...`) that breaks C++ `std::filesystem::recursive_directory_iterator`
      # in external level editors such as TrenchBroom once paths exceed MAX_PATH.
      def self.purge_recursive_shard_symlinks(project_dir : Path, dry_run : Bool = false) : Int32
        purged = 0
        lib_roots = [project_dir.join("lib")]
        addons_dir = project_dir.join("addons")
        if Dir.exists?(addons_dir)
          Dir.each_child(addons_dir) do |addon_name|
            addon_lib = addons_dir.join(addon_name, "lib")
            lib_roots << addon_lib if Dir.exists?(addon_lib)
          end
        end

        lib_roots.each do |lib_root|
          next unless Dir.exists?(lib_root)
          Dir.each_child(lib_root) do |shard_name|
            shard_dir = lib_root.join(shard_name)
            next unless Dir.exists?(shard_dir)
            nested_lib = shard_dir.join("lib")
            next unless reparse_point_or_symlink?(nested_lib)

            if dry_run
              Core::Logger.info("[Dry Run] Would remove recursive shard symlink: #{nested_lib}")
            else
              begin
                Core::WorkspaceRelocator.unlink_reparse_point!(nested_lib.to_s)
                File.delete(nested_lib) if reparse_point_or_symlink?(nested_lib)
                Core::Logger.debug("Removed recursive shard symlink: #{nested_lib}")
              rescue ex
                Core::Logger.debug("Skipped removing recursive shard symlink #{nested_lib}: #{ex.message}")
                next
              end
            end
            purged += 1
          end
        end

        purged
      end

      def self.topological_sort_extensions(
        entries : Array(String),
        addon_for_ext : Hash(String, String),
        ext_for_addon : Hash(String, String),
        deps_for_addon : Hash(String, Array(String)),
      ) : Array(String)
        sorted = [] of String
        visited = Set(String).new
        visiting = Set(String).new

        entries.each do |entry|
          visit_ext_node(entry, addon_for_ext, ext_for_addon, deps_for_addon, visited, visiting, sorted)
        end
        sorted
      end

      private def self.visit_ext_node(
        ext_item : String,
        addon_for_ext : Hash(String, String),
        ext_for_addon : Hash(String, String),
        deps_for_addon : Hash(String, Array(String)),
        visited : Set(String),
        visiting : Set(String),
        sorted : Array(String),
      ) : Nil
        return if visited.includes?(ext_item)
        return if visiting.includes?(ext_item)
        visiting.add(ext_item)

        if a = addon_for_ext[ext_item]?
          deps_for_addon[a].each do |dep_name|
            if dep_ext = ext_for_addon[dep_name]?
              visit_ext_node(dep_ext, addon_for_ext, ext_for_addon, deps_for_addon, visited, visiting, sorted)
            end
          end
        end

        visiting.delete(ext_item)
        visited.add(ext_item)
        sorted << ext_item
      end

      # Ensure .godot/extension_list.cfg contains all active GDExtension manifests
      def self.ensure_extension_list(project_dir : Path)
        addons_dir = project_dir.join("addons")
        return unless Dir.exists?(addons_dir)

        godot_dir = project_dir.join(".godot")
        FileUtils.mkdir_p(godot_dir) unless Dir.exists?(godot_dir)

        is_monorepo = Core::Env.is_libgodot_repo?(project_dir)
        ext_list = godot_dir.join("extension_list.cfg")
        existing_lines = File.exists?(ext_list) ? File.read(ext_list).lines.map(&.strip).reject(&.empty?) : [] of String
        # Clean up legacy, wrong, or non-existent entries
        existing_lines.reject! do |l|
          if l.ends_with?("crystal_integration.gdextension")
            true
          elsif !is_monorepo && (l.starts_with?("res://template/") || l.starts_with?("res://template-addon/") || l.starts_with?("res://performance/"))
            true
          elsif l.starts_with?("res://")
            rel_file = l.sub("res://", "")
            !File.exists?(project_dir.join(rel_file))
          else
            false
          end
        end

        pattern = addons_dir.to_s.gsub('\\', '/') + "/**/*.gdextension"
        discovered_entries = [] of String
        Dir.glob(pattern).sort.each do |gdext_path|
          rel = Path.new(gdext_path).relative_to(project_dir).to_s.gsub('\\', '/')
          entry = "res://#{rel}"
          discovered_entries << entry unless discovered_entries.includes?(entry)
        end

        # Map each extension to its addon folder and inspect dependencies
        addon_for_ext = Hash(String, String).new
        ext_for_addon = Hash(String, String).new
        deps_for_addon = Hash(String, Array(String)).new { |h, k| h[k] = [] of String }

        discovered_entries.each do |ext_entry|
          # e.g. res://addons/dummy_dep_combat/dummy_dep_combat.gdextension
          clean_path = ext_entry.sub(/^res:\/\//, "")
          parts = clean_path.split('/')
          if parts.size >= 2 && parts[0] == "addons"
            aname = parts[1]
            addon_for_ext[ext_entry] = aname
            ext_for_addon[aname] = ext_entry

            cfg_file = project_dir.join("addons", aname, "plugin.cfg")
            if File.exists?(cfg_file)
              File.each_line(cfg_file) do |line|
                if line.strip =~ /dependencies\s*=\s*\[(.*)\]/
                  $1.scan(/["']([^"']+)["']/) do |m|
                    dep_name = m[1].strip
                    deps_for_addon[aname] << dep_name
                  end
                end
              end
            end
          end
        end

        # Topologically sort discovered extensions
        sorted_entries = topological_sort_extensions(discovered_entries, addon_for_ext, ext_for_addon, deps_for_addon)

        sorted_entries.each do |entry|
          unless existing_lines.includes?(entry)
            existing_lines << entry
          end
        end

        # If existing_lines has out-of-order dependencies, re-sort existing_lines based on sorted_entries
        existing_lines.sort_by! do |line|
          idx = sorted_entries.index(line)
          idx ? idx : 9999
        end

        # Always ensure primary crystal extension is at index 0 if crystal_integration addon exists
        primary_ext = "res://addons/crystal_integration/crystal.gdextension"
        if Dir.exists?(addons_dir.join("crystal_integration"))
          existing_lines.delete(primary_ext)
          existing_lines.unshift(primary_ext)
        end

        File.write(ext_list, existing_lines.join("\n") + "\n")
        Core::Logger.debug("Updated extension_list.cfg in #{project_dir}")
      end

      def self.print_help
        puts <<-HELP
\e[35m=== Lapis: Binary & Addon Synchronizer ===\e[0m

Usage: lapis sync [options]

Options:
  -t, --target-bin=DIR  Explicit target bin directory to synchronize to
  -n, --dry-run         Preview synchronization actions without modifying files
  --addons-only         Sync only GDExtension addons and manifests
  --bins-only           Sync only compiled binaries and runtime libraries
  -h, --help            Show this help screen

Examples:
  lapis sync
  lapis sync --dry-run
  lapis sync --addons-only
  lapis sync --bins-only
  lapis sync -t custom/game/bin
HELP
      end

      def self.run(args : Array(String)) : Int32
        if args.includes?("-h") || args.includes?("--help")
          print_help
          return 0
        end

        proj_path : String? = nil
        target_bin : String? = nil
        addons_only = false
        bins_only = false
        dry_run = false

        OptionParser.parse(args) do |parser|
          parser.banner = "Usage: lapis sync [options]"
          parser.on("-p PATH", "--path=PATH", "Project directory (default: current project)") { |dir| proj_path = dir }
          parser.on("-t DIR", "--target-bin=DIR", "Explicit target bin directory") { |dir| target_bin = dir }
          parser.on("--target=DIR", "Explicit target bin directory") { |dir| target_bin = dir }
          parser.on("-n", "--dry-run", "Preview synchronization actions without modifying files") { dry_run = true }
          parser.on("--addons-only", "Sync only addons and manifests") { addons_only = true }
          parser.on("--bins-only", "Sync only compiled binaries and runtime DLLs") { bins_only = true }
          parser.on("-h", "--help", "Show help") { print_help; exit 0 }
        end

        root = (pp = proj_path) ? Path.new(pp).expand : Core::Env.find_root
        is_monorepo = Core::Env.is_libgodot_repo?(root)
        bin_dir = root.join("bin")
        target_dirs = Core::Env.collect_target_bin_dirs(root, target_bin)

        purge_recursive_shard_symlinks(root, dry_run: dry_run)
        unless is_monorepo
          purge_stray_monorepo_dirs(root, dry_run: dry_run)
          ensure_extension_list(root) unless dry_run
        end

        # 1. Sync addons
        unless bins_only
          src_addon = root.join("addons/crystal_integration")
          if Dir.exists?(src_addon)
            addon_targets = [] of Path
            if is_monorepo
              addon_targets.concat([
                root.join("template/addons/crystal_integration"),
                root.join("template-addon/addons/crystal_integration"),
                root.join("performance/addons/crystal_integration"),
              ])

              examples_dir = root.join("examples")
              if Dir.exists?(examples_dir)
                Dir.each_child(examples_dir) do |child|
                  ex = examples_dir.join(child)
                  if Dir.exists?(ex)
                    addon_targets << ex.join("addons/crystal_integration")
                    ensure_extension_list(ex)
                  end
                end
              end

              ensure_extension_list(root.join("template"))
              ensure_extension_list(root.join("template-addon"))
              ensure_extension_list(root.join("performance"))
            end

            ensure_extension_list(root)

            curr = Path.new(Dir.current).expand
            if (File.exists?(curr.join("project.godot")) || Dir.exists?(curr.join("addons"))) && curr != root
              ensure_extension_list(curr)
            end

            addon_targets.each do |dst|
              sync_addon_directory(src_addon, dst, dry_run: dry_run)
            end
            Core::Logger.step("Sync", "Addons and manifests synchronized across #{addon_targets.size} targets")
          end
        end

        # 2. Sync binaries
        unless addons_only
          platform_files = Core::Env.platform_bin_files.dup

          # Purge foreign binaries from root bin directory
          Core::Env.purge_foreign_binaries(bin_dir) unless dry_run

          # For standalone projects, refresh crystal_bridge, plugin, and runtime DLLs from version-verified candidate runtime dirs
          if !is_monorepo
            expected_ver = Core::GodotFinder.expected_version(root.to_s)
            Commands::Deps.ensure_bridge_and_plugin(root, need_plugin: !bins_only) unless dry_run
            cand_dirs = Core::Env.candidate_runtime_dirs(root)
            FileUtils.mkdir_p(bin_dir) unless dry_run || Dir.exists?(bin_dir)
            versioned_libs = [Core::Env.bridge_file, Core::Env.plugin_file]
            (platform_files + [Core::Env.plugin_file]).each do |bin_name|
              is_ver_lib = versioned_libs.includes?(bin_name)
              src_cand = cand_dirs.find do |d|
                next false if d == bin_dir || !File.exists?(d.join(bin_name))
                is_ver_lib ? Core::GodotFinder.binary_matches_godot_version?(d.join(bin_name), expected_ver) : true
              end
              if src_cand
                if is_ver_lib && !dry_run
                  Commands::Deps.copy_versioned_binary(src_cand.join(bin_name), bin_dir.join(bin_name), expected_ver)
                else
                  safe_copy(src_cand.join(bin_name), bin_dir.join(bin_name), dry_run: dry_run)
                end
              end
            end
            Commands::Deps.run(["-t", bin_dir.to_s]) unless dry_run
          end

          synced_count = 0
          target_dirs.each do |dir|
            next if dir == bin_dir
            FileUtils.mkdir_p(dir) unless dry_run || Dir.exists?(dir)

            dir_str = dir.to_s.gsub('\\', '/')
            is_addon_bin = dir_str.includes?("/addons/") || dir_str.ends_with?("/addons")
            files_to_sync = if is_addon_bin
                              platform_files.reject { |f| f.starts_with?("libgodot") }
                            else
                              platform_files
                            end

            files_to_sync.each do |bin_name|
              src = if File.exists?(bin_dir.join(bin_name))
                      bin_dir.join(bin_name)
                    elsif File.exists?(root.join("addons/crystal_integration/bin").join(bin_name)) && root.join("addons/crystal_integration/bin") != dir
                      root.join("addons/crystal_integration/bin").join(bin_name)
                    else
                      nil
                    end

              if src && safe_copy(src, dir.join(bin_name), dry_run: dry_run)
                synced_count += 1
              end
            end

            if is_addon_bin
              ["libgodot.dll", "libgodot.lib", "libgodot.so", "libgodot.dylib"].each do |lg|
                stray = dir.join(lg)
                File.delete(stray) if !dry_run && File.exists?(stray)
              end
            end

            # plugin file is strictly synced to crystal_integration/bin and root bin
            is_crystal_integration = dir_str.ends_with?("addons/crystal_integration/bin") || dir_str == root.join("bin").to_s.gsub('\\', '/')
            plugin_target = dir.join(Core::Env.plugin_file)

            if is_crystal_integration
              src_plugin = bin_dir.join(Core::Env.plugin_file)
              safe_copy(src_plugin, plugin_target, dry_run: dry_run)
            else
              # Purge any stray plugin binaries from non-crystal_integration addon directories
              ["plugin.dll", "plugin.so", "plugin.dylib"].each do |p_lib|
                stray = dir.join(p_lib)
                File.delete(stray) if !dry_run && File.exists?(stray)
              end
            end

            # Purge foreign stray files (.cr, .cr.uid, ~* temporary shadow copies)
            if Dir.exists?(dir)
              Dir.each_child(dir) do |item|
                full_path = dir.join(item)
                next if Dir.exists?(full_path)

                if item.ends_with?(".cr") || item.ends_with?(".cr.uid") || item.starts_with?("~")
                  begin
                    File.delete(full_path) unless dry_run
                    Core::Logger.debug("Purged temporary file: #{full_path}")
                  rescue
                  end
                end
              end
            end
          end

          # Sync game binary to corresponding addons/crystal_integration/bin for consumer projects and root
          game_file = Core::Env.game_file
          consumer_projs = is_monorepo ? [".", "test", "template", "performance"] : ["."]
          if is_monorepo
            examples_dir = root.join("examples")
            if Dir.exists?(examples_dir)
              Dir.each_child(examples_dir) do |child|
                ex_dir = examples_dir.join(child)
                consumer_projs << "examples/#{child}" if File.directory?(ex_dir)
              end
            end
          end
          consumer_projs.each do |proj|
            proj_dir = root.join(proj)
            src_game = proj_dir.join("bin", game_file)
            if File.exists?(src_game)
              dst_game = proj_dir.join("addons/crystal_integration/bin", game_file)
              safe_copy(src_game, dst_game, dry_run: dry_run)
              if is_monorepo
                dst_bin_game = proj_dir.join("bin/addons/crystal_integration/bin", game_file)
                safe_copy(src_game, dst_bin_game, dry_run: dry_run)
              end
              if Core::Env.windows?
                src_pdb = proj_dir.join("bin", "game.pdb")
                if File.exists?(src_pdb)
                  safe_copy(src_pdb, proj_dir.join("addons/crystal_integration/bin", "game.pdb"), dry_run: dry_run)
                  if is_monorepo
                    safe_copy(src_pdb, proj_dir.join("bin/addons/crystal_integration/bin", "game.pdb"), dry_run: dry_run)
                  end
                end
              end
            end
          end

          Core::Logger.step("Sync", "Binaries synchronized across #{target_dirs.size} destinations")
        end

        consumer_dep_targets = is_monorepo ? ["test", "template", "template-addon", "performance", "benchmarks", "godot-src"] : [] of String
        if is_monorepo
          ex_dir_check = root.join("examples")
          if Dir.exists?(ex_dir_check)
            Dir.each_child(ex_dir_check) do |child|
              consumer_dep_targets << "examples/#{child}" if Dir.exists?(ex_dir_check.join(child))
            end
          end
        end
        (["."] + consumer_dep_targets).each do |proj|
          proj_dir = root.join(proj)
          next unless Dir.exists?(proj_dir)
          root_gd = proj_dir.join(".gdignore")
          File.write(root_gd, "") if !dry_run && (proj == "benchmarks" || proj == "godot-src") && !File.exists?(root_gd)
          bin_gd = proj_dir.join("bin/.gdignore")
          File.write(bin_gd, "") if !dry_run && Dir.exists?(proj_dir.join("bin")) && !File.exists?(bin_gd)

          if (!bins_only || !Core::BakedFileSystem.engine_libs_present?(proj_dir)) && File.exists?(proj_dir.join("shard.yml")) && (proj != "." || !is_monorepo)
            if proj != "." && Dir.exists?(root.join("src")) && is_monorepo
              dest_lapis = proj_dir.join("lib/lapis")
              FileUtils.mkdir_p(dest_lapis.join("src")) unless dry_run
              FileUtils.cp_r(root.join("src").to_s, dest_lapis.to_s) unless dry_run
              if File.exists?(root.join("shard.yml"))
                FileUtils.cp(root.join("shard.yml").to_s, dest_lapis.join("shard.yml").to_s) unless dry_run
              end
              if File.exists?(root.join("godot-version.yml"))
                FileUtils.cp(root.join("godot-version.yml").to_s, dest_lapis.join("godot-version.yml").to_s) unless dry_run
              end
              File.write(dest_lapis.join(".gdignore"), "") if !dry_run && !File.exists?(dest_lapis.join(".gdignore"))

              ["cradare2", "opal"].each do |dep_shard|
                if Dir.exists?(root.join("lib/#{dep_shard}/src"))
                  dest_dep = proj_dir.join("lib/#{dep_shard}")
                  FileUtils.mkdir_p(dest_dep) unless dry_run
                  FileUtils.cp_r(root.join("lib/#{dep_shard}/src").to_s, dest_dep.to_s) unless dry_run
                  if File.exists?(root.join("lib/#{dep_shard}/shard.yml"))
                    FileUtils.cp(root.join("lib/#{dep_shard}/shard.yml").to_s, dest_dep.join("shard.yml").to_s) unless dry_run
                  end
                  File.write(dest_dep.join(".gdignore"), "") if !dry_run && !File.exists?(dest_dep.join(".gdignore"))
                end
              end
            elsif !dry_run
              Commands::ShardManager.ensure_dependencies(proj_dir)
            end
          end

          purge_recursive_shard_symlinks(proj_dir, dry_run: dry_run)
          unless Core::Env.is_libgodot_repo?(proj_dir)
            Core::WorkspaceRelocator.heal!(proj_dir, dry_run: dry_run)
          end

          lib_gd = proj_dir.join("lib/.gdignore")
          if Dir.exists?(proj_dir.join("lib")) && !File.exists?(lib_gd)
            File.write(lib_gd, "") unless dry_run
          end
        end

        if is_monorepo && !bins_only
          # 4. Sync godot-version.yml across all consumer projects
          root_version_yml = root.join("godot-version.yml")
          if File.exists?(root_version_yml)
            ver = Core::GodotFinder.expected_version(root.to_s)
            # Synchronize tag in template shard specifications only if using remote github tag
            ["template", "template-addon"].each do |t_dir|
              ["shard.yml", "shard.release.yml"].each do |s_name|
                s_file = root.join(t_dir, s_name)
                if File.exists?(s_file)
                  content = File.read(s_file)
                  if content.includes?("github: sol-vin/lapis")
                    updated = content.gsub(/tag:\s*[^\r\n]+/, "tag: #{ver}")
                    File.write(s_file, updated) if !dry_run && updated != content
                  end
                end
              end
            end

            consumer_projs = ["test", "template", "template-addon", "performance"]
            examples_dir = root.join("examples")
            if Dir.exists?(examples_dir)
              Dir.each_child(examples_dir) do |child|
                ex = examples_dir.join(child)
                consumer_projs << "examples/#{child}" if Dir.exists?(ex)
              end
            end

            consumer_projs.each do |proj|
              proj_dir = root.join(proj)
              next unless Dir.exists?(proj_dir)
              dst_yml = proj_dir.join("godot-version.yml")
              safe_copy(root_version_yml, dst_yml, dry_run: dry_run)
            end
          end

          # 5. Sync src/bridge/godot_version.h
          bridge_dir = root.join("src/bridge")
          if Dir.exists?(bridge_dir)
            target_ver = Core::GodotFinder.expected_version(root.to_s)
            hdr = bridge_dir.join("godot_version.h")
            hdr_content = <<-H
// Auto-generated target Godot version for C++ GDExtension loader bridge
#pragma once

#ifndef LIBGODOT_TARGET_VERSION
#define LIBGODOT_TARGET_VERSION "#{target_ver}"
#endif

H
            if !dry_run && (!File.exists?(hdr) || File.read(hdr).gsub("\r\n", "\n") != hdr_content.gsub("\r\n", "\n"))
              begin
                File.write(hdr, hdr_content)
                Core::Logger.debug("Updated #{hdr} to #{target_ver}")
              rescue ex
                Core::Logger.debug("Skipped writing #{hdr} (file locked): #{ex.message}")
              end
            end
          end

          # 6. Sync README.md badges and engine version requirement
          readme_file = root.join("README.md")
          if File.exists?(readme_file)
            readme_content = File.read(readme_file)
            updated_readme = readme_content

            # Godot version & badge
            godot_ver = Core::GodotFinder.expected_version(root.to_s)
            escaped_godot = godot_ver.gsub("-", "--")
            updated_readme = updated_readme.gsub(
              /\[!\[Godot\]\(https:\/\/img\.shields\.io\/badge\/Godot-[^-\s)]+(?:--[^-\s)]+)?-blue\.svg([^)]*)\)\]\([^)]+\)/,
              "[![Godot](https://img.shields.io/badge/Godot-#{escaped_godot}-blue.svg\\1)](https://godotengine.org)"
            )

            # Lapis version & badge
            lapis_ver = Lapis::VERSION
            if Core::Env.is_libgodot_repo?(root) && File.exists?(root.join("shard.yml"))
              if m = File.read(root.join("shard.yml")).match(/^version:\s*["']?([^"'\s#]+)["']?/m)
                lapis_ver = m[1]
              end
            end
            lapis_badge = "[![Lapis](https://img.shields.io/badge/Lapis-#{lapis_ver}-blueviolet.svg?style=flat)](https://github.com/sol-vin/lapis/releases)"
            if updated_readme =~ /\[!\[Lapis\]\(https:\/\/img\.shields\.io\/badge\/Lapis-[^-\s)]+-blueviolet\.svg[^)]*\)\]\([^)]+\)/
              updated_readme = updated_readme.gsub(
                /\[!\[Lapis\]\(https:\/\/img\.shields\.io\/badge\/Lapis-[^-\s)]+-blueviolet\.svg([^)]*)\)\]\([^)]+\)/,
                "[![Lapis](https://img.shields.io/badge/Lapis-#{lapis_ver}-blueviolet.svg\\1)](https://github.com/sol-vin/lapis/releases)"
              )
            else
              if updated_readme.includes?("[![Godot]")
                updated_readme = updated_readme.sub("[![Godot]", "#{lapis_badge}\n[![Godot]")
              elsif updated_readme.includes?("[![Crystal]")
                updated_readme = updated_readme.sub("[![Crystal]", "#{lapis_badge}\n[![Crystal]")
              end
            end

            # Godot Engine requirements text in README
            updated_readme = updated_readme.gsub(
              /-\s*\*\*Godot Engine\*\*:\s*4\.[0-9]+[^+]*\+?[^\n]*/,
              "- **Godot Engine**: #{godot_ver}+ (Standard build, 64-bit)"
            )

            if !dry_run && updated_readme != readme_content
              begin
                File.write(readme_file, updated_readme)
                Core::Logger.info("Synchronized README.md version badges (Godot: #{godot_ver}, Lapis: #{lapis_ver})")
              rescue ex
                Core::Logger.debug("Skipped updating README.md (file locked): #{ex.message}")
              end
            end
          end
        end

        0
      end
    end
  end
end
