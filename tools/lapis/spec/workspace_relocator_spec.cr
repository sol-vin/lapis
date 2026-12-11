require "./spec_helper"

private def create_test_dir_link(link_path : Path, target_path : Path) : Bool
  begin
    File.symlink(target_path.to_s, link_path.to_s)
    return true
  rescue
    {% if flag?(:windows) %}
      res = Process.run("cmd.exe", ["/c", "mklink", "/J", link_path.to_s, target_path.to_s],
        output: Process::Redirect::Close, error: Process::Redirect::Close)
      return res.success?
    {% else %}
      return false
    {% end %}
  end
end

describe Lapis::Core::WorkspaceRelocator do
  describe ".normalize_root" do
    it "normalizes slashes and trailing separators consistently" do
      {% if flag?(:windows) %}
        Lapis::Core::WorkspaceRelocator.normalize_root("C:\\Users\\sol.vin\\github\\lsdjam_2026\\")
          .should eq("c:/users/sol.vin/github/lsdjam_2026")
        Lapis::Core::WorkspaceRelocator.normalize_root("Z:/projects/lsdjam_2026/")
          .should eq("z:/projects/lsdjam_2026")
      {% else %}
        Lapis::Core::WorkspaceRelocator.normalize_root("/mnt/z/projects/lsdjam_2026/")
          .should eq("/mnt/z/projects/lsdjam_2026")
      {% end %}
    end
  end

  describe "C:/ laptop to Z:/ network drive relocation healing" do
    it "detects dead symlinks, recursive shard links, foreign roots, stale metadata, and rematerializes everything cleanly" do
      LapisSpecHelper.with_temp_dir("workspace_reloc_spec") do |tmp|
        proj_dir = tmp.join("lsdjam_2026")
        ghost_laptop_root = tmp.join("ghost_c_drive_laptop", "lsdjam_2026")
        ghost_addon_target = ghost_laptop_root.join("addons", "succ_cr")

        # 1. Scaffold local project on "Z:/" (simulated by proj_dir) with local path: addon in addons/succ_cr
        FileUtils.mkdir_p(proj_dir.join("src"))
        FileUtils.mkdir_p(proj_dir.join("addons/succ_cr/src"))
        FileUtils.mkdir_p(proj_dir.join("lib/lapis/src"))
        FileUtils.mkdir_p(proj_dir.join("bin"))
        FileUtils.mkdir_p(proj_dir.join(".godot/editor"))
        FileUtils.mkdir_p(proj_dir.join(".godot/lapis_android/arm64-v8a/cache/C-Users-laptop-github-lsdjam_2026-src-main.cr"))
        FileUtils.mkdir_p(proj_dir.join(".godot/lapis_android/arm64-v8a/cache/stdlib_vfs"))
        FileUtils.mkdir_p(proj_dir.join(".vscode"))

        File.write(proj_dir.join("project.godot"), "[application]\nconfig/name=\"lsdjam_2026\"\n")
        File.write(proj_dir.join("godot#{Lapis::Core::Env.exe_ext}"), "stub")
        File.write(proj_dir.join("src/main.cr"), "require \"succ_cr\"\n")
        File.write(proj_dir.join("addons/succ_cr/shard.yml"), "name: succ_cr\nversion: 0.1.22\n")
        File.write(proj_dir.join("addons/succ_cr/src/main.cr"), "require \"../spec/editor/**\"\nmodule SuccCr\n  VERSION = \"0.1.22\"\nend\n")
        File.write(proj_dir.join("shard.yml"), <<-YAML)
name: lsdjam_2026
version: 0.1.0
dependencies:
  succ_cr:
    path: ./addons/succ_cr
