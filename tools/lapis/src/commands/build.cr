require "../core/env"
require "../core/logger"
require "../core/text"
require "../core/process_runner"
require "../core/godot_finder"
require "../core/baked_file_system"
require "../core/archive_security"
require "../core/workspace_relocator"
require "./bind/project"
require "./sync"
require "./shard_manager"
require "./install"
require "./web_audit"
require "./android_audit"
require "../../../../src/libgodot/editor/embedded_compiler_client"
require "file_utils"
require "option_parser"
require "digest/sha256"
require "json"

module Lapis
  module Commands
    module Build
      SKIP_GD_SCAN_DIRS = Bind::Project::SKIP_SCAN_DIRS
      SKIP_CR_SCAN_DIRS = Set{".godot", ".git", ".shards", ".crystal", "bin", "docs", "dist", "scratch"}

      @@cached_base_crystal_path : String? = nil

      def self.base_crystal_path : String
        if cached = @@cached_base_crystal_path
          return cached
        end
        unless Process.find_executable("crystal")
          @@cached_base_crystal_path = ""
          return ""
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
          next if entry == "lib" && current_dir.parent.basename == "addons"
          next if entry == "lapis" && current_dir.basename == "lib" && current_dir.parent.parent.basename == "addons"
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
        binary_up_to_date?(output_path, digest, Core::WorkspaceRelocator.normalize_root(working_dir))
      end

      def self.binary_up_to_date?(output_path : Path, expected_digest : String, expected_workspace_root : String? = nil) : Bool
        return false unless File.exists?(output_path)
        out_info = File.info?(output_path.to_s)
        return false unless out_info && out_info.size > 0

        manifest_file = build_manifest_path(output_path)
        return false unless File.exists?(manifest_file)

        begin
          data = ::JSON.parse(File.read(manifest_file))
          saved_digest = data["digest"]?.try(&.as_s)
          return false unless saved_digest == expected_digest
          if exp_root = expected_workspace_root
            saved_root = data["workspace_root"]?.try(&.as_s?)
            return false if saved_root.nil? || Core::WorkspaceRelocator.normalize_root(saved_root) != Core::WorkspaceRelocator.normalize_root(exp_root)
          end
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
        save_build_manifest(output_path, digest, Core::WorkspaceRelocator.normalize_root(working_dir))
      end

      def self.save_build_manifest(output_path : Path, digest : String, workspace_root : String? = nil) : Nil
        return unless File.exists?(output_path)
        manifest_file = build_manifest_path(output_path)
        payload = if wr = workspace_root
                    {
                      "version"        => 2,
                      "output"         => output_path.basename,
                      "digest"         => digest,
                      "workspace_root" => Core::WorkspaceRelocator.normalize_root(wr),
                      "mtime"          => (File.info?(output_path.to_s).try(&.modification_time.to_unix_ms) || 0_i64),
                    }.to_json
                  else
                    {
                      "version" => 1,
                      "output"  => output_path.basename,
                      "digest"  => digest,
                      "mtime"   => (File.info?(output_path.to_s).try(&.modification_time.to_unix_ms) || 0_i64),
                    }.to_json
                  end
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

        # Self-heal relocated workspaces, dead symlinks, missing shard dependencies (lib/*), or embedded engine libs
        target_proj_for_libs = host_proj_dir || proj_dir
        target_lib_for_libs = host_lib || proj_lib
        relocated_rebuild = false
        norm_target_proj = Core::WorkspaceRelocator.normalize_root(target_proj_for_libs.expand)
        is_monorepo_subproject = Core::Env.is_libgodot_repo?(root) &&
                                 norm_target_proj.starts_with?(Core::WorkspaceRelocator.normalize_root(root.expand) + "/") &&
                                 !norm_target_proj.includes?("/scratch/")
        if !Core::Env.is_libgodot_repo?(target_proj_for_libs) && !is_monorepo_subproject
          reloc = Core::WorkspaceRelocator.heal!(target_proj_for_libs)
          relocated_rebuild = reloc.needs_rebuild
          if reloc.relocated || reloc.links_removed > 0
            Core::Logger.step("Relocate", "Repaired #{reloc.links_removed} stale/host-bound link(s) in #{target_proj_for_libs.basename}")
          end
          if File.exists?(target_proj_for_libs.join("shard.yml")) && !Core::Env.is_libgodot_repo?(root)
            Commands::ShardManager.ensure_dependencies(target_proj_for_libs)
          elsif !Core::Env.is_libgodot_repo?(root) &&
                !Core::BakedFileSystem.engine_libs_present?(target_proj_for_libs) &&
                File.exists?(target_proj_for_libs.join("project.godot")) &&
                Core::BakedFileSystem.files_with_prefix("src").size > 0
            Core::BakedFileSystem.extract_engine_lib(target_lib_for_libs.join("lapis"), overwrite: true)
          end
        end

        Commands::Sync.purge_recursive_shard_symlinks(target_proj_for_libs)
        Commands::Sync.purge_recursive_shard_symlinks(proj_dir) if proj_dir != target_proj_for_libs

        src_dir = if sp = source_path
                    Path.new(sp).expand
                  elsif (hl = host_lib) && Dir.exists?(hl.join("lapis/src"))
                    hl.join("lapis/src")
                  elsif (hl = host_lib) && Dir.exists?(hl.join("libgodot/src"))
                    hl.join("libgodot/src")
                  elsif Dir.exists?(proj_lib.join("lapis/src"))
                    proj_lib.join("lapis/src")
                  elsif Dir.exists?(proj_lib.join("libgodot/src"))
                    proj_lib.join("libgodot/src")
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
        if (hl = host_lib) && Dir.exists?(hl)
          path_parts << hl.to_s
        end
        path_parts << proj_lib.to_s if Dir.exists?(proj_lib) && proj_lib != host_lib
        path_parts << root.join("lib").to_s if Dir.exists?(root.join("lib")) && root.join("lib") != proj_lib
        if (global = Core::Env.global_libgodot_path) && Dir.exists?(global.join("lib"))
          glib = global.join("lib")
          path_parts << glib.to_s if glib != proj_lib && glib != root.join("lib")
        end
        path_parts << root.join("addons").to_s if Dir.exists?(root.join("addons"))
        project_crystal_paths = path_parts.dup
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
        cmd_args << "-Dstrict_dead_pointers" if ENV["STRICT_DEAD_POINTERS"]? == "1" && !cmd_args.includes?("-Dstrict_dead_pointers")
        cmd_args << "-Dwarn_dead_pointers" if ENV["WARN_DEAD_POINTERS"]? == "1" && !cmd_args.includes?("-Dwarn_dead_pointers")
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

        effective_force = force || relocated_rebuild || ENV["FORCE"]? == "1" || ENV["LAPIS_FORCE_BUILD"]? == "1"
        expected_ws_root = Core::WorkspaceRelocator.normalize_root(target_proj_for_libs.expand)
        source_digest = compute_source_digest(working_dir.expand, entry_path.expand, src_dir.expand, cmd_args, full_crystal_path)

        if !effective_force && binary_up_to_date?(output_path.expand, source_digest, expected_ws_root)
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
        hint_dir = (host_proj_dir || working_dir).to_s
        use_embedded = ENV["LAPIS_DISABLE_EMBEDDED_COMPILER"]? != "1" &&
                       (Lapis::EmbeddedCompiler.available?(hint_dir) || Lapis::EmbeddedCompiler.available?(root.to_s)) &&
                       (Lapis::EmbeddedCompiler.ensure_loaded!(search_hint: hint_dir) || Lapis::EmbeddedCompiler.ensure_loaded!(search_hint: root.to_s) || !Process.find_executable("crystal"))

        Core::Logger.step("Build", "Compiling #{output_path.basename}#{use_embedded ? " (embedded liblapis_compiler)" : ""}...")
        t0 = Time.instant
        build_log = root.join("log/build.log")

        build_ok = false
        exit_code_val = 1

        if use_embedded
          d_flags = [] of String
          cmd_args.each do |arg|
            if arg.starts_with?("-D") && arg.size > 2
              d_flags << arg[2..]
            end
          end
          lib_dirs = [
            working_dir.join("bin").to_s,
            working_dir.join("bin/lib").to_s,
            root.join("bin").to_s,
            root.join("bin/lib").to_s,
            working_dir.join("addons/crystal_integration/bin").to_s,
            root.join("addons/crystal_integration/bin").to_s,
            working_dir.join("addons/crystal_integration/lib/windows").to_s,
            root.join("addons/crystal_integration/lib/windows").to_s,
            working_dir.join("lib/lapis/rsrc/windows/libs").to_s,
            root.join("lib/lapis/rsrc/windows/libs").to_s,
            working_dir.join("rsrc/windows/libs").to_s,
            root.join("rsrc/windows/libs").to_s,
            Core::Env::ROOT_DIR.join("rsrc/windows/libs").to_s,
            Core::Env::ROOT_DIR.join("lib").to_s,
            "/usr/share/lapis/addons/crystal_integration/bin",
          ]
          if hp = host_proj_dir
            lib_dirs << hp.join("bin").to_s
            lib_dirs << hp.join("bin/lib").to_s
            lib_dirs << hp.join("addons/crystal_integration/bin").to_s
            lib_dirs << hp.join("addons/crystal_integration/lib/windows").to_s
            lib_dirs << hp.join("lib/lapis/rsrc/windows/libs").to_s
          end
          Core::Env.candidate_runtime_dirs(working_dir).each do |cand_rt|
            lib_dirs << cand_rt.to_s
            lib_dirs << cand_rt.join("lib/windows").to_s
          end
          if exe_p = Process.executable_path
            ep = Path.new(exe_p)
            lib_dirs << ep.parent.to_s
            lib_dirs << ep.parent.join("lib").to_s
            lib_dirs << ep.parent.join("rsrc/windows/libs").to_s
            lib_dirs << ep.parent.join("addons/crystal_integration/bin").to_s
            lib_dirs << ep.parent.join("addons/crystal_integration/lib/windows").to_s
            lib_dirs << ep.parent.parent.join("lib").to_s
            lib_dirs << ep.parent.parent.join("rsrc/windows/libs").to_s
            lib_dirs << ep.parent.parent.join("addons/crystal_integration/bin").to_s
            lib_dirs << ep.parent.parent.join("addons/crystal_integration/lib/windows").to_s
            lib_dirs << ep.parent.parent.join("share/lapis/addons/crystal_integration/bin").to_s
          end
          if env_lp = ENV["CRYSTAL_LIBRARY_PATH"]?
            env_lp.split(Core::Env.path_sep).each do |lp|
              lib_dirs << lp.strip unless lp.strip.empty?
            end
          end
          if Core::Env.windows?
            if cr_exe = Process.find_executable("crystal")
              cr_p = Path.new(cr_exe)
              lib_dirs << cr_p.parent.join("lib").to_s
              lib_dirs << cr_p.parent.parent.join("lib").to_s
            end
            [
              ENV["LOCALAPPDATA"]?.try { |la| Path.new(la, "Programs", "Lapis", "lib").to_s },
              ENV["ProgramFiles"]?.try { |pf| Path.new(pf, "Lapis", "lib").to_s },
              "C:/SolVinCache/tools/llvm-24-wasm/libs",
              "C:/SolVinCache/tools/crystal/lib",
            ].compact.each do |ld|
              lib_dirs << ld if Dir.exists?(ld)
            end
          end

          cleaned_lf_opt = effective_link_flags.try { |s| s.strip.sub(/^['"]+/, "").sub(/['"]+$/, "") }
          spec = Lapis::EmbeddedCompiler::BuildSpec.new(
            entry: norm_entry_arg,
            output: norm_output_arg,
            working_dir: working_dir.to_s,
            crystal_paths: project_crystal_paths.uniq.reject(&.empty?),
            library_paths: lib_dirs.select { |d| Dir.exists?(d) }.uniq,
            flags: d_flags,
            link_flags: cleaned_lf_opt,
            release: release,
            single_module: !!should_single_module,
            debug: !release,
            n_threads: 1
          )
          emb_res = Lapis::EmbeddedCompiler.build(
            spec,
            search_hint: root.to_s,
            on_diagnostic: ->(diag : Lapis::EmbeddedCompiler::Diagnostic) {
              if diag.severity == "warning"
                Core::Logger.warn(diag.formatted.empty? ? diag.message : diag.formatted)
              else
                STDERR.puts(diag.formatted.empty? ? diag.message : diag.formatted)
              end
              nil
            }
          )
          build_ok = emb_res.success
          exit_code_val = emb_res.exit_code
        else
          status = Core::ProcessRunner.run(
            "crystal",
            cmd_args,
            env: env,
            chdir: working_dir.to_s,
            tee_file: build_log
          )
          build_ok = status.success?
          exit_code_val = status.normal_exit? ? status.exit_code : -1
        end
        elapsed = (Time.instant - t0).total_seconds

        if build_ok
          save_build_manifest(output_path.expand, source_digest, expected_ws_root)
          Core::WorkspaceRelocator.write_workspace_stamp!(target_proj_for_libs.expand) unless Core::Env.is_libgodot_repo?(target_proj_for_libs)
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
          Core::Logger.error("Build failed with exit code #{exit_code_val} after #{elapsed.round(2)}s")
          exit_code_val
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

        if !Core::Env.is_libgodot_repo?(effective_proj)
          Deps.ensure_bridge_and_plugin(effective_proj, need_plugin: false)
        end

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
        android = false
        android_abi = "arm64-v8a"
        force = false

        parser = OptionParser.new do |opts|
          opts.banner = "Usage: lapis build examples [options]"
          opts.on("-r", "--release", "Compile in release mode with optimizations") { release = true }
          opts.on("-x", "--exe", "Compile standalone executable target (game_exe)") { exe = true }
          opts.on("-w", "--web", "Cross-compile WebAssembly target (game.wasm)") { web = true }
          opts.on("--wasm", "Alias for --web") { web = true }
          opts.on("-a", "--android", "Cross-compile Android target (libgame.so)") { android = true }
          opts.on("--abi=ABI", "Android ABI(s) for --android (arm64-v8a, x86_64, all)") { |v| android_abi = v }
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

          if android
            next unless File.exists?(ex_dir.join("src/main.cr"))
            Core::Logger.step("Examples", "Building Android native library (libgame.so) for #{name}...")
            and_args = ["-p", ex_dir.to_s, "--abi=#{android_abi}"]
            and_args << "-r" if release
            and_args << "-F" if force
            code = build_android(and_args)
            failed += 1 if code != 0
            next
          end

          if File.exists?(ex_dir.join("src/main.cr"))
            if exe
              bin_dir = ex_dir.join("bin")
              FileUtils.mkdir_p(bin_dir) unless Dir.exists?(bin_dir)
              out_file = bin_dir.join("game#{Core::Env.exe_ext}")
              Core::Logger.step("Examples", "Building standalone #{name} -> #{out_file.basename}...")
              code = compile_binary(
                entry_path: ex_dir.join("src/main.cr"),
                output_path: out_file,
                link_flags: nil,
                release: release,
                force: force
              )
              failed += 1 if code != 0
            else
              Core::Logger.step("Examples", "Building #{name} game library...")
              game_args = ["-p", ex_dir.to_s]
              game_args << "-r" if release
              game_args << "-F" if force
              code = build_game(game_args)
              failed += 1 if code != 0
            end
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
          opts.on("--strict-dead-pointers", "Raise DisposedObjectError on dead pointer access (-Dstrict_dead_pointers)") { flags = "#{flags} -Dstrict_dead_pointers" }
          opts.on("--warn-dead-pointers", "Log deduplicated warnings on dead pointer access (-Dwarn_dead_pointers)") { flags = "#{flags} -Dwarn_dead_pointers" }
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
        norm_proj = Core::WorkspaceRelocator.normalize_root(proj_dir.expand)
        is_monorepo_subproject = Core::Env.is_libgodot_repo?(root) &&
                                 norm_proj.starts_with?(Core::WorkspaceRelocator.normalize_root(root.expand) + "/") &&
                                 !norm_proj.includes?("/scratch/")

        if !Core::Env.is_libgodot_repo?(proj_dir) && !is_monorepo_subproject
          if !Core::Env.is_libgodot_repo?(root)
            if File.exists?(proj_dir.join("shard.yml"))
              Commands::ShardManager.ensure_dependencies(proj_dir)
            elsif !Core::BakedFileSystem.engine_libs_present?(proj_dir) && Core::BakedFileSystem.files_with_prefix("src").size > 0
              Core::Logger.step("Deps", "Extracting embedded Lapis engine library into lib/lapis...")
              Core::BakedFileSystem.extract_engine_lib(proj_dir.join("lib/lapis"), overwrite: true)
            end
          end

          # Stage crystal_bridge and CRT DLLs prior to compilation so headless Godot GDScript dumps load cleanly
          Deps.ensure_bridge_and_plugin(proj_dir, need_plugin: false)
          Deps.run(["-t", bin_dir.to_s, "--skip-engine-extract"])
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
        Deps.run(["-t", bin_dir.to_s, "--skip-engine-extract"])
        Sync.run(["-p", proj_dir.to_s, "-t", bin_dir.to_s, "--bins-only"])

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
          Deps.run(["-t", root_bin.to_s, "--skip-engine-extract"])
          Sync.run(["-p", proj_dir.to_s, "-t", root_bin.to_s, "--bins-only"])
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
        web_entries = [] of String
        if standalone_gdext.nil? && addon_subfolder.nil?
          web_entries << "web.editor.editor_hint.wasm32 = \"res://addons/crystal_integration/bin/web/libplugin.wasm\""
          web_entries << "web.editor.editor_hint.threads.wasm32 = \"res://addons/crystal_integration/bin/web/libplugin.wasm\""
        end
        web_entries += [
          "web.editor.editor_runtime.wasm32 = \"#{res_wasm_path}\"",
          "web.editor.editor_runtime.threads.wasm32 = \"#{res_wasm_path}\"",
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

        # In unified multi-addon game projects (using crystal_integration/crystal.gdextension),
        # strip web.* entries from secondary Crystal addon .gdextension manifests (even if prebuilt
        # bin/web/game.wasm exists) so Godot Web export never fails or collides on duplicate game.wasm.
        if standalone_gdext.nil? && addon_subfolder.nil? && Dir.exists?(proj_dir.join("addons"))
          Dir.children(proj_dir.join("addons")).each do |sub_name|
            next if sub_name == "crystal_integration"
            sub_dir = proj_dir.join("addons", sub_name)
            next unless Dir.exists?(sub_dir)
            Dir.glob(sub_dir.join("*.gdextension").to_s.gsub('\\', '/')).each do |sub_gdext|
              sub_txt = File.read(sub_gdext) rescue ""
              next unless sub_txt.includes?("crystal_library_init") || sub_txt.includes?("res://addons/#{sub_name}/bin/web/")
              cleaned = sub_txt.gsub(/^\s*web\.[a-zA-Z0-9_.]+\s*=\s*"[^"]*"\s*\r?\n?/m, "")
              File.write(sub_gdext, cleaned) if cleaned != sub_txt
            end
          end
        end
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

      # Resolves the multi-module LLVM bitcode/object cache directory for WebAssembly builds.
      # On Windows, deeply nested project directories can exceed MAX_PATH (260 chars) once
      # Crystal's CacheDir appends mangled source paths, so paths > 55 chars use `%TEMP%\lpc_w\<hash>`.
      def self.web_cache_dir(proj_dir : Path, flavor : String) : Path
        expanded = proj_dir.expand
        {% if flag?(:win32) %}
          if expanded.to_s.size > 55
            hash = Digest::SHA256.hexdigest("#{expanded.to_s.downcase}|web|#{flavor}")[0, 12]
            return Path.new(Dir.tempdir, "lpc_w", hash)
          end
        {% end %}
        expanded.join(".godot/lapis_web", flavor, "cache")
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
        emb_hint = "#{proj_dir}#{Process::PATH_DELIMITER}#{root}"
        explicit_wasm_bin = if (ewb = ENV["CRYSTAL_WASM_BIN"]?) && !ewb.strip.empty?
                              true
                            else
                              false
                            end
        use_embedded_web = !explicit_wasm_bin &&
                           ENV["LAPIS_DISABLE_EMBEDDED_COMPILER"]? != "1" &&
                           Lapis::EmbeddedCompiler.available?(emb_hint)
        crystal_bin = tc.crystal_bin
        if !use_embedded_web && crystal_bin.nil?
          prov = Core::CrystalToolchain.active_config
          Core::Logger.error("WASM-capable Crystal compiler not found.")
          Core::Logger.info("Active Crystal provider: #{prov.name} (#{prov.display_spec}). Set CRYSTAL_WASM_BIN or use embedded liblapis_compiler.")
          return 1
        end

        deps_dir = threads ? tc.threads_deps_dir : tc.nothreads_deps_dir
        if deps_dir.nil? || !File.exists?(deps_dir.not_nil!.join("crystal_bridge.o"))
          target_ver = Core::GodotFinder.expected_version(proj_dir.to_s)
          if Setup.ensure_wasm_deps_cached(target_ver)
            tc = WebToolchain.resolve(proj_dir)
            deps_dir = threads ? tc.threads_deps_dir : tc.nothreads_deps_dir
          end
        end
        unless deps_dir
          Core::Logger.error("WebAssembly static runtime libraries (#{threads ? "threads" : "nothreads"}) not found in rsrc/web/.")
          Core::Logger.info("Run 'lapis setup web' or 'scripts/build_wasm_deps.ps1' to provision crystal_bridge.o, libgc.a & libpcre2-8.a.")
          return 1
        end

        empp_bin = tc.empp_bin
        wasm_opt_bin = tc.wasm_opt_bin
        if wasm_opt_bin.nil?
          if Setup.ensure_portable_binaryen
            tc = WebToolchain.resolve(proj_dir)
            wasm_opt_bin = tc.wasm_opt_bin
          end
        end
        unless wasm_opt_bin
          Core::Logger.error("Binaryen 'wasm-opt' not found and could not be auto-provisioned.")
          Core::Logger.info("Run 'lapis setup web' or set EMSDK.")
          return 1
        end

        prebuilt_bridge = deps_dir.join("crystal_bridge.o")
        can_inproc_wasm_ld = use_embedded_web &&
                             ENV["LAPIS_WEB_LINKER"]? != "empp" &&
                             (File.exists?(prebuilt_bridge) || !empp_bin.nil?) &&
                             (!threads || File.exists?(deps_dir.join("crtbegin-mt.o")) || empp_bin.nil?)
        if !can_inproc_wasm_ld && empp_bin.nil?
          Core::Logger.error("Emscripten linker (em++) not found and prebuilt crystal_bridge.o / embedded wasm-ld is unavailable.")
          Core::Logger.info("Run 'lapis setup web' or set EMSDK.")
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
        if !File.exists?(prebuilt_bridge) && bridge_cpp.nil?
          Core::Logger.error("Neither precompiled #{prebuilt_bridge} nor static WebAssembly bridge source (src/bridge/crystal_bridge.cpp) was found.")
          return 1
        end
        rsrc_dirs = [
          bridge_cpp.try(&.parent.parent.parent.join("rsrc")),
          proj_dir.join("lib/lapis/rsrc"),
          root.join("rsrc"),
          bridge_cpp.try(&.parent),
        ].compact.select { |d| Dir.exists?(d) }.uniq

        emb_cpath_parts = [lapis_src.to_s]
        emb_cpath_parts << proj_dir.join("src").to_s if Dir.exists?(proj_dir.join("src"))
        emb_cpath_parts << proj_dir.join("addons").to_s if Dir.exists?(proj_dir.join("addons"))
        emb_cpath_parts << proj_dir.join("lib").to_s if Dir.exists?(proj_dir.join("lib"))
        emb_cpath_parts << root.join("lib").to_s if Dir.exists?(root.join("lib")) && root.join("lib") != proj_dir.join("lib")
        emb_cpath_parts << root.join("addons").to_s if Dir.exists?(root.join("addons")) && root.join("addons") != proj_dir.join("addons")

        cpath_parts = emb_cpath_parts.dup
        if std_wasm = tc.crystal_stdlib_path
          cpath_parts << std_wasm
        else
          std_host = base_crystal_path
          cpath_parts << std_host unless std_host.empty?
        end
        full_crystal_path = cpath_parts.uniq.join(Core::Env.path_sep)
        digest_crystal_path = use_embedded_web ? emb_cpath_parts.uniq.join(Core::Env.path_sep) : full_crystal_path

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
          "--progress",
          "--stats",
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

        digest_key_args = cr_args + [
          "keep_names=#{keep_names}",
          "opt_size=#{optimize_size}",
          "embedded=#{use_embedded_web}",
          "inproc_ld=#{can_inproc_wasm_ld}",
        ]
        effective_force = force || ENV["FORCE"]? == "1" || ENV["LAPIS_FORCE_BUILD"]? == "1"
        digest = compute_source_digest(proj_dir.expand, main_cr.expand, lapis_src.expand, digest_key_args, digest_crystal_path)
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
        wasm_mattr = "+mutable-globals,+bulk-memory,+sign-ext,+nontrapping-fptoint"
        flavor_name = threads ? "threads" : "nothreads"

        need_bridge_compile = !File.exists?(prebuilt_bridge)
        if !need_bridge_compile && empp_bin && (bcpp = bridge_cpp) && Core::Env.is_libgodot_repo?(root)
          pb_mtime = File.info(prebuilt_bridge).modification_time rescue Time.unix(0)
          newest_bridge_src = Dir.glob(bcpp.parent.to_s.gsub('\\', '/') + "/*.{cpp,hpp,h}").compact_map do |f|
            File.info(f).modification_time rescue nil
          end.max?
          if newest_bridge_src && newest_bridge_src > pb_mtime
            need_bridge_compile = true
          end
        end

        active_bridge_obj = if need_bridge_compile
                              unless empp_bin && bridge_cpp
                                Core::Logger.error("Precompiled crystal_bridge.o missing in #{deps_dir} and Emscripten em++ is not installed.")
                                return 1
                              end
                              Core::Logger.step("WebBuild", "Compiling static C++ GDExtension bridge (crystal_bridge.cpp)...")
                              empp_compile_args = [
                                "-c", bridge_cpp.not_nil!.to_s,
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
                              bridge_status = Core::ProcessRunner.run(empp_bin.not_nil!, empp_compile_args, env: child_env, chdir: proj_dir.to_s)
                              unless bridge_status.success? && File.exists?(bridge_obj)
                                Core::Logger.error("Failed to compile static C++ bridge for WebAssembly.")
                                return bridge_status.exit_code? || 1
                              end
                              bridge_obj
                            else
                              prebuilt_bridge
                            end

        File.delete(raw_wasm) if File.exists?(raw_wasm)

        if can_inproc_wasm_ld
          Core::Logger.step("WebBuild", "Cross-compiling & linking #{proj_dir.basename} -> wasm32-unknown-emscripten (#{flavor_name}#{release ? ", release" : ""}, embedded compiler + wasm-ld)...")
          d_flags = [] of String
          cr_args.each do |arg|
            d_flags << arg[2..] if arg.starts_with?("-D") && arg.size > 2
          end
          cache_sub = web_cache_dir(proj_dir, flavor_name)
          FileUtils.mkdir_p(cache_sub) unless Dir.exists?(cache_sub)

          # Deliberately omit --strip-debug at the wasm-ld step so Binaryen wasm-opt
          # retains function names for --asyncify-onlylist / --asyncify-removelist matching.
          emb_wasm_lld_args = [
            "wasm-ld",
            "-o", "@OUTPUT",
            "-Bdynamic",
          ]
          if threads
            emb_wasm_lld_args << "--import-memory"
            emb_wasm_lld_args << "--shared-memory"
          end
          emb_wasm_lld_args += [
            "--export=crystal_library_init",
            "--export=crystal_godot_init",
            "--export-if-defined=crystal_godot_frame",
            "--export-if-defined=crystal_godot_main_loop_shutdown",
            "--export=__wasm_call_ctors",
          ]
          emb_wasm_lld_args << "--export=_emscripten_tls_init" if threads
          emb_wasm_lld_args += [
            "--export-if-defined=__start_em_asm",
            "--export-if-defined=__stop_em_asm",
            "--export-if-defined=__start_em_lib_deps",
            "--export-if-defined=__stop_em_lib_deps",
            "--export-if-defined=__start_em_js",
            "--export-if-defined=__stop_em_js",
            "--export-if-defined=main",
            "--export-if-defined=__main_argc_argv",
            "--export-if-defined=fflush",
            "--unresolved-symbols=import-dynamic",
            "-shared",
            "--no-export-dynamic",
            "--stack-first",
            "--gc-sections",
            "-Bsymbolic",
            active_bridge_obj.to_s,
            "@OBJECTS",
          ]
          if threads
            crt_mt = deps_dir.join("crtbegin-mt.o")
            emb_wasm_lld_args << crt_mt.to_s if File.exists?(crt_mt)
          else
            emb_wasm_lld_args << deps_dir.join("libgc.a").to_s
          end
          emb_wasm_lld_args << deps_dir.join("libpcre2-8.a").to_s
          if File.exists?(deps_dir.join("libz.a"))
            emb_wasm_lld_args << deps_dir.join("libz.a").to_s
          end
          emb_wasm_lld_args += [
            "-mllvm", "-combiner-global-alias-analysis=false",
            "-mllvm", "-wasm-enable-sjlj",
            "-mllvm", "-wasm-use-legacy-eh",
            "-mllvm", "-disable-lsr",
            "-mllvm", "-exception-model=wasm",
          ]

          emb_spec = Lapis::EmbeddedCompiler::BuildSpec.new(
            entry: effective_entry.to_s,
            output: raw_wasm.to_s,
            cache_dir: cache_sub.to_s,
            working_dir: proj_dir.to_s,
            crystal_paths: emb_cpath_parts.uniq.reject(&.empty?),
            target_triple: "wasm32-unknown-emscripten",
            flags: d_flags,
            link_args: emb_wasm_lld_args,
            mattr: wasm_mattr,
            release: release,
            single_module: release,
            emit_obj_only: false,
            debug: !release
          )
          emb_res = Lapis::EmbeddedCompiler.build(
            emb_spec,
            search_hint: emb_hint,
            on_diagnostic: ->(diag : Lapis::EmbeddedCompiler::Diagnostic) {
              STDERR.puts(diag.formatted.empty? ? diag.message : diag.formatted) unless diag.severity == "warning"
              nil
            }
          )
          unless emb_res.success && File.exists?(raw_wasm)
            Core::Logger.error("Embedded Crystal wasm32-unknown-emscripten compilation & wasm-ld link failed.")
            return emb_res.exit_code == 0 ? 1 : emb_res.exit_code
          end
        else
          Core::Logger.step("WebBuild", "Cross-compiling #{proj_dir.basename} -> wasm32-unknown-emscripten (#{flavor_name}#{release ? ", release" : ""}#{use_embedded_web ? ", embedded compiler" : ""})...")
          File.delete(obj_file) if File.exists?(obj_file)
          File.delete(obj_base) if File.exists?(obj_base)
          if use_embedded_web
            d_flags = [] of String
            cr_args.each do |arg|
              d_flags << arg[2..] if arg.starts_with?("-D") && arg.size > 2
            end
            cache_sub = web_cache_dir(proj_dir, flavor_name)
            FileUtils.mkdir_p(cache_sub) unless Dir.exists?(cache_sub)
            emb_spec = Lapis::EmbeddedCompiler::BuildSpec.new(
              entry: effective_entry.to_s,
              output: obj_file.to_s,
              cache_dir: cache_sub.to_s,
              working_dir: proj_dir.to_s,
              crystal_paths: emb_cpath_parts.uniq.reject(&.empty?),
              target_triple: "wasm32-unknown-emscripten",
              flags: d_flags,
              mattr: wasm_mattr,
              release: release,
              single_module: true,
              emit_obj_only: true,
              debug: !release
            )
            emb_res = Lapis::EmbeddedCompiler.build(
              emb_spec,
              search_hint: emb_hint,
              on_diagnostic: ->(diag : Lapis::EmbeddedCompiler::Diagnostic) {
                STDERR.puts(diag.formatted.empty? ? diag.message : diag.formatted) unless diag.severity == "warning"
                nil
              }
            )
            if emb_res.success && !File.exists?(obj_file) && File.exists?(obj_base)
              File.rename(obj_base.to_s, obj_file.to_s)
            end
            unless emb_res.success && File.exists?(obj_file)
              Core::Logger.error("Embedded Crystal wasm32 cross-compilation failed.")
              return emb_res.exit_code == 0 ? 1 : emb_res.exit_code
            end
          else
            cr_status = if Core::Env.linux? && File.exists?("/bin/sh")
                          Core::ProcessRunner.run(
                            "/bin/sh",
                            ["-c", "ulimit -s 65536 2>/dev/null || true; exec \"$@\"", "--", crystal_bin.not_nil!] + cr_args,
                            env: child_env,
                            chdir: proj_dir.to_s
                          )
                        else
                          Core::ProcessRunner.run(crystal_bin.not_nil!, cr_args, env: child_env, chdir: proj_dir.to_s)
                        end
            if cr_status.success? && !File.exists?(obj_file) && File.exists?(obj_base)
              File.rename(obj_base.to_s, obj_file.to_s)
            end
            unless cr_status.success? && File.exists?(obj_file)
              Core::Logger.error("Crystal wasm32 cross-compilation failed (exit #{cr_status.exit_code? || -1}, reason: #{cr_status.exit_reason}).")
              return cr_status.exit_code? || 1
            end
          end

          Core::Logger.step("WebBuild", "Linking Godot 4.8 SIDE_MODULE=2 WebAssembly module...")
          link_args = [
            "-sSIDE_MODULE=2",
            "-fwasm-exceptions",
            "-fvisibility=hidden",
            "-Wl,--gc-sections",
            "-Wl,-Bsymbolic",
            "-Wl,--export-if-defined=crystal_godot_frame",
            "-Wl,--export-if-defined=crystal_godot_main_loop_shutdown",
            "-sEXPORTED_FUNCTIONS=_crystal_library_init,_crystal_godot_init",
          ]
          # Retain WASM function names before Binaryen wasm-opt on single-threaded builds so
          # --asyncify-onlylist / --asyncify-removelist match symbols; wasm-opt strips debug
          # names afterward when release && !keep_names.
          link_args << "--profiling-funcs" if !threads || keep_names
          link_args << "-pthread" if threads
          link_args << active_bridge_obj.to_s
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

          link_status = Core::ProcessRunner.run(empp_bin.not_nil!, link_args, env: child_env, chdir: proj_dir.to_s)
          unless link_status.success? && File.exists?(raw_wasm)
            Core::Logger.error("Emscripten SIDE_MODULE=2 link failed.")
            return link_status.exit_code? || 1
          end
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
              "*platform_get_mem*",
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

      # Ensures crystal.gdextension (or standalone addon .gdextension) includes unified Android libgame.so entries
      def self.ensure_android_gdextension(
        proj_dir : Path,
        addon_subfolder : Path? = nil,
        standalone_gdext : Path? = nil,
      ) : Nil
        root = Core::Env::ROOT_DIR
        gdext, res_prefix = if sg = standalone_gdext
                              slug = sg.basename(".gdextension")
                              {sg, "res://addons/#{slug}/bin/android"}
                            elsif asf = addon_subfolder
                              slug = asf.basename
                              found = Dir.glob(asf.join("*.gdextension").to_s.gsub('\\', '/')).first?.try { |p| Path.new(p) } || asf.join("#{slug}.gdextension")
                              {found, "res://addons/#{slug}/bin/android"}
                            else
                              {proj_dir.join("addons/crystal_integration/crystal.gdextension"), "res://addons/crystal_integration/bin/android"}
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
        # Upgrade any legacy two-SO android entries (libcrystal_bridge.so + [dependencies] libgame.so) to unified libgame.so
        updated = content.gsub(/android\.(debug|release)\.arm64\s*=\s*"[^"]*libcrystal_bridge\.so"/, "android.\\1.arm64 = \"#{res_prefix}/arm64-v8a/libgame.so\"")
        updated = updated.gsub(/^\s*android\.(?:debug|release)\.arm64\s*=\s*\{[^\r\n]*\}\r?\n?/m, "")

        android_entries = [
          "android.debug.arm64 = \"#{res_prefix}/arm64-v8a/libgame.so\"",
          "android.release.arm64 = \"#{res_prefix}/arm64-v8a/libgame.so\"",
          "android.debug.x86_64 = \"#{res_prefix}/x86_64/libgame.so\"",
          "android.release.x86_64 = \"#{res_prefix}/x86_64/libgame.so\"",
        ]
        missing = android_entries.reject { |line| updated.includes?(line.split('=').first.strip) }
        if !missing.empty?
          if updated.includes?("[dependencies]")
            updated = updated.sub("[dependencies]", missing.join("\n") + "\n\n[dependencies]")
          elsif updated.includes?("[libraries]")
            updated = updated.rstrip + "\n" + missing.join("\n") + "\n"
          end
        end
        File.write(gdext, updated) if updated != content

        # In unified multi-addon game projects (using crystal_integration/crystal.gdextension),
        # strip android.* entries from secondary Crystal addon .gdextension manifests (even if prebuilt
        # bin/android/*/libgame.so exists) so Godot Android export never collides on duplicate libgame.so.
        if standalone_gdext.nil? && addon_subfolder.nil? && Dir.exists?(proj_dir.join("addons"))
          Dir.children(proj_dir.join("addons")).each do |sub_name|
            next if sub_name == "crystal_integration"
            sub_dir = proj_dir.join("addons", sub_name)
            next unless Dir.exists?(sub_dir)
            Dir.glob(sub_dir.join("*.gdextension").to_s.gsub('\\', '/')).each do |sub_gdext|
              sub_txt = File.read(sub_gdext) rescue ""
              next unless sub_txt.includes?("crystal_library_init") || sub_txt.includes?("res://addons/#{sub_name}/bin/android/")
              cleaned = sub_txt.gsub(/^\s*android\.[a-zA-Z0-9_.]+\s*=\s*"[^"]*"\s*\r?\n?/m, "")
              File.write(sub_gdext, cleaned) if cleaned != sub_txt
            end
          end
        end
      rescue
      end

      # Resolves the multi-module LLVM bitcode/object cache directory for Android builds.
      # On Windows, deeply nested project directories easily exceed MAX_PATH (260 chars) once
      # Crystal's CacheDir appends the mangled source path + `<type>.o0.bc`, so projects whose
      # expanded path exceeds 55 chars automatically use a compact `%TEMP%\lpc_a\<hash>` cache.
      def self.android_cache_dir(proj_dir : Path, abi : String) : Path
        expanded = proj_dir.expand
        {% if flag?(:win32) %}
          if expanded.to_s.size > 55
            hash = Digest::SHA256.hexdigest("#{expanded.to_s.downcase}|#{abi}")[0, 12]
            return Path.new(Dir.tempdir, "lpc_a", hash)
          end
        {% end %}
        expanded.join(".godot/lapis_android", abi, "cache")
      end

      # Cross-compiles and links the project + Lapis C++ static bridge into 16KB page-aligned Android libgame.so (arm64-v8a & x86_64)
      def self.build_android(args : Array(String)) : Int32
        release = false
        force = false
        include_testing = false
        without_benchmarks = true
        abi_arg = "arm64-v8a"
        proj_path : String? = nil
        output_arg : String? = nil
        source_path : String? = nil
        flags : String? = nil

        parser = OptionParser.new do |opts|
          opts.banner = "Usage: lapis build android [options]"
          opts.on("-p PATH", "--path=PATH", "Game project directory (default: current project)") { |v| proj_path = v }
          opts.on("-o PATH", "--output=PATH", "Explicit output .so path (when building single ABI)") { |v| output_arg = v }
          opts.on("-a ABIS", "--abi=ABIS", "Comma-separated Android ABIs: arm64-v8a, x86_64, or all (default: arm64-v8a)") { |v| abi_arg = v }
          opts.on("-r", "--release", "Compile in release mode with LLVM -O3 & stripped symbols") { release = true }
          opts.on("-F", "--force", "Force rebuild even if sources are unchanged") { force = true }
          opts.on("-s PATH", "--source-path=PATH", "Source path for CRYSTAL_PATH") { |v| source_path = v }
          opts.on("-f FLAGS", "--flags=FLAGS", "Extra Crystal compiler flags") { |v| flags = "#{flags} #{v}".strip }
          opts.on("--testing", "Include Lapis::Test suite apparatus in Android binary (-Dtesting)") { include_testing = true }
          opts.on("--with-benchmarks", "Include benchmark definitions in compiled binary") { without_benchmarks = false }
          opts.on("--without-benchmarks", "Exclude benchmark definitions from compiled binary") { without_benchmarks = true }
          opts.on("--no-log", "Strip logging statements at compile-time (-Dno_log)") { flags = "#{flags} -Dno_log".strip }
          opts.on("--log=LEVEL", "--log-level=LEVEL", "Set compile-time log severity threshold") { |v| flags = "#{flags} -Dlog=#{v}".strip }
          opts.on("--strip-docs", "--no-doc", "Strip XML documentation (-Dno_doc)") { flags = "#{flags} -Dno_doc".strip }
          opts.on("--no-thread-safety", "--fast-dispatch", "Bypass main thread checks (-Dno_thread_safety)") { flags = "#{flags} -Dno_thread_safety".strip }
          opts.on("-h", "--help", "Show help") do
            puts opts
            exit 0
          end
        end
        parser.parse(args)

        requested_abis = if abi_arg.downcase == "all" || abi_arg.downcase == "universal"
                           ["arm64-v8a", "x86_64"]
                         else
                           abi_arg.split(',').map do |a|
                             norm = a.strip.downcase
                             norm == "arm64" || norm == "aarch64" ? "arm64-v8a" : norm
                           end.reject(&.empty?).uniq
                         end

        if requested_abis.empty? || requested_abis.any? { |a| !["arm64-v8a", "x86_64"].includes?(a) }
          Core::Logger.error("Unsupported Android ABI(s): #{requested_abis.join(", ")}. Supported ABIs: arm64-v8a, x86_64, all.")
          return 1
        end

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

        findings = AndroidAudit.audit_project(proj_dir)
        blocking = findings.select { |f| f.severity == :error }
        if !blocking.empty?
          Core::Logger.error("Android compatibility check detected #{blocking.size} blocking desktop dependency error(s):")
          blocking.each do |f|
            puts "  \e[1;31m[ERROR]\e[0m #{f.file}:#{f.line} — #{f.pattern}"
            puts "          Hint: #{f.hint}"
          end
          return 1
        end

        tc = AndroidToolchain.resolve(proj_dir)
        emb_hint = "#{proj_dir}#{Process::PATH_DELIMITER}#{root}"
        use_embedded_android = ENV["LAPIS_DISABLE_EMBEDDED_COMPILER"]? != "1" && Lapis::EmbeddedCompiler.available?(emb_hint)
        crystal_bin = tc.crystal_bin
        if !use_embedded_android && crystal_bin.nil?
          Core::Logger.error("Android-capable Crystal compiler (AArch64/X86 LLVM) not found.")
          Core::Logger.info("Build embedded liblapis_compiler, set CRYSTAL_ANDROID_BIN, or run 'lapis setup android'.")
          return 1
        end

        if !use_embedded_android && tc.lld_bin.nil? && tc.ndk_clangxx_bin.nil?
          Core::Logger.error("Neither LLVM LLD (ld.lld / lld) nor Android NDK clang++ was found.")
          Core::Logger.info("Run 'lapis setup android' to provision Android linker tools.")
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
        is_addon_project = true if standalone_gdext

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

        emb_cpath_parts = [lapis_src.to_s]
        emb_cpath_parts << proj_dir.join("src").to_s if Dir.exists?(proj_dir.join("src"))
        emb_cpath_parts << proj_dir.join("addons").to_s if Dir.exists?(proj_dir.join("addons"))
        emb_cpath_parts << proj_dir.join("lib").to_s if Dir.exists?(proj_dir.join("lib"))
        emb_cpath_parts << root.join("lib").to_s if Dir.exists?(root.join("lib")) && root.join("lib") != proj_dir.join("lib")
        emb_cpath_parts << root.join("addons").to_s if Dir.exists?(root.join("addons")) && root.join("addons") != proj_dir.join("addons")

        cpath_parts = emb_cpath_parts.dup
        if std_and = tc.crystal_stdlib_path
          cpath_parts << std_and
        else
          std_host = base_crystal_path
          cpath_parts << std_host unless std_host.empty?
        end
        full_crystal_path = cpath_parts.uniq.join(Core::Env.path_sep)

        work_dir = proj_dir.join(".godot/lapis_android")
        FileUtils.mkdir_p(work_dir) unless Dir.exists?(work_dir)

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
                            synth = work_dir.join("android_entry.cr")
                            rel_main = main_cr.expand.relative_to(work_dir.expand).to_s.gsub('\\', '/').sub(/\.cr$/, "")
                            lines = extra_addon_requires.map { |r| "require \"#{r}\"" } + ["require \"#{rel_main}\""]
                            File.write(synth, lines.join("\n") + "\n")
                            synth
                          end

        ver_script = work_dir.join("lapis_android.map")
        File.write(
          ver_script,
          "{\n  global:\n    crystal_library_init;\n    crystal_godot_*;\n  local:\n    *;\n};\n"
        )

        effective_force = force || ENV["FORCE"]? == "1" || ENV["LAPIS_FORCE_BUILD"]? == "1"
        child_env = {
          "CRYSTAL_PATH"     => full_crystal_path,
          "ANDROID_PLATFORM" => "android-29",
          "PATH"             => tc.tool_env_path,
        }

        requested_abis.each do |abi|
          target_triple, elf_emulation, deps_dir = if abi == "arm64-v8a"
                                                     {"aarch64-linux-android29", "aarch64linux", tc.arm64_deps_dir}
                                                   else
                                                     {"x86_64-linux-android29", "elf_x86_64", tc.x86_64_deps_dir}
                                                   end

          if deps_dir.nil?
            target_ver = Core::GodotFinder.expected_version(proj_dir.to_s)
            if Setup.ensure_android_deps_cached(target_ver)
              tc = AndroidToolchain.resolve(proj_dir)
              deps_dir = abi == "arm64-v8a" ? tc.arm64_deps_dir : tc.x86_64_deps_dir
            end
          end
          unless deps_dir
            Core::Logger.error("Android static runtime libraries for #{abi} not found in rsrc/android/#{abi}/.")
            Core::Logger.info("Run 'lapis setup android' or 'scripts/build_android_deps.ps1' to provision libgc.a & libpcre2-8.a.")
            return 1
          end

          addon_so_out = if standalone_gdext
                           proj_dir.join("bin/android/#{abi}/libgame.so")
                         elsif asf = addon_subfolder
                           asf.join("bin/android/#{abi}/libgame.so")
                         else
                           proj_dir.join("addons/crystal_integration/bin/android/#{abi}/libgame.so")
                         end
          bin_so_out = proj_dir.join("bin/android/#{abi}/libgame.so")
          primary_out = (oa = output_arg) && requested_abis.size == 1 ? Path.new(oa).expand : addon_so_out

          abi_work = work_dir.join(abi)
          FileUtils.mkdir_p(abi_work) unless Dir.exists?(abi_work)
          obj_base = abi_work.join("game")
          obj_file = abi_work.join("game.o")

          cr_args = [
            "build",
            effective_entry.to_s,
            "--progress",
            "--stats",
            "--cross-compile",
            "--target", target_triple,
            "-Dandroid",
            "-Dandroid_export",
            "-Dandroid_gdextension",
            "-Dno_editor",
            "-Dno_debugger",
            "-Dno_crash_handler",
            "-Dno_doc",
            "-Dwithout_openssl",
            "-o", obj_base.to_s,
          ]
          cr_args << (include_testing ? "-Dtesting" : "-Dno_testing")
          cr_args << "-Dlibgodot_addon" if is_addon_project
          cr_args << (release ? "--release" : "--debug")
          cr_args << "-Dno_benchmarks" if without_benchmarks
          if (fl = flags) && !fl.empty?
            fl.split(' ').each do |f|
              cleaned = f.strip
              cr_args << cleaned unless cleaned.empty? || cr_args.includes?(cleaned)
            end
          end

          digest = compute_source_digest(proj_dir.expand, main_cr.expand, lapis_src.expand, cr_args + ["abi=#{abi}"], full_crystal_path)
          if !effective_force && binary_up_to_date?(primary_out.expand, digest)
            ensure_android_gdextension(proj_dir, addon_subfolder, standalone_gdext)
            Sync.ensure_extension_list(proj_dir) if File.exists?(proj_dir.join("project.godot"))
            if primary_out.expand != addon_so_out.expand
              FileUtils.mkdir_p(addon_so_out.parent) unless Dir.exists?(addon_so_out.parent)
              FileUtils.cp(primary_out.to_s, addon_so_out.to_s)
            end
            if primary_out.expand != bin_so_out.expand
              FileUtils.mkdir_p(bin_so_out.parent) unless Dir.exists?(bin_so_out.parent)
              FileUtils.cp(primary_out.to_s, bin_so_out.to_s)
            end
            Core::Logger.success("#{primary_out.basename} (#{abi}) is up to date (0.0s — no source changes).")
            next
          end

          t0 = Time.instant
          Core::Logger.step("AndroidBuild", "Cross-compiling #{proj_dir.basename} -> #{target_triple} (#{release ? "release" : "debug"}#{use_embedded_android ? ", embedded compiler" : ""})...")
          FileUtils.mkdir_p(primary_out.parent) unless Dir.exists?(primary_out.parent)
          sysroot = deps_dir.join("sysroot")

          # Resolve or compile static C++ GDExtension bridge object upfront so in-process
          # multi-module builds can link cached `.o` units directly into `primary_out`.
          prebuilt_bridge = deps_dir.join("crystal_bridge.o")
          bridge_obj = if File.exists?(prebuilt_bridge)
                         prebuilt_bridge
                       elsif (cxx = tc.ndk_clangxx_bin) && (bcpp = bridge_cpp)
                         compiled_bobj = abi_work.join("crystal_bridge.o")
                         rsrc_dirs = [bcpp.parent.parent.parent.join("rsrc"), proj_dir.join("lib/lapis/rsrc"), root.join("rsrc"), bcpp.parent].select { |d| Dir.exists?(d) }.uniq
                         b_args = ["--target=#{target_triple}", "-c", bcpp.to_s, "-std=c++17", release ? "-O3" : "-O2", "-fPIC", "-fvisibility=hidden", "-fvisibility-inlines-hidden", "-DLAPIS_STATIC_BRIDGE=1"] +
                                  rsrc_dirs.map { |d| "-I#{d}" } + ["-o", compiled_bobj.to_s]
                         b_res = Core::ProcessRunner.run(cxx, b_args, env: child_env, chdir: proj_dir.to_s)
                         unless b_res.success? && File.exists?(compiled_bobj)
                           Core::Logger.error("Failed to compile static C++ bridge for #{target_triple}.")
                           return b_res.exit_code? || 1
                         end
                         compiled_bobj
                       else
                         Core::Logger.error("Precompiled crystal_bridge.o missing in #{deps_dir} and NDK clang++ not available.")
                         return 1
                       end

          if use_embedded_android && File.exists?(sysroot.join("libc.so")) && File.exists?(sysroot.join("crtbegin_so.o"))
            d_flags = [] of String
            cr_args.each do |arg|
              d_flags << arg[2..] if arg.starts_with?("-D") && arg.size > 2
            end
            cache_sub = android_cache_dir(proj_dir, abi)
            FileUtils.mkdir_p(cache_sub) unless Dir.exists?(cache_sub)

            emb_lld_args = [
              "ld.lld",
              "-m", elf_emulation,
              "-shared",
              "--no-undefined",
              "--eh-frame-hdr",
              "--build-id=sha1",
              "-Bsymbolic",
              "-soname", "libgame.so",
              "-z", "max-page-size=16384",
              "-z", "common-page-size=16384",
              "-z", "relro",
              "-z", "now",
              "-z", "noexecstack",
              "--gc-sections",
              "--exclude-libs", "ALL",
              "--version-script=#{ver_script}",
              sysroot.join("crtbegin_so.o").to_s,
              bridge_obj.to_s,
              "@OBJECTS",
              deps_dir.join("libgc.a").to_s,
              deps_dir.join("libpcre2-8.a").to_s,
            ]
            ["libc++_static.a", "libc++abi.a", "libunwind.a", "libclang_rt.builtins.a"].each do |rt_a|
              rt_path = sysroot.join(rt_a)
              emb_lld_args << rt_path.to_s if File.exists?(rt_path)
            end
            emb_lld_args += [
              "-L#{sysroot}",
              "-lz", "-llog", "-ldl", "-lm", "-lc",
              sysroot.join("crtend_so.o").to_s,
              "-o", "@OUTPUT",
            ]

            emb_spec = Lapis::EmbeddedCompiler::BuildSpec.new(
              entry: effective_entry.to_s,
              output: primary_out.to_s,
              cache_dir: cache_sub.to_s,
              working_dir: proj_dir.to_s,
              crystal_paths: emb_cpath_parts.uniq.reject(&.empty?),
              target_triple: target_triple,
              flags: d_flags,
              link_args: emb_lld_args,
              release: release,
              single_module: release,
              emit_obj_only: false,
              debug: !release
            )
            emb_res = Lapis::EmbeddedCompiler.build(
              emb_spec,
              search_hint: emb_hint,
              on_diagnostic: ->(diag : Lapis::EmbeddedCompiler::Diagnostic) {
                STDERR.puts(diag.formatted.empty? ? diag.message : diag.formatted) unless diag.severity == "warning"
                nil
              }
            )
            unless emb_res.success && File.exists?(primary_out)
              Core::Logger.error("Embedded Crystal #{target_triple} cross-compilation & link failed.")
              return emb_res.exit_code == 0 ? 1 : emb_res.exit_code
            end
          else
            File.delete(obj_file) if File.exists?(obj_file)
            File.delete(obj_base) if File.exists?(obj_base)
            if use_embedded_android
              d_flags = [] of String
              cr_args.each do |arg|
                d_flags << arg[2..] if arg.starts_with?("-D") && arg.size > 2
              end
              emb_spec = Lapis::EmbeddedCompiler::BuildSpec.new(
                entry: effective_entry.to_s,
                output: obj_file.to_s,
                working_dir: proj_dir.to_s,
                crystal_paths: emb_cpath_parts.uniq.reject(&.empty?),
                target_triple: target_triple,
                flags: d_flags,
                release: release,
                single_module: true,
                emit_obj_only: true,
                debug: !release
              )
              emb_res = Lapis::EmbeddedCompiler.build(
                emb_spec,
                search_hint: emb_hint,
                on_diagnostic: ->(diag : Lapis::EmbeddedCompiler::Diagnostic) {
                  STDERR.puts(diag.formatted.empty? ? diag.message : diag.formatted) unless diag.severity == "warning"
                  nil
                }
              )
              if emb_res.success && !File.exists?(obj_file) && File.exists?(obj_base)
                File.rename(obj_base.to_s, obj_file.to_s)
              end
              unless emb_res.success && File.exists?(obj_file)
                Core::Logger.error("Embedded Crystal #{target_triple} cross-compilation failed.")
                return emb_res.exit_code
              end
            else
              cr_status = if Core::Env.linux? && File.exists?("/bin/sh")
                            Core::ProcessRunner.run(
                              "/bin/sh",
                              ["-c", "ulimit -s 65536 2>/dev/null || true; exec \"$@\"", "--", crystal_bin.not_nil!] + cr_args,
                              env: child_env,
                              chdir: proj_dir.to_s
                            )
                          else
                            Core::ProcessRunner.run(crystal_bin.not_nil!, cr_args, env: child_env, chdir: proj_dir.to_s)
                          end
              if cr_status.success? && !File.exists?(obj_file) && File.exists?(obj_base)
                File.rename(obj_base.to_s, obj_file.to_s)
              end
              unless cr_status.success? && File.exists?(obj_file)
                Core::Logger.error("Crystal #{target_triple} cross-compilation failed (exit #{cr_status.exit_code? || -1}, reason: #{cr_status.exit_reason}).")
                return cr_status.exit_code? || 1
              end
            end

            # Link 16KB page-aligned unified libgame.so via zero-NDK LLD fast path or NDK clang++
            if tc.lld_bin && File.exists?(sysroot.join("libc.so")) && File.exists?(sysroot.join("crtbegin_so.o"))
              Core::Logger.step("AndroidBuild", "Linking 16KB page-aligned #{abi}/libgame.so via LLVM LLD...")
              core_lld_args = [
                "-m", elf_emulation,
                "-shared",
                "--no-undefined",
                "--eh-frame-hdr",
                "--build-id=sha1",
                "-Bsymbolic",
                "-soname", "libgame.so",
                "-z", "max-page-size=16384",
                "-z", "common-page-size=16384",
                "-z", "relro",
                "-z", "now",
                "-z", "noexecstack",
                "--gc-sections",
                "--exclude-libs", "ALL",
                "--version-script=#{ver_script}",
                sysroot.join("crtbegin_so.o").to_s,
                bridge_obj.to_s,
                obj_file.to_s,
                deps_dir.join("libgc.a").to_s,
                deps_dir.join("libpcre2-8.a").to_s,
              ]
              ["libc++_static.a", "libc++abi.a", "libunwind.a", "libclang_rt.builtins.a"].each do |rt_a|
                rt_path = sysroot.join(rt_a)
                core_lld_args << rt_path.to_s if File.exists?(rt_path)
              end
              core_lld_args += [
                "-L#{sysroot}",
                "-lz", "-llog", "-ldl", "-lm", "-lc",
                sysroot.join("crtend_so.o").to_s,
                "-o", primary_out.to_s,
              ]

              lld_args = [] of String
              lld_args += ["-flavor", "gnu"] if tc.lld_is_multicall
              lld_args.concat(core_lld_args)
              link_status = Core::ProcessRunner.run(tc.lld_bin.not_nil!, lld_args, env: child_env, chdir: proj_dir.to_s)
              unless link_status.success? && File.exists?(primary_out)
                Core::Logger.error("LLVM LLD link failed for Android #{abi}.")
                return link_status.exit_code? || 1
              end
            elsif cxx = tc.ndk_clangxx_bin
              Core::Logger.step("AndroidBuild", "Linking 16KB page-aligned #{abi}/libgame.so via Android NDK clang++...")
              cxx_link_args = [
                "--target=#{target_triple}",
                "-shared",
                "-static-libstdc++",
                "-fPIC",
                "-Wl,--no-undefined",
                "-Wl,-Bsymbolic",
                "-Wl,-soname,libgame.so",
                "-Wl,-z,max-page-size=16384",
                "-Wl,-z,common-page-size=16384",
                "-Wl,--gc-sections",
                "-Wl,--exclude-libs,ALL",
                "-Wl,--version-script,#{ver_script}",
                bridge_obj.to_s,
                obj_file.to_s,
                deps_dir.join("libgc.a").to_s,
                deps_dir.join("libpcre2-8.a").to_s,
                "-lz", "-llog", "-ldl", "-lm", "-lc",
                "-o", primary_out.to_s,
              ]
              link_status = Core::ProcessRunner.run(cxx, cxx_link_args, env: child_env, chdir: proj_dir.to_s)
              unless link_status.success? && File.exists?(primary_out)
                Core::Logger.error("Android NDK clang++ link failed for #{abi}.")
                return link_status.exit_code? || 1
              end
            else
              Core::Logger.error("Missing Bionic sysroot stubs in #{sysroot} and NDK clang++ not installed.")
              return 1
            end
          end

          if release && (strip_bin = tc.llvm_strip_bin)
            Core::ProcessRunner.run(strip_bin, ["--strip-unneeded", primary_out.to_s], env: child_env)
          end

          # Verify ELF64 integrity, 16KB PT_LOAD alignment, crystal_library_init symbol, and DT_NEEDED allowlist
          elf_res = AndroidAudit.verify_elf_bytes(File.read(primary_out).to_slice, abi)
          unless elf_res.valid
            Core::Logger.error("Compiled #{primary_out.basename} (#{abi}) failed Android ELF verification:")
            elf_res.errors.each { |e| puts "  \e[1;31m[FAIL]\e[0m #{e}" }
            return 1
          end

          if primary_out.expand != addon_so_out.expand
            FileUtils.mkdir_p(addon_so_out.parent) unless Dir.exists?(addon_so_out.parent)
            FileUtils.cp(primary_out.to_s, addon_so_out.to_s)
          end
          if primary_out.expand != bin_so_out.expand
            FileUtils.mkdir_p(bin_so_out.parent) unless Dir.exists?(bin_so_out.parent)
            FileUtils.cp(primary_out.to_s, bin_so_out.to_s)
          end

          save_build_manifest(primary_out.expand, digest)
          elapsed = (Time.instant - t0).total_seconds
          sz_mb = (File.size(primary_out).to_f64 / (1024.0 * 1024.0)).round(2)
          Core::Logger.success("Built Android #{abi} module: #{primary_out.basename} (#{sz_mb} MB, 16KB aligned, in #{elapsed.round(2)}s)")
        end

        ensure_android_gdextension(proj_dir, addon_subfolder, standalone_gdext)
        Sync.ensure_extension_list(proj_dir) if File.exists?(proj_dir.join("project.godot"))
        0
      end

      # Pure-Crystal workspace/project build orchestrator (replaces GNU Make 'make all')
      def self.build_all(args : Array(String)) : Int32
        release = false
        force = false
        skip_tests = true
        proj_path : String? = nil

        parser = OptionParser.new do |opts|
          opts.banner = "Usage: lapis build all [options]"
          opts.on("-p PATH", "--path=PATH", "Project or monorepo directory") { |v| proj_path = v }
          opts.on("-r", "--release", "Compile all targets in release mode") { release = true }
          opts.on("-F", "--force", "Force rebuild of all targets") { force = true }
          opts.on("--with-tests", "Run test suite after building all targets") { skip_tests = false }
          opts.on("-h", "--help", "Show help") { puts opts; exit 0 }
        end
        parser.parse(args)

        root = (pp = proj_path) ? Path.new(pp).expand : Core::Env::ROOT_DIR
        unless Core::Env.is_libgodot_repo?(root)
          g_args = ["-p", root.to_s]
          g_args << "-r" if release
          g_args << "-F" if force
          return build_game(g_args)
        end

        Dirs.run([] of String)
        Deps.run([] of String)

        # 1. Compile C++ GDExtension bridge if C++ compiler available or missing
        bridge_out = root.join("bin", Core::Env.bridge_file)
        bridge_cpp = root.join("src/bridge/crystal_bridge.cpp")
        if force || !File.exists?(bridge_out) || (File.exists?(bridge_cpp) && File.info(bridge_cpp).modification_time > File.info(bridge_out).modification_time)
          cxx = Core::Env.macos? ? (Process.find_executable("clang++") || "clang++") : (Process.find_executable("g++") || Process.find_executable("clang++"))
          if cxx
            cxx_args = Core::Env.macos? ? ["-dynamiclib", "-std=c++17", "-O2", "-fPIC", "-Irsrc", "-Isrc/bridge"] : Core::Env.windows? ? ["-shared", "-std=c++17", "-O2", "-g", "-Irsrc", "-Isrc/bridge", "-static", "-static-libgcc", "-static-libstdc++"] : ["-shared", "-std=c++17", "-O2", "-fPIC", "-Irsrc", "-Isrc/bridge"]
            cxx_args += ["-DLIBGODOT_RELEASE=1", "-DNDEBUG"] if release
            cxx_args += [bridge_cpp.to_s, "-o", bridge_out.to_s]
            Core::Logger.step("Bridge", "Compiling GDExtension bridge #{bridge_out.basename}...")
            b_stat = Core::ProcessRunner.run(cxx, cxx_args, chdir: root.to_s)
            return b_stat.exit_code? || 1 unless b_stat.success?
          end
        end

        # 2. Compile Crystal editor plugin library
        plugin_out = root.join("bin", "plugin.#{Core::Env.dll_ext}")
        code = compile_binary(
          entry_path: root.join("src/editor/plugin.cr"),
          output_path: plugin_out,
          link_flags: Core::Env.link_flags,
          flags: "-Dlibgodot_addon -Deditor",
          release: release,
          force: force
        )
        return code if code != 0

        Sync.run(["--addons-only"])
        addon_flags = [] of String
        addon_flags << "-r" if release
        addon_flags << "-F" if force
        code = build_addons(addon_flags)
        return code if code != 0

        # 3. Host test project library & standalone runner
        code = compile_binary(entry_path: root.join("src/main.cr"), output_path: root.join("bin", Core::Env.game_file), link_flags: Core::Env.link_flags, release: release, force: force)
        return code if code != 0
        code = compile_binary(entry_path: root.join("src/main.cr"), output_path: root.join("bin", "game#{Core::Env.exe_ext}"), link_flags: nil, release: release, force: force)
        return code if code != 0

        # 4. Examples, template, template-addon, performance
        code = build_examples(addon_flags)
        return code if code != 0

        ["template", "template-addon", "performance"].each do |sub|
          sub_dir = root.join(sub)
          next unless Dir.exists?(sub_dir) && File.exists?(sub_dir.join("src/main.cr"))
          code = build_game(["-p", sub_dir.to_s] + addon_flags)
          return code if code != 0
        end

        Sync.run([] of String)

        # Keep bin/lapis[.exe] and any existing global PATH installations synchronized with the monorepo
        cli_out = root.join("bin", "lapis#{Core::Env.exe_ext}")
        rv = Commands::Install.repo_version(root)
        if force || !File.exists?(cli_out) || (rv && Commands::Install.binary_version(cli_out) != rv)
          Core::Logger.step("CLI", "Building Lapis CLI #{cli_out.basename} (v#{rv || Lapis::VERSION})...")
          Commands::Install.compile_cli_binary(root, cli_out)
        end
        if File.exists?(cli_out) && ENV["CI"]? != "true" && (Commands::Install.read_config || !Commands::Install.all_binaries_in_path.empty?)
          default_dest = Commands::Install.resolve_install_dir(nil, nil).join(cli_out.basename)
          Commands::Install.sync_global_installations(cli_out, default_dest)
          Commands::Install.sync_global_runtime_cache(root, cli_out, default_dest.parent)
          Commands::Install.save_config(root, default_dest, rv) if Commands::Install.read_config
        end

        Core::Logger.success("All Lapis workspace targets built and synchronized in pure Crystal!")
        0
      end

      def self.print_help
        puts <<-HELP
\e[35m=== Lapis: Crystal Game & Plugin Compiler ===\e[0m

Usage:
  lapis build [game] [options]
  lapis build android [options]
  lapis build web [options]
  lapis build addons [options]
  lapis build examples [options]
  lapis build all [options]

Subcommands:
  game                  Build game library for current or specified project (default)
  android               Cross-compile & link 16KB page-aligned Android libgame.so (arm64-v8a, x86_64)
  web                   Cross-compile & link Godot 4.8 WebAssembly SIDE_MODULE (game.wasm)
  addons                Build all test/dummy addons in addons/
  examples              Build all showcase examples in examples/
  all                   Build and synchronize all workspace targets without GNU Make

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
      --strict-dead-pointers Raise DisposedObjectError on dead pointer access (-Dstrict_dead_pointers)
      --warn-dead-pointers Log deduplicated warnings on dead pointer access (-Dwarn_dead_pointers)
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
          elsif ["android", "apk"].includes?(args[0])
            return build_android(args[1..])
          elsif args[0] == "all"
            return build_all(args[1..])
          elsif !args[0].starts_with?("-") && !args[0].ends_with?(".cr")
            targets = ["game", "android", "web", "addons", "examples", "all"]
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
          explicit_proj : Path? = nil
          args.each_with_index do |a, i|
            if (a == "-p" || a == "--path") && i + 1 < args.size
              explicit_proj = Path.new(args[i + 1]).expand
              break
            elsif a.starts_with?("-p=") || a.starts_with?("--path=")
              explicit_proj = Path.new(a.split("=", 2)[1]).expand
              break
            end
          end

          if ep = explicit_proj
            if File.exists?(ep.join("src/main.cr"))
              return build_game(args)
            elsif Dir.exists?(ep.join("addons"))
              return build_addons(args)
            end
          end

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
          opts.on("--strict-dead-pointers", "Raise DisposedObjectError on dead pointer access (-Dstrict_dead_pointers)") { flags = "#{flags} -Dstrict_dead_pointers" }
          opts.on("--warn-dead-pointers", "Log deduplicated warnings on dead pointer access (-Dwarn_dead_pointers)") { flags = "#{flags} -Dwarn_dead_pointers" }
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
