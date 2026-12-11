# tools/lapis/spec/commands_spec.cr
require "./spec_helper"

describe "Lapis Subcommands" do
  describe "scaffold" do
    it "scaffolds a complete game project with valid structure" do
      LapisSpecHelper.with_temp_dir("scaffold_game_test") do |dir|
        target_dir = dir.join("cool_game")
        res = LapisSpecHelper.run_lapis(["new", "game", "cool_game", "-t", target_dir.to_s, "--skip-godot", "--local"])
        res.success?.should be_true

        File.exists?(target_dir.join("project.godot")).should be_true
        File.exists?(target_dir.join("shard.yml")).should be_true
        File.exists?(target_dir.join("Makefile")).should be_true
        File.exists?(target_dir.join("src/main.cr")).should be_true
        File.exists?(target_dir.join("scenes/main.tscn")).should be_true

        # Verify project title and Lapis boot splash in project.godot
        p_godot = File.read(target_dir.join("project.godot"))
        p_godot.should contain("config/name=\"Cool Game\"")
        p_godot.should contain("config_version=5")
        p_godot.should contain("boot_splash/image=\"res://logo.png\"")
        p_godot.should contain("boot_splash/bg_color=Color(1, 1, 1, 1)")
        File.exists?(target_dir.join("logo.png")).should be_true

        # Verify shard.yml
        shard = File.read(target_dir.join("shard.yml"))
        shard.should contain("name: cool_game")
        shard.should contain("targets:")
        shard.should contain("main: src/main.cr")
      end
    end

    it "does not pollute parent directory when scaffolding from an isolated directory" do
      LapisSpecHelper.with_temp_dir("scaffold_isolation_test") do |isolated_dir|
        res = LapisSpecHelper.run_lapis(
          ["new", "game", "this_is_my_game", "--skip-godot"],
          chdir: isolated_dir
        )
        res.success?.should be_true

        entries = Dir.children(isolated_dir).sort
        entries.should eq(["this_is_my_game"])

        game_dir = isolated_dir.join("this_is_my_game")
        File.exists?(game_dir.join("project.godot")).should be_true
        File.exists?(game_dir.join("shard.yml")).should be_true
        File.exists?(game_dir.join("src/main.cr")).should be_true
        File.exists?(game_dir.join("bin")).should be_true

        shard_content = File.read(game_dir.join("shard.yml"))
        shard_content.should contain("path: lib/lapis")
      end
    end

    it "scaffolds a standalone exportable addon project when no project.godot is present" do
      LapisSpecHelper.with_temp_dir("scaffold_standalone_addon_test") do |dir|
        target_addon = dir.join("custom_inventory")
        res = LapisSpecHelper.run_lapis(
          ["new", "addon", "custom_inventory", "-t", target_addon.to_s, "-a", "GameDev", "-d", "Item management plugin", "--no-git"],
          chdir: dir
        )
        res.success?.should be_true

        Dir.exists?(target_addon).should be_true
        File.exists?(target_addon.join("project.godot")).should be_true
        File.exists?(target_addon.join("Makefile")).should be_true
        File.exists?(target_addon.join("shard.yml")).should be_true
        File.exists?(target_addon.join("README.md")).should be_true
        File.exists?(target_addon.join("src/main.cr")).should be_true
        File.exists?(target_addon.join("spec/main_spec.cr")).should be_true
        File.exists?(target_addon.join("addons/custom_inventory/custom_inventory.gdextension")).should be_true
        File.exists?(target_addon.join("addons/custom_inventory/plugin.cfg")).should be_true
        File.exists?(target_addon.join(".git")).should be_false # Verified --no-git

        shard = File.read(target_addon.join("shard.yml"))
        shard.should contain("name: custom_inventory")
        shard.should contain("GameDev")
      end
    end

    it "adds an addon into an existing Godot project under addons/<name> and honors --no-git" do
      LapisSpecHelper.with_temp_dir("scaffold_in_project_addon_test") do |project_dir|
        # 1. Create a dummy project.godot
        File.write(project_dir.join("project.godot"), "; Engine configuration file\nconfig_version=5\n[application]\nconfig/name=\"MainGame\"\n")

        res = LapisSpecHelper.run_lapis(
          ["new", "addon", "my_dialogue", "--no-git", "-a", "StoryTeller", "-d", "Dialogue system"],
          chdir: project_dir
        )
        res.success?.should be_true

        addon_dir = project_dir.join("addons/my_dialogue")
        Dir.exists?(addon_dir).should be_true
        File.exists?(addon_dir.join("plugin.cfg")).should be_true
        File.exists?(addon_dir.join("plugin.gd")).should be_true
        File.exists?(addon_dir.join("my_dialogue.gdextension")).should be_true
        File.exists?(addon_dir.join("shard.yml")).should be_true
        File.exists?(addon_dir.join("src/main.cr")).should be_true
        File.exists?(addon_dir.join("spec/main_spec.cr")).should be_true
        File.exists?(addon_dir.join(".git")).should be_false # Verified --no-git

        # Verify auto-registration in project.godot
        p_godot = File.read(project_dir.join("project.godot"))
        p_godot.should contain("res://addons/my_dialogue/plugin.cfg")
      end
    end

    it "prevents overwriting a non-empty directory unless --force is specified" do
      LapisSpecHelper.with_temp_dir("scaffold_force_test") do |dir|
        target_dir = dir.join("existing_game")
        FileUtils.mkdir_p(target_dir)
        File.write(target_dir.join("pre_existing.txt"), "keep me")

        # Without --force, should fail
        res = LapisSpecHelper.run_lapis(["new", "game", "existing_game", "-t", target_dir.to_s, "--skip-godot"])
        res.success?.should be_false
        res.all_output.should contain("not empty")

        #With --force, should succeed while preserving any existing custom boot splash and logo.png
        File.write(target_dir.join("logo.png"), "CUSTOM_USER_LOGO_BYTES")
        File.write(target_dir.join("project.godot"), "; Engine configuration file.\nconfig_version=5\n\n[application]\n\nconfig/name=\"Old\"\nconfig/features=PackedStringArray(\"4.8\")\nboot_splash/bg_color=Color(0, 0, 0, 1)\nboot_splash/image=\"res://my_custom_splash.png\"\n")

        res_forced = LapisSpecHelper.run_lapis(["new", "game", "existing_game", "-t", target_dir.to_s, "--skip-godot", "--force"])
        res_forced.success?.should be_true
        File.exists?(target_dir.join("project.godot")).should be_true
        forced_cfg = File.read(target_dir.join("project.godot"))
        forced_cfg.should contain("boot_splash/image=\"res://my_custom_splash.png\"")
        forced_cfg.should contain("boot_splash/bg_color=Color(0, 0, 0, 1)")
        forced_cfg.should_not contain("boot_splash/image=\"res://logo.png\"")
        File.read(target_dir.join("logo.png")).should eq("CUSTOM_USER_LOGO_BYTES")

        # Also verify lapis init --force never modifies an existing project's boot splash
        res_init = LapisSpecHelper.run_lapis(["init", "--force", "-p", target_dir.to_s])
        res_init.success?.should be_true
        init_cfg = File.read(target_dir.join("project.godot"))
        init_cfg.should contain("boot_splash/image=\"res://my_custom_splash.png\"")
        File.read(target_dir.join("logo.png")).should eq("CUSTOM_USER_LOGO_BYTES")
      end
    end

    it "scaffolds a new example project with Lapis logo.png and boot_splash" do
      LapisSpecHelper.with_temp_dir("scaffold_example_splash_test") do |dir|
        ex_dir = dir.join("demo_splash")
        res = LapisSpecHelper.run_lapis(["new", "example", "demo_splash", "-t", ex_dir.to_s])
        res.success?.should be_true
        File.exists?(ex_dir.join("logo.png")).should be_true
        ex_cfg = File.read(ex_dir.join("project.godot"))
        ex_cfg.should contain("boot_splash/image=\"res://logo.png\"")
        ex_cfg.should contain("boot_splash/bg_color=Color(1, 1, 1, 1)")
      end
    end
  end

  describe "dirs" do
    it "ensures output directories exist" do
      res = LapisSpecHelper.run_lapis(["dirs"])
      res.success?.should be_true
      res.output.should contain("Ensured all output directories exist")
    end
  end

  describe "install and uninstall" do
    it "installs and uninstalls to an explicit target directory" do
      LapisSpecHelper.with_temp_dir("install_test") do |target_dir|
        target_exe_name = "lapis" + (Lapis::Core::Env.windows? ? ".exe" : "")
        target_bin = target_dir.join(target_exe_name)

        # 1. Install to target_dir
        res_install = LapisSpecHelper.run_lapis(["install", "--dir", target_dir.to_s])
        res_install.success?.should be_true
        File.exists?(target_bin).should be_true

        # Verify installed binary works
        out_io = IO::Memory.new
        status = Process.run(target_bin.to_s, ["--version"], output: out_io)
        status.success?.should be_true
        out_io.to_s.should contain("Lapis v#{Lapis::VERSION}")

        # 2. Uninstall from target_dir
        res_uninstall = LapisSpecHelper.run_lapis(["uninstall", "--dir", target_dir.to_s])
        res_uninstall.success?.should be_true
        File.exists?(target_bin).should be_false
      end
    end
  end

  describe "ide setup" do
    it "configures VS Code workspace with settings, tasks, launch, and extensions" do
      LapisSpecHelper.with_temp_dir("ide_vscode_test") do |dir|
        res = LapisSpecHelper.run_lapis(["ide", "setup", "vscode", "-p", dir.to_s, "-f"])
        res.success?.should be_true

        vscode_dir = dir.join(".vscode")
        File.exists?(vscode_dir.join("settings.json")).should be_true
        File.exists?(vscode_dir.join("tasks.json")).should be_true
        File.exists?(vscode_dir.join("launch.json")).should be_true
        File.exists?(vscode_dir.join("extensions.json")).should be_true

        settings = File.read(vscode_dir.join("settings.json"))
        settings.should contain("crystal-lang.server")
        settings.should contain("--stdio")

        launch = File.read(vscode_dir.join("launch.json"))
        launch.should contain("radare2")

        tasks = File.read(vscode_dir.join("tasks.json"))
        tasks.should contain("lapis")

        extensions = File.read(vscode_dir.join("extensions.json"))
        extensions.should contain("crystal-lang.crystal-lang")
        extensions.should contain("geequlim.godot-tools")
      end
    end

    it "configures Zed workspace with ameba-ls via lapis lsp --stdio" do
      LapisSpecHelper.with_temp_dir("ide_zed_test") do |dir|
        res = LapisSpecHelper.run_lapis(["ide", "setup", "zed", "-p", dir.to_s, "-f"])
        res.success?.should be_true

        zed_file = dir.join(".zed/settings.json")
        File.exists?(zed_file).should be_true
        content = File.read(zed_file)
        content.should contain("ameba-ls")
        content.should contain("\"lsp\"")
        content.should contain("--stdio")
      end
    end

    it "configures Neovim workspace with .lapis_nvim.lua" do
      LapisSpecHelper.with_temp_dir("ide_nvim_test") do |dir|
        res = LapisSpecHelper.run_lapis(["ide", "setup", "neovim", "-p", dir.to_s, "-f"])
        res.success?.should be_true

        nvim_file = dir.join(".lapis_nvim.lua")
        File.exists?(nvim_file).should be_true
        content = File.read(nvim_file)
        content.should contain("lapis_lsp")
        content.should contain("\"lsp\"")
        content.should contain("--stdio")
      end
    end
  end

  describe "doctor" do
    it "checks all required tools and displays diagnostic summary" do
      res = LapisSpecHelper.run_lapis(["doctor"])
      res.success?.should be_true
      res.output.should contain("Diagnosing Lapis development environment")
      res.output.should contain("Crystal Compiler")
      res.output.should contain("Native Debugger (radare2)")
    end
  end

  describe "init addon" do
    it "initializes an addon in an existing Godot project" do
      LapisSpecHelper.with_temp_dir("init_addon_success_test") do |project_dir|
        File.write(project_dir.join("project.godot"), "; Engine configuration file\nconfig_version=5\n[application]\nconfig/name=\"ExistingGame\"\n")

        res = LapisSpecHelper.run_lapis(
          ["init", "addon", "sound_engine", "-a", "AudioDev", "-d", "Dynamic audio system", "--no-git"],
          chdir: project_dir
        )
        res.success?.should be_true

        addon_dir = project_dir.join("addons/sound_engine")
        Dir.exists?(addon_dir).should be_true
        File.exists?(addon_dir.join("plugin.cfg")).should be_true
        File.exists?(addon_dir.join("sound_engine.gdextension")).should be_true
        File.exists?(addon_dir.join("src/main.cr")).should be_true
        File.exists?(addon_dir.join("spec/main_spec.cr")).should be_true
      end
    end

    it "refuses to initialize an addon if no project.godot is found" do
      LapisSpecHelper.with_temp_dir("init_addon_fail_test") do |isolated_dir|
        res = LapisSpecHelper.run_lapis(
          ["init", "addon", "orphan_addon"],
          chdir: isolated_dir
        )
        res.success?.should be_false
        res.exit_code.should eq(1)
        res.all_output.should contain("No 'project.godot' found")
        res.all_output.should contain("lapis new addon orphan_addon")
      end
    end
  end

  describe "get release" do
    it "resolves and lists release asset URLs for different platforms and targets" do
      res_win_ex = LapisSpecHelper.run_lapis(["get", "release", "windows", "examples", "--list"])
      res_win_ex.success?.should be_true
      res_win_ex.output.should contain("examples-windows.zip")

      res_win_bench = LapisSpecHelper.run_lapis(["get", "release", "windows", "benchmark", "--list"])
      res_win_bench.success?.should be_true
      res_win_bench.output.should contain("benchmarks-windows.zip")

      res_win_perf = LapisSpecHelper.run_lapis(["get", "release", "windows", "performance", "--list"])
      res_win_perf.success?.should be_true
      res_win_perf.output.should contain("perf-windows.zip")

      res_win_tests = LapisSpecHelper.run_lapis(["get", "release", "windows", "tests", "--list"])
      res_win_tests.success?.should be_true
      res_win_tests.output.should contain("test-suite-windows.zip")

      res_win_cli = LapisSpecHelper.run_lapis(["get", "release", "windows", "--list"])
      res_win_cli.success?.should be_true
      res_win_cli.output.should contain("lapis-windows-x86_64.zip")

      res_linux_cli = LapisSpecHelper.run_lapis(["get", "release", "linux", "--list"])
      res_linux_cli.success?.should be_true
      res_linux_cli.output.should contain("lapis-linux-x86_64.tar.gz")

      res_mac_cli = LapisSpecHelper.run_lapis(["get", "release", "mac", "--list"])
      res_mac_cli.success?.should be_true
      res_mac_cli.output.should contain("lapis-macos.zip")

      res_all = LapisSpecHelper.run_lapis(["get", "release", "windows", "all", "--list"])
      res_all.success?.should be_true
      res_all.output.should contain("examples-windows.zip")
      res_all.output.should contain("benchmarks-windows.zip")
      res_all.output.should contain("template-project.zip")
    end
  end

  describe "update" do
    it "checks for toolchain updates in dry-run mode via --check" do
      res = LapisSpecHelper.run_lapis(["update", "--check"])
      res.success?.should be_true
      res.output.should contain("Checking for Lapis updates")
      res.output.should contain("Checking built-in Lapis Ameba & Security LSP status")
    end

    it "checks self update via 'lapis update self --check'" do
      res = LapisSpecHelper.run_lapis(["update", "self", "--check"])
      res.success?.should be_true
      res.output.should contain("Checking for Lapis updates")
    end
  end

  describe "test" do
    it "resolves and runs tests scoped to a consumer project like template" do
      res = LapisSpecHelper.run_lapis(["test", "template", "--no-tui", "--skip-runtime-tests", "--skip-tool-tests"])
      res.success?.should be_true, "Output:\n#{res.all_output}"
      res.output.should contain("Running project specifications in template/spec")
      res.output.should contain("0 failures")
    end
  end

  describe "driver" do
    it "displays driver help screen" do
      res = LapisSpecHelper.run_lapis(["driver", "--help"])
      res.success?.should be_true
      res.output.should contain("In-Editor Action Driver Controller")
      res.output.should contain("open-script")
      res.output.should contain("screen")
      res.output.should contain("find")
    end
  end

  describe "sync and clean standalone project isolation" do
    it "never creates template, template-addon, performance, or bin/addons in standalone projects and purges stray ones" do
      LapisSpecHelper.with_temp_dir("standalone_sync_isolation") do |dir|
        game_dir = dir.join("afterlife_test")
        res_new = LapisSpecHelper.run_lapis(["new", "game", "afterlife_test", "-t", game_dir.to_s, "--skip-godot"])
        res_new.success?.should be_true

        # Verify scaffolded project has no .uid files or stray monorepo directories
        Dir.glob(game_dir.join("**/*.uid").to_s.gsub('\\', '/')).should be_empty
        Dir.exists?(game_dir.join("template")).should be_false
        Dir.exists?(game_dir.join("template-addon")).should be_false
        Dir.exists?(game_dir.join("performance")).should be_false
        Dir.exists?(game_dir.join("bin/addons")).should be_false

        # Simulate prior polluted state: stray monorepo dirs and polluted .godot/extension_list.cfg
        FileUtils.mkdir_p(game_dir.join("template/addons/crystal_integration"))
        FileUtils.mkdir_p(game_dir.join("template-addon/addons/crystal_integration"))
        FileUtils.mkdir_p(game_dir.join("performance/addons/crystal_integration"))
        FileUtils.mkdir_p(game_dir.join("bin/addons/crystal_integration"))
        FileUtils.mkdir_p(game_dir.join(".godot"))
        File.write(game_dir.join(".godot/extension_list.cfg"), [
          "res://addons/crystal_integration/crystal.gdextension",
          "res://performance/addons/crystal_integration/crystal.gdextension",
          "res://template/addons/crystal_integration/crystal.gdextension",
          "res://template-addon/addons/crystal_integration/crystal.gdextension",
        ].join("\n") + "\n")

        # Run lapis sync inside the standalone game directory
        res_sync = LapisSpecHelper.run_lapis(["sync"], chdir: game_dir)
        res_sync.success?.should be_true

        # Verify all stray directories were purged and not recreated
        Dir.exists?(game_dir.join("template")).should be_false
        Dir.exists?(game_dir.join("template-addon")).should be_false
        Dir.exists?(game_dir.join("performance")).should be_false
        Dir.exists?(game_dir.join("bin/addons")).should be_false

        # Verify .godot/extension_list.cfg was sanitized
        ext_list = File.read(game_dir.join(".godot/extension_list.cfg")).lines.map(&.strip).reject(&.empty?)
        ext_list.should eq(["res://addons/crystal_integration/crystal.gdextension"])

        # Verify lapis sync -t bin --bins-only also keeps standalone project clean
        res_bins = LapisSpecHelper.run_lapis(["sync", "-t", game_dir.join("bin").to_s, "--bins-only"], chdir: game_dir)
        res_bins.success?.should be_true
        Dir.exists?(game_dir.join("template")).should be_false
        Dir.exists?(game_dir.join("template-addon")).should be_false
        Dir.exists?(game_dir.join("performance")).should be_false
        Dir.exists?(game_dir.join("bin/addons")).should be_false

        # Verify lapis clean also purges stray monorepo folders in standalone projects
        FileUtils.mkdir_p(game_dir.join("template/bin"))
        FileUtils.mkdir_p(game_dir.join("template-addon/bin"))
        res_clean = LapisSpecHelper.run_lapis(["clean"], chdir: game_dir)
        res_clean.success?.should be_true
        Dir.exists?(game_dir.join("template")).should be_false
        Dir.exists?(game_dir.join("template-addon")).should be_false
      end
    end
  end

  describe "bind project keyword sanitization" do
    it "sanitizes Crystal reserved keywords in GDScript parameters and supports --include-addons" do
      Lapis::Commands::Bind::Project.sanitize_ident("alias").should eq("alias_arg")
      Lapis::Commands::Bind::Project.sanitize_ident("def").should eq("def_arg")
      Lapis::Commands::Bind::Project.sanitize_ident("module").should eq("module_arg")
      Lapis::Commands::Bind::Project.sanitize_ident("include").should eq("include_arg")
      Lapis::Commands::Bind::Project.sanitize_ident("type").should eq("type_id")
      Lapis::Commands::Bind::Project.sanitize_ident("end").should eq("end_val")
      Lapis::Commands::Bind::Project.sanitize_ident("normal_param").should eq("normal_param")

      res_help = LapisSpecHelper.run_lapis(["bind", "--help"])
      res_help.success?.should be_true
      res_help.output.should contain("--include-addons")
    end

    it "extracts GDScript interface signatures ignoring method body implementation changes" do
      LapisSpecHelper.with_temp_dir("bind_sig_test") do |dir|
        gd_file = dir.join("scripts/enemy.gd")
        FileUtils.mkdir_p(gd_file.parent)

        File.write(gd_file, <<-GDSCRIPT)
        class_name EnemyActor
        extends CharacterBody3D

        signal defeated(score: int)

        @export_range(1, 100)
        var max_hp: int = 50

        func take_damage(amount: int) -> void:
            var remaining = max_hp - amount
            print("Took damage: ", remaining)
        GDSCRIPT

        sig_v1 = Lapis::Commands::Bind::Project.extract_gd_interface_signature(gd_file)
        digest_v1 = Lapis::Commands::Bind::Project.compute_interface_digest(dir)

        # Modify only function body and comments
        File.write(gd_file, <<-GDSCRIPT)
        class_name EnemyActor
        extends CharacterBody3D

        # Updated internal comment
        signal defeated(score: int)

        @export_range(1, 100)
        var max_hp: int = 50

        func take_damage(amount: int) -> void:
            var multiplier = 2
            var remaining = max_hp - (amount * multiplier)
            if remaining <= 0:
                emit_signal("defeated", 100)
        GDSCRIPT

        sig_v2 = Lapis::Commands::Bind::Project.extract_gd_interface_signature(gd_file)
        digest_v2 = Lapis::Commands::Bind::Project.compute_interface_digest(dir)

        sig_v2.should eq(sig_v1)
        digest_v2.should eq(digest_v1)

        # Modify exported property or function signature -> digest must change
        File.write(gd_file, <<-GDSCRIPT)
        class_name EnemyActor
        extends CharacterBody3D

        signal defeated(score: int)

        @export_range(1, 100)
        var max_hp: int = 50
        @export var armor: float = 10.0

        func take_damage(amount: int, critical: bool = false) -> void:
            pass
        GDSCRIPT

        digest_v3 = Lapis::Commands::Bind::Project.compute_interface_digest(dir)
        digest_v3.should_not eq(digest_v1)
      end
    end

    it "fast-paths zero-GDScript projects and caches bind manifest without invoking Godot" do
      LapisSpecHelper.with_temp_dir("bind_zero_gd_test") do |dir|
        File.write(dir.join("project.godot"), "; Engine configuration file\nconfig_version=5\n")
        # Stray .gd files inside lib/ and addons/ should be ignored by default
        FileUtils.mkdir_p(dir.join("lib/lapis/scripts"))
        File.write(dir.join("lib/lapis/scripts/ignored.gd"), "class_name IgnoredLibNode\nextends Node\n")
        FileUtils.mkdir_p(dir.join("addons/crystal_integration"))
        File.write(dir.join("addons/crystal_integration/plugin.gd"), "@tool\nextends EditorPlugin\n")

        Lapis::Commands::Bind::Project.find_custom_gd_files(dir).should be_empty

        rc = Lapis::Commands::Bind::Project.generate(project_path: dir)
        rc.should eq(0)

        out_dir = dir.join("src/generated/project_nodes")
        File.exists?(out_dir.join("all_project_nodes.cr")).should be_true
        File.exists?(out_dir.join(".bind_manifest.json")).should be_true
        Lapis::Commands::Bind::Project.up_to_date?(dir, out_dir).should be_true
      end
    end

    it "filters pseudo-properties, deduplicates methods, handles enum class_name, and skips CLI scripts" do
      LapisSpecHelper.with_temp_dir("bind_project_codegen_fixes") do |dir|
        out_json = dir.join("src/generated/project_nodes.json")
        out_dir = dir.join("src/generated/project_nodes")
        FileUtils.mkdir_p(out_json.parent)
        FileUtils.mkdir_p(out_dir)

        payload = {
          "gdscript_classes" => [
            {
              "name"           => "FuncGodotMapLike",
              "inherits"       => "Node3D",
              "path"           => "res://addons/func_godot/fgd_map.gd",
              "has_class_name" => true,
              "properties"     => [
                {"name" => "Map", "type" => 0, "usage" => 64},
                {"name" => "Build Flags", "type" => 0, "usage" => 128},
                {"name" => "local_map_file", "type" => 4, "usage" => 6},
                {"name" => "verify_and_build", "type" => 1, "usage" => 6},
                {"name" => "target_editor", "type" => 2, "class_name" => "FuncGodotFGDFile.FuncGodotTargetMapEditors", "usage" => 6},
              ],
              "methods" => [
                {
                  "name"        => "verify_and_build",
                  "return_type" => 0,
                  "args"        => [] of Hash(String, String | Int32),
                },
                {
                  "name"        => "verify_and_build",
                  "return_type" => 0,
                  "args"        => [] of Hash(String, String | Int32),
                },
                {
                  "name"              => "configure_editor",
                  "return_type"       => 2,
                  "return_class_name" => "FuncGodotFGDFile.FuncGodotTargetMapEditors",
                  "args"              => [
                    {"name" => "alias", "type" => 4, "class_name" => ""},
                    {"name" => "mode", "type" => 2, "class_name" => "FuncGodotFGDFile.FuncGodotTargetMapEditors"},
                  ],
                },
              ],
              "signals" => [] of Hash(String, String),
            },
            {
              "name"           => "BuildTestScript",
              "inherits"       => "SceneTree",
              "path"           => "res://scripts/build_test.gd",
              "has_class_name" => false,
              "properties"     => [] of Hash(String, String | Int32),
              "methods"        => [] of Hash(String, String | Int32),
              "signals"        => [] of Hash(String, String),
            },
          ],
          "plugin_classes" => [] of Hash(String, String),
        }

        File.write(out_json, payload.to_pretty_json)
        rc = Lapis::Commands::Bind::Project.generate_wrappers_from_json(dir, out_json, out_dir, include_addons: true)
        rc.should eq(0)

        # CLI script inheriting SceneTree without class_name should be excluded
        File.exists?(out_dir.join("build_test_script.cr")).should be_false

        wrapper_path = out_dir.join("func_godot_map_like.cr")
        File.exists?(wrapper_path).should be_true
        code = File.read(wrapper_path)

        # Group/category pseudo-properties with type 0 or spaces should not be emitted
        code.should_not contain("def map :")
        code.should_not contain("build_flags")

        # Valid property should be emitted
        code.should contain("def local_map_file : String")

        # Property colliding with method `verify_and_build` should only emit the method once
        code.scan(/def verify_and_build\b/).size.should eq(1)

        # Enum with dotted class_name and type 2 should resolve to Int64, not Godot::Object?
        code.should contain("def target_editor : Int64")
        code.should contain("def configure_editor(alias_arg : String, mode : Int64) : Int64")
      end
    end
  end

  describe "build manifest up-to-date detection" do
    it "detects unchanged Crystal sources and invalidates when sources or flags change" do
      LapisSpecHelper.with_temp_dir("build_manifest_test") do |dir|
        src_dir = dir.join("src")
        bin_dir = dir.join("bin")
        FileUtils.mkdir_p(src_dir)
        FileUtils.mkdir_p(bin_dir)

        main_cr = src_dir.join("main.cr")
        out_dll = bin_dir.join("game.dll")
        File.write(main_cr, "puts 1\n")
        File.write(out_dll, "dummy_binary")

        args_v1 = ["build", "src/main.cr", "-o", "bin/game.dll"]
        Lapis::Commands::Build.binary_up_to_date?(dir, main_cr, out_dll, args_v1, "lib").should be_false

        Lapis::Commands::Build.save_build_manifest(dir, main_cr, out_dll, args_v1, "lib")
        Lapis::Commands::Build.binary_up_to_date?(dir, main_cr, out_dll, args_v1, "lib").should be_true

        # Changing compiler flags invalidates manifest
        args_v2 = ["build", "src/main.cr", "-o", "bin/game.dll", "--release"]
        Lapis::Commands::Build.binary_up_to_date?(dir, main_cr, out_dll, args_v2, "lib").should be_false

        # Modifying source file invalidates manifest
        File.write(main_cr, "puts 222\n")
        Lapis::Commands::Build.binary_up_to_date?(dir, main_cr, out_dll, args_v1, "lib").should be_false
      end
    end
  end

  describe "recursive shard symlink cleanup" do
    it "purges self-referential lib/<shard>/lib symlinks and junctions while preserving real directories" do
      LapisSpecHelper.with_temp_dir("recursive_shard_symlink_test") do |dir|
        lib_dir = dir.join("lib")
        shard_a = lib_dir.join("alpha")
        shard_b = lib_dir.join("beta")
        real_nested = shard_b.join("lib")
        FileUtils.mkdir_p(shard_a.join("src"))
        FileUtils.mkdir_p(real_nested)
        File.write(shard_a.join("src/alpha.cr"), "module Alpha; end\n")
        File.write(real_nested.join("keep.txt"), "real nested file\n")

        recursive_link = shard_a.join("lib")
        shard_c = lib_dir.join("gamma")
        FileUtils.mkdir_p(shard_c.join("src"))
        recursive_symlink = shard_c.join("lib")
        expected_purged = 1
        {% if flag?(:win32) %}
          Process.run("cmd", ["/c", "mklink", "/J", recursive_link.to_s, lib_dir.to_s]).success?.should be_true
          begin
            File.symlink("..", recursive_symlink.to_s)
            expected_purged = 2
          rescue
          end
        {% else %}
          File.symlink("..", recursive_link.to_s)
        {% end %}

        File.info?(recursive_link, follow_symlinks: false).should_not be_nil

        purged = Lapis::Commands::Sync.purge_recursive_shard_symlinks(dir)
        purged.should eq(expected_purged)
        File.info?(recursive_link, follow_symlinks: false).should be_nil
        File.info?(recursive_symlink, follow_symlinks: false).should be_nil

        # Parent lib/ and real non-reparse nested directory remain untouched
        File.exists?(shard_a.join("src/alpha.cr")).should be_true
        File.exists?(real_nested.join("keep.txt")).should be_true
      end
    end
  end
end