YAML

        # 2. Create a genuine dangling directory link at lib/succ_cr (simulating laptop C:/ symlink viewed from Z:/)
        FileUtils.mkdir_p(ghost_addon_target)
        created_dead = create_test_dir_link(proj_dir.join("lib/succ_cr"), ghost_addon_target)
        created_dead.should be_true
        FileUtils.rm_rf(tmp.join("ghost_c_drive_laptop"))

        Lapis::Core::WorkspaceRelocator.reparse_point_or_symlink?(proj_dir.join("lib/succ_cr")).should be_true
        Dir.exists?(proj_dir.join("lib/succ_cr")).should be_false

        # 3. Create recursive lib/lapis/lib -> .. link
        create_test_dir_link(proj_dir.join("lib/lapis/lib"), proj_dir.join("lib")).should be_true
        Lapis::Core::WorkspaceRelocator.reparse_point_or_symlink?(proj_dir.join("lib/lapis/lib")).should be_true

        # 4. Seed laptop-host stamp, build manifest, Godot project_metadata.cfg, and VS Code settings
        File.write(proj_dir.join(".godot/.lapis_workspace.json"), %({"version":1,"workspace_root":"c:/users/laptop/github/lsdjam_2026","updated_at":1}))
        game_bin = proj_dir.join("bin", Lapis::Core::Env.game_file)
        File.write(game_bin, "compiled_on_laptop")
        File.write(proj_dir.join("bin", ".lapis_build_#{Lapis::Core::Env.game_file}.json"),
          %({"version":2,"output":"#{Lapis::Core::Env.game_file}","digest":"abc123","workspace_root":"c:/users/laptop/github/lsdjam_2026","mtime":1}))
        shadow_dll = proj_dir.join("bin/game.dll_loaded_99999_12345.dll")
        File.write(shadow_dll, "stale_shadow")

        File.write(proj_dir.join(".godot/editor/project_metadata.cfg"), <<-CFG)
[show_files_panel]

ScriptEditor=true

[editor_metadata]

executable_path="C:/Users/laptop/github/lsdjam_2026/godot#{Lapis::Core::Env.exe_ext}"

[recent_files]

