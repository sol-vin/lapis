require "spec"
require "file_utils"
require "../tools/installer/manifest"
{% if flag?(:win32) %}
  require "../tools/installer/win32_bindings"
  require "../tools/installer/engine"
{% end %}

describe Lapis::Installer do
  describe "LPSI Binary Trailer & Manifest Packing" do
    it "packs stub + compressed ZIP + manifest + 32-byte LPSI footer and slices clean uninstaller stub" do
      tmp_root = Path.new(Dir.tempdir, "lapis_lpsi_spec_#{Process.pid}_#{Random.rand(100_000)}")
      FileUtils.mkdir_p(tmp_root)
      begin
        stub_path = tmp_root.join("mock_stub.exe")
        stub_bytes = Bytes.new(4096) { |i| ((i * 37 + 13) & 0xFF).to_u8 }
        File.write(stub_path, stub_bytes)

        stage_dir = tmp_root.join("stage")
        FileUtils.mkdir_p(stage_dir.join("bin"))
        FileUtils.mkdir_p(stage_dir.join("assets"))
        FileUtils.mkdir_p(stage_dir.join("_installer_temp"))
        File.write(stage_dir.join("bin/app.exe"), "MZ_FAKE_PE_BINARY" * 200)
        File.write(stage_dir.join("assets/level1.json"), %({"name":"crystal_cavern"}))
        File.write(stage_dir.join("_installer_temp/helper.ps1"), "Write-Host 'temp helper'")

        manifest = Lapis::Installer::Manifest.new(
          app_id: "LapisSpec.MockApp",
          app_name: "Crystal Cavern",
          app_version: "1.2.3",
          default_dir_name: "CrystalCavern",
          publisher: "Lapis Test Studio",
          main_exe_rel: "bin\\app.exe",
          display_icon_rel: "bin\\app.exe"
        )

        setup_exe = tmp_root.join("crystal-cavern-setup.exe")
        packed_size = Lapis::Installer::Trailer.pack_installer(stub_path, stage_dir, manifest, setup_exe)
        packed_size.should be > stub_bytes.size.to_u64

        # Verify pure stub has no LPSI trailer
        Lapis::Installer::Trailer.read_from_exe(stub_path).should be_nil

        # Verify packed setup_exe reads back exact manifest & offsets
        info = Lapis::Installer::Trailer.read_from_exe(setup_exe)
        info.should_not be_nil
        t = info.not_nil!
        t.zip_offset.should eq(stub_bytes.size.to_u64)
        t.zip_size.should be > 0_u64
        t.manifest.app_id.should eq("LapisSpec.MockApp")
        t.manifest.app_name.should eq("Crystal Cavern")
        t.manifest.app_version.should eq("1.2.3")
        t.manifest.file_count.should eq(3)
        t.manifest.estimated_size_kb.should be >= 3_u64

        # Verify slicing [0, zip_offset) recovers byte-identical uninstaller stub with no trailer
        sliced_uninstall = tmp_root.join("uninstall.exe")
        File.open(setup_exe, "rb") do |src|
          File.open(sliced_uninstall, "wb") do |dst|
            IO.copy(IO::Sized.new(src, read_size: t.zip_offset), dst)
          end
        end
        File.read(sliced_uninstall).to_slice.should eq(stub_bytes)
        Lapis::Installer::Trailer.read_from_exe(sliced_uninstall).should be_nil
      ensure
        FileUtils.rm_rf(tmp_root) if Dir.exists?(tmp_root)
      end
    end
  end

  {% if flag?(:win32) %}
    describe "Windows Folder Resolution, Shortcuts & Full Install/Uninstall Lifecycle" do
      it "preselects %LOCALAPPDATA%\\Programs\\<AppName> on fresh install and detects prior registry InstallLocation on upgrades" do
        ::LibWin32Installer.w32_CoInitializeEx(nil, Lapis::Installer::Win32::COINIT_APARTMENTTHREADED)
        reg_prefix = "Software\\LapisSpecTest_#{Process.pid}\\Uninstall"
        app_id = "LapisSpec.FolderResolve"
        manifest = Lapis::Installer::Manifest.new(
          app_id: app_id,
          app_name: "Starforge",
          app_version: "0.5.0",
          default_dir_name: "Starforge"
        )

        begin
          # 1. Fresh install default
          fresh = Lapis::Installer::Engine.resolve_default_install_dir(manifest, nil, reg_prefix)
          fresh.downcase.should end_with("\\programs\\starforge")

          # 2. Smart Browse... folder append behavior
          Lapis::Installer::Engine.apply_folder_pick("D:\\Games", manifest).should eq("D:\\Games\\Starforge")
          Lapis::Installer::Engine.apply_folder_pick("D:\\Games\\Starforge", manifest).should eq("D:\\Games\\Starforge")

          # 3. Legacy _is1 registry location detection on upgrade
          Lapis::Installer::Win32.reg_write_string(
            Lapis::Installer::Win32::HKEY_CURRENT_USER,
            "#{reg_prefix}\\#{app_id}_is1",
            "InstallLocation",
            "C:\\CustomLegacyDir\\Starforge\\"
          )
          upgraded = Lapis::Installer::Engine.resolve_default_install_dir(manifest, nil, reg_prefix)
          upgraded.should eq("C:\\CustomLegacyDir\\Starforge")

          # 4. Native registry location takes precedence
          Lapis::Installer::Win32.reg_write_string(
            Lapis::Installer::Win32::HKEY_CURRENT_USER,
            "#{reg_prefix}\\#{app_id}",
            "InstallLocation",
            "D:\\NewDir\\Starforge"
          )
          resolved_native = Lapis::Installer::Engine.resolve_default_install_dir(manifest, nil, reg_prefix)
          resolved_native.should eq("D:\\NewDir\\Starforge")
        ensure
          Lapis::Installer::Win32.reg_delete_tree(Lapis::Installer::Win32::HKEY_CURRENT_USER, "Software\\LapisSpecTest_#{Process.pid}")
          ::LibWin32Installer.w32_CoUninitialize
        end
      end

      it "creates and reads back native Windows .lnk shortcuts via COM IShellLinkW" do
        ::LibWin32Installer.w32_CoInitializeEx(nil, Lapis::Installer::Win32::COINIT_APARTMENTTHREADED)
        tmp_dir = Path.new(Dir.tempdir, "lapis_lnk_spec_#{Process.pid}")
        FileUtils.mkdir_p(tmp_dir)
        begin
          target_exe = ENV["ComSpec"]? || "C:\\Windows\\System32\\cmd.exe"
          lnk_file = tmp_dir.join("TestShortcut.lnk").to_s
          ok = Lapis::Installer::Win32.create_shortcut(lnk_file, target_exe, "/c echo hi", tmp_dir.to_s, target_exe, "Spec Shortcut")
          ok.should be_true
          File.exists?(lnk_file).should be_true
          read_back = Lapis::Installer::Win32.read_shortcut_target(lnk_file)
          read_back.should_not be_nil
          read_back.not_nil!.downcase.should eq(target_exe.gsub('/', '\\').downcase)
        ensure
          FileUtils.rm_rf(tmp_dir) if Dir.exists?(tmp_dir)
          ::LibWin32Installer.w32_CoUninitialize
        end
      end

      it "executes full silent install, Windows registry registration, and standalone uninstall.exe cleanup" do
        repo_root = Path.new(__DIR__).parent
        stub_exe = repo_root.join("bin/lapis_installer_stub.exe")
        next unless File.exists?(stub_exe)

        tmp_root = Path.new(Dir.tempdir, "lapis_e2e_inst_#{Process.pid}")
        stage_dir = tmp_root.join("stage")
        inst_dir = tmp_root.join("installed_app")
        FileUtils.mkdir_p(stage_dir.join("bin"))
        FileUtils.mkdir_p(stage_dir.join("_installer_temp"))
        File.write(stage_dir.join("bin/demo_game.exe"), "MZ_DEMO_EXECUTABLE_PAYLOAD")
        File.write(stage_dir.join("README.txt"), "Hello from Lapis Native Installer!")
        File.write(stage_dir.join("_installer_temp/temp_only.txt"), "ephemeral")

        reg_root = "Software\\LapisSpecE2E_#{Process.pid}"
        reg_prefix = "#{reg_root}\\Uninstall"
        app_id = "LapisSpec.DemoGame.#{Process.pid}"

        manifest = Lapis::Installer::Manifest.new(
          app_id: app_id,
          app_name: "Demo Game",
          app_version: "2.4.0",
          default_dir_name: "DemoGame",
          publisher: "Lapis Engine Specs",
          main_exe_rel: "bin\\demo_game.exe",
          display_icon_rel: "bin\\demo_game.exe",
          add_to_path_rel: nil,
          add_to_path_default: false
        )

        setup_exe = tmp_root.join("demo-game-setup.exe")
        Lapis::Installer::Trailer.pack_installer(stub_exe, stage_dir, manifest, setup_exe)

        begin
          # 1. Run silent installation
          status = Process.run(
            setup_exe.to_s,
            ["--silent", "--user-scope", "--no-shortcuts", "--reg-prefix", reg_prefix, "--dir", inst_dir.to_s]
          )
          status.success?.should be_true

          # 2. Verify extracted payload, generated uninstall.exe, and receipt
          File.exists?(inst_dir.join("bin/demo_game.exe")).should be_true
          File.read(inst_dir.join("README.txt")).should eq("Hello from Lapis Native Installer!")
          File.exists?(inst_dir.join("_installer_temp")).should be_false
          File.exists?(inst_dir.join("uninstall.exe")).should be_true
          File.size(inst_dir.join("uninstall.exe")).should eq(File.size(stub_exe))
          File.exists?(inst_dir.join(".lapis_uninstall.json")).should be_true

          # 3. Verify Windows Registry registration
          Lapis::Installer::Win32.reg_read_string(
            Lapis::Installer::Win32::HKEY_CURRENT_USER,
            "#{reg_prefix}\\#{app_id}",
            "DisplayName"
          ).should eq("Demo Game")
          Lapis::Installer::Win32.reg_read_string(
            Lapis::Installer::Win32::HKEY_CURRENT_USER,
            "#{reg_prefix}\\#{app_id}",
            "DisplayVersion"
          ).should eq("2.4.0")
          Lapis::Installer::Win32.reg_read_string(
            Lapis::Installer::Win32::HKEY_CURRENT_USER,
            "#{reg_prefix}\\#{app_id}",
            "InstallLocation"
          ).should eq(inst_dir.to_s.gsub('/', '\\'))
          Lapis::Installer::Win32.reg_read_dword(
            Lapis::Installer::Win32::HKEY_CURRENT_USER,
            "#{reg_prefix}\\#{app_id}",
            "NoModify"
          ).should eq(1_u32)

          # 4. Run standalone uninstall.exe --silent and verify cleanup
          uninst_status = Process.run(
            inst_dir.join("uninstall.exe").to_s,
            ["--silent", "--reg-prefix", reg_prefix]
          )
          uninst_status.success?.should be_true

          File.exists?(inst_dir.join("bin/demo_game.exe")).should be_false
          File.exists?(inst_dir.join("README.txt")).should be_false
          Lapis::Installer::Win32.reg_read_string(
            Lapis::Installer::Win32::HKEY_CURRENT_USER,
            "#{reg_prefix}\\#{app_id}",
            "DisplayName"
          ).should be_nil
        ensure
          Lapis::Installer::Win32.reg_delete_tree(Lapis::Installer::Win32::HKEY_CURRENT_USER, reg_root)
          sleep 100.milliseconds
          FileUtils.rm_rf(tmp_root) if Dir.exists?(tmp_root)
        end
      end
    end
  {% end %}
end
