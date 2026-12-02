require "./spec_helper"

describe "Lapis Upgrade" do
  it "upgrades an existing project from remote git dependency to embedded path" do
    LapisSpecHelper.with_temp_dir("upgrade_test") do |dir|
      proj_dir = dir.join("legacy_game")
      FileUtils.mkdir_p(proj_dir.join("src"))
      FileUtils.mkdir_p(proj_dir.join("addons/crystal_integration"))

      # 1. Setup legacy project files (with custom user boot splash that must NOT be modified!)
      File.write(proj_dir.join("logo.png"), "USER_IN_PLACE_LOGO")
      File.write(proj_dir.join("project.godot"), <<-GODOT
; Engine configuration file.
config_version=5

[application]
config/name="Legacy Game"
config/features=PackedStringArray("4.8")
boot_splash/image="res://user_splash.png"
GODOT
      )

      File.write(proj_dir.join("shard.yml"), <<-YAML
name: legacy_game
version: 0.1.0

dependencies:
  lapis:
    github: sol-vin/lapis
    tag: 4.8-rc1

targets:
  game:
    main: src/main.cr
YAML
      )

      File.write(proj_dir.join("src/main.cr"), <<-CR
require "lapis"

node LegacyGame < Node3D do
  def _ready : Void
    Godot.print("Legacy Game ready")
  end
end
CR
      )

      # 2. Run lapis upgrade
      res = LapisSpecHelper.run_lapis(["upgrade", "-p", proj_dir.to_s])
      res.success?.should be_true

      # 3. Verify shard.yml was migrated
      shard_content = File.read(proj_dir.join("shard.yml"))
      shard_content.should contain("path: lib/lapis")
      shard_content.should_not contain("github: sol-vin/lapis")

      # 4. Verify embedded engine library was extracted
      File.exists?(proj_dir.join("lib/lapis/src/lapis.cr")).should be_true
      File.exists?(proj_dir.join("lib/lapis/src/libgodot.cr")).should be_true
      File.exists?(proj_dir.join("lib/lapis/shard.yml")).should be_true
      File.exists?(proj_dir.join("lib/lapis/.gdignore")).should be_true

      # 5. Verify addon manifests refreshed and user boot splash / logo.png preserved untouched
      File.exists?(proj_dir.join("addons/crystal_integration/crystal.gdextension")).should be_true
      File.exists?(proj_dir.join("addons/crystal_integration/plugin.cfg")).should be_true
      upgraded_cfg = File.read(proj_dir.join("project.godot"))
      upgraded_cfg.should contain("boot_splash/image=\"res://user_splash.png\"")
      upgraded_cfg.should_not contain("boot_splash/image=\"res://logo.png\"")
      File.read(proj_dir.join("logo.png")).should eq("USER_IN_PLACE_LOGO")

      # 6. Verify export_presets.cfg gained both Android and Web presets idempotently
      presets = File.read(proj_dir.join("export_presets.cfg"))
      presets.should contain("platform=\"Android\"")
      presets.should contain("architectures/arm64-v8a=true")
      presets.should contain("architectures/x86_64=true")
      presets.should contain("platform=\"Web\"")
      presets.should contain("variant/extensions_support=true")
    end
  end

  it "idempotently backfills Android (including android.editor.*) and WebAssembly targets on standalone addons" do
    LapisSpecHelper.with_temp_dir("upgrade_addon_test") do |dir|
      addon_proj = dir.join("sample_fx")
      FileUtils.mkdir_p(addon_proj.join("addons/sample_fx"))
      FileUtils.mkdir_p(addon_proj.join("addons/crystal_integration"))
      FileUtils.mkdir_p(addon_proj.join("src"))

      File.write(addon_proj.join("project.godot"), "config_version=5\n[application]\nconfig/name=\"SampleFX\"\n")
      File.write(addon_proj.join("shard.yml"), "name: sample_fx\nversion: 0.1.0\ndependencies:\n  lapis:\n    github: sol-vin/lapis\n    branch: 4.8-rc1_wasm\n")
      File.write(addon_proj.join("Makefile"), "all:\n\t@echo ok\n")
      File.write(addon_proj.join("addons/sample_fx/sample_fx.gdextension"), <<-GDEXT)
[configuration]
entry_symbol = "crystal_library_init"
compatibility_minimum = "4.1"
reloadable = true

[libraries]
windows.debug.x86_64 = "res://addons/sample_fx/bin/crystal_bridge.dll"
linux.debug.x86_64 = "res://addons/sample_fx/bin/crystal_bridge.so"
macos.debug = "res://addons/sample_fx/bin/crystal_bridge.dylib"

[dependencies]
macos.debug = { "res://addons/sample_fx/bin/game.dylib": "" }
GDEXT

      res = LapisSpecHelper.run_lapis(["upgrade", "--keep-remote-shard", "--workflows", "-p", addon_proj.to_s])
      res.success?.should be_true

      # Verify shard.yml kept remote github: sol-vin/lapis updated to branch: 4.8-rc1
      shard_after = File.read(addon_proj.join("shard.yml"))
      shard_after.should contain("github: sol-vin/lapis")
      shard_after.should contain("branch: 4.8-rc1")
      shard_after.should_not contain("4.8-rc1_wasm")

      # Verify .gdextension gained Android + Web entries before [dependencies]
      gdext_after = File.read(addon_proj.join("addons/sample_fx/sample_fx.gdextension"))
      gdext_after.should contain("android.editor.arm64 = \"res://addons/sample_fx/bin/android/arm64-v8a/libgame.so\"")
      gdext_after.should contain("android.release.x86_64 = \"res://addons/sample_fx/bin/android/x86_64/libgame.so\"")
      gdext_after.should contain("web.release.wasm32 = \"res://addons/sample_fx/bin/web/game.wasm\"")
      gdext_after.should contain("web.release.threads.wasm32 = \"res://addons/sample_fx/bin/web/game.wasm\"")

      # Second pass must be 100% idempotent
      res2 = LapisSpecHelper.run_lapis(["upgrade", "--keep-remote-shard", "-p", addon_proj.to_s])
      res2.success?.should be_true
      File.read(addon_proj.join("addons/sample_fx/sample_fx.gdextension")).should eq(gdext_after)

      # Verify Makefile and multiplatform CI/Release workflows were generated
      mk_after = File.read(addon_proj.join("Makefile"))
      mk_after.should contain("build web")
      mk_after.should contain("build android")
      File.exists?(addon_proj.join(".github/workflows/ci.yml")).should be_true
      File.exists?(addon_proj.join(".github/workflows/release.yml")).should be_true
      File.read(addon_proj.join(".github/workflows/ci.yml")).should contain("setup-lapis-android")
    end
  end
end