scenes=["res://scenes/main.tscn"]
CFG

        File.write(proj_dir.join(".vscode/settings.json"), %({"crystal-lang.server": "C:/Users/laptop/github/lapis/bin/crystalline.exe"}))
        File.write(proj_dir.join(".vscode/tasks.json"), %({"version":"2.0.0","tasks":[{"label":"Build","command":"C:/Users/laptop/github/lapis/bin/lapis.exe build game"}]}))

        # 5. Audit must flag every category
        report = Lapis::Core::WorkspaceRelocator.audit(proj_dir)
        report.clean?.should be_false
        report.relocated.should be_true
        report.needs_rebuild?.should be_true
        report.previous_root.should eq("c:/users/laptop/github/lsdjam_2026")
        report.link_issues.size.should eq(2)
        report.stale_build_manifests.size.should eq(1)
        report.stale_metadata_files.size.should eq(1)
        report.stale_ide_files.size.should eq(2)
        report.stale_cross_caches.size.should eq(1)

        # ShardManager must treat broken lib/succ_cr link as NOT installed prior to healing
        deps_before = Lapis::Commands::ShardManager.read_dependencies(proj_dir.join("shard.yml"))
        deps_before.find { |d| d.name == "succ_cr" }.not_nil!.installed.should be_false

        # 6. Execute atomic heal!
        healed = Lapis::Core::WorkspaceRelocator.heal!(proj_dir, write_stamp: true)
        healed.relocated.should be_true
        healed.needs_rebuild.should be_true
        healed.links_removed.should eq(2)
        healed.shards_materialized.should be >= 1
        healed.manifests_invalidated.should eq(1)
        healed.metadata_repaired.should be >= 1

        # Verify dead & recursive symlinks are gone and lib/succ_cr is now a real symlink-free directory
        Lapis::Core::WorkspaceRelocator.reparse_point_or_symlink?(proj_dir.join("lib/succ_cr")).should be_false
        Lapis::Core::WorkspaceRelocator.reparse_point_or_symlink?(proj_dir.join("lib/lapis/lib")).should be_false
        Dir.exists?(proj_dir.join("lib/succ_cr/src")).should be_true
        File.exists?(proj_dir.join("lib/succ_cr/src/succ_cr.cr")).should be_true
        File.exists?(proj_dir.join("lib/succ_cr/shard.yml")).should be_true
        File.exists?(proj_dir.join("lib/.gdignore")).should be_true

        # Unguarded spec/editor require in materialized addon entrypoint was sanitized
        File.read(proj_dir.join("lib/succ_cr/src/main.cr")).should contain("# require \"../spec/editor/**\"")

        # project_metadata.cfg updated to relocated godot binary while preserving [recent_files]
        repaired_meta = File.read(proj_dir.join(".godot/editor/project_metadata.cfg"))
        repaired_meta.should_not contain("C:/Users/laptop")
        repaired_meta.should contain(proj_dir.join("godot#{Lapis::Core::Env.exe_ext}").to_s.gsub('\\', '/'))
        repaired_meta.should contain("scenes=[\"res://scenes/main.tscn\"]")

        # VS Code configs sanitized to portable commands
        File.read(proj_dir.join(".vscode/settings.json")).should_not contain("C:/Users/laptop")
        File.read(proj_dir.join(".vscode/tasks.json")).should contain("\"command\": \"lapis build game\"")

        # Stale manifest, shadow DLL, and foreign android cache purged while stdlib_vfs preserved
        File.exists?(proj_dir.join("bin", ".lapis_build_#{Lapis::Core::Env.game_file}.json")).should be_false
        File.exists?(shadow_dll).should be_false
        Dir.exists?(proj_dir.join(".godot/lapis_android/arm64-v8a/cache/C-Users-laptop-github-lsdjam_2026-src-main.cr")).should be_false
        Dir.exists?(proj_dir.join(".godot/lapis_android/arm64-v8a/cache/stdlib_vfs")).should be_true

        # Build up-to-date check now returns false so binary will be rebuilt cleanly
        Lapis::Commands::Build.binary_up_to_date?(game_bin, "abc123", Lapis::Core::WorkspaceRelocator.normalize_root(proj_dir)).should be_false

        # Saving new manifest with current workspace_root makes subsequent audit 100% clean and idempotent
        Lapis::Commands::Build.save_build_manifest(game_bin, "abc123", Lapis::Core::WorkspaceRelocator.normalize_root(proj_dir))
        Lapis::Commands::Build.binary_up_to_date?(game_bin, "abc123", Lapis::Core::WorkspaceRelocator.normalize_root(proj_dir)).should be_true
        Lapis::Commands::Build.binary_up_to_date?(game_bin, "abc123", "c:/other/mount/lsdjam_2026").should be_false

        report_after = Lapis::Core::WorkspaceRelocator.audit(proj_dir)
        report_after.clean?.should be_true
        report_after.relocated.should be_false
        report_after.link_issues.should be_empty
      end
    end

    it "converts live shards-created symlinks in lib/ into portable directories and syncs subsequent addon edits" do
      LapisSpecHelper.with_temp_dir("live_symlink_materialize_spec") do |tmp|
        proj_dir = tmp.join("game_proj")
        addon_dir = proj_dir.join("addons/solvin-proc")
        FileUtils.mkdir_p(addon_dir.join("src"))
        FileUtils.mkdir_p(proj_dir.join("lib"))
        File.write(proj_dir.join("project.godot"), "[application]\nconfig/name=\"game_proj\"\n")
        File.write(addon_dir.join("shard.yml"), "name: solvin-proc\nversion: 0.1.0\n")
        File.write(addon_dir.join("src/solvin-proc.cr"), "module SolvinProc; V = 1; end\n")
        File.write(proj_dir.join("shard.yml"), "name: game_proj\nversion: 0.1.0\ndependencies:\n  solvin-proc:\n    path: ./addons/solvin-proc\n")

        # Simulate `shards install` on laptop creating a live symlink lib/solvin-proc -> C:/.../addons/solvin-proc
        create_test_dir_link(proj_dir.join("lib/solvin-proc"), addon_dir).should be_true
        Lapis::Core::WorkspaceRelocator.reparse_point_or_symlink?(proj_dir.join("lib/solvin-proc")).should be_true

        Lapis::Commands::ShardManager.ensure_dependencies(proj_dir)

        # Symlink is replaced by a real portable directory; original addon_dir is untouched!
        Lapis::Core::WorkspaceRelocator.reparse_point_or_symlink?(proj_dir.join("lib/solvin-proc")).should be_false
        Dir.exists?(addon_dir.join("src")).should be_true
        File.read(proj_dir.join("lib/solvin-proc/src/solvin-proc.cr")).should contain("V = 1")

        # Editing addon source and re-running heal!/materialize updates lib/solvin-proc incrementally
        sleep 15.milliseconds
        File.write(addon_dir.join("src/solvin-proc.cr"), "module SolvinProc; V = 2; end\n")
        Lapis::Core::WorkspaceRelocator.materialize_path_shards!(proj_dir)
        File.read(proj_dir.join("lib/solvin-proc/src/solvin-proc.cr")).should contain("V = 2")
      end
    end
  end

  describe "Lapis::Commands::Editor.preflight_check_and_autofix!" do
    it "audits and autofixes dead root/nested/addon/lib symlinks, restores missing addons, and remaps C:/ targets before launching editor" do
      LapisSpecHelper.with_temp_dir("editor_preflight_autofix_spec") do |tmp|
        proj_dir = tmp.join("lsdjam_2026")
        ghost_laptop = tmp.join("laptop_c_drive", "lsdjam_2026")

        # Scaffold standalone project on Z:/ (simulated by proj_dir)
        FileUtils.mkdir_p(proj_dir.join("src"))
        FileUtils.mkdir_p(proj_dir.join("editor/prefabs"))
        FileUtils.mkdir_p(proj_dir.join("maps"))
        FileUtils.mkdir_p(proj_dir.join("addons/solvin-proc/src"))
        FileUtils.mkdir_p(proj_dir.join("addons/diorite_local/src"))
        FileUtils.mkdir_p(proj_dir.join("lib/lapis/src"))
        FileUtils.mkdir_p(proj_dir.join("lib/crshader/addons/crshader"))
        FileUtils.mkdir_p(proj_dir.join("lib/crshader/src"))
        FileUtils.mkdir_p(proj_dir.join("lib/cradare2/src"))
        FileUtils.mkdir_p(proj_dir.join("lib/opal/src"))
        FileUtils.mkdir_p(proj_dir.join("bin"))

        File.write(proj_dir.join("project.godot"), "[application]\nconfig/name=\"lsdjam_2026\"\n")
        File.write(proj_dir.join("src/main.cr"), "require \"solvin-proc\"\n")
        File.write(proj_dir.join("editor/prefabs/crate.tres"), "[gd_resource]\n")

        # Populate valid engine marker files so ensure_dependencies runs offline without network calls
        Lapis::Core::BakedFileSystem.extract_engine_lib(proj_dir.join("lib/lapis"))
        File.write(proj_dir.join("lib/crshader/src/crshader.cr"), "module CrShader; end\n")
        File.write(proj_dir.join("lib/crshader/addons/crshader/plugin.cfg"), "[plugin]\nname=\"CrShader\"\n")

        File.write(proj_dir.join("addons/diorite_local/shard.yml"), "name: diorite_local\nversion: 0.1.0\n")
        File.write(proj_dir.join("addons/diorite_local/src/diorite_local.cr"), "module DioriteLocal; end\n")

        # Addon with its own nested shard.yml `path:` dependency (`../diorite_local`)
        File.write(proj_dir.join("addons/solvin-proc/shard.yml"), <<-YAML)
