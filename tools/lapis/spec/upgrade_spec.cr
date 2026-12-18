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
      File.write(addon_proj.join("shard.yml"), "name: sample_fx\nversion: 0.1.0\ndependencies:\n  lapis:\n    github: sol-vin/lapis\n    branch: 4.8-rc1\n")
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

      # Verify shard.yml kept remote github: sol-vin/lapis updated to branch: 4.8-stable
      shard_after = File.read(addon_proj.join("shard.yml"))
      shard_after.should contain("github: sol-vin/lapis")
      shard_after.should contain("branch: 4.8-stable")
      shard_after.should_not contain("branch: 4.8-rc1")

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

  it "preserves branch, tag, and path fields on sibling dependencies and addons in multi-shard projects" do
    LapisSpecHelper.with_temp_dir("upgrade_multishard_test") do |dir|
      proj_dir = dir.join("seven_day_fps")
      FileUtils.mkdir_p(proj_dir.join("src"))
      File.write(proj_dir.join("project.godot"), "config_version=5\n[application]\nconfig/name=\"7DFPS\"\n")

      multi_shard = <<-YAML
name: seven_day_fps
version: 0.1.0

dependencies:
  lapis:
    github: sol-vin/lapis
    branch: 4.8-beta5
  diorite:
    github: sol-vin/diorite
    branch: main
  crshader:
    github: sol-vin/crshader
    tag: v0.2.0
  succ_cr:
    path: ./addons/succ_cr

addons:
  diorite:
    github: sol-vin/diorite
    branch: main
  crshader:
    github: sol-vin/crshader
    tag: v0.2.0
  succ_cr:
    path: ./addons/succ_cr

targets:
  game:
    main: src/main.cr
