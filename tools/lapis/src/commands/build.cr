require "../core/env"
require "../core/logger"
require "../core/text"
require "../core/process_runner"
require "../core/godot_finder"
require "../core/baked_file_system"
require "../core/archive_security"
require "./bind/project"
require "./sync"
require "./shard_manager"
require "./web_audit"
require "file_utils"
require "option_parser"
require "digest/sha256"
require "json"

module Lapis
  module Commands
    module Build
      SKIP_GD_SCAN_DIRS = Bind::Project::SKIP_SCAN_DIRS
      SKIP_CR_SCAN_DIRS = Set{".godot", ".git", "bin", "docs", "dist", "scratch"}

      @@cached_base_crystal_path : String? = nil

      def self.base_crystal_path : String
        if cached = @@cached_base_crystal_path
          return cached
        end
        val = Core::ProcessRunner.capture("crystal", ["env", "CRYSTAL_PATH"])[:output].strip
        @@cached_base_crystal_path = val
        val
      end

      # Recursively scans a directory for .cr files and updates the SHA-256 digest with relative paths, sizes, and mtimes.
      private def self.hash_cr_tree(ctx : Digest::SHA256, base_dir : Path, current_dir : Path = base_dir) : Nil
        return unless Dir.exists?(current_dir)
        entries = Dir.children(current_dir.to_s).sort!
        entries.each do |entry|
          next if SKIP_CR_SCAN_DIRS.includes?(entry)
          child = current_dir.join(entry)
          info = File.info?(child.to_s, follow_symlinks: false)
          next unless info
          next if info.symlink? || Commands::Sync.reparse_point_or_symlink?(child)
          if info.directory?
            hash_cr_tree(ctx, base_dir, child)
          elsif entry.ends_with?(".cr") || entry == "shard.yml" || entry == "shard.lock"
            rel = child.relative_to(base_dir).to_s.gsub('\\', '/') rescue entry
            ctx.update("#{rel}:#{info.size}:#{info.modification_time.to_unix_ms}\n")
          end
        end
      rescue
      end

      # Computes a fast fingerprint of all Crystal sources, shard manifests, and compiler flags affecting a binary build.
      def self.compute_source_digest(
        working_dir : Path,
        entry_path : Path,
        src_dir : Path,
        cmd_args : Array(String),
        full_crystal_path : String,
      ) : String
        Digest::SHA256.hexdigest do |ctx|
          ctx.update("v1|args=#{cmd_args.join(" ")}|cpath=#{full_crystal_path}\n")
          if File.exists?(entry_path)
            if info = File.info?(entry_path.to_s)
              ctx.update("entry:#{info.size}:#{info.modification_time.to_unix_ms}\n")
            end
          end
          ["shard.yml", "shard.lock"].each do |manifest|
            m_path = working_dir.join(manifest)
            if info = File.info?(m_path.to_s)
              ctx.update("#{manifest}:#{info.size}:#{info.modification_time.to_unix_ms}\n")
            end
          end
          hash_cr_tree(ctx, working_dir, working_dir.join("src"))
          hash_cr_tree(ctx, working_dir, working_dir.join("spec"))
          hash_cr_tree(ctx, working_dir, working_dir.join("addons"))
          hash_cr_tree(ctx, working_dir, working_dir.join("lib"))
          if src_dir != working_dir.join("src") && !src_dir.to_s.starts_with?(working_dir.to_s)
            hash_cr_tree(ctx, src_dir, src_dir)
          end
        end
      end

      def self.build_manifest_path(output_path : Path) : Path
        output_path.parent.join(".lapis_build_#{output_path.basename}.json")
      end

      def self.binary_up_to_date?(
        working_dir : Path,
        entry_path : Path,
        output_path : Path,
        cmd_args : Array(String),
        full_crystal_path : String,
      ) : Bool
        digest = compute_source_digest(working_dir, entry_path, working_dir.join("src"), cmd_args, full_crystal_path)
        binary_up_to_date?(output_path, digest)
      end

      def self.binary_up_to_date?(output_path : Path, expected_digest : String) : Bool
        return false unless File.exists?(output_path)
        out_info = File.info?(output_path.to_s)
        return false unless out_info && out_info.size > 0

        manifest_file = build_manifest_path(output_path)
        return false unless File.exists?(manifest_file)

        begin
          data = ::JSON.parse(File.read(manifest_file))
          saved_digest = data["digest"]?.try(&.as_s)
          return false unless saved_digest == expected_digest
          true
        rescue
          false
        end
      end

      def self.save_build_manifest(
        working_dir : Path,
        entry_path : Path,
        output_path : Path,
        cmd_args : Array(String),
        full_crystal_path : String,
      ) : Nil
        digest = compute_source_digest(working_dir, entry_path, working_dir.join("src"), cmd_args, full_crystal_path)
        save_build_manifest(output_path, digest)
      end

      def self.save_build_manifest(output_path : Path, digest : String) : Nil
        return unless File.exists?(output_path)
        manifest_file = build_manifest_path(output_path)
        payload = {
          "version" => 1,
          "output"  => output_path.basename,
          "digest"  => digest,
          "mtime"   => (File.info?(output_path.to_s).try(&.modification_time.to_unix_ms) || 0_i64),
        }.to_json
        File.write(manifest_file, payload)
      rescue
      end

      # Automatically dump and generate project GDScript bindings if project contains custom .gd files
      # whose ClassDB/script interface signatures have changed.
      def self.check_and_generate_project_bindings(entry : Path, root : Path)
        proj_dir = entry.parent
        proj_dir = proj_dir.parent if proj_dir.basename == "src"
        return if proj_dir.to_s.gsub('\\', '/').includes?("/addons/")
        return unless File.exists?(proj_dir.join("project.godot"))

        gd_files = Bind::Project.find_custom_gd_files(proj_dir)
        return if gd_files.empty?

        # Fast signature check: if GDScript interface signatures (class_name, extends, @export, signal, func headers)
        # have not changed since the last bind, skip booting headless Godot!
        return if Bind::Project.up_to_date?(proj_dir)

        # Ensure that if bin/game.dll already exists, addons/crystal_integration/bin/game.dll is synced before Godot boots.
        # If bin/game.dll does not exist yet, remove any stale orphan in addons/crystal_integration/bin.
        bin_game = proj_dir.join("bin", Core::Env.game_file)
        addon_game = proj_dir.join("addons/crystal_integration/bin", Core::Env.game_file)
        if File.exists?(bin_game)
          if Dir.exists?(addon_game.parent)
            Sync.safe_copy(bin_game, addon_game)
            if Core::Env.windows?
              src_pdb = proj_dir.join("bin", "game.pdb")
              dst_pdb = proj_dir.join("addons/crystal_integration/bin", "game.pdb")
              Sync.safe_copy(src_pdb, dst_pdb) if File.exists?(src_pdb)
            end
          end
        elsif File.exists?(addon_game)
          File.delete(addon_game) rescue nil
        end

        Core::Logger.info("Detected modified GDScript interface signatures in #{proj_dir.basename}, generating project bindings...")
        Bind::Project.generate(project_path: proj_dir)
      end

      # Core compilation function for a single Crystal binary
      def self.compile_binary(
        entry_path : Path,
        output_path : Path,
        link_flags : String? = nil,
        flags : String? = nil,
        release : Bool = false,
        source_path : String? = nil,
        single_module : Bool? = nil,
        without_benchmarks : Bool = false,
        force : Bool = false,
      ) : Int32
        root = Core::Env::ROOT_DIR
        FileUtils.mkdir_p(output_path.parent) unless Dir.exists?(output_path.parent)

        check_and_generate_project_bindings(entry_path, root)

        entry_parent = entry_path.parent
        proj_dir = (entry_parent.basename == "src" ? entry_parent.parent : entry_parent)
        host_proj_dir : Path? = (proj_dir.parent.basename == "addons" ? proj_dir.parent.parent : nil)
        proj_lib = proj_dir.join("lib")
        host_lib = host_proj_dir.try(&.join("lib"))

        # Self-heal standalone projects missing shard dependencies (lib/*) or embedded engine libs
        target_proj_for_libs = host_proj_dir || proj_dir
        target_lib_for_libs = host_lib || proj_lib
        if !Core::Env.is_libgodot_repo?(root) && !Core::Env.is_libgodot_repo?(target_proj_for_libs)
          if File.exists?(target_proj_for_libs.join("shard.yml"))
            Commands::ShardManager.ensure_dependencies(target_proj_for_libs)
          elsif !Core::BakedFileSystem.engine_libs_present?(target_proj_for_libs) &&
                File.exists?(target_proj_for_libs.join("project.godot")) &&
                Core::BakedFileSystem.files_with_prefix("src").size > 0
            Core::BakedFileSystem.extract_engine_lib(target_lib_for_libs.join("lapis"), overwrite: true)
          end
        end

        Commands::Sync.purge_recursive_shard_symlinks(target_proj_for_libs)
        Commands::Sync.purge_recursive_shard_symlinks(proj_dir) if proj_dir != target_proj_for_libs

        src_dir = if sp = source_path
                    Path.new(sp).expand
                  elsif Dir.exists?(proj_lib.join("lapis/src"))
                    proj_lib.join("lapis/src")
                  elsif Dir.exists?(proj_lib.join("libgodot/src"))
                    proj_lib.join("libgodot/src")
                  elsif (hl = host_lib) && Dir.exists?(hl.join("lapis/src"))
                    hl.join("lapis/src")
                  elsif (hl = host_lib) && Dir.exists?(hl.join("libgodot/src"))
                    hl.join("libgodot/src")
                  elsif Dir.exists?(root.join("src")) && (File.exists?(root.join("src/libgodot.cr")) || File.exists?(root.join("src/lapis.cr")))
                    root.join("src")
                  elsif (global = Core::Env.global_libgodot_path) && Dir.exists?(global.join("src"))
                    global.join("src")
                  else
                    root.join("src")
                  end

        path_parts = [src_dir.to_s]
        path_parts << proj_dir.join("src").to_s if Dir.exists?(proj_dir.join("src")) && proj_dir.join("src") != src_dir
        path_parts << proj_dir.join("addons").to_s if Dir.exists?(proj_dir.join("addons"))
        if hp = host_proj_dir
          path_parts << hp.join("addons").to_s if Dir.exists?(hp.join("addons"))
        end
        path_parts << proj_lib.to_s if Dir.exists?(proj_lib)
        if (hl = host_lib) && Dir.exists?(hl) && hl != proj_lib
          path_parts << hl.to_s
        end
        path_parts << root.join("lib").to_s if Dir.exists?(root.join("lib")) && root.join("lib") != proj_lib
        if (global = Core::Env.global_libgodot_path) && Dir.exists?(global.join("lib"))
          glib = global.join("lib")
          path_parts << glib.to_s if glib != proj_lib && glib != root.join("lib")
        end
        path_parts << root.join("addons").to_s if Dir.exists?(root.join("addons"))
        std_cpath = base_crystal_path
        path_parts << std_cpath unless std_cpath.empty?
        full_crystal_path = path_parts.uniq.join(Core::Env.path_sep)

        working_dir = if entry_path.to_s.starts_with?("src/") || entry_path.to_s.starts_with?("src\\")
                        root
                      elsif entry_path.parent.basename == "src"
                        entry_path.parent.parent
                      else
                        entry_path.parent
                      end

        # Normalize entry and output paths relative to working_dir when inside working_dir
        # so CLI builds (`make` / `lapis build`) and Editor builds (`F5`) share the exact same Crystal cache directory.
        norm_entry_arg = begin
          rel_e = entry_path.expand.relative_to(working_dir.expand).to_s.gsub('\\', '/')
          rel_e.starts_with?("../") ? entry_path.to_s : rel_e
        rescue
          entry_path.to_s
        end

        norm_output_arg = begin
          rel_o = output_path.expand.relative_to(working_dir.expand).to_s.gsub('\\', '/')
          rel_o.starts_with?("../") ? output_path.to_s : rel_o
        rescue
          output_path.to_s
        end

        cmd_args = ["build", norm_entry_arg, "-o", norm_output_arg]
        if release
          cmd_args << "--release"
        else
          cmd_args << "--debug"
        end

        cmd_args << "-Dno_benchmarks" if without_benchmarks

        no_log = ENV["NO_LOG"]? == "1"
        log_flag : String? = nil
        if env_log = (ENV["LOG"]? || ENV["LOG_LEVEL"]?)
          log_flag = env_log unless env_log.empty?
        end

        if (fl = flags) && !fl.empty?
          fl.split(' ').each do |f|
            cleaned = f.strip.sub(/^['"]+/, "").sub(/['"]+$/, "")
            no_log = true if cleaned == "--no-log" || cleaned == "-Dno_log"
            if cleaned.starts_with?("--log=") || cleaned.starts_with?("-Dlog=") || cleaned.starts_with?("--log-level=")
              log_flag = cleaned.split('=', 2)[1]
            end
          end
        end

        if no_log
          cmd_args << "-Dno_log" unless cmd_args.includes?("-Dno_log")
        elsif lf = log_flag
          cmd_args << "-Dlog=#{lf}" unless cmd_args.includes?("-Dlog=#{lf}")
        end

        cmd_args << "-Dno_doc" if (ENV["STRIP_DOCS"]? == "1" || ENV["NO_DOC"]? == "1") && !cmd_args.includes?("-Dno_doc")
        cmd_args << "-Dno_thread_safety" if (ENV["NO_THREAD_SAFETY"]? == "1" || ENV["FAST_DISPATCH"]? == "1") && !cmd_args.includes?("-Dno_thread_safety")
        cmd_args << "-Dno_testing" if ENV["NO_TESTING"]? == "1" && !cmd_args.includes?("-Dno_testing")
        cmd_args << "-Dtesting" if ENV["TESTING"]? == "1" && !cmd_args.includes?("-Dtesting")
        cmd_args << "-Dleak_tracker" if (ENV["LEAK_TRACKER"]? == "1" || ENV["TRACE_ALLOCATIONS"]? == "1") && !cmd_args.includes?("-Dleak_tracker")
        cmd_args << "-Dtrace_signals" if (ENV["TRACE_SIGNALS"]? == "1" || ENV["SIGNAL_SPY"]? == "1") && !cmd_args.includes?("-Dtrace_signals")
        cmd_args << "-Dprofile_dispatches" if ENV["PROFILE_DISPATCHES"]? == "1" && !cmd_args.includes?("-Dprofile_dispatches")
        cmd_args << "-Dtrace_dead_pointers" if ENV["TRACE_DEAD_POINTERS"]? == "1" && !cmd_args.includes?("-Dtrace_dead_pointers")
        cmd_args << "-Dno_crash_handler" if ENV["NO_CRASH_HANDLER"]? == "1" && !cmd_args.includes?("-Dno_crash_handler")

        # Determine whether to use --single-module:
        # 1. If explicitly specified via CLI or SINGLE_MODULE env var, respect that choice.
        # 2. Otherwise, only auto-enable for shared libraries on Linux ELF targets where Crystal's '@' symbol
        #    mangling triggers ELF symbol versioning errors in lld/mold.
        #    On Windows (MSVC link.exe) and macOS (ld64), multi-module builds link cleanly, enabling multi-core
        #    LLVM compilation and incremental .o/.obj caching across builds.
        is_shared_lib = [".so", ".dll", ".dylib"].includes?(output_path.extension) ||
                        (link_flags && (link_flags.includes?("-shared") || link_flags.includes?("/DLL") || link_flags.includes?("-dynamiclib")))
        env_single = ENV["SINGLE_MODULE"]?
        should_single_module = if !single_module.nil?
                                 single_module
                               elsif env_single == "1"
                                 true
                               elsif env_single == "0"
                                 false
                               else
                                 Core::Env.linux? && is_shared_lib
                               end

        if should_single_module && !release
          cmd_args << "--single-module"
        end

        effective_link_flags = if (lf = link_flags) && !lf.empty?
                                 lf
                               elsif is_shared_lib
                                 Core::Env.link_flags
                               else
                                 nil
                               end

        # On macOS, Crystal's release tarball embeds static libgc.a in embedded/lib.
        # Linking multiple GDExtension .dylibs (game.dylib + addon .dylibs) with separate
        # static copies of Boehm GC causes Mach thread_suspend collisions and GC_mark_local
        # segfaults inside a single Godot process. Prefer Homebrew's shared libgc.dylib
        # for shared libraries so all loaded Crystal .dylibs share one GC instance.
        if Core::Env.macos? && is_shared_lib
          brew_gc_dirs = ["/opt/homebrew/opt/bdw-gc/lib", "/opt/homebrew/lib", "/usr/local/opt/bdw-gc/lib", "/usr/local/lib"]
          if gc_dir = brew_gc_dirs.find { |d| File.exists?("#{d}/libgc.dylib") }
            unless effective_link_flags.try(&.includes?(gc_dir))
              gc_flags = "-L#{gc_dir} -Wl,-rpath,@loader_path -Wl,-rpath,#{gc_dir}"
              effective_link_flags = effective_link_flags ? "#{effective_link_flags} #{gc_flags}" : "-dynamiclib #{gc_flags}"
            end
          end
        end

        if (lf = effective_link_flags) && !lf.empty?
          cleaned_lf = lf.strip.sub(/^['"]+/, "").sub(/['"]+$/, "")
          unless cleaned_lf.empty?
            cmd_args << "--link-flags"
            cmd_args << cleaned_lf
          end
        end

        has_addon_flag = false
        if (fl = flags) && !fl.empty?
          fl.split(' ').each do |f|
            next if f.empty?
            cleaned = f.strip.sub(/^['"]+/, "").sub(/['"]+$/, "")
            next if cleaned.empty?
            if cleaned == "--no-single-module"
              cmd_args.delete("--single-module")
            else
              has_addon_flag = true if cleaned == "-Dlibgodot_addon"
              cmd_args << cleaned
            end
          end
        end

        # Auto-detect if compiling a third-party / redistributable addon binary:
        # If output_path or entry_path resides within an addon folder (and NOT crystal_integration),
        # automatically inject -Dlibgodot_addon to prevent compiling editor integration / language bindings into the addon DLL.
        norm_out = output_path.to_s.gsub('\\', '/')
        norm_entry = entry_path.to_s.gsub('\\', '/')
        is_addon_target = (norm_out.includes?("/addons/") || norm_out.starts_with?("addons/") ||
                           norm_entry.includes?("/addons/") || norm_entry.starts_with?("addons/")) &&
                          !norm_out.includes?("crystal_integration") && !norm_entry.includes?("crystal_integration")

        if is_addon_target && !has_addon_flag && !cmd_args.includes?("-Dlibgodot_addon")
          cmd_args << "-Dlibgodot_addon"
        end

        effective_force = force || ENV["FORCE"]? == "1" || ENV["LAPIS_FORCE_BUILD"]? == "1"
        source_digest = compute_source_digest(working_dir.expand, entry_path.expand, src_dir.expand, cmd_args, full_crystal_path)

        if !effective_force && binary_up_to_date?(output_path.expand, source_digest)
          if output_path.basename == Core::Env.game_file
            addon_bin = working_dir.join("addons/crystal_integration/bin")
            if Dir.exists?(addon_bin)
              Commands::Sync.safe_copy(output_path, addon_bin.join(output_path.basename))
              if Core::Env.windows?
                src_pdb = Path.new(output_path.to_s.sub(/\.dll$/, ".pdb"))
                dst_pdb = addon_bin.join(output_path.basename.to_s.sub(/\.dll$/, ".pdb"))
                Commands::Sync.safe_copy(src_pdb, dst_pdb) if File.exists?(src_pdb)
              end
            end
          end
          Core::Logger.success("#{output_path.basename} is up to date (0.0s — no source changes).")
          return 0
        end

        env = {"CRYSTAL_PATH" => full_crystal_path}

        Core::Logger.step("Build", "Compiling #{output_path.basename}...")
        t0 = Time.instant
        build_log = root.join("log/build.log")
        status = Core::ProcessRunner.run(
          "crystal",
          cmd_args,
          env: env,
          chdir: working_dir.to_s,
          tee_file: build_log
        )
        elapsed = (Time.instant - t0).total_seconds

        if status.success?
          save_build_manifest(output_path.expand, source_digest)
          Core::Logger.success("#{output_path.basename} built successfully in #{elapsed.round(2)}s!")
          # If output is a game library, also sync to addons/crystal_integration/bin if present
          if output_path.basename == Core::Env.game_file
            addon_bin = working_dir.join("addons/crystal_integration/bin")
            if Dir.exists?(addon_bin)
              Commands::Sync.safe_copy(output_path, addon_bin.join(output_path.basename))
              if Core::Env.windows?
                src_pdb = Path.new(output_path.to_s.sub(/\.dll$/, ".pdb"))
                dst_pdb = addon_bin.join(output_path.basename.to_s.sub(/\.dll$/, ".pdb"))
                Commands::Sync.safe_copy(src_pdb, dst_pdb) if File.exists?(src_pdb)
              end
            end
          end
          0
        else
          code = status.normal_exit? ? status.exit_code : -1
          Core::Logger.error("Build failed with exit code #{code} after #{elapsed.round(2)}s")
          code
        end
      end

      def self.topological_sort_addons(names : Array(String), deps_graph : Hash(String, Array(String))) : Array(String)
        sorted = [] of String
        visited = Set(String).new
        visiting = Set(String).new

        names.sort.each do |name|
          visit_addon_node(name, names, deps_graph, visited, visiting, sorted)
        end
        sorted
      end

      private def self.visit_addon_node(
        node : String,
        all_nodes : Array(String),
        deps_graph : Hash(String, Array(String)),
        visited : Set(String),
        visiting : Set(String),
        sorted : Array(String),
      ) : Nil
        return if visited.includes?(node)
        return if visiting.includes?(node)
        visiting.add(node)

        if deps = deps_graph[node]?
          deps.each do |dep|
            visit_addon_node(dep, all_nodes, deps_graph, visited, visiting, sorted) if all_nodes.includes?(dep)
          end
        end

        visiting.delete(node)
        visited.add(node)
        sorted << node
      end

      # Resolves the compilable Crystal GDExtension entrypoint for an addon in `addons/<name>`,
      # returning nil for pure-Crystal library shards (no .gdextension, no src/main.cr, no shard.yml targets)
      # or non-Crystal addons (GDScript / C++).
      def self.resolve_addon_entrypoint(addon_dir : Path) : Path?
        name = addon_dir.basename
        return nil if name == "crystal_integration"
        return nil unless Dir.exists?(addon_dir)

        main_cr = addon_dir.join("src/main.cr")
        return main_cr if File.exists?(main_cr)

        shard_file = addon_dir.join("shard.yml")
        if File.exists?(shard_file)
          in_targets = false
          current_target : String? = nil
          (File.read(shard_file) rescue "").each_line do |line|
            if line =~ /^targets:\s*$/
              in_targets = true
              current_target = nil
              next
            elsif in_targets && line =~ /^[a-zA-Z0-9_\-]+:/
              in_targets = false
              current_target = nil
            end
            if in_targets
              if line =~ /^\s{2}([a-zA-Z0-9_\-]+):\s*$/
                current_target = $1
              elsif line =~ /^\s{4}main:\s*["']?([^"'\r\n]+)["']?/
                t_name = current_target || ""
                next if ["carbon", "jasper", "lapis"].includes?(t_name)
                rel_main = $1.strip
                if safe_entry = Core::ArchiveSecurity.resolve_safe_destination(addon_dir, rel_main)
                  return safe_entry if File.exists?(safe_entry)
                end
              end
            end
          end
        end

        has_gdext = !Dir.glob(addon_dir.join("**/*.gdextension").to_s.gsub('\\', '/')).empty?
        if has_gdext && Dir.exists?(addon_dir.join("src"))
          [
            addon_dir.join("src", "#{name}.cr"),
            addon_dir.join("src", "#{name.tr("-", "_")}.cr"),
          ].each do |cand|
            return cand if File.exists?(cand)
          end
          top_crs = Dir.glob(addon_dir.join("src/*.cr").to_s.gsub('\\', '/')).sort
          if top_crs.size == 1
            return Path.new(top_crs[0])
          end
        end

        nil
      end

      # Ensures addons/<name>/src/<name>.cr exists if addons/<name> has a compilable entrypoint,
      # allowing game code or dependent addons to `require "<name>"` directly from CRYSTAL_PATH.
      # Also sanitizes unguarded `require "../spec/editor/**"` in the entrypoint when
      # `addons/<name>/spec/editor` does not exist so source-installed addons compile cleanly.
      def self.ensure_addon_library_entrypoint(addon_dir : Path, addon_name : String = addon_dir.basename) : Void
        return unless Core::ArchiveSecurity.valid_single_name?(addon_name)
        src_dir = addon_dir.join("src")
        return unless Core::ArchiveSecurity.resolve_safe_destination(addon_dir, "src/#{addon_name}.cr")
        entry_cr = resolve_addon_entrypoint(addon_dir)
        return unless entry_cr && File.exists?(entry_cr)
        lib_cr = src_dir.join("#{addon_name}.cr")
        if !Dir.exists?(addon_dir.join("spec/editor"))
          content = File.read(entry_cr)
          if content =~ /^\s*require\s+"\.\.\/spec\/editor\/\*\*"/m
            sanitized = content.gsub(/^(\s*)require\s+"\.\.\/spec\/editor\/\*\*"/m, "\\1# require \"../spec/editor/**\" # omitted when installed as addon without spec/editor")
            File.write(entry_cr, sanitized) if sanitized != content
          end
        end
        if !File.exists?(lib_cr) && entry_cr.expand != lib_cr.expand
          rel_target = entry_cr.expand.relative_to(src_dir.expand).to_s.gsub('\\', '/').sub(/\.cr$/, "")
          if !rel_target.starts_with?("../")
            File.write(lib_cr, "require \"./#{rel_target}\"\n")
          end
        end
      rescue
      end

      # Compiles a single source-included addon in `addons/<name>` (`src/main.cr` or target entrypoint -> `bin/<name>.<ext>`)
      def self.compile_addon_dir(
        addon_dir : Path,
        proj_dir : Path? = nil,
        release : Bool = false,
        force : Bool = false,
      ) : Int32
        name = addon_dir.basename
        entry_cr = resolve_addon_entrypoint(addon_dir)
        return 0 unless entry_cr && File.exists?(entry_cr)

        ensure_addon_library_entrypoint(addon_dir, name)

        effective_proj = proj_dir || (addon_dir.parent.basename == "addons" ? addon_dir.parent.parent : addon_dir)
        if !Core::Env.is_libgodot_repo?(effective_proj) && File.exists?(addon_dir.join("shard.yml"))
          addon_deps = Commands::ShardManager.read_dependencies(addon_dir.join("shard.yml"))
          has_unmet_external_dep = addon_deps.any? do |dep|
            dep_name = dep.name
            next false if ["lapis", "libgodot", "cradare2", "opal"].includes?(dep_name)
            !Dir.exists?(effective_proj.join("lib", dep_name)) &&
              !Dir.exists?(effective_proj.join("addons", dep_name)) &&
              !Dir.exists?(addon_dir.join("lib", dep_name))
          end
          if has_unmet_external_dep
            Commands::ShardManager.ensure_dependencies(addon_dir)
          end
        end

        ext = Core::Env.dll_ext
        link_flags = Core::Env.link_flags
        bin_dir = addon_dir.join("bin")
        FileUtils.mkdir_p(bin_dir) unless Dir.exists?(bin_dir)
        out_lib = bin_dir.join("#{name}.#{ext}")

        Core::Logger.step("Addon", "Compiling #{name} -> #{out_lib.basename}...")
        code = compile_binary(
          entry_path: entry_cr,
          output_path: out_lib,
          link_flags: link_flags,
          flags: "-Dlibgodot_addon",
          release: release,
          force: force
        )
        return code if code != 0

        gdexts = Dir.glob(addon_dir.join("**/*.gdextension").to_s.gsub('\\', '/'))
        gdext_text = gdexts.map { |gf| File.read(gf) rescue "" }.join("\n")

        # Sync manifest binary aliases (`game.<ext>` or `lib<name>.<ext>`) if referenced or already present
        game_lib = bin_dir.join(Core::Env.game_file)
        needs_game_alias = File.exists?(game_lib) ||
                           gdext_text.includes?("/#{Core::Env.game_file}") ||
                           gdext_text.includes?("bin/game.")
        if needs_game_alias && game_lib != out_lib
          Commands::Sync.safe_copy(out_lib, game_lib)
          if Core::Env.windows?
            src_pdb = Path.new(out_lib.to_s.sub(/\.dll$/, ".pdb"))
            dst_pdb = bin_dir.join("game.pdb")
            Commands::Sync.safe_copy(src_pdb, dst_pdb) if File.exists?(src_pdb)
          end
        end

        lib_prefixed = bin_dir.join("lib#{name}.#{ext}")
        if gdext_text.includes?("lib#{name}.#{ext}") && lib_prefixed != out_lib
          Commands::Sync.safe_copy(out_lib, lib_prefixed)
        end

        # Stage crystal_bridge (when used by .gdextension) and platform CRT/companion DLLs into addon bin/
        if !Core::Env.is_libgodot_repo?(effective_proj)
          Deps.ensure_bridge_and_plugin(effective_proj, need_plugin: false)
        end
        uses_bridge = gdexts.empty? || gdext_text.includes?("crystal_bridge") || gdext_text.includes?("crystal_library_init")
        Deps.run(["-t", bin_dir.to_s, "--addon"])
        if !uses_bridge && !gdexts.empty?
          stray_bridge = bin_dir.join(Core::Env.bridge_file)
          File.delete(stray_bridge) if File.exists?(stray_bridge) rescue nil
        end

        ["libgodot.dll", "libgodot.lib", "libgodot.so", "libgodot.dylib"].each do |lg|
          lg_path = bin_dir.join(lg)
          File.delete(lg_path) if File.exists?(lg_path) rescue nil
        end

        0
      end

      def self.build_addons(args : Array(String)) : Int32
        release = false
        force = false
        proj_path : String? = nil
        parser = OptionParser.new do |opts|
          opts.banner = "Usage: lapis build addons [options]"
          opts.on("-p PATH", "--path=PATH", "Game project directory (default: current project)") { |v| proj_path = v }
          opts.on("-r", "--release", "Compile in release mode with optimizations") { release = true }
          opts.on("-F", "--force", "Force rebuild even if sources are unchanged") { force = true }
          opts.on("-h", "--help", "Show help") do
            puts opts
            exit 0
          end
        end
        parser.parse(args)

        root = Core::Env::ROOT_DIR
        curr = Path.new(Dir.current).expand
        proj_dir = if (pp = proj_path) && !pp.empty?
                     Path.new(pp).expand
                   elsif (nearest = Core::Env.find_project_dir(curr)) && Dir.exists?(nearest.join("addons"))
                     nearest
                   elsif Dir.exists?(curr.join("addons"))
                     curr
                   else
                     root
                   end

        addons_dir = Dir.exists?(proj_dir.join("addons")) ? proj_dir.join("addons") : proj_dir.join("test/addons")
        return 0 unless Dir.exists?(addons_dir)

        # Discover compilable Crystal GDExtension addons
        candidate_names = Dir.children(addons_dir).select do |name|
          next false if name == "crystal_integration"
          addon_dir = addons_dir.join(name)
          Dir.exists?(addon_dir) && !resolve_addon_entrypoint(addon_dir).nil?
        end
        return 0 if candidate_names.empty?

        # Ensure library entrypoints (`src/<name>.cr`) exist across all candidate addons before compiling
        candidate_names.each do |name|
          ensure_addon_library_entrypoint(addons_dir.join(name), name)
        end

        # Read dependency graph from plugin.cfg and shard.yml
        deps_graph = Hash(String, Array(String)).new { |h, k| h[k] = [] of String }
        candidate_names.each do |name|
          cfg = addons_dir.join(name, "plugin.cfg")
          if File.exists?(cfg)
            File.each_line(cfg) do |line|
              if line.strip =~ /dependencies\s*=\s*\[(.*)\]/
                $1.scan(/["']([^"']+)["']/) do |m|
                  dep_name = m[1].strip
                  if candidate_names.includes?(dep_name) && !deps_graph[name].includes?(dep_name)
                    deps_graph[name] << dep_name
                  end
                end
              end
            end
          end

          shard_yml = addons_dir.join(name, "shard.yml")
          if File.exists?(shard_yml)
            in_dep_block = false
            (File.read(shard_yml) rescue "").each_line do |line|
              if line =~ /^(dependencies|addons):\s*$/
                in_dep_block = true
                next
              elsif in_dep_block && line =~ /^[a-zA-Z0-9_\-]+:/
                in_dep_block = false
              end
              if in_dep_block && line =~ /^\s{2}([a-zA-Z0-9_\-]+):\s*$/
                dep_key = $1
                if candidate_names.includes?(dep_key) && !deps_graph[name].includes?(dep_key)
                  deps_graph[name] << dep_key
                end
              end
            end
          end
        end

        # Topologically sort so base dependencies compile before dependent plugins
        sorted_names = topological_sort_addons(candidate_names, deps_graph)

        failed = 0
        sorted_names.each do |name|
          addon_dir = addons_dir.join(name)
          code = compile_addon_dir(addon_dir, proj_dir, release: release, force: force)
          failed += 1 if code != 0
        end

        Sync.ensure_extension_list(proj_dir) if File.exists?(proj_dir.join("project.godot"))

        if failed == 0
          Core::Logger.success("All #{sorted_names.size} Crystal addon(s) built successfully!")
          0
        else
          Core::Logger.error("#{failed} addon(s) failed to build.")
          1
        end
      end

      def self.build_examples(args : Array(String)) : Int32
        release = false
        exe = false
        web = false
        force = false

        parser = OptionParser.new do |opts|
          opts.banner = "Usage: lapis build examples [options]"
          opts.on("-r", "--release", "Compile in release mode with optimizations") { release = true }
          opts.on("-x", "--exe", "Compile standalone executable target (game_exe)") { exe = true }
          opts.on("-w", "--web", "Cross-compile WebAssembly target (game.wasm)") { web = true }
          opts.on("--wasm", "Alias for --web") { web = true }
          opts.on("-F", "--force", "Force rebuild even if sources are unchanged") { force = true }
          opts.on("-h", "--help", "Show help") do
            puts opts
            exit 0
          end
        end
        parser.parse(args)

        root = Core::Env::ROOT_DIR
        examples_dir = root.join("examples")
        return 0 unless Dir.exists?(examples_dir)

        failed = 0
        Dir.children(examples_dir).sort.each do |name|
          ex_dir = examples_dir.join(name)
          next unless Dir.exists?(ex_dir)

          if web
            next unless File.exists?(ex_dir.join("src/main.cr"))
            Core::Logger.step("Examples", "Building WebAssembly side module (game.wasm) for #{name}...")
            web_args = ["-p", ex_dir.to_s]
            web_args << "-r" if release
            web_args << "-F" if force
            code = build_web(web_args)
            failed += 1 if code != 0
            next
          end

          makefile = ex_dir.join("Makefile")
          if File.exists?(makefile)
            target = exe ? "game_exe" : "all"
            make_args = [target]
            make_args << "RELEASE=1" if release
            make_args << "FORCE=1" if force

            Core::Logger.step("Examples", "Building #{target} for #{name}...")
            status = Core::ProcessRunner.run("make", make_args, chdir: ex_dir.to_s)
            failed += 1 unless status.success?
          elsif File.exists?(ex_dir.join("src/main.cr"))
            bin_dir = ex_dir.join("bin")
            FileUtils.mkdir_p(bin_dir) unless Dir.exists?(bin_dir)
            out_file = if exe
                         bin_dir.join("game#{Core::Env.exe_ext}")
                       else
                         bin_dir.join("game.#{Core::Env.dll_ext}")
                       end
            link_flags = exe ? nil : Core::Env.link_flags

            Core::Logger.step("Examples", "Building #{name} -> #{out_file.basename}...")
            code = compile_binary(
              entry_path: ex_dir.join("src/main.cr"),
              output_path: out_file,
              link_flags: link_flags,
              release: release,
              force: force
            )
            failed += 1 if code != 0
          end
        end

        if failed == 0
          Core::Logger.success("All examples built successfully!")
          0
        else
          Core::Logger.error("#{failed} example(s) failed to build.")
          1
        end
      end

      # Compiles the game library (bin/game.dll, bin/game.so, etc.) for the current or specified project
      def self.build_game(args : Array(String)) : Int32
        release = false
        single_module : Bool? = nil
        proj_path : String? = nil
        source_path : String? = nil
        link_flags : String? = nil
        flags : String? = nil
        without_benchmarks = false
        force = false

        parser = OptionParser.new do |opts|
          opts.banner = "Usage: lapis build game [options]"
          opts.on("-p PATH", "--path=PATH", "Game project directory (default: current project)") { |v| proj_path = v }
          opts.on("-r", "--release", "Compile in release mode with optimizations (-O3)") { release = true }
          opts.on("-F", "--force", "Force rebuild even if sources are unchanged") { force = true }
          opts.on("--without-benchmarks", "Exclude benchmark definitions from compiled binary") { without_benchmarks = true }
          opts.on("--with-benchmarks", "Include benchmark definitions in compiled binary") { without_benchmarks = false }
          opts.on("-m", "--single-module", "Generate a single LLVM module") { single_module = true }
          opts.on("--no-single-module", "Disable single LLVM module generation") { single_module = false }
          opts.on("-s PATH", "--source-path=PATH", "Source path for CRYSTAL_PATH") { |v| source_path = v }
          opts.on("-l FLAGS", "--link-flags=FLAGS", "Linker flags") { |v| link_flags = v }
          opts.on("--no-log", "Strip all logging statements from compiled binary at compile-time (-Dno_log)") { flags = "#{flags} -Dno_log" }
          opts.on("--log=LEVEL", "--log-level=LEVEL", "Set compile-time log severity threshold (-Dlog=LEVEL, e.g. 4, error, warn)") { |v| flags = "#{flags} -Dlog=#{v}" }
          opts.on("--strip-docs", "--no-doc", "Strip editor XML documentation from binary (-Dno_doc)") { flags = "#{flags} -Dno_doc" }
          opts.on("--no-thread-safety", "--fast-dispatch", "Bypass main thread checks for maximum performance (-Dno_thread_safety)") { flags = "#{flags} -Dno_thread_safety" }
          opts.on("--no-testing", "Strip test runner apparatus (-Dno_testing)") { flags = "#{flags} -Dno_testing" }
          opts.on("--testing", "Force include test runner apparatus in release (-Dtesting)") { flags = "#{flags} -Dtesting" }
          opts.on("--leak-tracker", "--trace-allocations", "Track ObjectDB instances and report leaks on exit (-Dleak_tracker)") { flags = "#{flags} -Dleak_tracker" }
          opts.on("--trace-signals", "--signal-spy", "Trace signal emissions and listener counts (-Dtrace_signals)") { flags = "#{flags} -Dtrace_signals" }
          opts.on("--profile-dispatches", "Profile execution time of Crystal method dispatches (-Dprofile_dispatches)") { flags = "#{flags} -Dprofile_dispatches" }
          opts.on("--trace-dead-pointers", "Track tombstone history for freed objects (-Dtrace_dead_pointers)") { flags = "#{flags} -Dtrace_dead_pointers" }
          opts.on("--no-crash-handler", "Disable custom Vectored Exception Handler (-Dno_crash_handler)") { flags = "#{flags} -Dno_crash_handler" }
          opts.on("-h", "--help", "Show help") do
            puts opts
            exit 0
          end
        end
        parser.parse(args)

        root = Core::Env::ROOT_DIR
        curr = Path.new(Dir.current).expand

        proj_dir = if (pp = proj_path) && !pp.empty?
                     Path.new(pp).expand
                   elsif (nearest = Core::Env.find_project_dir(curr)) && File.exists?(nearest.join("src/main.cr"))
                     nearest
                   elsif File.exists?(curr.join("project.godot")) || File.exists?(curr.join("src/main.cr"))
                     curr
                   elsif File.exists?(root.join("project.godot")) || File.exists?(root.join("src/main.cr"))
                     root
                   elsif File.exists?(root.join("template/project.godot"))
                     root.join("template")
                   else
                     curr
                   end

        main_cr = proj_dir.join("src/main.cr")
        unless File.exists?(main_cr)
          Core::Logger.error("Game entry point not found: #{main_cr}")
          return 1
        end

        # Check if this is an addon project (targets: addon: in shard.yml)
        is_addon_project = false
        addon_subfolder : Path? = nil
        if File.exists?(proj_dir.join("shard.yml"))
          shard_txt = File.read(proj_dir.join("shard.yml")) rescue ""
          if shard_txt =~ /targets:\s*\n\s*addon:/
            is_addon_project = true
            if Dir.exists?(proj_dir.join("addons"))
              Dir.children(proj_dir.join("addons")).each do |child|
                next if child == "crystal_integration"
                if File.exists?(proj_dir.join("addons", child, "plugin.cfg"))
                  addon_subfolder = proj_dir.join("addons", child)
                  break
                end
              end
            end
          end
        end

        bin_dir = if asf = addon_subfolder
                    asf.join("bin")
                  else
                    proj_dir.join("bin")
                  end
        FileUtils.mkdir_p(bin_dir) unless Dir.exists?(bin_dir)
        output_lib = bin_dir.join(Core::Env.game_file)

        if is_addon_project && (flags.nil? || !flags.not_nil!.includes?("-Dlibgodot_addon"))
          flags = flags ? "#{flags} -Dlibgodot_addon" : "-Dlibgodot_addon"
        end
        Sync.ensure_extension_list(proj_dir)

        # Ensure all shard.yml dependencies (including GitHub/local addons and embedded engine libs) are installed in lib/
        if !Core::Env.is_libgodot_repo?(root) && !Core::Env.is_libgodot_repo?(proj_dir)
          if File.exists?(proj_dir.join("shard.yml"))
            Commands::ShardManager.ensure_dependencies(proj_dir)
          elsif !Core::BakedFileSystem.engine_libs_present?(proj_dir) && Core::BakedFileSystem.files_with_prefix("src").size > 0
            Core::Logger.step("Deps", "Extracting embedded Lapis engine library into lib/lapis...")
            Core::BakedFileSystem.extract_engine_lib(proj_dir.join("lib/lapis"), overwrite: true)
          end

          # Stage crystal_bridge and CRT DLLs prior to compilation so headless Godot GDScript dumps load cleanly
          Deps.ensure_bridge_and_plugin(proj_dir, need_plugin: false)
          Deps.run(["-t", bin_dir.to_s])
          if Dir.exists?(proj_dir.join("addons/crystal_integration"))
            Deps.run(["-t", proj_dir.join("addons/crystal_integration/bin").to_s, "--addon"])
          end

          # Compile all Crystal source addons in topological dependency order prior to GDScript dump & game build
          if !is_addon_project && Dir.exists?(proj_dir.join("addons"))
            addon_args = ["-p", proj_dir.to_s]
            addon_args << "-r" if release
            addon_args << "-F" if force
            addon_code = build_addons(addon_args)
            return addon_code if addon_code != 0
          end
        end

        # Resolve libgodot Crystal source path
        src_dir = if sp = source_path
                    Path.new(sp).expand.to_s
                  elsif Dir.exists?(proj_dir.join("lib/lapis/src"))
                    proj_dir.join("lib/lapis/src").to_s
                  elsif Dir.exists?(proj_dir.join("lib/libgodot/src"))
                    proj_dir.join("lib/libgodot/src").to_s
                  elsif Dir.exists?(root.join("src")) && (File.exists?(root.join("src/libgodot.cr")) || File.exists?(root.join("src/lapis.cr")))
                    root.join("src").to_s
                  elsif (global = Core::Env.global_libgodot_path) && Dir.exists?(global.join("src"))
                    global.join("src").to_s
                  else
                    proj_dir.join("src").to_s
                  end

        effective_link_flags = link_flags || Core::Env.link_flags
        code = compile_binary(
          entry_path: main_cr,
          output_path: output_lib,
          link_flags: effective_link_flags,
          flags: flags,
          release: release,
          source_path: src_dir,
          single_module: single_module,
          without_benchmarks: without_benchmarks,
          force: force
        )

        return code if code != 0

        # Ensure runtime dependencies & bridge are synced into bin
        Deps.run(["-t", bin_dir.to_s])
        Sync.run(["-t", bin_dir.to_s, "--bins-only"])

        # Sync game binary & PDB to addons/crystal_integration/bin if present
        ci_bin = proj_dir.join("addons/crystal_integration/bin")
        if Dir.exists?(ci_bin)
          Commands::Deps.safe_copy(output_lib, ci_bin.join(output_lib.basename))
          if Core::Env.windows?
            src_pdb = Path.new(output_lib.to_s.sub(/\.dll$/, ".pdb"))
            dst_pdb = ci_bin.join(output_lib.basename.to_s.sub(/\.dll$/, ".pdb"))
            Commands::Deps.safe_copy(src_pdb, dst_pdb) if File.exists?(src_pdb)
          end
          # Stage bridge and runtime dependencies in crystal_integration bin
          Deps.run(["-t", ci_bin.to_s, "--addon"])
        end

        # If building a standalone addon project, also sync the compiled library and dependencies to root bin/
        if is_addon_project && Dir.exists?(proj_dir.join("bin")) && proj_dir.join("bin") != bin_dir
          root_bin = proj_dir.join("bin")
          Commands::Deps.safe_copy(output_lib, root_bin.join(output_lib.basename))
          if Core::Env.windows?
            src_pdb = Path.new(output_lib.to_s.sub(/\.dll$/, ".pdb"))
            dst_pdb = root_bin.join(output_lib.basename.to_s.sub(/\.dll$/, ".pdb"))
            Commands::Deps.safe_copy(src_pdb, dst_pdb) if File.exists?(src_pdb)
          end
          Deps.run(["-t", root_bin.to_s])
          Sync.run(["-t", root_bin.to_s, "--bins-only"])
        end

        Core::Logger.success("Game library compiled and synced: #{output_lib.basename}")
        0
      end

      # Ensures crystal.gdextension (or standalone addon .gdextension) includes WebAssembly library entries
      def self.ensure_web_gdextension(
        proj_dir : Path,
        addon_subfolder : Path? = nil,
        standalone_gdext : Path? = nil,
      ) : Nil
        root = Core::Env::ROOT_DIR
        gdext, res_wasm_path = if sg = standalone_gdext
                                 slug = sg.basename(".gdextension")
                                 {sg, "res://addons/#{slug}/bin/web/game.wasm"}
                               elsif asf = addon_subfolder
                                 slug = asf.basename
                                 found = Dir.glob(asf.join("*.gdextension").to_s.gsub('\\', '/')).first?.try { |p| Path.new(p) } || asf.join("#{slug}.gdextension")
                                 {found, "res://addons/#{slug}/bin/web/game.wasm"}
                               else
                                 {proj_dir.join("addons/crystal_integration/crystal.gdextension"), "res://addons/crystal_integration/bin/web/game.wasm"}
                               end

        if !File.exists?(gdext)
          if standalone_gdext.nil? && addon_subfolder.nil?
            src_gdext = root.join("addons/crystal_integration/crystal.gdextension")
            if File.exists?(src_gdext)
              FileUtils.mkdir_p(gdext.parent) unless Dir.exists?(gdext.parent)
              FileUtils.cp(src_gdext.to_s, gdext.to_s)
            else
              return
            end
          else
            return
          end
        end

        content = File.read(gdext)
        web_entries = [
          "web.debug.wasm32 = \"#{res_wasm_path}\"",
          "web.release.wasm32 = \"#{res_wasm_path}\"",
          "web.debug.threads.wasm32 = \"#{res_wasm_path}\"",
          "web.release.threads.wasm32 = \"#{res_wasm_path}\"",
        ]
        # Upgrade any legacy res://bin/web/game.wasm paths (hidden by bin/.gdignore)
        updated = content.gsub("\"res://bin/web/game.wasm\"", "\"#{res_wasm_path}\"")
        missing = web_entries.reject { |line| updated.includes?(line.split('=').first.strip) }
        if !missing.empty?
          if updated.includes?("[dependencies]")
            updated = updated.sub("[dependencies]", missing.join("\n") + "\n\n[dependencies]")
          elsif updated.includes?("[libraries]")
            updated = updated.rstrip + "\n" + missing.join("\n") + "\n"
          end
        end
        File.write(gdext, updated) if updated != content
      rescue
      end

      # Detects whether the target project's Crystal gameplay/addon sources spawn or yield
      # Crystal Fibers (`godot_spawn`, `spawn`, `Fiber.yield`, `Signal#await`, `Coroutine`)
      # on WebAssembly, ignoring desktop-only `{% unless flag?(:wasm) %}` / `{% else %}` blocks.
      # Frame-driven Godot games that do not switch fibers only need Asyncify import lowering,
      # cutting Binaryen post-link optimization from minutes down to a few seconds.
      def self.project_uses_wasm_fibers?(proj_dir : Path) : Bool
        fiber_re = /\bgodot_spawn\b|\bspawn\s*(?:\(|do\b|\{)|::spawn\b|\bFiber\.(?:yield|new)\b|\bCoroutine\b|\.await\b/
        wasm_flag_re = /flag\?\(:(?:wasm|web|emscripten|wasm_side_module)\)/
        roots = [proj_dir.join("src"), proj_dir.join("addons")]
        roots.each do |r|
          next unless Dir.exists?(r)
          Dir.glob(r.join("**/*.cr").to_s.gsub('\\', '/')).each do |file|
            norm = file.gsub('\\', '/')
            next if norm.includes?("/addons/crystal_integration/")
            next if norm.matches?(/\/addons\/[^\/]+\/(?:lib|spec)\//)
            content = File.read(file) rescue ""
            # Stack entries: {is_wasm_cond, branch_active_on_wasm}
            macro_stack = [] of Tuple(Bool, Bool)
            content.each_line do |line|
              stripped = line.lstrip
              next if stripped.starts_with?("#")
              if stripped.starts_with?("{%")
                if m = stripped.match(/^\{\%-?\s*(if|unless)\b(.*?)\%\}/)
                  kw = m[1]
                  cond = m[2]
                  if cond.matches?(wasm_flag_re)
                    negated = cond.includes?("!flag?")
                    is_pos = (kw == "if") ? !negated : negated
                    macro_stack << {true, is_pos}
                  else
                    macro_stack << {false, true}
                  end
                  next
                elsif stripped.matches?(/^\{\%-?\s*else\b/)
                  if !macro_stack.empty?
                    is_wc, act = macro_stack.pop
                    macro_stack << (is_wc ? {true, !act} : {false, true})
                  end
                  next
                elsif stripped.matches?(/^\{\%-?\s*(?:for|begin)\b/)
                  macro_stack << {false, true}
                  next
                elsif stripped.matches?(/^\{\%-?\s*end\b/)
                  macro_stack.pop unless macro_stack.empty?
                  next
                end
              end
              next unless macro_stack.all?(&.[1])
              return true if stripped.matches?(fiber_re)
            end
          end
        end
        false
      end

      # Cross-compiles and links the project + Lapis C++ static bridge into a Godot 4.8 SIDE_MODULE=2 .wasm
      def self.build_web(args : Array(String)) : Int32
        release = false
        force = false
        threads = false
        fibers_override : Bool? = nil
        profiling_funcs : Bool? = nil
        optimize_size = false
        with_thread_safety = false
        without_benchmarks = true
        proj_path : String? = nil
        output_arg : String? = nil
        source_path : String? = nil
        flags : String? = nil

        parser = OptionParser.new do |opts|
          opts.banner = "Usage: lapis build web [options]"
          opts.on("-p PATH", "--path=PATH", "Game project directory (default: current project)") { |v| proj_path = v }
          opts.on("-o PATH", "--output=PATH", "Explicit output .wasm path") { |v| output_arg = v }
          opts.on("-r", "--release", "Compile in release mode with LLVM -O3 & Binaryen -O2/DCE") { release = true }
          opts.on("-Oz", "--optimize-size", "Aggressively optimize WebAssembly output size (-Oz)") { optimize_size = true }
          opts.on("-F", "--force", "Force rebuild even if sources are unchanged") { force = true }
          opts.on("--threads", "Compile for SharedArrayBuffer pthreads (-Dexecution_context -Dgc_none)") { threads = true }
          opts.on("--fibers", "Force full Binaryen Asyncify fiber instrumentation") { fibers_override = true }
          opts.on("--no-fibers", "Skip full Asyncify call-graph transform (frame-driven mode)") { fibers_override = false }
          opts.on("--profiling-funcs", "Retain WASM function name section even in release builds") { profiling_funcs = true }
          opts.on("--no-profiling-funcs", "Strip WASM function name section even in debug builds") { profiling_funcs = false }
          opts.on("-s PATH", "--source-path=PATH", "Source path for CRYSTAL_PATH") { |v| source_path = v }
          opts.on("-f FLAGS", "--flags=FLAGS", "Extra Crystal compiler flags") { |v| flags = "#{flags} #{v}".strip }
          opts.on("--with-benchmarks", "Include benchmark definitions in compiled binary") { without_benchmarks = false }
          opts.on("--without-benchmarks", "Exclude benchmark definitions from compiled binary") { without_benchmarks = true }
          opts.on("--no-log", "Strip logging statements at compile-time (-Dno_log)") { flags = "#{flags} -Dno_log".strip }
          opts.on("--log=LEVEL", "--log-level=LEVEL", "Set compile-time log severity threshold") { |v| flags = "#{flags} -Dlog=#{v}".strip }
          opts.on("--strip-docs", "--no-doc", "Strip XML documentation (-Dno_doc)") { flags = "#{flags} -Dno_doc".strip }
          opts.on("--no-thread-safety", "--fast-dispatch", "Bypass main thread checks (-Dno_thread_safety)") { flags = "#{flags} -Dno_thread_safety".strip }
          opts.on("--with-thread-safety", "Retain main-thread affinity checks on single-threaded Web") { with_thread_safety = true }
          opts.on("-h", "--help", "Show help") do
            puts opts
            exit 0
          end
        end
        parser.parse(args)

        root = Core::Env::ROOT_DIR
        curr = Path.new(Dir.current).expand
        proj_dir = if (pp = proj_path) && !pp.empty?
                     Path.new(pp).expand
                   elsif (nearest = Core::Env.find_project_dir(curr)) && File.exists?(nearest.join("src/main.cr"))
                     nearest
                   elsif File.exists?(curr.join("project.godot")) || File.exists?(curr.join("src/main.cr"))
                     curr
                   elsif File.exists?(root.join("project.godot")) || File.exists?(root.join("src/main.cr"))
                     root
                   elsif File.exists?(root.join("template/project.godot"))
                     root.join("template")
                   else
                     curr
                   end

        main_cr = proj_dir.join("src/main.cr")
        unless File.exists?(main_cr)
          Core::Logger.error("Game entry point not found: #{main_cr}")
          return 1
        end

        findings = WebAudit.audit_project(proj_dir)
        blocking = findings.select { |f| f.severity == :error }
        if !blocking.empty?
          Core::Logger.error("Web compatibility check detected #{blocking.size} blocking native dependency error(s):")
          blocking.each do |f|
            puts "  \e[1;31m[ERROR]\e[0m #{f.file}:#{f.line} — #{f.pattern}"
            puts "          Hint: #{f.hint}"
          end
          return 1
        end

        tc = WebToolchain.resolve(proj_dir)
        crystal_bin = tc.crystal_bin
        unless crystal_bin
          Core::Logger.error("WASM-capable Crystal compiler (LLVM >= 24 + WebAssembly) not found.")
          Core::Logger.info("Set CRYSTAL_WASM_BIN to your sol-vin/crystal wasm32-emscripten compiler binary.")
          return 1
        end

        empp_bin = tc.empp_bin
        wasm_opt_bin = tc.wasm_opt_bin
        unless empp_bin && wasm_opt_bin
          Core::Logger.error("Emscripten toolchain (em++ / wasm-opt) not found.")
          Core::Logger.info("Set EMSDK or run 'lapis setup web' to configure Emscripten.")
          return 1
        end

        deps_dir = threads ? tc.threads_deps_dir : tc.nothreads_deps_dir
        if deps_dir.nil?
          target_ver = Core::GodotFinder.expected_version(proj_dir.to_s)
          if Setup.ensure_wasm_deps_cached(target_ver)
            tc = WebToolchain.resolve(proj_dir)
            deps_dir = threads ? tc.threads_deps_dir : tc.nothreads_deps_dir
          end
        end
        unless deps_dir
          Core::Logger.error("WebAssembly static runtime libraries (#{threads ? "threads" : "nothreads"}) not found in rsrc/web/.")
          Core::Logger.info("Run 'lapis setup web' or 'scripts/build_wasm_deps.ps1' to build libgc.a & libpcre2-8.a.")
          return 1
        end

        is_addon_project = false
        addon_subfolder : Path? = nil
        if File.exists?(proj_dir.join("shard.yml"))
          shard_txt = File.read(proj_dir.join("shard.yml")) rescue ""
          if shard_txt =~ /targets:\s*\n\s*addon:/
            is_addon_project = true
            if Dir.exists?(proj_dir.join("addons"))
              Dir.children(proj_dir.join("addons")).sort.each do |child|
                next if child == "crystal_integration"
                if File.exists?(proj_dir.join("addons", child, "plugin.cfg")) || !Dir.glob(proj_dir.join("addons", child, "*.gdextension").to_s.gsub('\\', '/')).empty?
                  addon_subfolder = proj_dir.join("addons", child)
                  break
                end
              end
            end
          end
        end
        standalone_gdext = if !File.exists?(proj_dir.join("project.godot"))
                             Dir.glob(proj_dir.join("*.gdextension").to_s.gsub('\\', '/')).first?.try { |p| Path.new(p) }
                           else
                             nil
                           end
        if standalone_gdext
          is_addon_project = true
        end

        if !Core::Env.is_libgodot_repo?(root) && !Core::Env.is_libgodot_repo?(proj_dir)
          if File.exists?(proj_dir.join("shard.yml"))
            Commands::ShardManager.ensure_dependencies(proj_dir)
          end
          if !Core::BakedFileSystem.engine_libs_present?(proj_dir) && Core::BakedFileSystem.files_with_prefix("src").size > 0
            Core::Logger.step("Deps", "Extracting embedded Lapis engine library into lib/lapis...")
            Core::BakedFileSystem.extract_engine_lib(proj_dir.join("lib/lapis"), overwrite: true)
          end
        end
        Commands::Sync.purge_recursive_shard_symlinks(proj_dir)
        check_and_generate_project_bindings(main_cr, root)

        lapis_src = if sp = source_path
                      Path.new(sp).expand
                    elsif Core::Env.is_libgodot_repo?(root) && Dir.exists?(root.join("src"))
                      root.join("src")
                    elsif Dir.exists?(proj_dir.join("lib/lapis/src"))
                      proj_dir.join("lib/lapis/src")
                    elsif Dir.exists?(proj_dir.join("lib/libgodot/src"))
                      proj_dir.join("lib/libgodot/src")
                    elsif Dir.exists?(root.join("src")) && (File.exists?(root.join("src/lapis.cr")) || File.exists?(root.join("src/libgodot.cr")))
                      root.join("src")
                    elsif (global_lp = Core::Env.global_libgodot_path) && Dir.exists?(global_lp.join("src"))
                      global_lp.join("src")
                    else
                      root.join("src")
                    end

        bridge_cpp_candidates = [
          lapis_src.join("bridge/crystal_bridge.cpp"),
          root.join("src/bridge/crystal_bridge.cpp"),
          proj_dir.join("lib/lapis/src/bridge/crystal_bridge.cpp"),
        ]
        if global_lp = Core::Env.global_libgodot_path
          bridge_cpp_candidates << global_lp.join("src/bridge/crystal_bridge.cpp")
        end
        bridge_cpp = bridge_cpp_candidates.find { |p| File.exists?(p) }
        unless bridge_cpp
          Core::Logger.error("Static WebAssembly bridge source (src/bridge/crystal_bridge.cpp) not found.")
          return 1
        end
        rsrc_dirs = [
          bridge_cpp.parent.parent.parent.join("rsrc"),
          proj_dir.join("lib/lapis/rsrc"),
          root.join("rsrc"),
          bridge_cpp.parent,
        ].select { |d| Dir.exists?(d) }.uniq

        cpath_parts = [lapis_src.to_s]
        cpath_parts << proj_dir.join("src").to_s if Dir.exists?(proj_dir.join("src"))
        cpath_parts << proj_dir.join("addons").to_s if Dir.exists?(proj_dir.join("addons"))
        cpath_parts << proj_dir.join("lib").to_s if Dir.exists?(proj_dir.join("lib"))
        cpath_parts << root.join("lib").to_s if Dir.exists?(root.join("lib")) && root.join("lib") != proj_dir.join("lib")
        cpath_parts << root.join("addons").to_s if Dir.exists?(root.join("addons")) && root.join("addons") != proj_dir.join("addons")
        if std_wasm = tc.crystal_stdlib_path
          cpath_parts << std_wasm
        else
          std_host = base_crystal_path
          cpath_parts << std_host unless std_host.empty?
        end
        full_crystal_path = cpath_parts.uniq.join(Core::Env.path_sep)

        work_dir = proj_dir.join(".godot/lapis_web")
        FileUtils.mkdir_p(work_dir) unless Dir.exists?(work_dir)

        # Unify any standalone Crystal GDExtension addons not already required by src/main.cr
        main_src_text = File.read(main_cr) rescue ""
        extra_addon_requires = [] of String
        addons_dir = proj_dir.join("addons")
        if !is_addon_project && Dir.exists?(addons_dir)
          Dir.children(addons_dir).sort.each do |addon_name|
            next if addon_name == "crystal_integration"
            addon_dir = addons_dir.join(addon_name)
            next unless Dir.exists?(addon_dir)
            if entry_cr = resolve_addon_entrypoint(addon_dir)
              ensure_addon_library_entrypoint(addon_dir, addon_name)
              already_required = main_src_text.includes?(addon_name) || main_src_text.includes?(addon_name.tr("-", "_"))
              unless already_required
                rel_req = entry_cr.expand.relative_to(work_dir.expand).to_s.gsub('\\', '/').sub(/\.cr$/, "")
                extra_addon_requires << rel_req
              end
            end
          end
        end

        effective_entry = if extra_addon_requires.empty?
                            main_cr
                          else
                            synth = work_dir.join("web_entry.cr")
                            rel_main = main_cr.expand.relative_to(work_dir.expand).to_s.gsub('\\', '/').sub(/\.cr$/, "")
                            lines = extra_addon_requires.map { |r| "require \"#{r}\"" } + ["require \"#{rel_main}\""]
                            File.write(synth, lines.join("\n") + "\n")
                            synth
                          end

        addon_wasm_out = if standalone_gdext
                           proj_dir.join("bin/web/game.wasm")
                         elsif asf = addon_subfolder
                           asf.join("bin/web/game.wasm")
                         else
                           proj_dir.join("addons/crystal_integration/bin/web/game.wasm")
                         end
        bin_wasm_out = proj_dir.join("bin/web/game.wasm")
        primary_out = (oa = output_arg) ? Path.new(oa).expand : addon_wasm_out

        obj_base = work_dir.join("game")
        obj_file = work_dir.join("game.o")
        bridge_obj = work_dir.join("crystal_bridge.o")
        raw_wasm = work_dir.join("game.raw.wasm")

        use_fibers = !threads && (fibers_override.nil? ? project_uses_wasm_fibers?(proj_dir) : fibers_override.not_nil!)
        keep_names = profiling_funcs.nil? ? !release : profiling_funcs.not_nil!

        if threads
          Core::Logger.warn("Web '--threads' mode is experimental: uses -Dgc_none (uncollected heap) and requires COOP/COEP HTTP headers (Cross-Origin-Opener-Policy: same-origin, Cross-Origin-Embedder-Policy: require-corp).")
        end

        cr_args = [
          "build",
          effective_entry.to_s,
          "--cross-compile",
          "--target", "wasm32-unknown-emscripten",
          "--mattr=+mutable-globals,+bulk-memory,+sign-ext,+nontrapping-fptoint",
          "-Dweb",
          "-Dwasm_side_module",
          "-Dno_editor",
          "-Dno_debugger",
          "-Dno_crash_handler",
          "-Dno_testing",
          "-Dno_doc",
          "-Dwithout_iconv",
          "-Dwithout_openssl",
          "-Dwithout_zlib",
          "-o", obj_base.to_s,
        ]
        cr_args << "-Dlibgodot_addon" if is_addon_project
        cr_args << "-Dno_thread_safety" if !threads && !with_thread_safety
        cr_args << "-Dno_wasm_fibers" if !threads && !use_fibers
        cr_args << (release ? "--release" : "--debug")
        cr_args << "-Dno_benchmarks" if without_benchmarks
        if threads
          cr_args << "-Dexecution_context"
          cr_args << "-Dgc_none"
        end
        if (fl = flags) && !fl.empty?
          fl.split(' ').each do |f|
            cleaned = f.strip
            cr_args << cleaned unless cleaned.empty? || cr_args.includes?(cleaned)
          end
        end

        digest_key_args = cr_args + ["keep_names=#{keep_names}", "opt_size=#{optimize_size}"]
        effective_force = force || ENV["FORCE"]? == "1" || ENV["LAPIS_FORCE_BUILD"]? == "1"
        digest = compute_source_digest(proj_dir.expand, main_cr.expand, lapis_src.expand, digest_key_args, full_crystal_path)
        if !effective_force && binary_up_to_date?(primary_out.expand, digest)
          ensure_web_gdextension(proj_dir, addon_subfolder, standalone_gdext)
          Sync.ensure_extension_list(proj_dir) if File.exists?(proj_dir.join("project.godot"))
          if primary_out.expand != addon_wasm_out.expand
            FileUtils.mkdir_p(addon_wasm_out.parent) unless Dir.exists?(addon_wasm_out.parent)
            FileUtils.cp(primary_out.to_s, addon_wasm_out.to_s)
          end
          if primary_out.expand != bin_wasm_out.expand
            FileUtils.mkdir_p(bin_wasm_out.parent) unless Dir.exists?(bin_wasm_out.parent)
            FileUtils.cp(primary_out.to_s, bin_wasm_out.to_s)
          end
          Core::Logger.success("#{primary_out.basename} (wasm32) is up to date (0.0s — no source changes).")
          return 0
        end

        child_env = {
          "CRYSTAL_PATH" => full_crystal_path,
          "PATH"         => tc.emsdk_env_path,
        }
        if py = tc.python_bin
          child_env["EMSDK_PYTHON"] = py
        end

        t0 = Time.instant
        Core::Logger.step("WebBuild", "Cross-compiling #{proj_dir.basename} -> wasm32-unknown-emscripten (#{threads ? "threads" : "nothreads"}#{release ? ", release" : ""})...")
        File.delete(obj_file) if File.exists?(obj_file)
        cr_status = Core::ProcessRunner.run(crystal_bin, cr_args, env: child_env, chdir: proj_dir.to_s)
        unless cr_status.success? && File.exists?(obj_file)
          Core::Logger.error("Crystal wasm32 cross-compilation failed.")
          return cr_status.exit_code? || 1
        end

        Core::Logger.step("WebBuild", "Compiling static C++ GDExtension bridge (crystal_bridge.cpp)...")
        empp_compile_args = [
          "-c", bridge_cpp.to_s,
          "-std=c++17",
          release ? "-O3" : "-O2",
          "-fPIC",
          "-fvisibility=hidden",
          "-fvisibility-inlines-hidden",
          "-fwasm-exceptions",
          "-DLAPIS_STATIC_BRIDGE=1",
        ] + rsrc_dirs.map { |d| "-I#{d}" } + [
          "-o", bridge_obj.to_s,
        ]
        empp_compile_args << "-pthread" if threads
        bridge_status = Core::ProcessRunner.run(empp_bin, empp_compile_args, env: child_env, chdir: proj_dir.to_s)
        unless bridge_status.success? && File.exists?(bridge_obj)
          Core::Logger.error("Failed to compile static C++ bridge for WebAssembly.")
          return bridge_status.exit_code? || 1
        end

        Core::Logger.step("WebBuild", "Linking Godot 4.8 SIDE_MODULE=2 WebAssembly module...")
        link_args = [
          "-sSIDE_MODULE=2",
          "-fwasm-exceptions",
          "-fvisibility=hidden",
          "-Wl,--gc-sections",
          "-sEXPORTED_FUNCTIONS=_crystal_library_init",
        ]
        link_args << "--profiling-funcs" if keep_names
        link_args << "-pthread" if threads
        link_args << bridge_obj.to_s
        link_args << obj_file.to_s
        if !threads
          link_args << deps_dir.join("libgc.a").to_s
        end
        link_args << deps_dir.join("libpcre2-8.a").to_s
        if File.exists?(deps_dir.join("libz.a"))
          link_args << deps_dir.join("libz.a").to_s
        end
        link_args << "-o"
        link_args << raw_wasm.to_s

        link_status = Core::ProcessRunner.run(empp_bin, link_args, env: child_env, chdir: proj_dir.to_s)
        unless link_status.success? && File.exists?(raw_wasm)
          Core::Logger.error("Emscripten SIDE_MODULE=2 link failed.")
          return link_status.exit_code? || 1
        end

        FileUtils.mkdir_p(primary_out.parent) unless Dir.exists?(primary_out.parent)
        Core::Logger.step("WebBuild", "Running Binaryen wasm-opt #{threads ? "optimization" : (use_fibers ? "pointer-spilling + full Asyncify fiber" : "pointer-spilling + fast DCE")} pass...")
        opt_args = [
          raw_wasm.to_s,
          "--no-validation",
          "--enable-exception-handling",
          "--enable-bulk-memory",
          "--enable-sign-ext",
          "--enable-mutable-globals",
          "--enable-nontrapping-float-to-int",
          "--enable-reference-types",
          "--enable-multivalue",
        ]
        if !threads
          opt_args += [
            "--spill-pointers",
            "--asyncify",
            "--pass-arg=asyncify-ignore-imports",
          ]
          if use_fibers
            rm_file = work_dir.join("asyncify_remove.txt")
            File.write(rm_file, [
              "*__crystal_wasm_fiber_trampoline*",
              "*__crystal_main*",
              "GC_*",
              "~*",
              "*CrShader*",
              "*Diorite*",
              "pcre2_*",
            ].join("\n") + "\n")
            opt_args << "--pass-arg=asyncify-removelist@@#{rm_file}"
          else
            opt_args << "--pass-arg=asyncify-onlylist@*__crystal_wasm_fiber_swap*"
          end
          opt_args += [
            "--dce",
            "--remove-unused-brs",
            "--vacuum",
            "--remove-unused-module-elements",
          ]
          if optimize_size
            opt_args << "-Oz"
          elsif release
            opt_args << "-O2"
          end
          if release && !keep_names
            opt_args << "--strip-debug"
            opt_args << "--strip-producers"
          end
        else
          opt_args << (optimize_size ? "-Oz" : (release ? "-O2" : "-O1"))
          if release && !keep_names
            opt_args << "--strip-debug"
            opt_args << "--strip-producers"
          end
        end
        opt_args << "-o"
        opt_args << primary_out.to_s

        opt_status = Core::ProcessRunner.run(wasm_opt_bin, opt_args, env: child_env, chdir: proj_dir.to_s)
        unless opt_status.success? && File.exists?(primary_out)
          Core::Logger.error("Binaryen wasm-opt post-processing failed.")
          return opt_status.exit_code? || 1
        end

        if primary_out.expand != addon_wasm_out.expand
          FileUtils.mkdir_p(addon_wasm_out.parent) unless Dir.exists?(addon_wasm_out.parent)
          FileUtils.cp(primary_out.to_s, addon_wasm_out.to_s)
        end
        if primary_out.expand != bin_wasm_out.expand
          FileUtils.mkdir_p(bin_wasm_out.parent) unless Dir.exists?(bin_wasm_out.parent)
          FileUtils.cp(primary_out.to_s, bin_wasm_out.to_s)
        end

        ensure_web_gdextension(proj_dir, addon_subfolder, standalone_gdext)
        Sync.ensure_extension_list(proj_dir) if File.exists?(proj_dir.join("project.godot"))
        save_build_manifest(primary_out.expand, digest)

        elapsed = (Time.instant - t0).total_seconds
        sz_mb = (File.size(primary_out).to_f64 / (1024.0 * 1024.0)).round(2)
        Core::Logger.success("Built WebAssembly side module: #{primary_out.basename} (#{sz_mb} MB in #{elapsed.round(2)}s)")
        0
      end

      def self.print_help
        puts <<-HELP
\e[35m=== Lapis: Crystal Game & Plugin Compiler ===\e[0m

Usage:
  lapis build [game] [options]
  lapis build web [options]
  lapis build addons [options]
  lapis build examples [options]

Subcommands:
  game                  Build game library for current or specified project (default)
  web                   Cross-compile & link Godot 4.8 WebAssembly SIDE_MODULE (game.wasm)
  addons                Build all test/dummy addons in addons/
  examples              Build all showcase examples in examples/

Options for game library build ('lapis build' or 'lapis build game'):
  -p, --path=PATH       Game project directory (default: current project)
  -r, --release         Compile in release mode with optimizations (-O3)
  -F, --force           Force rebuild even if Crystal sources are unchanged
      --without-benchmarks Exclude benchmark definitions from compiled binary
      --with-benchmarks Include benchmark definitions in compiled binary
  -m, --single-module   Generate a single LLVM module (auto-enabled on Linux shared libraries)
      --no-single-module Disable single LLVM module generation
  -s, --source-path=DIR Source path prepended to CRYSTAL_PATH
  -l, --link-flags=FLAGS Linker flags passed to crystal build
  -f, --flags=FLAGS     Extra Crystal compiler flags (e.g. -Dlibgodot_addon)
      --strip-docs      Strip editor XML documentation from binary (-Dno_doc)
      --no-thread-safety Bypass main thread checks for maximum performance (-Dno_thread_safety)
      --leak-tracker    Track ObjectDB instances and report leaks on exit (-Dleak_tracker)
      --trace-signals   Trace signal emissions and listener counts (-Dtrace_signals)
      --profile-dispatches Profile execution time of Crystal method dispatches (-Dprofile_dispatches)
      --trace-dead-pointers Track tombstone history for freed objects (-Dtrace_dead_pointers)
      --no-crash-handler Disable custom Vectored Exception Handler (-Dno_crash_handler)

Options for single binary build:
  -e, --entry=PATH      Entry source file (.cr) [Required for direct build]
  -o, --output=PATH     Output binary path (.dll, .so, .dylib, or .exe) [Required for direct build]
  -r, --release         Compile in release mode with optimizations (-O3)
  -F, --force           Force rebuild even if Crystal sources are unchanged
  -m, --single-module   Generate a single LLVM module (auto-enabled on Linux shared libraries)
      --no-single-module Disable single LLVM module generation
  -l, --link-flags=FLAGS Linker flags passed to crystal build
  -f, --flags=FLAGS     Extra Crystal compiler flags (e.g. -Dlibgodot_addon)
  -s, --source-path=DIR Source path prepended to CRYSTAL_PATH
  -x, --exe             Target executable instead of library (for examples)
  -h, --help            Show this help screen

Examples:
  lapis build game
  lapis build game -r
  lapis build -e src/editor/plugin.cr -o bin/plugin.dll --flags "-Dlibgodot_addon"
  lapis build -e template/src/main.cr -o template/bin/game.dll --release
  lapis build addons --release
  lapis build examples
HELP
      end

      def self.run(args : Array(String)) : Int32
        if args.includes?("-h") || args.includes?("--help")
          print_help
          return 0
        end

        if !args.empty?
          if args[0] == "addons"
            return build_addons(args[1..])
          elsif args[0] == "examples"
            return build_examples(args[1..])
          elsif args[0] == "game"
            return build_game(args[1..])
          elsif ["web", "wasm", "html5"].includes?(args[0])
            return build_web(args[1..])
          elsif !args[0].starts_with?("-") && !args[0].ends_with?(".cr")
            targets = ["game", "web", "addons", "examples"]
            if suggestion = Core::Text.suggest(args[0], targets)
              Core::Logger.error("Unknown build target: '#{args[0]}'")
              puts "  \e[33mDid you mean 'lapis build #{suggestion}'?\e[0m\n\n"
              return 1
            end
          end
        end

        # Auto-detect `lapis build` inside a game project
        has_entry_arg = args.any? { |a| a == "-e" || a.starts_with?("-e=") || a.starts_with?("--entry") }
        has_output_arg = args.any? { |a| a == "-o" || a.starts_with?("-o=") || a.starts_with?("--output") }

        if !has_entry_arg && !has_output_arg
          curr = Path.new(Dir.current).expand
          root = Core::Env::ROOT_DIR
          nearest = Core::Env.find_project_dir(curr)
          if nearest && File.exists?(nearest.join("project.godot")) && File.exists?(nearest.join("src/main.cr"))
            return build_game(args)
          elsif File.exists?(curr.join("project.godot")) && File.exists?(curr.join("src/main.cr"))
            return build_game(args)
          elsif (curr == root) && File.exists?(root.join("project.godot")) && File.exists?(root.join("src/main.cr"))
            return build_game(args)
          else
            unless Core::Env.is_crystal_dir?(curr)
              Core::Logger.warn("Warning: Current directory '#{curr}' is not a Crystal/Lapis project (missing shard.yml or src/).")
            end
            if args.empty?
              print_help
              return 0
            end
          end
        end

        entry : String? = nil
        output : String? = nil
        link_flags : String? = nil
        flags : String? = nil
        release = false
        single_module : Bool? = nil
        source_path : String? = nil
        without_benchmarks = false
        force = false

        parser = OptionParser.new do |opts|
          opts.banner = "Usage: lapis build --entry <path> --output <path> [options]"
          opts.on("-e PATH", "--entry=PATH", "Entry source file (.cr)") { |v| entry = v }
          opts.on("-o PATH", "--output=PATH", "Output binary path") { |v| output = v }
          opts.on("-l FLAGS", "--link-flags=FLAGS", "Linker flags") { |v| link_flags = v }
          opts.on("-f FLAGS", "--flags=FLAGS", "Extra Crystal compiler flags") { |v| flags = v }
          opts.on("-r", "--release", "Compile in release mode with optimizations") { release = true }
          opts.on("-F", "--force", "Force rebuild even if Crystal sources are unchanged") { force = true }
          opts.on("--without-benchmarks", "Exclude benchmark definitions from compiled binary") { without_benchmarks = true }
          opts.on("--with-benchmarks", "Include benchmark definitions in compiled binary") { without_benchmarks = false }
          opts.on("-m", "--single-module", "Generate a single LLVM module (auto-enabled on Linux shared libraries)") { single_module = true }
          opts.on("--no-single-module", "Disable single LLVM module generation") { single_module = false }
          opts.on("-s PATH", "--source-path=PATH", "Source path for CRYSTAL_PATH") { |v| source_path = v }
          opts.on("--no-log", "Strip all logging statements from compiled binary at compile-time (-Dno_log)") { flags = "#{flags} -Dno_log" }
          opts.on("--log=LEVEL", "--log-level=LEVEL", "Set compile-time log severity threshold (-Dlog=LEVEL, e.g. 4, error, warn)") { |v| flags = "#{flags} -Dlog=#{v}" }
          opts.on("--strip-docs", "--no-doc", "Strip editor XML documentation from binary (-Dno_doc)") { flags = "#{flags} -Dno_doc" }
          opts.on("--no-thread-safety", "--fast-dispatch", "Bypass main thread checks for maximum performance (-Dno_thread_safety)") { flags = "#{flags} -Dno_thread_safety" }
          opts.on("--no-testing", "Strip test runner apparatus (-Dno_testing)") { flags = "#{flags} -Dno_testing" }
          opts.on("--testing", "Force include test runner apparatus in release (-Dtesting)") { flags = "#{flags} -Dtesting" }
          opts.on("--leak-tracker", "--trace-allocations", "Track ObjectDB instances and report leaks on exit (-Dleak_tracker)") { flags = "#{flags} -Dleak_tracker" }
          opts.on("--trace-signals", "--signal-spy", "Trace signal emissions and listener counts (-Dtrace_signals)") { flags = "#{flags} -Dtrace_signals" }
          opts.on("--profile-dispatches", "Profile execution time of Crystal method dispatches (-Dprofile_dispatches)") { flags = "#{flags} -Dprofile_dispatches" }
          opts.on("--trace-dead-pointers", "Track tombstone history for freed objects (-Dtrace_dead_pointers)") { flags = "#{flags} -Dtrace_dead_pointers" }
          opts.on("--no-crash-handler", "Disable custom Vectored Exception Handler (-Dno_crash_handler)") { flags = "#{flags} -Dno_crash_handler" }
          opts.on("-v", "--verbose", "Enable verbose diagnostic output") { Core::Logger.verbose = true }
          opts.on("-h", "--help", "Show help") { print_help; exit 0 }
        end

        parser.parse(args)

        unless entry && output
          Core::Logger.error("Both --entry and --output are required.")
          puts
          print_help
          return 1
        end

        compile_binary(
          entry_path: Path.new(entry.not_nil!).expand,
          output_path: Path.new(output.not_nil!).expand,
          link_flags: link_flags,
          flags: flags,
          release: release,
          source_path: source_path,
          single_module: single_module,
          without_benchmarks: without_benchmarks,
          force: force
        )
      end
    end
  end
end
