# tools/lapis/spec/platform_spec.cr
require "./spec_helper"

describe "Lapis Platform-Specific Operations" do
  describe "platform identification and extensions" do
    it "identifies the current host platform" do
      plat = Lapis::Core::Env.current_platform
      ["windows", "linux", "macos"].should contain(plat)
    end

    it "resolves the appropriate dynamic library extension" do
      ext = Lapis::Core::Env.dll_ext
      if Lapis::Core::Env.windows?
        ext.should eq("dll")
      elsif Lapis::Core::Env.macos?
        ext.should eq("dylib")
      else
        ext.should eq("so")
      end
    end

    it "resolves the appropriate executable extension" do
      ext = Lapis::Core::Env.exe_ext
      if Lapis::Core::Env.windows?
        ext.should eq(".exe")
      else
        ext.should eq("")
      end
    end

    it "resolves the appropriate path separator" do
      sep = Lapis::Core::Env.path_sep
      if Lapis::Core::Env.windows?
        sep.should eq(";")
      else
        sep.should eq(":")
      end
    end

    it "resolves appropriate linker flags" do
      flags = Lapis::Core::Env.link_flags
      if Lapis::Core::Env.windows?
        flags.should contain("/DLL")
        flags.should contain("crystal_godot_init")
      elsif Lapis::Core::Env.macos?
        flags.should eq("-dynamiclib")
      else
        flags.should eq("-shared")
      end
    end
  end

  describe "foreign and native binary classification" do
    it "classifies native and foreign binaries correctly" do
      if Lapis::Core::Env.windows?
        Lapis::Core::Env.is_native_binary?("game.dll").should be_true
        Lapis::Core::Env.is_native_binary?("game.exe").should be_true
        Lapis::Core::Env.is_foreign_binary?("game.so").should be_true
        Lapis::Core::Env.is_foreign_binary?("game.dylib").should be_true
        Lapis::Core::Env.is_foreign_binary?("game.deb").should be_true
      elsif Lapis::Core::Env.linux?
        Lapis::Core::Env.is_native_binary?("game.so").should be_true
        Lapis::Core::Env.is_foreign_binary?("game.dll").should be_true
        Lapis::Core::Env.is_foreign_binary?("game.exe").should be_true
        Lapis::Core::Env.is_foreign_binary?("game.dylib").should be_true
      elsif Lapis::Core::Env.macos?
        Lapis::Core::Env.is_native_binary?("game.dylib").should be_true
        Lapis::Core::Env.is_foreign_binary?("game.dll").should be_true
        Lapis::Core::Env.is_foreign_binary?("game.so").should be_true
      end
    end

    it "purges foreign binaries without removing native ones" do
      LapisSpecHelper.with_temp_dir("purge_test") do |dir|
        # Create a mock native file and mock foreign file
        native_file = dir.join(Lapis::Core::Env.windows? ? "test.dll" : (Lapis::Core::Env.macos? ? "test.dylib" : "test.so"))
        foreign_file = dir.join(Lapis::Core::Env.windows? ? "test.so" : "test.dll")

        File.write(native_file, "dummy native content")
        File.write(foreign_file, "dummy foreign content")

        File.exists?(native_file).should be_true
        File.exists?(foreign_file).should be_true

        purged = Lapis::Core::Env.purge_foreign_binaries(dir)
        purged.should be >= 1

        File.exists?(native_file).should be_true
        File.exists?(foreign_file).should be_false
      end
    end
  end

  describe "Windows & Linux zero-Crystal-dep installer and packaging definitions" do
    it "verifies install_deps.ps1 defaults to companion tools (vctools, radare2, git) without Make or mandatory Crystal" do
      deps_ps1 = LapisSpecHelper.repo_root.join("scripts/windows/install_deps.ps1")
      File.exists?(deps_ps1).should be_true
      content = File.read(deps_ps1)
      content.should contain("$ProgressPreference = \"SilentlyContinue\"")
      content.should contain("$Tools = @(\"vctools\", \"radare2\", \"git\")")
      content.should_not contain("make-4.4.1-without-guile-w32-bin.zip")
      content.should_not contain("Install-PortableMake")
      content.should contain("Install-PortableGit")
      content.should contain("Install-PortableRadare2")
      content.should contain("vs_buildtools.exe")
      content.should_not contain("1.15.1")
      content.should_not contain("CrystalLang.Crystal")
      content.should_not contain("crystalline_x86_64-windows.zip")
      content.should contain("Register-CrystalEnvironment")
      content.should contain("SendMessageTimeout")
    end

    it "verifies native Windows GUI installer and package.cr bundle embedded compiler & runtime libs without make.exe, mandatory Crystal, or Inno Setup" do
      File.exists?(LapisSpecHelper.repo_root.join("packaging/windows/lapis_installer.iss")).should be_false
      stub_src = LapisSpecHelper.repo_root.join("tools/installer/lapis_installer_stub.cr")
      engine_src = LapisSpecHelper.repo_root.join("tools/installer/engine.cr")
      manifest_src = LapisSpecHelper.repo_root.join("tools/installer/manifest.cr")
      File.exists?(stub_src).should be_true
      File.exists?(engine_src).should be_true
      File.exists?(manifest_src).should be_true

      engine_content = File.read(engine_src)
      engine_content.should contain("Software\\\\Microsoft\\\\Windows\\\\CurrentVersion\\\\Uninstall")
      engine_content.should contain("uninstall.exe")
      engine_content.should contain(".lapis_uninstall.json")
      engine_content.should contain("install_deps.log")

      install_ps1 = LapisSpecHelper.repo_root.join("scripts/windows/install.ps1")
      install_content = File.read(install_ps1)
      install_content.should contain("raw.githubusercontent.com/sol-vin/lapis/master/scripts/windows/install_deps.ps1")
      install_content.should_not contain("raw.githubusercontent.com/sol-vin/lapis/main/")
      install_content.should contain("@(\"vctools\", \"radare2\", \"git\")")
      install_content.should_not contain("\"make\"")

      pkg_cr = File.read(LapisSpecHelper.repo_root.join("tools/lapis/src/commands/package.cr"))
      pkg_cr.should contain("Depends: libc6, libstdc++6, zlib1g")
      pkg_cr.should_not contain("Depends: crystal")
      pkg_cr.should_not contain("find_iscc")
      pkg_cr.should contain("liblapis_compiler.so")
      pkg_cr.should contain("lapis_compiler.dll")
      pkg_cr.should contain("Lapis::Installer::Trailer.pack_installer")
    end
  end

  # Platform-specific conditional suites
  {% if flag?(:windows) %}
    describe "Windows-Specific Features" do
      it "validates PowerShell AST syntax for Windows installer scripts" do
        ["scripts/windows/install_deps.ps1", "scripts/windows/install.ps1"].each do |rel|
          ps_file = LapisSpecHelper.repo_root.join(rel).to_s.gsub("'", "''")
          cmd = "$errs = $null; [void][System.Management.Automation.Language.Parser]::ParseFile('#{ps_file}', [ref]$null, [ref]$errs); if ($errs.Count -gt 0) { $errs | ForEach-Object { Write-Error $_.ToString() }; exit 1 }"
          res = Lapis::Core::ProcessRunner.capture("powershell.exe", ["-NoProfile", "-NonInteractive", "-Command", cmd])
          res[:status].success?.should be_true, "PowerShell syntax error in #{rel}:\n#{res[:output]}\n#{res[:error]}"
        end
      end

      it "has valid native Lapis Windows installer stub & companion task definitions" do
        tasks = Lapis::Commands::Package.lapis_toolchain_companion_tasks
        ids = tasks.map(&.id)
        ids.should contain("vctools")
        ids.should contain("radare2")
        ids.should contain("git")
        ids.should contain("crystal")
        ids.should_not contain("crystalline")
        ids.should_not contain("innosetup")

        res_file = LapisSpecHelper.repo_root.join("rsrc/windows/installer_manifest.res")
        File.exists?(res_file).should be_true
        File.size(res_file).should be > 500
      end

      it "lists complete Windows runtime dependencies" do
        bins = Lapis::Core::Env.platform_bin_files
        bins.should contain("crystal_bridge.dll")
        bins.should contain("gc.dll")
        bins.should contain("iconv-2.dll")
        bins.should contain("pcre2-8.dll")
        bins.should contain("libgodot.dll")
      end

      it "verifies ToolChecker check_all contains zero legacy Inno Setup checks" do
        statuses = Lapis::Core::ToolChecker.check_all
        statuses.map(&.name).should_not contain("innosetup")
      end
    end
  {% elsif flag?(:linux) %}
    describe "Linux-Specific Features" do
      it "lists complete Linux runtime dependencies" do
        bins = Lapis::Core::Env.platform_bin_files
        bins.should contain("crystal_bridge.so")
        bins.should contain("libgodot.so")
      end
    end
  {% elsif flag?(:darwin) %}
    describe "macOS-Specific Features" do
      it "lists complete macOS runtime dependencies" do
        bins = Lapis::Core::Env.platform_bin_files
        bins.should contain("crystal_bridge.dylib")
        bins.should contain("libgodot.dylib")
      end
    end
  {% end %}
end