YAML

      # 1. Test --keep-remote-shard updates ONLY lapis's branch to EMBEDDED_GODOT_VERSION
      File.write(proj_dir.join("shard.yml"), multi_shard)
      res_remote = LapisSpecHelper.run_lapis(["upgrade", "--keep-remote-shard", "-p", proj_dir.to_s], chdir: dir)
      res_remote.success?.should be_true, "upgrade --keep-remote-shard failed:\n#{res_remote.all_output}"

      remote_after = File.read(proj_dir.join("shard.yml")).gsub("\r\n", "\n")
      remote_after.should contain("github: sol-vin/lapis\n    branch: #{Lapis::Core::GodotFinder::EMBEDDED_GODOT_VERSION}")
      remote_after.should_not contain("4.8-beta5")
      remote_after.should contain("diorite:\n    github: sol-vin/diorite\n    branch: main")
      remote_after.should contain("crshader:\n    github: sol-vin/crshader\n    tag: v0.2.0")
      remote_after.should contain("succ_cr:\n    path: ./addons/succ_cr")
      remote_after.scan(/branch:\s*main/).size.should eq(2)
      remote_after.scan(/tag:\s*v0\.2\.0/).size.should eq(2)

      # 2. Test default embedded migration rewrites ONLY lapis to path: lib/lapis while preserving all sibling shards & addons
      res_embedded = LapisSpecHelper.run_lapis(["upgrade", "-p", proj_dir.to_s], chdir: dir)
      res_embedded.success?.should be_true, "upgrade embedded failed:\n#{res_embedded.all_output}"

      emb_after = File.read(proj_dir.join("shard.yml")).gsub("\r\n", "\n")
      emb_after.should contain("lapis:\n    path: lib/lapis")
      emb_after.should_not contain("github: sol-vin/lapis")
      emb_after.should contain("diorite:\n    github: sol-vin/diorite\n    branch: main")
      emb_after.should contain("crshader:\n    github: sol-vin/crshader\n    tag: v0.2.0")
      emb_after.should contain("succ_cr:\n    path: ./addons/succ_cr")
      emb_after.scan(/branch:\s*main/).size.should eq(2)
      emb_after.scan(/tag:\s*v0\.2\.0/).size.should eq(2)
    end
  end

  it "stages runtime bridge binaries into bin/ and addons/crystal_integration/bin/ on fresh clones via -p and compiles game" do
    LapisSpecHelper.with_temp_dir("upgrade_fresh_clone_test") do |dir|
      outside_cwd = dir.join("unrelated_cwd")
      proj_dir = dir.join("fresh_cloned_game")
      FileUtils.mkdir_p(outside_cwd)
      FileUtils.mkdir_p(proj_dir.join("src"))

      File.write(proj_dir.join("project.godot"), "config_version=5\n[application]\nconfig/name=\"Fresh Clone\"\n")
      File.write(proj_dir.join("shard.yml"), <<-YAML
name: fresh_cloned_game
version: 0.1.0
dependencies:
  lapis:
    github: sol-vin/lapis
    branch: 4.8-stable
targets:
  game:
    main: src/main.cr
YAML
      )
      File.write(proj_dir.join("src/main.cr"), <<-CR
require "lapis"

node FreshUpgradedHero < Node2D do
  def _ready : Void
    Godot.print("Upgraded hero ready")
  end
end
CR
      )

      # Note: neither bin/ nor addons/crystal_integration/bin/ exist before upgrade
      Dir.exists?(proj_dir.join("bin")).should be_false
      Dir.exists?(proj_dir.join("addons/crystal_integration/bin")).should be_false

      res_upg = LapisSpecHelper.run_lapis(["upgrade", "-p", proj_dir.to_s], chdir: outside_cwd)
      res_upg.success?.should be_true, "upgrade -p failed:\n#{res_upg.all_output}"

      bridge_fn = Lapis::Core::Env.bridge_file
      File.exists?(proj_dir.join("bin", bridge_fn)).should be_true
      File.exists?(proj_dir.join("addons/crystal_integration/bin", bridge_fn)).should be_true
      File.exists?(proj_dir.join(".godot/extension_list.cfg")).should be_true
      Dir.exists?(outside_cwd.join("bin")).should be_false

      # Verify the upgraded standalone project compiles cleanly into bin/game.{dll,so,dylib}
      res_build = LapisSpecHelper.run_lapis(["build", "game"], chdir: proj_dir)
      res_build.success?.should be_true, "Building upgraded project failed:\n#{res_build.all_output}"
      File.exists?(proj_dir.join("bin", Lapis::Core::Env.game_file)).should be_true
    end
  end

  it "guards against downgrading a newer lib/lapis without --force and unlinks symlinks/junctions safely" do
    LapisSpecHelper.with_temp_dir("upgrade_downgrade_and_symlink_test") do |dir|
      # 1. Downgrade guard on real lib/lapis directory
      proj_newer = dir.join("newer_proj")
      FileUtils.mkdir_p(proj_newer.join("lib/lapis/src"))
      File.write(proj_newer.join("project.godot"), "config_version=5\n")
      File.write(proj_newer.join("shard.yml"), "name: newer_proj\nversion: 0.1.0\ndependencies:\n  lapis:\n    path: lib/lapis\n")
      File.write(proj_newer.join("lib/lapis/shard.yml"), "name: lapis\nversion: 99.88.77\n")
      File.write(proj_newer.join("lib/lapis/src/sentinel.cr"), "# newer sentinel\n")

      res_no_force = LapisSpecHelper.run_lapis(["upgrade", "-p", proj_newer.to_s], chdir: dir)
      res_no_force.success?.should be_true
      File.read(proj_newer.join("lib/lapis/shard.yml")).should contain("99.88.77")
      File.exists?(proj_newer.join("lib/lapis/src/sentinel.cr")).should be_true

      # With --force, refreshes lib/lapis to running CLI version
      res_forced = LapisSpecHelper.run_lapis(["upgrade", "--force", "-p", proj_newer.to_s], chdir: dir)
      res_forced.success?.should be_true
      File.read(proj_newer.join("lib/lapis/shard.yml")).should contain(Lapis::VERSION)
      File.exists?(proj_newer.join("lib/lapis/src/lapis.cr")).should be_true

      # 2. Symlink / NTFS junction at lib/lapis must be unlinked, never written through
      external_target = dir.join("external_checkout")
      FileUtils.mkdir_p(external_target.join("src"))
      File.write(external_target.join("shard.yml"), "name: lapis\nversion: 99.88.77\n")
      File.write(external_target.join("src/do_not_touch.cr"), "EXTERNAL_UNTOUCHED")

      proj_linked = dir.join("linked_proj")
      FileUtils.mkdir_p(proj_linked.join("lib"))
      File.write(proj_linked.join("project.godot"), "config_version=5\n")
      File.write(proj_linked.join("shard.yml"), "name: linked_proj\nversion: 0.1.0\ndependencies:\n  lapis:\n    path: lib/lapis\n")

      linked_lapis = proj_linked.join("lib", "lapis")
      {% if flag?(:win32) %}
        Process.run("cmd.exe", ["/c", "mklink", "/J", linked_lapis.to_s.gsub('/', '\\'), external_target.to_s.gsub('/', '\\')]).success?.should be_true
      {% else %}
        File.symlink(external_target.to_s, linked_lapis.to_s)
      {% end %}

      res_link = LapisSpecHelper.run_lapis(["upgrade", "-p", proj_linked.to_s], chdir: dir)
      res_link.success?.should be_true

      Lapis::Core::WorkspaceRelocator.reparse_point_or_symlink?(linked_lapis).should be_false
      File.exists?(linked_lapis.join("src/lapis.cr")).should be_true
      File.read(external_target.join("src/do_not_touch.cr")).should eq("EXTERNAL_UNTOUCHED")
      File.exists?(external_target.join("src/lapis.cr")).should be_false
    end
  end

  it "purges stale nested addons/*/lib/lapis, preserves crystal_integration libs, syncs runtime DLLs under --keep-remote-shard, and avoids double-rebuild" do
    LapisSpecHelper.with_temp_dir("upgrade_nested_addons_7dfps_test") do |dir|
      proj_dir = dir.join("seven_day_fps_2026")
      FileUtils.mkdir_p(proj_dir.join("src"))
      FileUtils.mkdir_p(proj_dir.join("addons/crystal_integration/lib/windows"))
      FileUtils.mkdir_p(proj_dir.join("addons/solvin-trenchbroom/lib/lapis/src"))
      FileUtils.mkdir_p(proj_dir.join("addons/succ_cr/lib/lapis/src"))
      FileUtils.mkdir_p(proj_dir.join("addons/succ_cr/src"))

      File.write(proj_dir.join("project.godot"), "config_version=5\n[application]\nconfig/name=\"7DFPS\"\n")
      File.write(proj_dir.join("addons/crystal_integration/lib/windows/sentinel_keep.lib"), "SENTINEL_GC_LIB_MUST_SURVIVE")

      File.write(proj_dir.join("shard.yml"), <<-YAML
name: seven_day_fps_2026
version: 0.1.0
dependencies:
  lapis:
    github: sol-vin/lapis
    branch: 4.8-rc1
  succ_cr:
    path: ./addons/succ_cr
  solvin-trenchbroom:
    path: ./addons/solvin-trenchbroom
targets:
  game:
    main: src/main.cr
YAML
      )

      # Seed stale v0.7.4 nested lib/lapis folders (with poisoned syntax that would fail compilation if shadowed)
      ["solvin-trenchbroom", "succ_cr"].each do |aname|
        adir = proj_dir.join("addons", aname)
        File.write(adir.join("shard.yml"), "name: #{aname}\nversion: 0.1.0\ndependencies:\n  lapis:\n    github: sol-vin/lapis\n    branch: 4.8-rc1\n")
        File.write(adir.join("shard.lock"), "version: 2.0\nshards:\n  lapis:\n    version: 0.7.4\n")
        File.write(adir.join("lib/lapis/shard.yml"), "name: lapis\nversion: 0.7.4\n")
        File.write(adir.join("lib/lapis/src/lapis.cr"), "STALE_NESTED_LAPIS_SYNTAX_ERROR @@@\n")
      end

      File.write(proj_dir.join("addons/succ_cr/succ_cr.gdextension"), <<-GDEXT
[configuration]
entry_symbol = "crystal_library_init"
compatibility_minimum = "4.1"
reloadable = true

[libraries]
windows.debug.x86_64 = "res://addons/succ_cr/bin/crystal_bridge.dll"
linux.debug.x86_64 = "res://addons/succ_cr/bin/crystal_bridge.so"
macos.debug = "res://addons/succ_cr/bin/crystal_bridge.dylib"
GDEXT
      )

      File.write(proj_dir.join("addons/succ_cr/src/main.cr"), <<-CR
require "lapis"

node SuccNestedProbe < Node3D do
  def _ready : Void
  end
end
CR
      )

      # 1. Run upgrade with --keep-remote-shard (and --no-shards for deterministic offline test)
      res_upg = LapisSpecHelper.run_lapis(["upgrade", "--keep-remote-shard", "--no-shards", "-p", proj_dir.to_s], chdir: dir)
      res_upg.success?.should be_true, "upgrade --keep-remote-shard failed:\n#{res_upg.all_output}"

      # Stale nested lib/lapis and shard.lock removed; nested shard.yml branch aligned; crystal_integration/lib/windows/gc.lib untouched
      Dir.exists?(proj_dir.join("addons/solvin-trenchbroom/lib/lapis")).should be_false
      Dir.exists?(proj_dir.join("addons/succ_cr/lib/lapis")).should be_false
      File.exists?(proj_dir.join("addons/succ_cr/shard.lock")).should be_false
      File.read(proj_dir.join("addons/succ_cr/shard.yml")).should contain("branch: #{Lapis::Core::GodotFinder::EMBEDDED_GODOT_VERSION}")
      File.read(proj_dir.join("addons/crystal_integration/lib/windows/sentinel_keep.lib")).should eq("SENTINEL_GC_LIB_MUST_SURVIVE")

      # Runtime binaries ARE staged even under --keep-remote-shard, without extracting root lib/lapis
      bridge_fn = Lapis::Core::Env.bridge_file
      File.exists?(proj_dir.join("bin", bridge_fn)).should be_true
      File.exists?(proj_dir.join("addons/crystal_integration/bin", bridge_fn)).should be_true
      File.exists?(proj_dir.join("addons/succ_cr/bin", bridge_fn)).should be_true
      Dir.exists?(proj_dir.join("lib/lapis")).should be_false

      # 2. Verify `lapis clean -p <proj_dir>` also purges re-seeded nested addons/*/lib/lapis while preserving crystal_integration/lib/windows/gc.lib
      FileUtils.mkdir_p(proj_dir.join("addons/succ_cr/lib/lapis/src"))
      File.write(proj_dir.join("addons/succ_cr/lib/lapis/shard.yml"), "name: lapis\nversion: 0.7.4\n")
      res_clean = LapisSpecHelper.run_lapis(["clean", "-p", proj_dir.to_s], chdir: dir)
      res_clean.success?.should be_true, "clean -p failed:\n#{res_clean.all_output}"
      Dir.exists?(proj_dir.join("addons/succ_cr/lib/lapis")).should be_false
      File.read(proj_dir.join("addons/crystal_integration/lib/windows/sentinel_keep.lib")).should eq("SENTINEL_GC_LIB_MUST_SURVIVE")

      # 3. Verify Deps.run('-t addons/succ_cr/bin --addon') does NOT re-extract addons/succ_cr/lib/lapis
      res_deps = LapisSpecHelper.run_lapis(["deps", "-t", proj_dir.join("addons/succ_cr/bin").to_s, "--addon"], chdir: proj_dir)
      res_deps.success?.should be_true
      Dir.exists?(proj_dir.join("addons/succ_cr/lib/lapis")).should be_false

      # 4. Seed root lib/lapis (simulating shards update), compile nested addon, and verify second build is a 0.0s cache hit (zero double-rebuild)
      Lapis::Core::BakedFileSystem.extract_engine_lib(proj_dir.join("lib/lapis"), overwrite: true)
      res_b1 = LapisSpecHelper.run_lapis(["build", "addons", "-p", proj_dir.to_s], chdir: proj_dir)
      res_b1.success?.should be_true, "First addon build failed:\n#{res_b1.all_output}"
      Dir.exists?(proj_dir.join("addons/succ_cr/lib/lapis")).should be_false
      File.exists?(proj_dir.join("addons/succ_cr/bin", "succ_cr.#{Lapis::Core::Env.dll_ext}")).should be_true

      res_b2 = LapisSpecHelper.run_lapis(["build", "addons", "-p", proj_dir.to_s], chdir: proj_dir)
      res_b2.success?.should be_true, "Second addon build failed:\n#{res_b2.all_output}"
      res_b2.all_output.should contain("is up to date")
    end
  end

  it "normalizes CRLF-only git diffs and fast-forwards on 'lapis upgrade --pull' while preserving real local edits" do
    if Process.find_executable("git")
      LapisSpecHelper.with_temp_dir("upgrade_git_pull_crlf_test") do |dir|
        origin_dir = dir.join("origin.git")
        seed_dir = dir.join("seed")
        clone_dir = dir.join("clone_proj")

        Process.run("git", ["init", "--bare", origin_dir.to_s]).success?.should be_true
        Process.run("git", ["clone", origin_dir.to_s, seed_dir.to_s]).success?.should be_true
        [
          ["config", "user.email", "spec@lapis.dev"],
          ["config", "user.name", "Lapis Spec"],
          ["config", "core.autocrlf", "false"],
        ].each { |cfg| Process.run("git", cfg, chdir: seed_dir.to_s).success?.should be_true }

        File.write(seed_dir.join("project.godot"), "config_version=5\n[application]\nconfig/name=\"PullTest\"\n")
        File.write(seed_dir.join("icon.svg.import"), "[remap]\nimporter=\"texture\"\ntype=\"CompressedTexture2D\"\n")
        File.write(seed_dir.join("shard.yml"), "name: pull_test\nversion: 0.1.0\ndependencies:\n  lapis:\n    github: sol-vin/lapis\n    branch: 4.8-stable\n")
        Process.run("git", ["add", "."], chdir: seed_dir.to_s).success?.should be_true
        Process.run("git", ["commit", "-m", "initial"], chdir: seed_dir.to_s).success?.should be_true
        Process.run("git", ["push", "-u", "origin", "HEAD"], chdir: seed_dir.to_s).success?.should be_true

        Process.run("git", ["clone", origin_dir.to_s, clone_dir.to_s]).success?.should be_true
        Process.run("git", ["config", "core.autocrlf", "false"], chdir: clone_dir.to_s).success?.should be_true

        # Push an upstream commit modifying icon.svg.import and adding upstream_marker.txt
        File.write(seed_dir.join("icon.svg.import"), "[remap]\nimporter=\"texture\"\ntype=\"CompressedTexture2D\"\nuid=\"uid://updated\"\n")
        File.write(seed_dir.join("upstream_marker.txt"), "UPSTREAM_V2")
        Process.run("git", ["add", "."], chdir: seed_dir.to_s).success?.should be_true
        Process.run("git", ["commit", "-m", "upstream v2"], chdir: seed_dir.to_s).success?.should be_true
        Process.run("git", ["push"], chdir: seed_dir.to_s).success?.should be_true

        # Introduce pure LF -> CRLF noise in clone_dir/icon.svg.import (dirty git status, 0 non-EOL diff lines)
        File.write(clone_dir.join("icon.svg.import"), "[remap]\r\nimporter=\"texture\"\r\ntype=\"CompressedTexture2D\"\r\n")

        res_pull = LapisSpecHelper.run_lapis(["upgrade", "--keep-remote-shard", "--no-shards", "--pull", "-p", clone_dir.to_s], chdir: dir)
        res_pull.success?.should be_true, "upgrade --pull failed on CRLF noise:\n#{res_pull.all_output}"
        File.exists?(clone_dir.join("upstream_marker.txt")).should be_true
        File.read(clone_dir.join("upstream_marker.txt")).should eq("UPSTREAM_V2")

        # Now push conflicting v3 upstream while writing a REAL uncommitted edit in clone_dir: must NOT discard real user work!
        File.write(seed_dir.join("icon.svg.import"), "[remap]\nimporter=\"texture\"\nuid=\"uid://v3\"\n")
        Process.run("git", ["add", "."], chdir: seed_dir.to_s).success?.should be_true
        Process.run("git", ["commit", "-m", "upstream v3"], chdir: seed_dir.to_s).success?.should be_true
        Process.run("git", ["push"], chdir: seed_dir.to_s).success?.should be_true

        File.write(clone_dir.join("icon.svg.import"), "USER_REAL_UNCOMMITTED_EDIT\n")
        res_dirty = LapisSpecHelper.run_lapis(["upgrade", "--keep-remote-shard", "--no-shards", "--pull", "-p", clone_dir.to_s], chdir: dir)
        res_dirty.success?.should be_false
        File.read(clone_dir.join("icon.svg.import")).should eq("USER_REAL_UNCOMMITTED_EDIT\n")
      end
    end
  end
end