name: solvin-proc
version: 0.1.0
dependencies:
  diorite_local:
    path: ../diorite_local
YAML
        File.write(proj_dir.join("addons/solvin-proc/src/solvin-proc.cr"), "module SolvinProc; end\n")

        File.write(proj_dir.join("shard.yml"), <<-YAML)
name: lsdjam_2026
version: 0.1.0
dependencies:
  lapis:
    path: ./lib/lapis
  crshader:
    github: sol-vin/crshader
addons:
  crshader:
    github: sol-vin/crshader
YAML

        # Create ghost laptop targets on C:/ then delete laptop_c_drive so every link is genuinely dead
        FileUtils.mkdir_p(ghost_laptop.join("addons/solvin-proc"))
        FileUtils.mkdir_p(ghost_laptop.join("addons/crshader"))
        FileUtils.mkdir_p(ghost_laptop.join("editor/prefabs"))
        File.write(ghost_laptop.join("godot#{Lapis::Core::Env.exe_ext}"), "laptop_godot")

        # 1. Dead lib/solvin-proc -> laptop C:/.../lsdjam_2026/addons/solvin-proc (NOT even listed in root shard.yml!)
        create_test_dir_link(proj_dir.join("lib/solvin-proc"), ghost_laptop.join("addons/solvin-proc")).should be_true
        # 2. Dead addons/crshader -> laptop C:/.../lsdjam_2026/addons/crshader (should be unlinked & restored from lib/crshader/addons/crshader!)
        create_test_dir_link(proj_dir.join("addons/crshader"), ghost_laptop.join("addons/crshader")).should be_true
        # 3. Dead nested project directory link maps/shared_prefabs -> laptop C:/.../lsdjam_2026/editor/prefabs
        create_test_dir_link(proj_dir.join("maps/shared_prefabs"), ghost_laptop.join("editor/prefabs")).should be_true
        # 4. Dead root godot executable link (if File.symlink supported; fallback to dir link at godot_dead_bin)
        dead_root_node = proj_dir.join("godot#{Lapis::Core::Env.exe_ext}")
        root_link_ok = begin
          File.symlink(ghost_laptop.join("godot#{Lapis::Core::Env.exe_ext}").to_s, dead_root_node.to_s)
          true
        rescue
          create_test_dir_link(dead_root_node, ghost_laptop)
        end
        root_link_ok.should be_true
        # 5. Recursive cycle link in src/loop_back -> ..
        create_test_dir_link(proj_dir.join("src/loop_back"), proj_dir).should be_true

        # Delete ghost laptop drive so links 1..4 are dangling/dead!
        FileUtils.rm_rf(tmp.join("laptop_c_drive"))

        # Run `lapis editor`'s pre-flight check & autofix
        res = Lapis::Commands::Editor.preflight_check_and_autofix!(proj_dir)
        res.relocated.should be_true
        res.needs_rebuild.should be_true
        res.links_removed.should be >= 5

        # Dead root godot link was unlinked cleanly so Setup.ensure_godot_binary can write a real binary
        Lapis::Core::WorkspaceRelocator.reparse_point_or_symlink?(dead_root_node).should be_false

        # Recursive cycle in src/loop_back was unlinked without recursing into proj_dir!
        Lapis::Core::WorkspaceRelocator.reparse_point_or_symlink?(proj_dir.join("src/loop_back")).should be_false
        File.exists?(proj_dir.join("src/main.cr")).should be_true

        # Dead lib/solvin-proc was remapped from ghost_laptop/.../lsdjam_2026/addons/solvin-proc -> proj_dir/addons/solvin-proc and materialized!
        Lapis::Core::WorkspaceRelocator.reparse_point_or_symlink?(proj_dir.join("lib/solvin-proc")).should be_false
        File.exists?(proj_dir.join("lib/solvin-proc/src/solvin-proc.cr")).should be_true

        # Nested addon `addons/solvin-proc/shard.yml` path: dep `../diorite_local` was materialized into `addons/solvin-proc/lib/diorite_local`!
        File.exists?(proj_dir.join("addons/solvin-proc/lib/diorite_local/src/diorite_local.cr")).should be_true

        # Dead `addons/crshader` link was unlinked and restored from `lib/crshader/addons/crshader`!
        Lapis::Core::WorkspaceRelocator.reparse_point_or_symlink?(proj_dir.join("addons/crshader")).should be_false
        File.exists?(proj_dir.join("addons/crshader/plugin.cfg")).should be_true

        # Dead `maps/shared_prefabs` was remapped to `proj_dir/editor/prefabs` and materialized!
        Lapis::Core::WorkspaceRelocator.reparse_point_or_symlink?(proj_dir.join("maps/shared_prefabs")).should be_false
        File.exists?(proj_dir.join("maps/shared_prefabs/crate.tres")).should be_true

        # Post-autofix audit reports zero remaining link issues!
        post = Lapis::Core::WorkspaceRelocator.audit(proj_dir)
        post.link_issues.should be_empty
      end
    end
  end
end
