require "../core/env"
require "../core/logger"
require "../core/process_runner"
require "../core/godot_finder"
require "../core/tool_checker"
require "../core/baked_file_system"
require "./build"
require "./package"
require "./setup"
require "./shard_manager"
require "./web_audit"
require "./android_audit"
require "../tui/debugger_view"
require "../tui/run_monitor"
require "option_parser"
require "file_utils"

module Lapis
  module Commands
    module Editor
      def self.print_help
        puts <<-HELP
\e[35m=== Lapis: Godot Editor & Runtime Launcher ===\e[0m

Usage: lapis editor [options] [path]
       lapis run [options] [path]

Options:
  -p, --path=PATH            Godot project path (default: current directory or workspace root)
  -r, --run                  Run standalone project directly instead of opening editor
  --android                  Build/package APK, install via adb, launch, and stream logcat
  --device=SERIAL            Target adb device/emulator serial for --android
  --abi=ABIS                 Target Android ABI(s) for --android (default: auto-detected from device)
  --web                      Package (if needed) and serve HTML5 / WebAssembly build via HTTP
  --host=HOST                Bind address for --web HTTP server (default: 0.0.0.0)
  --port=PORT                Bind port for --web HTTP server (default: 8090)
  --threads                  Serve --web with COOP/COEP headers for SharedArrayBuffer
  --monitor                  Run with real-time TUI performance charts (FPS & RAM)
  -q, --quit-after=SEC       Auto-quit after N seconds
  -l, --log-file=FILE        Save editor log output to file
  -d, --debug                Launch under radare2 debugger
  --r2                       Alias for --debug
  --batch                    Non-interactive batch mode
  -g, --godot=PATH           Explicit Godot binary path
  --skip-version-check       Bypass Godot engine version verification
  -h, --help                 Show this help screen

Examples:
  lapis editor
  lapis editor my_game
  lapis editor -p template
  lapis editor -p template --quit-after 10
  lapis editor --debug
  lapis run
  lapis run -p template
HELP
      end

      # Resolves the target Godot project directory:
      # 1. Explicit path if provided (absolute, relative to CWD, or relative to root).
      # 2. Current working directory if it contains project.godot.
      # 3. Workspace root if it contains project.godot (standalone project).
      # 4. Standard monorepo test project (test/) or template (template/).
      # 5. Fallback to current working directory.
      def self.resolve_target_dir(proj_path : String?, root : Path) : Path
        curr = Path.new(Dir.current).expand

        if proj_path && !proj_path.empty?
          p = Path.new(proj_path)
          if p.absolute? && Dir.exists?(p)
            return p
          end
          if Dir.exists?(curr.join(p))
            return curr.join(p).expand
          end
          if Dir.exists?(root.join(p))
            return root.join(p).expand
          end
          return p.expand
        end

        # Auto-detect target project when no path is explicitly provided:
        # 1. Search upwards from current directory for nearest enclosing project.godot
        if (nearest = Core::Env.find_project_dir(curr)) && nearest != root
          return nearest
        end

        # 2. Current working directory if it contains project.godot
        if File.exists?(curr.join("project.godot"))
          return curr
        end

        # 2. Workspace root if it contains project.godot (standalone project)
        if File.exists?(root.join("project.godot"))
          return root
        end

        # 3. LibGodot monorepo: default to test project suite
        if File.exists?(root.join("test/project.godot"))
          return root.join("test")
        end

        # 4. LibGodot monorepo: fallback to template project
        if File.exists?(root.join("template/project.godot"))
          return root.join("template")
        end

        curr
      end

      def self.run(args : Array(String)) : Int32
        if args.includes?("-h") || args.includes?("--help")
          print_help
          return 0
        end

        proj_path : String? = nil
        run_standalone = false
        quit_after : Int32? = nil
        log_file : String? = nil
        debug_mode = false
        batch = false
        monitor_mode = false
        godot_path : String? = nil
        skip_version_check = false
        web_mode = false
        web_threads = false
        web_rebuild = false
        web_host = "0.0.0.0"
        web_port = 8090
        android_mode = false
        android_device : String? = nil
        android_abi : String? = nil

        parser = OptionParser.new do |opts|
          opts.banner = "Usage: lapis editor [options] [path]"
          opts.on("-p PATH", "--path=PATH", "Godot project path (default: current project or test)") { |p| proj_path = p }
          opts.on("-r", "--run", "Run standalone project directly") { run_standalone = true }
          opts.on("--android", "Package APK (if needed), install via adb, launch, and stream logcat") { android_mode = true }
          opts.on("--device=SERIAL", "Target adb device/emulator serial for --android") { |s| android_device = s }
          opts.on("--abi=ABIS", "Target Android ABI(s) for --android") { |ab| android_abi = ab }
          opts.on("--web", "Serve HTML5 / WebAssembly build over local HTTP") { web_mode = true }
          opts.on("--host=HOST", "Bind host for --web server (default: 0.0.0.0)") { |h| web_host = h }
          opts.on("--port=PORT", "Bind port for --web server (default: 8090)") { |pt| web_port = pt.to_i? || 8090 }
          opts.on("--threads", "Enable COOP/COEP headers & pthreads for --web") { web_threads = true }
          opts.on("-F", "--force", "Force Web/Android rebuild before running") { web_rebuild = true }
          opts.on("-m", "--monitor", "Run with real-time TUI performance charts (FPS & RAM)") { monitor_mode = true }
          opts.on("-q SEC", "--quit-after=SEC", "Auto-quit after N seconds") { |s| quit_after = s.to_i? }
          opts.on("-l FILE", "--log-file=FILE", "Save editor log output to file") { |f| log_file = f }
          opts.on("-d", "--debug", "Launch under native radare2 debugger") { debug_mode = true }
          opts.on("--r2", "Alias for --debug") { debug_mode = true }
          opts.on("--batch", "Non-interactive batch mode") { batch = true }
          opts.on("-g PATH", "--godot=PATH", "Explicit Godot binary path") { |g| godot_path = g }
          opts.on("--skip-version-check", "Bypass Godot engine version check") { skip_version_check = true }
          opts.on("-h", "--help", "Show help") { print_help; exit 0 }
          opts.unknown_args do |before, after|
            remaining = before + after
            proj_path ||= remaining.first if !remaining.empty?
          end
        end

        parser.parse(args)

        root = Core::Env::ROOT_DIR
        target_dir = resolve_target_dir(proj_path, root)
        unless Dir.exists?(target_dir)
          Core::Logger.error("Target project directory does not exist: #{target_dir}")
          return 1
        end

        if android_mode
          return run_android_device(target_dir, device: android_device, abi_override: android_abi, force_rebuild: web_rebuild, quit_after: quit_after)
        end

        if web_mode
          web_bundle = target_dir.join("dist/web")
          if web_rebuild || !File.exists?(web_bundle.join("index.html"))
            pkg_res = Commands::Package.package_web(target_dir, release: true, force_compile: web_rebuild, threads: web_threads)
            return pkg_res if pkg_res != 0
          end
          return Commands::WebServer.serve(web_bundle, host: web_host, port: web_port, coop_coep: web_threads)
        end

        unless File.exists?(target_dir.join("project.godot"))
          Core::Logger.warn("Notice: No project.godot found in #{target_dir}. Godot may open the Project Manager.")
        end

        # Ensure GDExtension list is clean and primary crystal extension is at index 0
        Sync.ensure_extension_list(target_dir)

        expected_ver = Core::GodotFinder.expected_version(target_dir.to_s)
        godot_exe = Commands::Setup.ensure_godot_binary(target_dir, godot_path, filter_version: !skip_version_check)

        unless godot_exe
          Core::Logger.error("Godot executable not found.")
          return 1
        end

        unless skip_version_check
          Core::ToolChecker.verify_all(strict: false)
          unless Core::GodotFinder.verify_version(godot_exe, expected_ver, strict: true)
            Core::Logger.error("To bypass this verification check, pass --skip-version-check.")
            return 1
          end
        end

        # Pre-flight check: purge recursive lib/<shard>/lib symlinks and poisoned UID caches
        # so external editors (e.g. TrenchBroom) never hit MAX_PATH cycles and Godot resolves clean UIDs.
        Commands::Sync.purge_recursive_shard_symlinks(target_dir)
        Commands::Sync.purge_stray_monorepo_dirs(target_dir)

        # Pre-flight check: ensure shard dependencies (lib/), GDExtension bridge & editor plugin binaries are present in target project
        if !Core::Env.is_libgodot_repo?(target_dir) && File.exists?(target_dir.join("shard.yml"))
          Commands::ShardManager.ensure_dependencies(target_dir)
        end

        addon_bin = target_dir.join("addons/crystal_integration/bin")
        proj_bin = target_dir.join("bin")
        FileUtils.mkdir_p(proj_bin) unless Dir.exists?(proj_bin)
        File.write(proj_bin.join(".gdignore"), "") unless File.exists?(proj_bin.join(".gdignore"))

        bridge_file = Core::Env.bridge_file
        plugin_file = Core::Env.plugin_file
        if Dir.exists?(target_dir.join("addons/crystal_integration")) && !File.exists?(addon_bin.join(bridge_file))
          FileUtils.mkdir_p(addon_bin)
          if Core::BakedFileSystem.has_file?("addons/crystal_integration/bin/#{bridge_file}")
            Core::Logger.step("Sync", "Restoring missing GDExtension bridge from BakedFileSystem...")
            Core::BakedFileSystem.extract_folder("addons/crystal_integration/bin", addon_bin)
          end
        end

        purged_stale_bridge = false
        if !Core::Env.is_libgodot_repo?(target_dir)
          purged_stale_bridge = Commands::Deps.ensure_bridge_and_plugin(target_dir, need_plugin: !run_standalone)
          candidate_dirs = (Core::Env.candidate_runtime_dirs(target_dir) + Core::Env.candidate_runtime_dirs(root)).uniq
          if Dir.exists?(target_dir.join("addons/crystal_integration"))
            FileUtils.mkdir_p(addon_bin) unless Dir.exists?(addon_bin)
            [bridge_file, plugin_file].each do |bin_name|
              next if bin_name == plugin_file && run_standalone
              src_cand = candidate_dirs.compact_map do |d|
                cand = d.join(bin_name)
                cand if File.exists?(cand) && Core::GodotFinder.binary_matches_godot_version?(cand, expected_ver)
              end.first?
              if src_cand
                Commands::Deps.copy_versioned_binary(src_cand, addon_bin.join(bin_name), expected_ver, force: purged_stale_bridge)
                Commands::Deps.copy_versioned_binary(src_cand, proj_bin.join(bin_name), expected_ver, force: purged_stale_bridge)
              end
            end
          end

          # Also ensure installed Crystal GDExtension addons (with active .gdextension) receive the up-to-date bridge and CRT
          addons_parent = target_dir.join("addons")
          bridge_src = candidate_dirs.compact_map do |d|
            cand = d.join(bridge_file)
            cand if File.exists?(cand) && Core::GodotFinder.binary_matches_godot_version?(cand, expected_ver)
          end.first?
          if bridge_src.nil? && File.exists?(addon_bin.join(bridge_file)) && Core::GodotFinder.binary_matches_godot_version?(addon_bin.join(bridge_file), expected_ver)
            bridge_src = addon_bin.join(bridge_file)
          end
          if bridge_src && Dir.exists?(addons_parent)
            Dir.each_child(addons_parent) do |sub_name|
              next if sub_name == "crystal_integration"
              sub_dir = addons_parent.join(sub_name)
              next unless Dir.exists?(sub_dir)
              gdexts = Dir.glob(sub_dir.join("**/*.gdextension").to_s.gsub('\\', '/'))
              next if gdexts.empty?
              if gdexts.any? { |gf| (File.read(gf) rescue "").includes?("crystal_bridge") }
                sub_bin = sub_dir.join("bin")
                FileUtils.mkdir_p(sub_bin) unless Dir.exists?(sub_bin)
                Commands::Deps.copy_versioned_binary(bridge_src, sub_bin.join(bridge_file), expected_ver, force: purged_stale_bridge)
                Commands::Deps.run(["-t", sub_bin.to_s, "--addon"])
              end
            end
          end
        end

        # Ensure runtime dependencies (CRT, stdlib companion DLLs, LibVLC) are staged to proj_bin and crystal_integration/bin
        Commands::Deps.run(["-t", proj_bin.to_s])
        if Dir.exists?(target_dir.join("addons/crystal_integration"))
          Commands::Deps.run(["-t", addon_bin.to_s, "--addon"])
        end

        # Ensure Crystal source addons and game.dll/so are compiled prior to launching Godot
        if !Core::Env.is_libgodot_repo?(target_dir) && Dir.exists?(target_dir.join("addons"))
          addon_build_args = ["-p", target_dir.to_s]
          addon_build_args << "-F" if purged_stale_bridge
          addon_res = Commands::Build.build_addons(addon_build_args)
          if addon_res != 0
            Core::Logger.error("Aborting #{run_standalone ? "game" : "editor"} launch because Crystal addon build failed.")
            return addon_res
          end
        end

        game_file = Core::Env.game_file
        if File.exists?(target_dir.join("src/main.cr")) && (!File.exists?(proj_bin.join(game_file)) || purged_stale_bridge)
          Core::Logger.step("Build", "Building game library prior to launching #{run_standalone ? "game" : "editor"}...")
          game_build_args = ["game", "-p", target_dir.to_s]
          game_build_args << "-F" if purged_stale_bridge
          build_res = Commands::Build.run(game_build_args)
          if build_res != 0
            Core::Logger.error("Aborting #{run_standalone ? "game" : "editor"} launch because initial game library build failed.")
            return build_res
          end
        elsif File.exists?(proj_bin.join(game_file)) && Dir.exists?(target_dir.join("addons/crystal_integration"))
          FileUtils.mkdir_p(addon_bin) unless Dir.exists?(addon_bin)
          Commands::Sync.safe_copy(proj_bin.join(game_file), addon_bin.join(game_file))
        end

        godot_args = run_standalone ? ["--path", target_dir.to_s] : ["--editor", "--path", target_dir.to_s]
        if qa = quit_after
          godot_args << "--quit-after"
          godot_args << qa.to_s
        end

        proj_display_name = if (pp = proj_path) && !pp.empty? && pp != "."
                              pp
                            else
                              target_dir.basename
                            end

        action_name = run_standalone ? "Running Godot standalone" : "Launching Godot Editor"
        Core::Logger.step("Editor", "#{action_name} for #{proj_display_name} (#{File.basename(godot_exe)})...")

        # 1. Ensure target log directory exists with .gdignore and .gitkeep
        log_dir = target_dir.join("log")
        FileUtils.mkdir_p(log_dir) unless Dir.exists?(log_dir)
        gdignore = log_dir.join(".gdignore")
        File.write(gdignore, "# Prevents Godot from indexing log directory\n") unless File.exists?(gdignore)
        gitkeep = log_dir.join(".gitkeep")
        File.write(gitkeep, "# Keep log directory in git\n") unless File.exists?(gitkeep)

        # 2. Configure dual log context files
        godot_log = if lf = log_file
                      Path.new(lf)
                    else
                      run_standalone ? log_dir.join("game.log") : log_dir.join("editor.log")
                    end
        crystal_log = run_standalone ? log_dir.join("game-crystal.log") : log_dir.join("editor-crystal.log")
        log_context = run_standalone ? "game" : "editor"

        Core::Logger.info("  Engine Log:  #{godot_log}")
        Core::Logger.info("  Crystal Log: #{crystal_log}")

        child_env = {
          "LAPIS_LOG_FILE"    => crystal_log.expand.to_s,
          "LAPIS_LOG_CONTEXT" => log_context,
          "LAPIS_LOG_LEVEL"   => (ENV["LAPIS_LOG_LEVEL"]? || "trace"),
          "LAPIS_BRIDGE_LOG"  => log_dir.join("bridge.log").expand.to_s,
        }

        if monitor_mode
          target_bin = run_standalone ? target_dir.join("bin/game.exe").to_s : godot_exe
          TUI::RunMonitor.run(target_bin, spawn_process: true)
          return 0
        end

        status = if debug_mode
                   r2_cmd = Core::ToolChecker.find_radare2 || "r2"
                   r2_args = ["-d", godot_exe] + godot_args
                   Core::ProcessRunner.run(r2_cmd, r2_args, env: child_env, chdir: target_dir.to_s, tee_file: godot_log)
                 else
                   Core::ProcessRunner.run(godot_exe, godot_args, env: child_env, chdir: target_dir.to_s, tee_file: godot_log)
                 end

        u32_code = status.system_exit_status
        ret_code = status.exit_code? || (u32_code != 0 ? u32_code.to_i32! : 1)
        if !status.success?
          Core::Logger.error("Godot process exited abnormally: #{status.exit_reason.description} (0x#{u32_code.to_s(16).upcase}).")
        end
        if (!status.success? || debug_mode) && STDOUT.tty? && (status.exit_reason.abnormal? || debug_mode)
          Core::Logger.error("Detected abnormal process exit (0x#{u32_code.to_s(16).upcase}). Swapping to Radare2 Crash Forensics View...")
          TUI::DebuggerView.auto_swap_on_crash(target_dir.join("bin/game.dll").to_s, 0x00007ff624328b40_u64, "Process terminated with exit code 0x#{u32_code.to_s(16).upcase}")
        end

        status.success? ? 0 : ret_code
      end

      def self.detect_android_package_id(proj_dir : Path) : String
        presets = proj_dir.join("export_presets.cfg")
        if File.exists?(presets)
          content = File.read(presets)
          if m = content.match(/package\/unique_name="([^"]+)"/)
            pkg = m[1].strip
            return pkg unless pkg.empty?
          end
        end
        slug = Package.detect_project_name(proj_dir).gsub(/[^a-zA-Z0-9]/, "").downcase
        slug = "game" if slug.empty?
        "org.lapis.#{slug}"
      end

      def self.run_android_device(
        target_dir : Path,
        device : String? = nil,
        abi_override : String? = nil,
        force_rebuild : Bool = false,
        quit_after : Int32? = nil,
      ) : Int32
        tc = AndroidToolchain.resolve(target_dir)
        adb = tc.adb_bin
        unless adb
          Core::Logger.error("Android Debug Bridge ('adb') not found. Run 'lapis setup android' first.")
          return 1
        end

        devs_out = Core::ProcessRunner.capture(adb, ["devices"])[:output]
        online_serials = [] of String
        devs_out.each_line do |line|
          stripped = line.strip
          next if stripped.empty? || stripped.starts_with?("List of devices")
          parts = stripped.split(/\s+/)
          if parts.size >= 2 && parts[1] == "device"
            online_serials << parts[0]
          end
        end

        serial = device || online_serials.first?
        unless serial
          Core::Logger.error("No connected Android device or running emulator found via 'adb devices'.")
          Core::Logger.info("Tip: Start an AVD via Android Device Hub or 'android emulator start <avd>' and retry.")
          return 1
        end

        adb_prefix = ["-s", serial]
        detected_abi = abi_override
        if detected_abi.nil? || detected_abi.empty?
          abi_prop = Core::ProcessRunner.capture(adb, adb_prefix + ["shell", "getprop", "ro.product.cpu.abi"])[:output].strip
          detected_abi = abi_prop.empty? ? "arm64-v8a" : abi_prop
        end

        game_name = Package.detect_project_name(target_dir)
        clean_name = game_name.gsub(/[^a-zA-Z0-9_\-]/, "-").downcase
        apk_path = target_dir.join("dist", "#{clean_name}.apk")

        if force_rebuild || !File.exists?(apk_path)
          pkg_code = Package.package_android(target_dir, release: true, force_compile: force_rebuild, abi_arg: detected_abi.not_nil!)
          return pkg_code if pkg_code != 0
        end

        pkg_id = detect_android_package_id(target_dir)
        Core::Logger.step("RunAndroid", "Installing #{apk_path.basename} onto #{serial} (#{detected_abi})...")
        Core::ProcessRunner.run(adb, adb_prefix + ["logcat", "-c"])
        inst_status = Core::ProcessRunner.run(adb, adb_prefix + ["install", "-r", apk_path.to_s])
        unless inst_status.success?
          Core::Logger.error("adb install failed on #{serial}.")
          return inst_status.exit_code? || 1
        end

        Core::Logger.step("RunAndroid", "Launching #{pkg_id}/com.godot.game.GodotAppLauncher on #{serial}...")
        launch_res = Core::ProcessRunner.capture(adb, adb_prefix + ["shell", "am", "start", "-n", "#{pkg_id}/com.godot.game.GodotAppLauncher"])
        unless launch_res[:status].success?
          Core::ProcessRunner.run(adb, adb_prefix + ["shell", "monkey", "-p", pkg_id, "-c", "android.intent.category.LAUNCHER", "1"])
        end

        logcat_args = adb_prefix + ["logcat", "-v", "brief", "godot:V", "LapisCrystal:V", "AndroidRuntime:E", "DEBUG:V", "*:S"]
        if qa = quit_after
          Core::Logger.info("Streaming logcat for #{qa}s...")
          proc = Process.new(adb, logcat_args, output: STDOUT, error: STDERR)
          sleep qa.seconds
          proc.terminate rescue nil
          Core::ProcessRunner.capture(adb, adb_prefix + ["shell", "am", "force-stop", pkg_id])
          return 0
        else
          Core::Logger.info("Streaming logcat (Ctrl+C to stop)...")
          status = Core::ProcessRunner.run(adb, logcat_args)
          return status.exit_code? || 0
        end
      end
    end
  end
end
