require "./spec_helper"
require "http/server"
require "compress/gzip"
require "compress/zip"

private module UpdateSpecServer
  def self.with_server(&handler : HTTP::Server::Context ->)
    server = HTTP::Server.new do |ctx|
      handler.call(ctx)
    end
    addr = server.bind_tcp("127.0.0.1", 0)
    ready = Channel(Nil).new(1)
    spawn do
      ready.send(nil)
      begin
        server.listen
      rescue
      end
    end
    ready.receive
    base_url = "http://127.0.0.1:#{addr.port}"
    begin
      yield base_url
    ensure
      server.close rescue nil
    end
  end

  def self.build_archive(stage_dir : Path, archive_path : Path)
    FileUtils.mkdir_p(archive_path.parent) unless Dir.exists?(archive_path.parent)
    File.delete(archive_path) if File.exists?(archive_path)
    if archive_path.to_s.ends_with?(".tar.gz")
      status = File.open(archive_path.to_s, "wb") do |out_io|
        Process.run("tar", ["-czf", "-", "."], chdir: stage_dir.to_s, output: out_io, error: Process::Redirect::Close)
      end
      status.success?.should be_true
    else
      Lapis::Commands::Package.zip_directory(stage_dir, archive_path)
    end
  end

  def self.expected_cli_archive_name : String
    if Lapis::Core::Env.windows?
      "lapis-windows-x86_64.zip"
    elsif Lapis::Core::Env.macos?
      "lapis-macos.zip"
    else
      "lapis-linux-x86_64.tar.gz"
    end
  end

  def self.isolated_env(sandbox : Path, extra : Hash(String, String) = Hash(String, String).new) : Hash(String, String)
    home_dir = sandbox.join("home")
    local_app = sandbox.join("localappdata")
    roaming_app = sandbox.join("appdata")
    xdg_cache = sandbox.join("xdg_cache")
    xdg_config = sandbox.join("xdg_config")
    [home_dir, local_app, roaming_app, xdg_cache, xdg_config].each { |d| FileUtils.mkdir_p(d) }

    env = Hash(String, String).new
    ENV.each do |k, v|
      if Lapis::Core::Env.windows? && k.compare("PATH", case_insensitive: true) == 0
        env["PATH"] = v
      else
        env[k] = v
      end
    end
    set_ci_key = ->(key : String, val : String) do
      if Lapis::Core::Env.windows?
        env.reject! { |ek, _| ek.compare(key, case_insensitive: true) == 0 }
      end
      env[key] = val
    end
    set_ci_key.call("HOME", home_dir.to_s)
    set_ci_key.call("USERPROFILE", home_dir.to_s)
    set_ci_key.call("LOCALAPPDATA", local_app.to_s)
    set_ci_key.call("APPDATA", roaming_app.to_s)
    set_ci_key.call("XDG_CACHE_HOME", xdg_cache.to_s)
    set_ci_key.call("XDG_CONFIG_HOME", xdg_config.to_s)
    set_ci_key.call("SCOOP", "")
    set_ci_key.call("LAPIS_UPDATE_ISOLATED", "1")
    set_ci_key.call("LAPIS_NO_AUTO_SYNC", "1")
    extra.each { |k, v| set_ci_key.call(k, v) }
    env
  end
end

