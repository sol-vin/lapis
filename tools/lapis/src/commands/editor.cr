require "../core/env"
require "../core/logger"
require "../core/process_runner"
require "../core/godot_finder"
require "../core/tool_checker"
require "../core/baked_file_system"
require "../core/workspace_relocator"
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

Usage: lapis editor [web|android] [options] [path]
       lapis run [web|android] [options] [path]

Targets:
  (default)                  Launch desktop Godot Editor (or run native game with `lapis run`)
  web, web-editor            Provision & open the Godot Crystal Web Editor in browser (`lapis run web` serves game build)
  android, android-editor    Launch on connected Android device/emulator via adb

Options:
  -p, --path=PATH            Godot project path (default: current directory or workspace root)
  -r, --run                  Run standalone project directly instead of opening editor
  --android                  Build/package APK (if needed), install via adb, launch, and stream logcat
  --apk=PATH                 Explicit .apk file to install for --android (skips rebuild unless -F)
  --usb                      Prefer physical USB-C Android devices over running emulators
  --device=SERIAL            Target adb device/emulator serial for --android
  --abi=ABIS                 Target Android ABI(s) for --android (default: auto-detected from device)
  --web                      Package (if needed) and serve HTML5 / WebAssembly build via HTTP
  --web-editor               Launch the dlink-enabled Godot Web Editor in browser with live Crystal compiler
  --host=HOST                Bind address for --web / --web-editor HTTP server (default: 0.0.0.0)
  --port=PORT                Bind port for --web / --web-editor HTTP server (default: 8090, auto-fallbacks if busy)
  --open                     Automatically open Web Editor / Web build URL in default browser (default when interactive)
  --no-open                  Do not automatically launch a browser window
  --reinstall-bundle         Force re-download and re-extract the Godot Crystal Web Editor archive
  --threads                  Serve --web with COOP/COEP headers for SharedArrayBuffer
  -F, --force                Force Web/Android binary rebuild before launching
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
  lapis editor web
  lapis editor web my_game
  lapis editor android
  lapis editor -p template --quit-after 10
  lapis editor --debug
  lapis run
  lapis run web
  lapis run android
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

      # Audits `target_dir` for dead/host-specific symlinks, NTFS junctions, recursive `lib/*/lib` cycles,
      # stale editor/IDE paths, and workspace relocation (e.g. `C:/...` -> `Z:/...`), automatically healing
      # any detected issues, restoring missing shard/addon folders, and verifying a 100% clean workspace.
      def self.preflight_check_and_autofix!(target_dir : Path) : Core::WorkspaceRelocator::HealResult
        proj = target_dir.expand
        return Core::WorkspaceRelocator::HealResult.new(normalized_root: Core::WorkspaceRelocator.normalize_root(proj)) unless Dir.exists?(proj)

        audit = Core::WorkspaceRelocator.audit(proj)
        unless audit.clean?
          diag_parts = [] of String
          dead_n = audit.link_issues.count { |i| i.kind == :dead_link }
          foreign_n = audit.link_issues.count { |i| i.kind == :foreign_target }
          cycle_n = audit.link_issues.count { |i| i.kind == :recursive_shard_lib }
          unportable_n = audit.link_issues.count { |i| i.kind == :unportable_shard_symlink }
          diag_parts << "#{dead_n} dead symlink/junction(s)" if dead_n > 0
          diag_parts << "#{foreign_n} foreign-host link(s)" if foreign_n > 0
          diag_parts << "#{cycle_n} recursive directory cycle(s)" if cycle_n > 0
          diag_parts << "#{unportable_n} non-portable symlink(s)" if unportable_n > 0
          if audit.relocated
            from_lbl = audit.previous_root || "previous host"
            diag_parts << "relocated workspace (#{from_lbl} -> #{audit.normalized_root})"
          end
          meta_n = audit.stale_metadata_files.size + audit.stale_ide_files.size
          diag_parts << "#{meta_n} stale metadata/IDE path(s)" if meta_n > 0
          diag_parts << "#{audit.stale_build_manifests.size} stale build manifest(s)" unless audit.stale_build_manifests.empty?
          Core::Logger.step("Editor:Check", "Detected workspace link/portability issues in #{proj.basename}: #{diag_parts.join(", ")}")
        end

        healed = Core::WorkspaceRelocator.heal!(proj)
        extra_cycles = Commands::Sync.purge_recursive_shard_symlinks(proj)
        Commands::Sync.purge_stray_monorepo_dirs(proj)

        restored_addons = 0
        if !Core::Env.is_libgodot_repo?(proj) && File.exists?(proj.join("shard.yml"))
          Commands::ShardManager.ensure_dependencies(proj)

          # Restore any declared addon directory `addons/<name>` that was missing (e.g. after unlinking a dead `addons/<name>` symlink)
          # when its package payload is present in `lib/<name>/addons/<name>` or `lib/<name>`.
          ShardManager.read_addons(proj.join("shard.yml")).each do |addon_name, _req|
            next unless Core::ArchiveSecurity.valid_single_name?(addon_name)
            dst_addon = proj.join("addons", addon_name)
            if Core::WorkspaceRelocator.reparse_point_or_symlink?(dst_addon)
              Core::WorkspaceRelocator.unlink_reparse_point!(dst_addon)
            end
            next if Dir.exists?(dst_addon)
            lib_nested_addon = proj.join("lib", addon_name, "addons", addon_name)
            lib_direct_addon = proj.join("lib", addon_name)
            src_addon_cand = if Dir.exists?(lib_nested_addon)
                               lib_nested_addon
                             elsif Dir.exists?(lib_direct_addon) && File.exists?(lib_direct_addon.join("plugin.cfg"))
                               lib_direct_addon
                             else
                               nil
                             end
            if sac = src_addon_cand
              FileUtils.mkdir_p(dst_addon.parent) unless Dir.exists?(dst_addon.parent)
              FileUtils.cp_r(sac.to_s, dst_addon.to_s) rescue nil
              if Dir.exists?(dst_addon)
                restored_addons += 1
                Core::Logger.step("Editor:Autofix", "Restored missing addon 'addons/#{addon_name}' from #{sac.relative_to(proj)}")
              end
            end
          end
        end

        # Final post-dependency verification pass: guarantee zero symlinks remain even if `shards install` ran
        post_audit = Core::WorkspaceRelocator.audit(proj)
        extra_removed = extra_cycles
        extra_materialized = 0
        extra_repaired = 0
        extra_manifests = 0
        extra_caches = 0
        if !post_audit.link_issues.empty? || !post_audit.stale_metadata_files.empty? || !post_audit.stale_ide_files.empty?
          post_heal = Core::WorkspaceRelocator.heal!(proj)
          extra_removed += post_heal.links_removed
          extra_materialized += post_heal.shards_materialized
          extra_repaired += post_heal.metadata_repaired
          extra_manifests += post_heal.manifests_invalidated
          extra_caches += post_heal.caches_purged
        end

        combined = Core::WorkspaceRelocator::HealResult.new(
          relocated: healed.relocated || post_audit.relocated,
          needs_rebuild: healed.needs_rebuild || post_audit.needs_rebuild? || restored_addons > 0,
          previous_root: healed.previous_root || post_audit.previous_root,
          normalized_root: healed.normalized_root,
          links_removed: healed.links_removed + extra_removed,
          shards_materialized: healed.shards_materialized + extra_materialized,
          manifests_invalidated: healed.manifests_invalidated + extra_manifests,
          metadata_repaired: healed.metadata_repaired + extra_repaired,
          caches_purged: healed.caches_purged + extra_caches
        )

        if !audit.clean? || combined.changed? || restored_addons > 0
          fix_notes = [] of String
          fix_notes << "unlinked #{combined.links_removed} symlink/junction(s)" if combined.links_removed > 0
          fix_notes << "materialized #{combined.shards_materialized} local shard/directory target(s)" if combined.shards_materialized > 0
          fix_notes << "restored #{restored_addons} addon(s)" if restored_addons > 0
          fix_notes << "repaired #{combined.metadata_repaired} host config(s)" if combined.metadata_repaired > 0
          fix_notes << "invalidated #{combined.manifests_invalidated} stale manifest(s)" if combined.manifests_invalidated > 0
          fix_notes << "purged #{combined.caches_purged} stale cache/shadow file(s)" if combined.caches_purged > 0
          unless fix_notes.empty?
            Core::Logger.success("Autofixed workspace links & portability: #{fix_notes.join(", ")}.")
          end
          if combined.needs_rebuild
            from_note = combined.previous_root ? " (#{combined.previous_root} -> #{combined.normalized_root})" : ""
            Core::Logger.step("Relocate", "Workspace relocated or stale links healed#{from_note}; forcing clean rebuild of project binaries...")
          end
        end

        combined
      end

      record PositionalTargetResolution,
        web_mode : Bool,
        web_editor_mode : Bool,
        android_mode : Bool,
        run_standalone : Bool,
        proj_path : String?

      # Disambiguates positional target keywords (`lapis editor web [path]`, `lapis run web [path]`,
      # `lapis editor android [path]`) from literal project directories (e.g. `./web/project.godot`).
      def self.resolve_positional_target(
        remaining : Array(String),
        explicit_proj_path : String?,
        run_standalone : Bool,
        web_mode : Bool = false,
        web_editor_mode : Bool = false,
        android_mode : Bool = false,
        cwd : Path = Path.new(Dir.current).expand,
      ) : PositionalTargetResolution
        proj_path = explicit_proj_path
        rem = remaining.dup

        if !rem.empty?
          first_raw = rem.first
          first = first_raw.downcase
          # Only treat single-arg `web` / `android` as a literal directory when no `-p` was passed
          # and `<cwd>/<first_raw>/project.godot` actually exists on disk.
          is_local_godot_dir = explicit_proj_path.nil? &&
                               rem.size == 1 &&
                               File.exists?(cwd.join(first_raw, "project.godot"))

          unless is_local_godot_dir
            case first
            when "web-editor", "webeditor"
              web_editor_mode = true
              run_standalone = false
              rem.shift
            when "web", "wasm", "html5"
              if run_standalone
                web_mode = true
              else
                web_editor_mode = true
              end
              rem.shift
            when "android-editor"
              android_mode = true
              run_standalone = false
              rem.shift
            when "android"
              android_mode = true
              rem.shift
            when "desktop", "native"
              rem.shift
            end
          end
        end

        proj_path ||= rem.first if !rem.empty?
        PositionalTargetResolution.new(
          web_mode: web_mode,
          web_editor_mode: web_editor_mode,
          android_mode: android_mode,
          run_standalone: run_standalone,
          proj_path: proj_path
        )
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
        web_editor_mode = false
        web_threads = false
        web_rebuild = false
        reinstall_bundle = false
        open_browser : Bool? = nil
        explicit_port = false
        web_host = "0.0.0.0"
        web_port = 8090
        android_mode = false
        android_device : String? = nil
        android_abi : String? = nil
        android_apk : String? = nil
        prefer_usb = true
        positional_remaining = [] of String

        parser = OptionParser.new do |opts|
          opts.banner = "Usage: lapis editor [web|android] [options] [path]"
          opts.on("-p PATH", "--path=PATH", "Godot project path (default: current project or test)") { |p| proj_path = p }
          opts.on("-r", "--run", "Run standalone project directly") { run_standalone = true }
          opts.on("--android", "Package APK (if needed), install via adb, launch, and stream logcat") { android_mode = true }
          opts.on("--apk=PATH", "Explicit .apk file to install for --android") { |ap| android_apk = ap }
          opts.on("--usb", "Prefer physical USB-C Android devices over emulators") { prefer_usb = true }
          opts.on("--device=SERIAL", "Target adb device/emulator serial for --android") { |s| android_device = s }
          opts.on("--abi=ABIS", "Target Android ABI(s) for --android") { |ab| android_abi = ab }
          opts.on("--web", "Serve HTML5 / WebAssembly build over local HTTP") { web_mode = true }
          opts.on("--web-editor", "Serve dlink-enabled Godot Web Editor with live Crystal compiler over local HTTP") { web_editor_mode = true }
          opts.on("--host=HOST", "Bind host for --web / --web-editor server (default: 0.0.0.0)") { |h| web_host = h }
          opts.on("--port=PORT", "Bind port for --web / --web-editor server (default: 8090)") do |pt|
            web_port = pt.to_i? || 8090
            explicit_port = true
          end
          opts.on("--open", "Automatically open Web Editor / Web build URL in default browser") { open_browser = true }
          opts.on("--no-open", "Do not automatically launch a browser window") { open_browser = false }
          opts.on("--reinstall-bundle", "Force re-download and re-extract the Godot Crystal Web Editor bundle") { reinstall_bundle = true }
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
            positional_remaining = before + after
          end
        end

        parser.parse(args)

        resolved_pos = resolve_positional_target(
          positional_remaining,
          explicit_proj_path: proj_path,
          run_standalone: run_standalone,
          web_mode: web_mode,
          web_editor_mode: web_editor_mode,
          android_mode: android_mode
        )
        web_mode = resolved_pos.web_mode
        web_editor_mode = resolved_pos.web_editor_mode
        android_mode = resolved_pos.android_mode
        run_standalone = resolved_pos.run_standalone
        proj_path = resolved_pos.proj_path

        should_open_browser = if !(ob = open_browser).nil?
                                ob
                              else
                                !batch && quit_after.nil? && ENV["CI"]? != "true" && ENV["LAPIS_NO_BROWSER"]? != "1"
                              end

        root = Core::Env::ROOT_DIR
        target_dir = resolve_target_dir(proj_path, root)
        unless Dir.exists?(target_dir)
          Core::Logger.error("Target project directory does not exist: #{target_dir}")
          return 1
        end

        has_project_layout = File.exists?(target_dir.join("project.godot")) ||
                             File.exists?(target_dir.join("shard.yml")) ||
                             Dir.exists?(target_dir.join("lib")) ||
                             Dir.exists?(target_dir.join("addons"))
        reloc = has_project_layout ? preflight_check_and_autofix!(target_dir) : Core::WorkspaceRelocator::HealResult.new
        web_rebuild = true if reloc.needs_rebuild

        if android_mode
          if run_standalone
            return run_android_device(
              target_dir,
              device: android_device,
              abi_override: android_abi,
              apk_override: android_apk,
              prefer_usb: prefer_usb,
              force_rebuild: web_rebuild,
              quit_after: quit_after
            )
          else
            return launch_android_editor(
              target_dir,
              device: android_device,
              abi_override: android_abi,
              prefer_usb: prefer_usb,
              quit_after: quit_after
            )
          end
        end

        if web_editor_mode
          expected_ver = Core::GodotFinder.expected_version(target_dir.to_s)
          editor_bundle = Commands::Setup.ensure_web_editor_bundle(expected_ver, force: reinstall_bundle)
          unless editor_bundle
            Core::Logger.error("Could not provision Godot Crystal Web Editor bundle for Godot #{expected_ver}.")
            return 1
          end

          proj_for_web_editor : Path? = nil
          if File.exists?(target_dir.join("project.godot"))
            proj_for_web_editor = target_dir
            Commands::Build.ensure_web_gdextension(target_dir)
            Sync.ensure_extension_list(target_dir)

            game_wasm = target_dir.join("addons/crystal_integration/bin/web/game.wasm")
            if File.exists?(target_dir.join("src/main.cr")) && (web_rebuild || !File.exists?(game_wasm))
              Core::Logger.step("WebEditor", "Pre-compiling initial game.wasm for #{target_dir.basename}...")
              b_args = ["-p", target_dir.to_s]
              b_args << "-F" if web_rebuild
              build_rc = Commands::Build.build_web(b_args)
              if build_rc != 0
                Core::Logger.warn("Initial host game.wasm pre-compile exited with #{build_rc}; you can still compile live inside the Web Editor.")
              end
            end
          end

          return Commands::WebServer.serve_web_editor(
            editor_bundle,
            project_dir: proj_for_web_editor,
            host: web_host,
            port: web_port,
            quit_after: quit_after,
            open_browser: should_open_browser,
            allow_port_fallback: !explicit_port
          )
        end

        if web_mode
          web_bundle = target_dir.join("dist/web")
          if web_rebuild || !File.exists?(web_bundle.join("index.html"))
            pkg_res = Commands::Package.package_web(target_dir, release: true, force_compile: web_rebuild, threads: web_threads)
            return pkg_res if pkg_res != 0
          end
          return Commands::WebServer.serve(
            web_bundle,
            host: web_host,
            port: web_port,
            coop_coep: web_threads,
            open_browser: should_open_browser,
            allow_port_fallback: !explicit_port
          )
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

        force_relocated_rebuild = purged_stale_bridge || reloc.needs_rebuild

        # Ensure Crystal source addons and game.dll/so are compiled prior to launching Godot
        if !Core::Env.is_libgodot_repo?(target_dir) && Dir.exists?(target_dir.join("addons"))
          addon_build_args = ["-p", target_dir.to_s]
          addon_build_args << "-F" if force_relocated_rebuild
          addon_res = Commands::Build.build_addons(addon_build_args)
          if addon_res != 0
            Core::Logger.error("Aborting #{run_standalone ? "game" : "editor"} launch because Crystal addon build failed.")
            return addon_res
          end
        end

        game_file = Core::Env.game_file
        if File.exists?(target_dir.join("src/main.cr")) && (!File.exists?(proj_bin.join(game_file)) || force_relocated_rebuild)
          Core::Logger.step("Build", "Building game library prior to launching #{run_standalone ? "game" : "editor"}...")
          game_build_args = ["game", "-p", target_dir.to_s]
          game_build_args << "-F" if force_relocated_rebuild
          build_res = Commands::Build.run(game_build_args)
          if build_res != 0
            Core::Logger.error("Aborting #{run_standalone ? "game" : "editor"} launch because initial game library build failed.")
            return build_res
          end
        elsif File.exists?(proj_bin.join(game_file)) && Dir.exists?(target_dir.join("addons/crystal_integration"))
          FileUtils.mkdir_p(addon_bin) unless Dir.exists?(addon_bin)
          Commands::Sync.safe_copy(proj_bin.join(game_file), addon_bin.join(game_file))
        end

        Core::WorkspaceRelocator.write_workspace_stamp!(target_dir) unless Core::Env.is_libgodot_repo?(target_dir)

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

      record AdbDeviceEntry,
        serial : String,
        state : String,
        model : String,
        product : String,
        is_emulator : Bool

      def self.parse_adb_devices(output : String) : Array(AdbDeviceEntry)
        entries = [] of AdbDeviceEntry
        output.each_line do |line|
          stripped = line.strip
          next if stripped.empty? || stripped.starts_with?("List of devices") || stripped.starts_with?("*")
          parts = stripped.split(/\s+/)
          next if parts.size < 2
          serial = parts[0]
          state = parts[1]
          model = ""
          product = ""
          parts[2..].each do |tok|
            if tok.starts_with?("model:")
              model = tok[6..]
            elsif tok.starts_with?("product:")
              product = tok[8..]
            end
          end
          entries << AdbDeviceEntry.new(
            serial: serial,
            state: state,
            model: model,
            product: product,
            is_emulator: serial.starts_with?("emulator-")
          )
        end
        entries
      end

      def self.select_android_device_serial(
        entries : Array(AdbDeviceEntry),
        requested : String? = nil,
        prefer_usb : Bool = true,
      ) : Tuple(String?, AdbDeviceEntry?)
        if (req = requested) && !req.empty?
          found = entries.find { |e| e.serial == req }
          return {req, found}
        end
        online = entries.select { |e| e.state == "device" }
        if prefer_usb
          if usb = online.find { |e| !e.is_emulator }
            return {usb.serial, usb}
          end
        end
        if any_online = online.first?
          return {any_online.serial, any_online}
        end
        if pending = entries.find { |e| e.state == "unauthorized" || e.state == "authorizing" }
          return {nil, pending}
        end
        {nil, entries.first?}
      end

      def self.wait_for_authorized_android_device(
        adb : String,
        requested : String? = nil,
        prefer_usb : Bool = true,
        timeout_sec : Int32 = 30,
      ) : String?
        prompted = false
        (timeout_sec + 1).times do |attempt|
          raw = Core::ProcessRunner.capture(adb, ["devices", "-l"])[:output]
          entries = parse_adb_devices(raw)
          sel_serial, entry = select_android_device_serial(entries, requested: requested, prefer_usb: prefer_usb)
          if sel_serial && (entry.nil? || entry.state == "device")
            return sel_serial
          end
          if entry && (entry.state == "unauthorized" || entry.state == "authorizing")
            unless prompted
              label = entry.model.empty? ? entry.serial : "#{entry.model} (#{entry.serial})"
              Core::Logger.warn("USB device #{label} is '#{entry.state}' — unlock your phone and tap 'Allow' on the 'Allow USB debugging?' prompt.")
              Core::Logger.info("Samsung tip: Ensure 'Settings -> Security and privacy -> Auto Blocker' is turned Off. Waiting up to #{timeout_sec}s...")
              prompted = true
            end
            break if attempt >= timeout_sec
            sleep 1.second
          else
            break
          end
        end
        nil
      end

      def self.resolve_existing_android_apk(target_dir : Path, explicit_apk : String? = nil) : Path
        if (exp = explicit_apk) && !exp.empty?
          p = Path.new(exp)
          return p if p.absolute? && File.exists?(p)
          curr_p = Path.new(Dir.current).join(p).expand
          return curr_p if File.exists?(curr_p)
          return target_dir.join(p).expand
        end

        candidates = [] of Path
        preset_apk : Path? = nil
        presets_file = target_dir.join("export_presets.cfg")
        if File.exists?(presets_file)
          content = File.read(presets_file) rescue ""
          in_android = false
          content.each_line do |line|
            stripped = line.strip
            if stripped.starts_with?("[preset.") && !stripped.ends_with?(".options]")
              in_android = false
            elsif stripped == "platform=\"Android\""
              in_android = true
            elsif in_android && (m = stripped.match(/^export_path="([^"]+\.apk)"/))
              rel = m[1].strip
              if !rel.empty?
                ep = target_dir.join(rel).expand
                preset_apk = ep
                candidates << ep if File.exists?(ep)
              end
            end
          end
        end

        ["dist", "bin"].each do |sub|
          dir = target_dir.join(sub)
          next unless Dir.exists?(dir)
          Dir.glob(dir.join("*.apk").to_s.gsub('\\', '/')).each do |f|
            fp = Path.new(f).expand
            candidates << fp if File.exists?(fp)
          end
        end

        if !candidates.empty?
          return candidates.uniq.max_by { |f| File.info(f).modification_time }
        end

        return preset_apk.not_nil! if preset_apk
        game_name = Package.detect_project_name(target_dir)
        clean_name = game_name.gsub(/[^a-zA-Z0-9_\-]/, "-").downcase
        target_dir.join("dist", "#{clean_name}.apk")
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
        apk_override : String? = nil,
        prefer_usb : Bool = true,
        force_rebuild : Bool = false,
        quit_after : Int32? = nil,
      ) : Int32
        tc = AndroidToolchain.resolve(target_dir)
        adb = tc.adb_bin
        unless adb
          Core::Logger.error("Android Debug Bridge ('adb') not found. Run 'lapis setup android' first.")
          return 1
        end

        serial = wait_for_authorized_android_device(adb, requested: device, prefer_usb: prefer_usb, timeout_sec: 30)
        unless serial
          Core::Logger.error("No connected Android device or running emulator found via 'adb devices'.")
          Core::Logger.info("Tip: Plug in your phone via USB-C (with USB debugging enabled & Samsung Auto Blocker Off) or start an AVD via Android Device Hub.")
          return 1
        end

        adb_prefix = ["-s", serial]
        detected_abi = abi_override
        if detected_abi.nil? || detected_abi.empty?
          abi_prop = Core::ProcessRunner.capture(adb, adb_prefix + ["shell", "getprop", "ro.product.cpu.abi"])[:output].strip
          detected_abi = abi_prop.empty? ? "arm64-v8a" : abi_prop
        end

        apk_path = resolve_existing_android_apk(target_dir, apk_override)

        if force_rebuild || !File.exists?(apk_path)
          pkg_code = Package.package_android(target_dir, release: true, out_path: apk_path, force_compile: force_rebuild, abi_arg: detected_abi.not_nil!)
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
        launch_res = Core::ProcessRunner.capture(adb, adb_prefix + ["shell", "am", "start", "-a", "android.intent.action.MAIN", "-c", "android.intent.category.LAUNCHER", "-n", "#{pkg_id}/com.godot.game.GodotAppLauncher"])
        unless launch_res[:status].success?
          Core::ProcessRunner.run(adb, adb_prefix + ["shell", "monkey", "-p", pkg_id, "-c", "android.intent.category.LAUNCHER", "1"])
        end

        logcat_args = adb_prefix + ["logcat", "-v", "brief", "godot:V", "LapisCrystal:V", "CrystalBridge:V", "EmbeddedCompiler:V", "AndroidRuntime:E", "DEBUG:V", "*:S"]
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

      def self.launch_android_editor(
        target_dir : Path,
        device : String? = nil,
        abi_override : String? = nil,
        prefer_usb : Bool = true,
        quit_after : Int32? = nil,
      ) : Int32
        tc = AndroidToolchain.resolve(target_dir)
        adb = tc.adb_bin
        unless adb
          Core::Logger.error("Android Debug Bridge ('adb') not found. Run 'lapis setup android --editor' first.")
          return 1
        end

        serial = wait_for_authorized_android_device(adb, requested: device, prefer_usb: prefer_usb, timeout_sec: 30)
        unless serial
          Core::Logger.error("No connected Android device or running emulator found via 'adb devices'.")
          return 1
        end

        adb_prefix = ["-s", serial]
        detected_abi = abi_override
        if detected_abi.nil? || detected_abi.empty?
          abi_prop = Core::ProcessRunner.capture(adb, adb_prefix + ["shell", "getprop", "ro.product.cpu.abi"])[:output].strip
          detected_abi = abi_prop.empty? ? "arm64-v8a" : abi_prop
        end

        # Ensure Godot Android Editor APK is installed on the target device
        pkg_list = Core::ProcessRunner.capture(adb, adb_prefix + ["shell", "pm", "list", "packages", "org.godotengine.editor.v4"])[:output]
        unless pkg_list.includes?("package:org.godotengine.editor.v4")
          expected_ver = Core::GodotFinder.expected_version(target_dir.to_s)
          ed_rc = Setup.ensure_android_editor_apk(tc, expected_ver, false, serial)
          return ed_rc if ed_rc != 0
        end
        Core::ProcessRunner.capture(adb, adb_prefix + ["shell", "appops", "set", "org.godotengine.editor.v4", "MANAGE_EXTERNAL_STORAGE", "allow"])

        # Ensure project has Android Editor addon binaries & offline SDK/link-kit staged locally before pushing
        root = Core::Env::ROOT_DIR
        Sync.ensure_extension_list(target_dir)
        if !Core::Env.is_libgodot_repo?(target_dir)
          src_addon = root.join("addons/crystal_integration")
          dst_addon = target_dir.join("addons/crystal_integration")
          if Dir.exists?(src_addon)
            Commands::Sync.sync_addon_directory(src_addon, dst_addon)
            src_and_bin = src_addon.join("bin/android", detected_abi.not_nil!)
            dst_and_bin = dst_addon.join("bin/android", detected_abi.not_nil!)
            if Dir.exists?(src_and_bin)
              FileUtils.mkdir_p(dst_and_bin)
              Dir.children(src_and_bin).each do |f|
                s = src_and_bin.join(f)
                FileUtils.cp(s.to_s, dst_and_bin.join(f).to_s) if File.file?(s)
              end
            end
            src_rsrc = src_addon.join("rsrc")
            dst_rsrc = dst_addon.join("rsrc")
            if Dir.exists?(src_rsrc)
              FileUtils.mkdir_p(dst_rsrc.join("sdk"))
              File.write(dst_rsrc.join(".gdignore"), "") unless File.exists?(dst_rsrc.join(".gdignore"))
              sdk_zip = src_rsrc.join("sdk/lapis_sdk.zip")
              FileUtils.cp(sdk_zip.to_s, dst_rsrc.join("sdk/lapis_sdk.zip").to_s) if File.exists?(sdk_zip)
              src_and_rsrc = src_rsrc.join("android", detected_abi.not_nil!)
              dst_and_rsrc = dst_rsrc.join("android", detected_abi.not_nil!)
              if Dir.exists?(src_and_rsrc)
                FileUtils.rm_rf(dst_and_rsrc.to_s) if Dir.exists?(dst_and_rsrc)
                FileUtils.mkdir_p(dst_rsrc.join("android"))
                FileUtils.cp_r(src_and_rsrc.to_s, dst_and_rsrc.to_s)
              end
            end
          end
          Sync.ensure_extension_list(target_dir)
        end

        proj_slug = target_dir.basename.gsub(/[^a-zA-Z0-9_\-]/, "_")
        remote_dir = "/storage/emulated/0/Documents/LapisProjects/#{proj_slug}"
        Core::Logger.step("AndroidEditor", "Syncing project '#{proj_slug}' (#{detected_abi}) -> #{serial}:#{remote_dir}...")
        Core::ProcessRunner.capture(adb, adb_prefix + ["shell", "mkdir -p #{remote_dir}"])

        # Ensure .gdignore exists inside every non-symlink shard folder under lib/ so Godot never scans shard .gdextension files
        lib_root = target_dir.join("lib")
        if Dir.exists?(lib_root)
          File.write(lib_root.join(".gdignore"), "") unless File.exists?(lib_root.join(".gdignore"))
          Dir.children(lib_root).each do |sub|
            sub_p = lib_root.join(sub)
            next if Commands::Sync.reparse_point_or_symlink?(sub_p)
            if Dir.exists?(sub_p) && !File.exists?(sub_p.join(".gdignore"))
              File.write(sub_p.join(".gdignore"), "") rescue nil
            end
          end
        end

        # Package clean project snapshot via tar (preserving .godot/extension_list.cfg, uid_cache.bin,
        # global_script_class_cache.cfg, and mobile .etc2.ctex imports while excluding desktop bloat & symlinks)
        tar_bin = {% if flag?(:win32) %}
                    sys_tar = Path.new(ENV["SystemRoot"]? || "C:\\Windows", "System32\\tar.exe").to_s
                    File.exists?(sys_tar) ? sys_tar : Process.find_executable("tar")
                  {% else %}
                    Process.find_executable("tar")
                  {% end %}
        pushed_via_tar = false
        if tar_bin
          tmp_tar = Path.new(Dir.tempdir, "lapis_android_proj_#{Process.pid}_#{Time.utc.to_unix_ms}.tar")
          begin
            other_abi = detected_abi == "arm64-v8a" ? "x86_64" : "arm64-v8a"
            dynamic_excludes = [] of String
            # Exclude all symlinks / Windows junctions (Android external storage FUSE forbids symlink())
            ["", "lib", "addons"].each do |rel_parent|
              scan_p = rel_parent.empty? ? target_dir : target_dir.join(rel_parent)
              next unless Dir.exists?(scan_p) && !Commands::Sync.reparse_point_or_symlink?(scan_p)
              Dir.children(scan_p).each do |child_name|
                child_p = scan_p.join(child_name)
                rel_c = rel_parent.empty? ? child_name : "#{rel_parent}/#{child_name}"
                if Commands::Sync.reparse_point_or_symlink?(child_p)
                  dynamic_excludes << "--exclude=#{rel_c}"
                  dynamic_excludes << "--exclude=./#{rel_c}"
                elsif rel_parent == "addons" && child_name != "crystal_integration" && Dir.exists?(child_p.join("lib"))
                  dynamic_excludes << "--exclude=#{rel_c}/lib"
                  dynamic_excludes << "--exclude=./#{rel_c}/lib"
                end
              end
            end

            # Exclude top-level bin/<subdir> desktop tool folders without matching addons/crystal_integration/bin!
            top_bin = target_dir.join("bin")
            if Dir.exists?(top_bin) && !Commands::Sync.reparse_point_or_symlink?(top_bin)
              Dir.children(top_bin).each do |bchild|
                next if bchild == "android"
                dynamic_excludes << "--exclude=bin/#{bchild}"
              end
            end

            tar_args = [
              "-cf", tmp_tar.to_s,
              "--exclude=.git",
              "--exclude=_dev",
              "--exclude=log",
              "--exclude=dist",
              "--exclude=.godot/editor",
              "--exclude=.godot/exported",
              "--exclude=.godot/shader_cache",
              "--exclude=.godot/mono",
              "--exclude=.godot/android*",
              "--exclude=.godot/lapis*",
              "--exclude=.godot/wasm*",
              "--exclude=*.s3tc.ctex",
              "--exclude=*.bptc.ctex",
              "--exclude=lib/lapis",
              "--exclude=lib/cradare2",
              "--exclude=lib/opal",
              "--exclude=*.dll",
              "--exclude=*.dylib",
              "--exclude=*.wasm",
              "--exclude=*.pdb",
              "--exclude=*.exp",
              "--exclude=*.lib",
              "--exclude=*.pck",
              "--exclude=*.exe",
              "--exclude=*.apk",
              "--exclude=*.aab",
              "--exclude=bin/android/#{other_abi}",
              "--exclude=addons/crystal_integration/bin/android/#{other_abi}",
              "--exclude=addons/crystal_integration/rsrc/android/#{other_abi}",
            ] + dynamic_excludes + [
              "-C", target_dir.to_s,
              ".",
            ]
            if Core::ProcessRunner.run(tar_bin, tar_args).success? && File.exists?(tmp_tar)
              tar_mb = (File.size(tmp_tar).to_f / (1024.0 * 1024.0)).round(2)
              Core::Logger.info("Streaming clean #{tar_mb} MB project bundle to #{serial}...")
              remote_tar = "/data/local/tmp/lapis_proj_#{proj_slug}.tar"
              if Core::ProcessRunner.run(adb, adb_prefix + ["push", tmp_tar.to_s, remote_tar]).success?
                untar = Core::ProcessRunner.capture(adb, adb_prefix + ["shell", "tar -xf #{remote_tar} -C #{remote_dir} && rm -f #{remote_tar}"])
                if untar[:status].success?
                  pushed_via_tar = true
                else
                  Core::Logger.warn("Remote tar extract warning: #{untar[:output].strip}")
                end
              end
            end
          ensure
            File.delete(tmp_tar) if File.exists?(tmp_tar)
          end
        end

        unless pushed_via_tar
          Core::ProcessRunner.run(adb, adb_prefix + ["push", "#{target_dir}/.", remote_dir])
        end

        # On Android Editor, Godot's OS_Android::open_dynamic_library rewrites library_path to
        # <cache>/dynamic_libraries/ without updating library_last_modified_time, causing any
        # reloadable = true .gdextension to force an unsolicited reload_extension() on every
        # NOTIFICATION_APPLICATION_FOCUS_IN (such as closing EmbeddedGodotGame). Set
        # reloadable = false on the synced Android project copy while keeping Desktop reloadable = true!
        Core::ProcessRunner.capture(
          adb,
          adb_prefix + ["shell", "for f in #{remote_dir}/addons/*/*.gdextension; do [ -f \"$f\" ] && sed -i 's/reloadable *= *true/reloadable = false/g' \"$f\"; done 2>/dev/null || true"]
        )

        Core::Logger.step("AndroidEditor", "Launching Godot Android Editor on #{serial} (#{remote_dir})...")
        Core::ProcessRunner.run(adb, adb_prefix + ["shell", "am", "force-stop", "org.godotengine.editor.v4"])
        Core::ProcessRunner.run(adb, adb_prefix + ["logcat", "-c"])
        Core::ProcessRunner.run(
          adb,
          adb_prefix + [
            "shell", "am", "start",
            "-a", "android.intent.action.VIEW",
            "-d", "file://#{remote_dir}/project.godot",
            "-n", "org.godotengine.editor.v4/org.godotengine.editor.ProjectManager",
          ]
        )

        logcat_args = adb_prefix + ["logcat", "-v", "brief", "godot:V", "LapisCrystal:V", "CrystalBridge:V", "EmbeddedCompiler:V", "AndroidRuntime:E", "DEBUG:V", "*:S"]
        if qa = quit_after
          Core::Logger.info("Streaming Android Editor logcat for #{qa}s...")
          proc = Process.new(adb, logcat_args, output: STDOUT, error: STDERR)
          sleep qa.seconds
          proc.terminate rescue nil
          Core::ProcessRunner.capture(adb, adb_prefix + ["shell", "am", "force-stop", "org.godotengine.editor.v4"])
          return 0
        else
          Core::Logger.info("Streaming Android Editor logcat (Ctrl+C to stop)...")
          status = Core::ProcessRunner.run(adb, logcat_args)
          return status.exit_code? || 0
        end
      end
    end
  end
end
