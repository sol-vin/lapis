require "../core/env"
require "../core/logger"
require "../core/workspace_relocator"
require "file_utils"
require "option_parser"
require "opal"

module Lapis
  module Commands
    module Clean
      def self.preserved_files : Set(String)
        if Core::Env.windows?
          Set{"libgodot.dll", "libgodot.lib", "gc.dll", "iconv-2.dll", "pcre2-8.dll", ".gitkeep"}
        elsif Core::Env.macos?
          Set{"libgodot.dylib", ".gitkeep"}
        else
          Set{"libgodot.so", ".gitkeep"}
        end
      end

      # Known cross-project nested paths created by legacy scaffolding cycles
      CROSS_PROJECT_NESTED_DIRS = [
        "template/test", "template/template", "template/template-addon", "template/performance",
        "template-addon/test", "template-addon/template", "template-addon/template-addon", "template-addon/performance",
        "test/test", "test/template", "test/template-addon", "test/performance",
        "performance/test", "performance/template", "performance/template-addon", "performance/performance",
        "examples/basic_demo/test", "examples/basic_demo/template", "examples/basic_demo/template-addon", "examples/basic_demo/performance",
      ]

      def self.print_help
        puts <<-HELP
\e[35m=== Lapis: Workspace Clean Tool ===\e[0m

Usage: lapis clean [options]

Options:
  -p, --path=PATH       Target project directory to clean (default: current workspace)
  -d, -n, --dry-run     Preview files and space to be reclaimed without deleting
  -s, --shadows         Only purge stale Windows shadow DLLs (*_loaded_*.dll/pdb)
  --docs                Also purge generated HTML documentation in docs/
  --all                 Purge build artifacts, shadow DLLs, docs/, .godot/ and .crystal/ caches
  -h, --help            Show this help screen

Examples:
  lapis clean
  lapis clean --shadows
  lapis clean --dry-run
  lapis clean --all
HELP
      end

      # Cleans only shadow DLLs and PDBs (*_loaded_*) from the target directory
      private def self.clean_shadow_dlls(dir : Path, dry_run : Bool, tracker : CleanTracker) : Void
        return unless Dir.exists?(dir)
        Dir.each_child(dir) do |child|
          if child.includes?("_loaded_")
            p = dir.join(child)
            if File.file?(p)
              size = File.size(p) rescue 0_i64
              tracker.record(p, size)
              File.delete(p) unless dry_run rescue nil
            end
          end
        end
      end

      private def self.clean_bin_dir(dir : Path, dry_run : Bool, tracker : CleanTracker, shadows_only : Bool = false) : Void
        return unless Dir.exists?(dir)
        Dir.each_child(dir) do |child|
          next if preserved_files.includes?(child)
          p = dir.join(child)
          begin
            if File.file?(p)
              if shadows_only
                next unless child.includes?("_loaded_")
              end
              size = File.size(p) rescue 0_i64
              tracker.record(p, size)
              File.delete(p) unless dry_run rescue nil
            elsif Dir.exists?(p)
              next if shadows_only
              # Critical safety invariant: Never recursively delete subprojects or git repositories (e.g. bin/crshader)
              if Dir.exists?(p.join(".git")) || File.exists?(p.join(".git")) || File.exists?(p.join(".gitkeep"))
                Core::Logger.debug("Safely preserved subproject/repository directory: #{p}")
                next
              end
              size = dir_size(p)
              tracker.record(p, size, is_dir: true)
              FileUtils.rm_rf(p) unless dry_run rescue nil
            end
          rescue ex
            Core::Logger.debug("Could not delete #{p}: #{ex.message}")
          end
        end
      end

      private def self.clean_project_caches(dir : Path, dry_run : Bool, tracker : CleanTracker) : Void
        [".godot", ".crystal"].each do |cache_name|
          cache_dir = dir.join(cache_name)
          if Dir.exists?(cache_dir)
            size = dir_size(cache_dir)
            tracker.record(cache_dir, size, is_dir: true)
            FileUtils.rm_rf(cache_dir) unless dry_run rescue nil
          end
        end
      end

      private def self.dir_size(dir : Path) : Int64
        total = 0_i64
        return total unless Dir.exists?(dir)
        return total if Core::WorkspaceRelocator.reparse_point_or_symlink?(dir)
        Dir.glob(dir.to_s.gsub('\\', '/') + "/**/*").each do |item|
          next if Core::WorkspaceRelocator.reparse_point_or_symlink?(item)
          total += File.size(item) if File.file?(item) rescue 0_i64
        end
        total
      end

      # Safely unlinks any symlinks or Windows NTFS reparse points inside `target` (and `target` itself)
      # before recursive removal so external link targets are never traversed or deleted.
      def self.safe_remove_dir_or_link!(target : Path) : Nil
        if Core::WorkspaceRelocator.reparse_point_or_symlink?(target)
          Core::WorkspaceRelocator.unlink_reparse_point!(target)
          return
        end
        return unless Dir.exists?(target)
        Dir.each_child(target) do |entry|
          child = target.join(entry)
          if Core::WorkspaceRelocator.reparse_point_or_symlink?(child)
            Core::WorkspaceRelocator.unlink_reparse_point!(child)
          elsif Dir.exists?(child)
            safe_remove_dir_or_link!(child)
          end
        end
        FileUtils.rm_rf(target) rescue nil
      end

      class CleanTracker
        record Item, path : Path, size : Int64, is_dir : Bool
        getter items_count = 0
        getter bytes_reclaimed = 0_i64
        getter items = [] of Item
        property? dry_run = false

        def initialize(@dry_run : Bool)
        end

        def record(path : Path, size : Int64, is_dir : Bool = false)
          @items_count += 1
          @bytes_reclaimed += size
          @items << Item.new(path, size, is_dir)
          if @dry_run
            Core::Logger.info("  [dry-run] Would remove #{is_dir ? "directory" : "file"}: #{path.basename} (#{format_bytes(size)})")
          else
            Core::Logger.debug("Removed #{path} (#{format_bytes(size)})")
          end
        end

        def format_bytes(bytes : Int64) : String
          if bytes >= 1_073_741_824_i64
            "#{(bytes.to_f / 1_073_741_824.0).round(2)} GB"
          elsif bytes >= 1_048_576_i64
            "#{(bytes.to_f / 1_048_576.0).round(2)} MB"
          elsif bytes >= 1024_i64
            "#{(bytes.to_f / 1024.0).round(2)} KB"
          else
            "#{bytes} B"
          end
        end
      end

      def self.run(args : Array(String)) : Int32
        if args.includes?("-h") || args.includes?("--help")
          print_help
          return 0
        end

        dry_run = args.includes?("-d") || args.includes?("-n") || args.includes?("--dry-run")
        purge_all = args.includes?("--all")
        shadows_only = args.includes?("-s") || args.includes?("--shadows")
        clean_docs = purge_all || args.includes?("--docs")
        proj_path : String? = nil

        idx = 0
        while idx < args.size
          arg = args[idx]
          if (arg == "-p" || arg == "--path") && idx + 1 < args.size
            idx += 1
            proj_path = args[idx]
          elsif arg.starts_with?("-p=") || arg.starts_with?("--path=")
            proj_path = arg.split("=", 2)[1]
          end
          idx += 1
        end

        root = (pp = proj_path) && !pp.strip.empty? ? Path.new(pp).expand : Core::Env.find_root
        is_monorepo = Core::Env.is_libgodot_repo?(root)
        tracker = CleanTracker.new(dry_run)

        action_word = dry_run ? "Analyzing" : "Cleaning"
        target_desc = shadows_only ? "stale shadow DLLs (*_loaded_*)" : "build artifacts and redundant files"
        Core::Logger.step("Clean", "#{action_word} #{target_desc} across workspace...")

        # 1. Clean bin directories across root and consumers
        target_dirs = Core::Env.collect_target_bin_dirs(root)
        target_dirs << root.join("template-addon/dist") if is_monorepo
        target_dirs.uniq!

        # Only clean generated documentation if explicitly requested (--docs or --all)
        if clean_docs
          target_dirs << root.join("docs")
        end

        target_dirs.each do |d|
          clean_bin_dir(d, dry_run, tracker, shadows_only: shadows_only)
        end

        # Fast exit if only shadow DLL pruning was requested
        if shadows_only
          if dry_run
            Core::Logger.info("Dry run complete: #{tracker.items_count} shadow item(s) analyzed, #{tracker.format_bytes(tracker.bytes_reclaimed)} would be reclaimed.")
          else
            reclaimed_str = tracker.format_bytes(tracker.bytes_reclaimed)
            Core::Logger.success("Shadow libraries cleaned successfully! Reclaimed #{reclaimed_str} across #{tracker.items_count} file(s).")
          end
          return 0
        end

        # 2. Prune legacy cross-project nested directories and stray flag directories (-p)
        stray_dirs = CROSS_PROJECT_NESTED_DIRS + ["-p", "bin/-p", "template/-p", "template-addon/-p"]
        stray_dirs.each do |nested_rel|
          p = root.join(nested_rel)
          if Dir.exists?(p)
            size = dir_size(p)
            tracker.record(p, size, is_dir: true)
            FileUtils.rm_rf(p) unless dry_run rescue nil
          end
        end

        # In standalone consumer projects, also remove accidental monorepo addon-sync shells
        unless is_monorepo
          ["template", "template-addon", "performance"].each do |dir_name|
            sub = root.join(dir_name)
            if Dir.exists?(sub) && !File.exists?(sub.join("project.godot")) && !File.exists?(sub.join("shard.yml"))
              size = dir_size(sub)
              tracker.record(sub, size, is_dir: true)
              FileUtils.rm_rf(sub) unless dry_run rescue nil
            end
          end
          bin_addons = root.join("bin/addons")
          if Dir.exists?(bin_addons)
            size = dir_size(bin_addons)
            tracker.record(bin_addons, size, is_dir: true)
            FileUtils.rm_rf(bin_addons) unless dry_run rescue nil
          end

          # Prune redundant nested addons/<name>/lib/lapis copies (preserving addons/crystal_integration untouched)
          addons_root = root.join("addons")
          if Dir.exists?(addons_root)
            Dir.each_child(addons_root) do |addon_name|
              next if addon_name == "crystal_integration"
              addon_dir = addons_root.join(addon_name)
              next unless Dir.exists?(addon_dir) && File.exists?(addon_dir.join("shard.yml"))

              if purge_all
                nested_lib = addon_dir.join("lib")
                if Dir.exists?(nested_lib) || Core::WorkspaceRelocator.reparse_point_or_symlink?(nested_lib)
                  size = dir_size(nested_lib)
                  tracker.record(nested_lib, size, is_dir: true)
                  safe_remove_dir_or_link!(nested_lib) unless dry_run
                end
                nested_lock = addon_dir.join("shard.lock")
                if File.exists?(nested_lock)
                  size = File.size(nested_lock) rescue 0_i64
                  tracker.record(nested_lock, size)
                  File.delete(nested_lock) unless dry_run rescue nil
                end
              else
                nested_lapis = addon_dir.join("lib/lapis")
                if Dir.exists?(nested_lapis) || Core::WorkspaceRelocator.reparse_point_or_symlink?(nested_lapis)
                  size = dir_size(nested_lapis)
                  tracker.record(nested_lapis, size, is_dir: true)
                  unless dry_run
                    safe_remove_dir_or_link!(nested_lapis)
                    nested_lib = addon_dir.join("lib")
                    if Dir.exists?(nested_lib) && !Core::WorkspaceRelocator.reparse_point_or_symlink?(nested_lib)
                      rem = (Dir.children(nested_lib) rescue ["_"]).reject { |c| c == ".gdignore" || c == ".shards.info" }
                      safe_remove_dir_or_link!(nested_lib) if rem.empty?
                    end
                  end
                end
              end
            end
          end
        end

        # 3. Prune stray crash logs and temporary files in consumer directories
        consumer_roots = is_monorepo ? [
          root,
          root.join("test"),
          root.join("template"),
          root.join("template-addon"),
          root.join("performance"),
        ] : [root]
        if is_monorepo
          examples_dir = root.join("examples")
          if Dir.exists?(examples_dir)
            Dir.each_child(examples_dir) { |c| consumer_roots << examples_dir.join(c) if Dir.exists?(examples_dir.join(c)) }
          end
        end

        consumer_roots.each do |c_root|
          # Stray log files
          Dir.glob(c_root.to_s.gsub('\\', '/') + "/*.log").each do |log_file|
            p = Path.new(log_file)
            size = File.size(p) rescue 0_i64
            tracker.record(p, size)
            File.delete(p) unless dry_run rescue nil
          end

          # Stray temporary files
          [c_root.join("bin"), c_root.join(".godot")].each do |target_sub|
            next unless Dir.exists?(target_sub)
            Dir.each_child(target_sub) do |child|
              if child.ends_with?(".tmp") || child.ends_with?(".TMP") || child.starts_with?("~")
                p = target_sub.join(child)
                size = File.size(p) rescue 0_i64
                tracker.record(p, size)
                File.delete(p) unless dry_run rescue nil
              end
            end
          end
        end

        # 4. Purge caches and test scratch if --all is specified
        if purge_all
          action_desc = dry_run ? "Scanning .godot/.crystal caches and scratch/..." : "Purging .godot/.crystal caches and scratch/..."
          Core::Logger.step("Clean", action_desc)
          cache_projs = is_monorepo ? [root, root.join("test"), root.join("template"), root.join("template-addon"), root.join("performance")] : [root]
          cache_projs.each do |proj|
            clean_project_caches(proj, dry_run, tracker)
          end

          # Clean scratch test remnants
          scratch_dir = root.join("scratch")
          if Dir.exists?(scratch_dir)
            Dir.each_child(scratch_dir) do |item|
              p = scratch_dir.join(item)
              size = Dir.exists?(p) ? dir_size(p) : (File.size(p) rescue 0_i64)
              tracker.record(p, size, is_dir: Dir.exists?(p))
              if !dry_run
                FileUtils.rm_rf(p) rescue nil
              end
            end
          end

          # Clean release_dist
          dist_dir = root.join("bin/release_dist")
          if Dir.exists?(dist_dir)
            size = dir_size(dist_dir)
            tracker.record(dist_dir, size, is_dir: true)
            FileUtils.rm_rf(dist_dir) unless dry_run rescue nil
          end
        end

        if dry_run
          if !tracker.items.empty?
            puts
            puts Opal.style.bold.fg(:cyan).render("  📦 Reclaimable Artifacts Preview:")
            tbl = Opal::UI::Table.new(headers: ["Type", "Item", "Size"], header_fg: :cyan)
            tracker.items.first(10).each do |it|
              rel = it.path.to_s.sub(root.to_s, "").lstrip("/\\")
              type_str = it.is_dir ? "DIR" : "FILE"
              tbl.row([type_str, rel, tracker.format_bytes(it.size)])
            end
            puts tbl.to_print_s(width: 80)
            if tracker.items.size > 10
              puts "    \e[2m... and #{tracker.items.size - 10} more items\e[0m"
            end
            puts
          end
          Core::Logger.info("Dry run complete: #{tracker.items_count} items analyzed, #{tracker.format_bytes(tracker.bytes_reclaimed)} would be reclaimed.")
        else
          reclaimed_str = tracker.format_bytes(tracker.bytes_reclaimed)
          Core::Logger.success("Workspace cleaned successfully! Reclaimed #{reclaimed_str} across #{tracker.items_count} item(s) (runtime libraries safely preserved).")
        end
        0
      end
    end
  end
end