describe "Lapis Update & Archive / Shim Infrastructure" do
  describe "Get.asset_url and Get.extract_archive" do
    it "normalizes Godot milestone tags for sol-vin/lapis without prepending 'v'" do
      Lapis::Commands::Get.asset_url("sol-vin/lapis", nil, "lapis-windows-x86_64.zip")
        .should eq("https://github.com/sol-vin/lapis/releases/latest/download/lapis-windows-x86_64.zip")

      Lapis::Commands::Get.asset_url("sol-vin/lapis", "latest", "lapis-windows-x86_64.zip")
        .should eq("https://github.com/sol-vin/lapis/releases/latest/download/lapis-windows-x86_64.zip")

      Lapis::Commands::Get.asset_url("sol-vin/lapis", "4.8-stable", "lapis-windows-x86_64.zip")
        .should eq("https://github.com/sol-vin/lapis/releases/download/4.8-stable/lapis-windows-x86_64.zip")

      Lapis::Commands::Get.asset_url("sol-vin/lapis", "v4.8-stable", "lapis-windows-x86_64.zip")
        .should eq("https://github.com/sol-vin/lapis/releases/download/4.8-stable/lapis-windows-x86_64.zip")

      # Third-party semver repos keep 'v' prefix behavior
      Lapis::Commands::Get.asset_url("elbywan/crystalline", "0.20.0", "crystalline.gz")
        .should eq("https://github.com/elbywan/crystalline/releases/download/v0.20.0/crystalline.gz")
    end

    it "extracts .zip archives even when saved with a generic .archive extension and rejects corrupt archives" do
      LapisSpecHelper.with_temp_dir("extract_archive_magic_test") do |dir|
        src_dir = dir.join("payload")
        FileUtils.mkdir_p(src_dir.join("nested"))
        File.write(src_dir.join("hello.txt"), "hello world")
        File.write(src_dir.join("nested/inner.txt"), "inner content")

        zip_path = dir.join("bundle.zip")
        Lapis::Commands::Package.zip_directory(src_dir, zip_path)

        # Rename to .archive (exact extension that previously broke update_self)
        archive_path = dir.join("lapis_dl_test.archive")
        FileUtils.cp(zip_path.to_s, archive_path.to_s)

        out_dir = dir.join("extracted")
        Lapis::Commands::Get.extract_archive(archive_path, out_dir).should be_true
        File.read(out_dir.join("hello.txt")).should eq("hello world")
        File.read(out_dir.join("nested/inner.txt")).should eq("inner content")

        # Also verify .tar.gz extraction via Get.extract_tar_gz / Get.extract_archive (Linux release format)
        if Process.find_executable("tar")
          tgz_path = dir.join("lapis-linux-x86_64.tar.gz")
          UpdateSpecServer.build_archive(src_dir, tgz_path)
          tgz_out = dir.join("extracted_tgz")
          Lapis::Commands::Get.extract_archive(tgz_path, tgz_out).should be_true
          File.read(tgz_out.join("hello.txt")).should eq("hello world")
          File.read(tgz_out.join("nested/inner.txt")).should eq("inner content")
        end

        # Corrupt non-archive file must return false
        corrupt_path = dir.join("corrupt.archive")
        File.write(corrupt_path, "NOT_A_VALID_ARCHIVE_PAYLOAD")
        Lapis::Commands::Get.extract_archive(corrupt_path, dir.join("corrupt_out")).should be_false
      end
    end
  end

  {% if flag?(:windows) %}
    describe "Windows .cmd and .ps1 shim execution (Scoop / Choco regression)" do
      it "executes .cmd and .ps1 shims cleanly via ProcessRunner without File::NotFoundError" do
        LapisSpecHelper.with_temp_dir("win_shim_exec_test") do |dir|
          shim_dir = dir.join("dir with spaces", "shims")
          scoop_shims = dir.join("user_home", "scoop", "shims")
          FileUtils.mkdir_p(shim_dir)
          FileUtils.mkdir_p(scoop_shims)

          # 1. .cmd shim in a directory containing spaces
          cmd_shim = shim_dir.join("fake_pkg_mgr.cmd")
          File.write(cmd_shim, "@echo off\r\necho CMD_SHIM_OK:%1:%2\r\nexit /b 0\r\n")

          # 2. .ps1-only Scoop shim in USERPROFILE\scoop\shims (no .exe!)
          ps1_shim = scoop_shims.join("scoop.ps1")
          File.write(ps1_shim, "Write-Output \"SCOOP_PS1_OK:$($args -join ':')\"\r\nexit 0\r\n")

          orig_path = ENV["PATH"]?
          orig_user = ENV["USERPROFILE"]?
          orig_scoop = ENV["SCOOP"]?
          begin
            ENV["PATH"] = "#{shim_dir};#{orig_path}"
            ENV["USERPROFILE"] = dir.join("user_home").to_s
            ENV["SCOOP"] = ""

            Lapis::Commands::Update.has_tool?("fake_pkg_mgr").should be_true
            res_cmd = Lapis::Core::ProcessRunner.capture("fake_pkg_mgr", ["update", "target_tool"])
            res_cmd[:status].success?.should be_true
            res_cmd[:output].should contain("CMD_SHIM_OK:update:target_tool")

            Lapis::Commands::Update.has_tool?("scoop").should be_true
            res_ps1 = Lapis::Core::ProcessRunner.capture("scoop", ["update", "crystalline"])
            res_ps1[:status].success?.should be_true
            res_ps1[:output].should contain("SCOOP_PS1_OK:update:crystalline")
          ensure
            ENV["PATH"] = orig_path || ""
            ENV["USERPROFILE"] = orig_user if orig_user
            ENV["SCOOP"] = orig_scoop || ""
          end
        end
      end
    end
  {% end %}

  describe "lapis update self end-to-end" do
    it "downloads via HTTP redirect, extracts archive, replaces running binary, and syncs runtime cache" do
      LapisSpecHelper.with_temp_dir("update_self_e2e") do |sandbox|
        source_lapis = LapisSpecHelper.lapis_bin
        exe_name = "lapis#{Lapis::Core::Env.exe_ext}"

        # 1. Stage a realistic release archive matching `package_lapis` layout with version 99.99.99
        stage_dir = sandbox.join("release_stage")
        stage_addon_bin = stage_dir.join("addons/crystal_integration/bin")
        FileUtils.mkdir_p(stage_addon_bin)
        FileUtils.cp(source_lapis.to_s, stage_dir.join(exe_name).to_s)
        File.chmod(stage_dir.join(exe_name), 0o755) unless Lapis::Core::Env.windows?

        File.write(stage_dir.join("shard.yml"), "name: lapis\nversion: 99.99.99\n")
        File.write(stage_dir.join("godot-version.yml"), "version: \"#{Lapis::Core::Env::EMBEDDED_REPO_GODOT_VERSION}\"\n")
        File.write(stage_dir.join("addons/crystal_integration/plugin.cfg"), "[plugin]\nname=\"Crystal\"\n")

        bridge_fn = Lapis::Core::Env.bridge_file
        plugin_fn = Lapis::Core::Env.plugin_file
        File.write(stage_addon_bin.join(bridge_fn), "BRIDGE_PAYLOAD_\0#{Lapis::Core::Env::EMBEDDED_REPO_GODOT_VERSION}\0_END")
        File.write(stage_addon_bin.join(plugin_fn), "PLUGIN_PAYLOAD_DATA")

        if Lapis::Core::Env.windows?
          FileUtils.mkdir_p(stage_dir.join("lib"))
          File.write(stage_dir.join("lib/gc.lib"), "FAKE_GC_STATIC_LIB")
          File.write(stage_dir.join("lapis_installer_stub.exe"), "FAKE_INSTALLER_STUB")
        end

        archive_name = UpdateSpecServer.expected_cli_archive_name
        built_archive = sandbox.join("server_assets", archive_name)
        UpdateSpecServer.build_archive(stage_dir, built_archive)

        # 2. Create isolated installation directory mimicking `{app}/bin/lapis[.exe]`
        install_app = sandbox.join("Programs", "Lapis")
        install_bin = install_app.join("bin")
        FileUtils.mkdir_p(install_bin)
        FileUtils.mkdir_p(install_app.join("addons/crystal_integration"))
        installed_exe = install_bin.join(exe_name)
        FileUtils.cp(source_lapis.to_s, installed_exe.to_s)
        File.chmod(installed_exe, 0o755) unless Lapis::Core::Env.windows?

        old_mtime = Time.utc - 300.seconds
        File.touch(installed_exe, old_mtime)

        # 3. Serve archive over loopback HTTP with a 302 redirect (matching GitHub /releases/latest/download/...)
        server = HTTP::Server.new do |ctx|
          case ctx.request.path
          when "/#{archive_name}"
            ctx.response.status_code = 302
            ctx.response.headers["Location"] = "http://#{ctx.request.headers["Host"]}/download/4.8-stable/#{archive_name}"
          when "/download/4.8-stable/#{archive_name}"
            ctx.response.content_type = "application/octet-stream"
            File.open(built_archive, "rb") { |f| IO.copy(f, ctx.response) }
          else
            ctx.response.status_code = 404
          end
        end
        addr = server.bind_tcp("127.0.0.1", 0)
        ready = Channel(Nil).new(1)
        spawn do
          ready.send(nil)
          server.listen rescue nil
        end
        ready.receive

        begin
          base_url = "http://127.0.0.1:#{addr.port}"
          env = UpdateSpecServer.isolated_env(sandbox, {"LAPIS_UPDATE_BASE_URL" => base_url})
          work_dir = sandbox.join("cwd")
          FileUtils.mkdir_p(work_dir)

          out_io = IO::Memory.new
          err_io = IO::Memory.new
          status = Process.run(
            installed_exe.to_s,
            ["update", "self"],
            chdir: work_dir.to_s,
            env: env,
            output: out_io,
            error: err_io
          )
          combined = "#{out_io}\n#{err_io}"
          status.success?.should be_true, "lapis update self failed:\n#{combined}"
          combined.should contain("successfully updated")
          combined.should contain("99.99.99")

          # Verify running binary was replaced on disk and companion assets synced
          File.info(installed_exe).modification_time.should be > old_mtime
          File.exists?(install_bin.join(bridge_fn)).should be_true
          File.exists?(install_bin.join(plugin_fn)).should be_true
          File.read(install_app.join("addons/crystal_integration/plugin.cfg")).should contain("Crystal")

          # Verify isolated runtime cache received bridge + plugin (+ Windows .lib)
          expected_cache = if Lapis::Core::Env.windows?
                             Path.new(env["LOCALAPPDATA"]).join("lapis", "runtime", Lapis::Core::Env::EMBEDDED_REPO_GODOT_VERSION)
                           elsif Lapis::Core::Env.macos?
                             Path.new(env["HOME"]).join("Library", "Caches", "lapis", "runtime", Lapis::Core::Env::EMBEDDED_REPO_GODOT_VERSION)
                           else
                             Path.new(env["XDG_CACHE_HOME"]).join("lapis", "runtime", Lapis::Core::Env::EMBEDDED_REPO_GODOT_VERSION)
                           end
          File.exists?(expected_cache.join(bridge_fn)).should be_true
          File.exists?(expected_cache.join(plugin_fn)).should be_true

          if Lapis::Core::Env.windows?
            File.exists?(install_bin.join("lapis_installer_stub.exe")).should be_true
            File.exists?(expected_cache.join("lib/windows/gc.lib")).should be_true
            File.exists?(install_app.join("lib/gc.lib")).should be_true
          end

          # Verify updated binary runs cleanly
          ver_out = IO::Memory.new
          ver_status = Process.run(installed_exe.to_s, ["--version"], chdir: work_dir.to_s, env: env, output: ver_out)
          ver_status.success?.should be_true
          ver_out.to_s.should contain("Lapis v#{Lapis::VERSION}")
        ensure
          server.close rescue nil
        end
      end
    end

    it "prevents accidental CLI version downgrades unless --force is specified and returns exit 1 on broken archives" do
      LapisSpecHelper.with_temp_dir("update_downgrade_and_error") do |sandbox|
        exe_name = "lapis#{Lapis::Core::Env.exe_ext}"
        archive_name = UpdateSpecServer.expected_cli_archive_name

        # 1. Build an older release archive (v0.0.1)
        old_stage = sandbox.join("old_stage")
        FileUtils.mkdir_p(old_stage)
        File.write(old_stage.join(exe_name), "OLDER_RELEASE_BINARY_BYTES")
        File.write(old_stage.join("shard.yml"), "name: lapis\nversion: 0.0.1\n")
        old_archive = sandbox.join("old", archive_name)
        UpdateSpecServer.build_archive(old_stage, old_archive)

        # 2. Build a broken archive missing lapis[.exe]
        bad_stage = sandbox.join("bad_stage")
        FileUtils.mkdir_p(bad_stage)
        File.write(bad_stage.join("README.md"), "missing binary")
        bad_archive = sandbox.join("bad", archive_name)
        UpdateSpecServer.build_archive(bad_stage, bad_archive)

        target_bin = sandbox.join("installed", exe_name)
        FileUtils.mkdir_p(target_bin.parent)
        File.write(target_bin, "CURRENT_NEWER_BINARY_BYTES")

        server = HTTP::Server.new do |ctx|
          case ctx.request.path
          when "/old/#{archive_name}"
            File.open(old_archive, "rb") { |f| IO.copy(f, ctx.response) }
          when "/bad/#{archive_name}"
            File.open(bad_archive, "rb") { |f| IO.copy(f, ctx.response) }
          else
            ctx.response.status_code = 404
          end
        end
        addr = server.bind_tcp("127.0.0.1", 0)
        ready = Channel(Nil).new(1)
        spawn do
          ready.send(nil)
          server.listen rescue nil
        end
        ready.receive

        begin
          base = "http://127.0.0.1:#{addr.port}"

          # Without --force: must NOT downgrade target_bin
          env_old = UpdateSpecServer.isolated_env(sandbox, {
            "LAPIS_UPDATE_TARGET_EXE" => target_bin.to_s,
            "LAPIS_UPDATE_BASE_URL"   => "#{base}/old",
          })
          res_skip = LapisSpecHelper.run_lapis(["update", "self"], chdir: sandbox, env: env_old)
          res_skip.success?.should be_true
          res_skip.all_output.should contain("Skipping downgrade")
          File.read(target_bin).should eq("CURRENT_NEWER_BINARY_BYTES")

          # With --force: must replace target_bin
          res_force = LapisSpecHelper.run_lapis(["update", "self", "--force"], chdir: sandbox, env: env_old)
          res_force.success?.should be_true
          File.read(target_bin).should eq("OLDER_RELEASE_BINARY_BYTES")

          # Broken archive missing lapis[.exe]: full `lapis update` must return non-zero exit code 1
          env_bad = UpdateSpecServer.isolated_env(sandbox, {
            "LAPIS_UPDATE_TARGET_EXE" => target_bin.to_s,
            "LAPIS_UPDATE_BASE_URL"   => "#{base}/bad",
          })
          res_bad = LapisSpecHelper.run_lapis(["update"], chdir: sandbox, env: env_bad)
          res_bad.success?.should be_false
          res_bad.exit_code.should eq(1)
          res_bad.all_output.should contain("Could not find #{exe_name} in extracted archive")
        ensure
          server.close rescue nil
        end
      end
    end
  end

  describe "lapis update lsp and crystal" do
    it "verifies built-in Lapis Ameba & Security LSP status without external binary downloads" do
      LapisSpecHelper.with_temp_dir("update_lsp_test") do |sandbox|
        project_dir = sandbox.join("my_game_project")
        FileUtils.mkdir_p(project_dir)
        File.write(project_dir.join("project.godot"), "config_version=5\n")

        res = LapisSpecHelper.run_lapis(["update", "lsp"], chdir: project_dir)
        res.success?.should be_true, "update lsp failed:\n#{res.all_output}"
        res.output.should contain("Checking built-in Lapis Ameba & Security LSP status")
        res.output.should contain("Built-in Lapis LSP verified")
        res.output.should contain("ameba-ls")

        # Must NOT pollute current project directory with external LSP binaries
        Dir.exists?(project_dir.join("bin")).should be_false
      end
    end

    {% if flag?(:windows) %}
      it "extracts nested portable Crystal zip archive into Programs/Crystal on Windows" do
        LapisSpecHelper.with_temp_dir("win_portable_crystal_test") do |sandbox|
          stage = sandbox.join("crystal_zip_stage", "crystal-1.22.3-1")
          FileUtils.mkdir_p(stage.join("src"))
          File.write(stage.join("crystal.exe"), "FAKE_PORTABLE_CRYSTAL_EXE")
          File.write(stage.join("src/prelude.cr"), "# prelude\n")

          zip_file = sandbox.join("crystal-portable.zip")
          Lapis::Commands::Package.zip_directory(sandbox.join("crystal_zip_stage"), zip_file)

          server = HTTP::Server.new do |ctx|
            if ctx.request.path == "/crystal.zip"
              File.open(zip_file, "rb") { |f| IO.copy(f, ctx.response) }
            else
              ctx.response.status_code = 404
            end
          end
          addr = server.bind_tcp("127.0.0.1", 0)
          ready = Channel(Nil).new(1)
          spawn do
            ready.send(nil)
            server.listen rescue nil
          end
          ready.receive

          begin
            sys_root = ENV["SystemRoot"]? || "C:\\Windows"
            env = UpdateSpecServer.isolated_env(sandbox, {
              "LAPIS_CRYSTAL_PORTABLE_URL" => "http://127.0.0.1:#{addr.port}/crystal.zip",
              "PATH"                       => "#{sys_root}\\System32",
            })

            res = LapisSpecHelper.run_lapis(["update", "crystal", "--force"], chdir: sandbox, env: env)
            res.success?.should be_true, "Portable crystal update failed:\n#{res.all_output}"

            installed_crystal = Path.new(env["LOCALAPPDATA"]).join("Programs", "Crystal", "crystal.exe")
            File.exists?(installed_crystal).should be_true
            File.read(installed_crystal).should eq("FAKE_PORTABLE_CRYSTAL_EXE")
            File.exists?(Path.new(env["LOCALAPPDATA"]).join("Programs", "Crystal", "src", "prelude.cr")).should be_true
          ensure
            server.close rescue nil
          end
        end
      end
    {% end %}

    it "succeeds cleanly when standalone 'crystal' CLI is absent from PATH but embedded compiler is present" do
      LapisSpecHelper.with_temp_dir("update_embedded_crystal_test") do |sandbox|
        emb_file = sandbox.join(Lapis::Core::ToolChecker.embedded_compiler_filename)
        File.write(emb_file, "FAKE_EMBEDDED_LAPIS_COMPILER")

        env = UpdateSpecServer.isolated_env(sandbox, {
          "PATH"               => sandbox.join("empty_path").to_s,
          "LAPIS_STRICT_PATH"  => "1",
          "LAPIS_COMPILER_LIB" => emb_file.to_s,
        })

        res = LapisSpecHelper.run_lapis(["update", "crystal"], chdir: sandbox, env: env)
        res.success?.should be_true, "Embedded crystal check failed:\n#{res.all_output}"
        res.all_output.should contain("Embedded Crystal compiler")
      end
    end
  end

  describe "CLI option parsing, project hint, and 'lapis update project' subcommand" do
    it "parses space-separated -v and --version flags and prints project upgrade tip inside standalone projects" do
      LapisSpecHelper.with_temp_dir("update_flags_and_project_tip") do |sandbox|
        proj_dir = sandbox.join("fps_jam_game")
        FileUtils.mkdir_p(proj_dir.join("src"))
        original_shard = <<-YAML
name: fps_jam_game
version: 0.1.0
dependencies:
  lapis:
    github: sol-vin/lapis
    branch: 4.8-stable
YAML
        File.write(proj_dir.join("project.godot"), "config_version=5\n[application]\nconfig/name=\"FPS Jam\"\n")
        File.write(proj_dir.join("shard.yml"), original_shard)
        File.write(proj_dir.join("src/main.cr"), "require \"lapis\"\n")

        # Space-separated -v <tag>
        res_v = LapisSpecHelper.run_lapis(["update", "self", "-v", "4.8-stable", "--check"], chdir: proj_dir)
        res_v.success?.should be_true, "Output:\n#{res_v.all_output}"
        res_v.output.should contain("releases/download/4.8-stable/")
        res_v.output.should_not contain("releases/download/v4.8-stable/")

        # Full `lapis update --check` inside standalone project prints tip and never mutates shard.yml
        res_full = LapisSpecHelper.run_lapis(["update", "--check"], chdir: proj_dir)
        res_full.success?.should be_true, "Output:\n#{res_full.all_output}"
        res_full.output.should contain("Tip: Detected Lapis project 'fps_jam_game'")
        res_full.output.should contain("lapis upgrade")
        File.read(proj_dir.join("shard.yml")).should eq(original_shard)

        # `lapis update project --check` delegates to `lapis upgrade --dry-run` without modifying files
        res_dry = LapisSpecHelper.run_lapis(["update", "project", "--check", "-p", proj_dir.to_s], chdir: sandbox)
        res_dry.success?.should be_true
        res_dry.output.should contain("[Dry Run]")
        File.read(proj_dir.join("shard.yml")).should eq(original_shard)

        # `lapis update project` upgrades the project end-to-end
        res_upg = LapisSpecHelper.run_lapis(["update", "project", "-p", proj_dir.to_s], chdir: sandbox)
        res_upg.success?.should be_true, "lapis update project failed:\n#{res_upg.all_output}"
        File.read(proj_dir.join("shard.yml")).should contain("path: lib/lapis")
        File.exists?(proj_dir.join("lib/lapis/src/lapis.cr")).should be_true
      end
    end

    it "extracts embedded Godot version from raw non-UTF-8 binary crystal_bridge when godot-version.yml is omitted" do
      LapisSpecHelper.with_temp_dir("update_non_utf8_bridge") do |sandbox|
        source_lapis = LapisSpecHelper.lapis_bin
        exe_name = "lapis#{Lapis::Core::Env.exe_ext}"
        bridge_fn = Lapis::Core::Env.bridge_file
        plugin_fn = Lapis::Core::Env.plugin_file
        expected_gv = Lapis::Core::Env::EMBEDDED_REPO_GODOT_VERSION

        # 1. Direct unit check across exact 64KB chunk boundary surrounded by invalid UTF-8 bytes
        boundary_bin = sandbox.join("chunk_boundary_bridge.bin")
        File.open(boundary_bin.to_s, "wb") do |io|
          prefix = Bytes.new(65_533) { |idx| ((idx & 1) == 0 ? 0x80_u8 : 0xFF_u8) }
          io.write(prefix)
          io.write_byte(0_u8)
          io.write(expected_gv.to_slice)
          io.write_byte(0_u8)
          io.write(Bytes[0xFE_u8, 0xC0_u8, 0x80_u8, 0xFF_u8])
        end
        Lapis::Core::GodotFinder.detect_embedded_godot_version(boundary_bin).should eq(expected_gv)

        # 2. Build release archive WITHOUT godot-version.yml and with >70KB invalid UTF-8 binary bridge & plugin
        stage_dir = sandbox.join("release_stage_no_yml")
        stage_addon_bin = stage_dir.join("addons/crystal_integration/bin")
        FileUtils.mkdir_p(stage_addon_bin)
        FileUtils.cp(source_lapis.to_s, stage_dir.join(exe_name).to_s)
        File.chmod(stage_dir.join(exe_name), 0o755) unless Lapis::Core::Env.windows?
        File.write(stage_dir.join("shard.yml"), "name: lapis\nversion: 99.99.98\n")
        File.write(stage_dir.join("addons/crystal_integration/plugin.cfg"), "[plugin]\nname=\"Crystal\"\n")

        File.open(stage_addon_bin.join(bridge_fn).to_s, "wb") do |io|
          io.write(Bytes[0x4D_u8, 0x5A_u8, 0x90_u8, 0x00_u8, 0x80_u8, 0xFF_u8, 0xFE_u8, 0xC1_u8])
          io.write(Bytes.new(70_000, 0x80_u8))
          io.write_byte(0_u8)
          io.write(expected_gv.to_slice)
          io.write_byte(0_u8)
          io.write(Bytes.new(512, 0xFF_u8))
        end
        File.open(stage_addon_bin.join(plugin_fn).to_s, "wb") do |io|
          io.write(Bytes[0x7F_u8, 0x45_u8, 0x4C_u8, 0x46_u8, 0x80_u8, 0xFE_u8])
          io.write(Bytes.new(8192, 0x9F_u8))
          io.write_byte(0_u8)
          io.write(expected_gv.to_slice)
          io.write_byte(0_u8)
        end

        if Lapis::Core::Env.windows?
          FileUtils.mkdir_p(stage_dir.join("lib"))
          File.write(stage_dir.join("lib/gc.lib"), "FAKE_GC_STATIC_LIB_98")
        end

        archive_name = UpdateSpecServer.expected_cli_archive_name
        built_archive = sandbox.join("assets_no_yml", archive_name)
        UpdateSpecServer.build_archive(stage_dir, built_archive)

        install_app = sandbox.join("Programs", "Lapis")
        install_bin = install_app.join("bin")
        FileUtils.mkdir_p(install_bin)
        installed_exe = install_bin.join(exe_name)
        FileUtils.cp(source_lapis.to_s, installed_exe.to_s)
        File.chmod(installed_exe, 0o755) unless Lapis::Core::Env.windows?

        # Seed stale v0.7.10 companion DLLs to confirm they are overwritten cleanly
        File.write(install_bin.join(plugin_fn), "STALE_PLUGIN_V0_7_10")
        File.write(install_bin.join(bridge_fn), "STALE_BRIDGE_V0_7_10")

        server = HTTP::Server.new do |ctx|
          if ctx.request.path == "/#{archive_name}"
            ctx.response.content_type = "application/octet-stream"
            File.open(built_archive, "rb") { |f| IO.copy(f, ctx.response) }
          else
            ctx.response.status_code = 404
          end
        end
        addr = server.bind_tcp("127.0.0.1", 0)
        ready = Channel(Nil).new(1)
        spawn do
          ready.send(nil)
          server.listen rescue nil
        end
        ready.receive

        begin
          env = UpdateSpecServer.isolated_env(sandbox, {"LAPIS_UPDATE_BASE_URL" => "http://127.0.0.1:#{addr.port}"})
          work_dir = sandbox.join("work_cwd")
          FileUtils.mkdir_p(work_dir)

          out_io = IO::Memory.new
          err_io = IO::Memory.new
          status = Process.run(
            installed_exe.to_s,
            ["update", "self"],
            chdir: work_dir.to_s,
            env: env,
            output: out_io,
            error: err_io
          )
          combined = "#{out_io}\n#{err_io}"
          status.success?.should be_true, "update self crashed on non-UTF-8 bridge:\n#{combined}"
          combined.should_not contain("UTF-8 error")
          combined.should_not contain("Regex match error")

          File.size(install_bin.join(bridge_fn)).should be > 70_000
          File.size(install_bin.join(plugin_fn)).should be > 8_000

          expected_cache = if Lapis::Core::Env.windows?
                             Path.new(env["LOCALAPPDATA"]).join("lapis", "runtime", expected_gv)
                           elsif Lapis::Core::Env.macos?
                             Path.new(env["HOME"]).join("Library", "Caches", "lapis", "runtime", expected_gv)
                           else
                             Path.new(env["XDG_CACHE_HOME"]).join("lapis", "runtime", expected_gv)
                           end
          File.size(expected_cache.join(bridge_fn)).should be > 70_000
          File.size(expected_cache.join(plugin_fn)).should be > 8_000
          if Lapis::Core::Env.windows?
            File.exists?(expected_cache.join("lib/windows/gc.lib")).should be_true
            File.exists?(expected_cache.join("lib/gc.lib")).should be_true
          end
        ensure
          server.close rescue nil
        end
      end
    end

    it "replaces CLI binary first and spawns the newly replaced executable in 'lapis update all'" do
      LapisSpecHelper.with_temp_dir("update_all_reexec") do |sandbox|
        source_lapis = LapisSpecHelper.lapis_bin
        exe_name = "lapis#{Lapis::Core::Env.exe_ext}"
        bridge_fn = Lapis::Core::Env.bridge_file
        plugin_fn = Lapis::Core::Env.plugin_file
        expected_gv = Lapis::Core::Env::EMBEDDED_REPO_GODOT_VERSION
        archive_name = UpdateSpecServer.expected_cli_archive_name

        # Build release archive containing real Lapis binary + valid >=4KB version-stamped companion binaries
        stage_dir = sandbox.join("release_stage_all")
        stage_addon_bin = stage_dir.join("addons/crystal_integration/bin")
        FileUtils.mkdir_p(stage_addon_bin)
        FileUtils.cp(source_lapis.to_s, stage_dir.join(exe_name).to_s)
        File.chmod(stage_dir.join(exe_name), 0o755) unless Lapis::Core::Env.windows?
        File.write(stage_dir.join("shard.yml"), "name: lapis\nversion: 99.99.99\n")
        File.write(stage_dir.join("godot-version.yml"), "version: \"#{expected_gv}\"\n")

        [bridge_fn, plugin_fn].each do |bf|
          File.open(stage_addon_bin.join(bf).to_s, "wb") do |io|
            io.write(Bytes.new(4500, 0x80_u8))
            io.write_byte(0_u8)
            io.write(expected_gv.to_slice)
            io.write_byte(0_u8)
          end
        end
        built_archive = sandbox.join("assets_all", archive_name)
        UpdateSpecServer.build_archive(stage_dir, built_archive)

        # Start target_exe as non-executable placeholder bytes: child spawn ONLY succeeds if update_self replaced it first!
        target_exe = sandbox.join("Programs", "Lapis", "bin", exe_name)
        FileUtils.mkdir_p(target_exe.parent)
        File.write(target_exe, "UNEXECUTABLE_OLD_PLACEHOLDER_BYTES")

        # Create standalone project with stale nested addon lib/lapis & remote shard.yml
        proj_dir = sandbox.join("reexec_game")
        FileUtils.mkdir_p(proj_dir.join("addons/crystal_integration"))
        FileUtils.mkdir_p(proj_dir.join("addons/nested_tool/lib/lapis/src"))
        File.write(proj_dir.join("project.godot"), "config_version=5\n[application]\nconfig/name=\"ReExec\"\n")
        File.write(proj_dir.join("shard.yml"), "name: reexec_game\nversion: 0.1.0\ndependencies:\n  lapis:\n    github: sol-vin/lapis\n    branch: 4.8-rc1\n")
        File.write(proj_dir.join("addons/nested_tool/shard.yml"), "name: nested_tool\nversion: 0.1.0\ndependencies:\n  lapis:\n    github: sol-vin/lapis\n    branch: 4.8-rc1\n")
        File.write(proj_dir.join("addons/nested_tool/lib/lapis/shard.yml"), "name: lapis\nversion: 0.7.4\n")

        server = HTTP::Server.new do |ctx|
          if ctx.request.path == "/#{archive_name}"
            File.open(built_archive, "rb") { |f| IO.copy(f, ctx.response) }
          else
            ctx.response.status_code = 404
          end
        end
        addr = server.bind_tcp("127.0.0.1", 0)
        ready = Channel(Nil).new(1)
        spawn do
          ready.send(nil)
          server.listen rescue nil
        end
        ready.receive

        begin
          emb_file = sandbox.join(Lapis::Core::ToolChecker.embedded_compiler_filename)
          File.write(emb_file, "FAKE_EMBEDDED_LAPIS_COMPILER")

          env = UpdateSpecServer.isolated_env(sandbox, {
            "LAPIS_UPDATE_TARGET_EXE" => target_exe.to_s,
            "LAPIS_UPDATE_BASE_URL"   => "http://127.0.0.1:#{addr.port}",
            "LAPIS_COMPILER_LIB"      => emb_file.to_s,
            "LAPIS_OFFLINE"           => "1",
            "LAPIS_NO_AUTO_GODOT"     => "1",
          })

          res = LapisSpecHelper.run_lapis(["update", "all", "-p", proj_dir.to_s], chdir: proj_dir, env: env)
          res.success?.should be_true, "lapis update all failed:\n#{res.all_output}"
          res.all_output.should contain("Spawning updated Lapis CLI")

          # Project was upgraded by the spawned child binary with --full (--keep-remote-shard + clean + runtime sync)
          upgraded_shard = File.read(proj_dir.join("shard.yml"))
          upgraded_shard.should contain("github: sol-vin/lapis")
          upgraded_shard.should contain("branch: #{expected_gv}")
          Dir.exists?(proj_dir.join("addons/nested_tool/lib/lapis")).should be_false
          Dir.exists?(proj_dir.join("lib/lapis")).should be_false
          File.exists?(proj_dir.join("bin", bridge_fn)).should be_true
          File.exists?(proj_dir.join("addons/crystal_integration/bin", plugin_fn)).should be_true
        ensure
          server.close rescue nil
        end
      end
    end
  end
end
