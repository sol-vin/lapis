require "./spec_helper"
require "../src/commands/android_audit"
require "../src/core/tool_checker"
require "../../../src/libgodot/editor/apk_signer"
require "yaml"

describe "Lapis Android Cross-Compilation, 16KB ELF Verifier & APK Audit" do
  describe "De-Makeification (ToolChecker)" do
    it "marks GNU Make as optional so Lapis never hard-requires make" do
      status = Lapis::Core::ToolChecker.check_make
      status.required.should be_false
    end
  end

  describe "Static Source Compatibility Audit (AndroidAudit.audit_project)" do
    it "passes clean Lapis template and basic_demo projects" do
      root = LapisSpecHelper.repo_root
      tpl_findings = Lapis::Commands::AndroidAudit.audit_project(root.join("template"))
      tpl_findings.select { |f| f.severity == :error }.should be_empty

      demo_findings = Lapis::Commands::AndroidAudit.audit_project(root.join("examples/basic_demo"))
      demo_findings.select { |f| f.severity == :error }.should be_empty
    end

    it "flags desktop-only @[Link(\"libgodot\")] and unguarded Process.run without flag?(:android) guards" do
      tmp_dir = Path.new(Dir.tempdir, "lapis_android_audit_spec_#{Time.utc.to_unix_ms}")
      FileUtils.mkdir_p(tmp_dir.join("src"))
      begin
        File.write(tmp_dir.join("project.godot"), "config_version=5\n[application]\nconfig/name=\"Test\"\n")
        File.write(tmp_dir.join("src/main.cr"), <<-CR)
          @[Link("libgodot")]
          lib LibFoo
          end

          def bad_proc
            Process.run("echo", ["hi"])
          end
        CR

        findings = Lapis::Commands::AndroidAudit.audit_project(tmp_dir)
        findings.select { |f| f.severity == :error }.should_not be_empty
        patterns = findings.map(&.pattern)
        patterns.any?(&.includes?("libgodot")).should be_true
        patterns.any?(&.includes?("subprocess")).should be_true
      ensure
        FileUtils.rm_rf(tmp_dir) if Dir.exists?(tmp_dir)
      end
    end
  end

  describe "ELF64 16KB Page Alignment & ABI Verifier (AndroidAudit.verify_elf_bytes)" do
    it "verifies real compiled arm64-v8a and x86_64 libgame.so binaries" do
      root = LapisSpecHelper.repo_root
      arm64_so = root.join("template/addons/crystal_integration/bin/android/arm64-v8a/libgame.so")
      x64_so = root.join("template/addons/crystal_integration/bin/android/x86_64/libgame.so")

      if File.exists?(arm64_so)
        arm_res = Lapis::Commands::AndroidAudit.verify_elf_file(arm64_so, expected_abi: "arm64-v8a")
        arm_res.valid.should be_true
        arm_res.machine.should eq(183_u16) # EM_AARCH64
        arm_res.min_load_align.should be >= 16384_u64
        arm_res.exports_init.should be_true
        arm_res.errors.should be_empty
      end

      if File.exists?(x64_so)
        x64_res = Lapis::Commands::AndroidAudit.verify_elf_file(x64_so, expected_abi: "x86_64")
        x64_res.valid.should be_true
        x64_res.machine.should eq(62_u16) # EM_X86_64
        x64_res.min_load_align.should be >= 16384_u64
        x64_res.exports_init.should be_true
        x64_res.errors.should be_empty
      end
    end

    it "verifies Phase 3 Android Editor dynamic bridge (libcrystal_bridge.so) and editor plugin (libplugin.so) for arm64-v8a & x86_64 when built" do
      root = LapisSpecHelper.repo_root
      {
        "arm64-v8a" => 183_u16,
        "x86_64"    => 62_u16,
      }.each do |abi, expected_machine|
        bridge_so = root.join("addons/crystal_integration/bin/android/#{abi}/libcrystal_bridge.so")
        plugin_so = root.join("addons/crystal_integration/bin/android/#{abi}/libplugin.so")

        if File.exists?(bridge_so)
          b_res = Lapis::Commands::AndroidAudit.verify_elf_file(bridge_so, expected_abi: abi)
          b_res.errors.should be_empty
          b_res.valid.should be_true
          b_res.machine.should eq(expected_machine)
          b_res.min_load_align.should be >= 16384_u64
          b_res.exports_init.should be_true
        end

        if File.exists?(plugin_so)
          p_res = Lapis::Commands::AndroidAudit.verify_elf_file(plugin_so, expected_abi: abi, expected_symbol: "crystal_godot_init")
          p_res.errors.should be_empty
          p_res.valid.should be_true
          p_res.machine.should eq(expected_machine)
          p_res.min_load_align.should be >= 16384_u64
          p_res.exports_init.should be_true
        end
      end
    end

    it "rejects non-ELF payloads and wrong-ABI binaries" do
      bad = Bytes[0x00, 0x01, 0x02, 0x03, 0x04]
      res = Lapis::Commands::AndroidAudit.verify_elf_bytes(bad, expected_abi: "arm64-v8a")
      res.valid.should be_false

      root = LapisSpecHelper.repo_root
      arm64_so = root.join("template/addons/crystal_integration/bin/android/arm64-v8a/libgame.so")
      if File.exists?(arm64_so)
        mismatch = Lapis::Commands::AndroidAudit.verify_elf_file(arm64_so, expected_abi: "x86_64")
        mismatch.valid.should be_false
        mismatch.errors.any?(&.includes?("ELF machine mismatch")).should be_true
      end
    end
  end

  describe "APK Structural, ELF & Signature Verifier (AndroidAudit.verify_apk)" do
    it "verifies real packaged basic-demo.apk and template.apk (v2/v3 signed, 16KB ELF aligned, zero editor leaks)" do
      root = LapisSpecHelper.repo_root
      [
        root.join("examples/basic_demo/dist/basic-demo.apk"),
        root.join("template/dist/template.apk"),
      ].each do |apk_path|
        if File.exists?(apk_path)
          res = Lapis::Commands::AndroidAudit.verify_apk(apk_path, expected_abis: ["arm64-v8a", "x86_64"])
          res.valid.should be_true
          res.has_v2_or_v1_sig.should be_true
          res.errors.should be_empty
          res.elf_results.keys.sort.should eq(["arm64-v8a", "x86_64"])
          res.elf_results.each_value do |elf|
            elf.valid.should be_true
            elf.min_load_align.should be >= 16384_u64
            elf.exports_init.should be_true
          end
        end
      end
    end

    it "aligns (16KB .so) and signs a real 52 MB Godot APK in 100% pure Crystal (Lapis::ApkSigner) passing Google zipalign & apksigner" do
      root = LapisSpecHelper.repo_root
      src_apk = root.join("examples/basic_demo/dist/basic-demo.apk")
      next unless File.exists?(src_apk)

      unsigned_apk = Path.new(Dir.tempdir, "lapis_pure_unsigned_#{Time.utc.to_unix_ms}.apk")
      signed_apk = Path.new(Dir.tempdir, "lapis_pure_signed_#{Time.utc.to_unix_ms}.apk")
      begin
        # Strip existing APK Signing Block & v1 signatures by rebuilding clean ZIP from Central Directory
        raw_bytes = File.open(src_apk, "rb") { |f| f.getb_to_end }
        unsigned_bytes = Lapis::ApkSigner.align_zip_bytes(raw_bytes, so_page_align: 4_u32, strip_v1_sigs: true)
        File.open(unsigned_apk, "wb") { |f| f.write(unsigned_bytes) }

        # Confirm stripped APK is genuinely unsigned
        unsigned_audit = Lapis::Commands::AndroidAudit.verify_apk(unsigned_apk, expected_abis: ["arm64-v8a", "x86_64"])
        unsigned_audit.has_v2_or_v1_sig.should be_false

        # Re-align to 16KB page boundaries and sign with pure-Crystal APK Signature Scheme v2
        Lapis::ApkSigner.align_and_sign_apk(unsigned_apk, signed_apk)
        File.exists?(signed_apk).should be_true

        audit = Lapis::Commands::AndroidAudit.verify_apk(signed_apk, expected_abis: ["arm64-v8a", "x86_64"])
        audit.errors.should be_empty
        audit.valid.should be_true
        audit.has_v2_or_v1_sig.should be_true

        tc = Lapis::Commands::AndroidToolchain.resolve(root)
        if zipalign = tc.zipalign_bin
          za_out = IO::Memory.new
          za_status = Process.run(zipalign, ["-c", "-P", "16", "4", signed_apk.to_s], output: za_out, error: za_out)
          za_status.success?.should be_true
        end

        if apksigner = tc.apksigner_bin
          as_out = IO::Memory.new
          env_h = {"PATH" => tc.tool_env_path}
          if jb = tc.java_bin
            env_h["JAVA_HOME"] = Path.new(jb).parent.parent.to_s
          end
          as_status = {% if flag?(:win32) %}
                        Process.run("cmd.exe", ["/c", apksigner.gsub('/', '\\'), "verify", "--verbose", signed_apk.to_s], env: env_h, output: as_out, error: as_out)
                      {% else %}
                        Process.run(apksigner, ["verify", "--verbose", signed_apk.to_s], env: env_h, output: as_out, error: as_out)
                      {% end %}
          unless as_status.success?
            fail "apksigner verify failed:\n#{as_out}"
          end
          as_out.to_s.should contain("Verified using v2 scheme (APK Signature Scheme v2): true")
        end
      ensure
        File.delete(unsigned_apk) if File.exists?(unsigned_apk)
        File.delete(signed_apk) if File.exists?(signed_apk)
      end
    end

    it "rejects fake or incomplete ZIP archives masquerading as APKs" do
      fake_apk = Path.new(Dir.tempdir, "fake_stub_#{Time.utc.to_unix_ms}.apk")
      begin
        File.open(fake_apk, "wb") do |f|
          Compress::Zip::Writer.open(f) do |zip|
            zip.add("AndroidManifest.xml", "stub")
          end
        end

        res = Lapis::Commands::AndroidAudit.verify_apk(fake_apk, expected_abis: ["arm64-v8a"])
        res.valid.should be_false
        res.errors.any?(&.includes?("suspiciously small")).should be_true
        res.errors.any?(&.includes?("classes.dex")).should be_true
        res.errors.any?(&.includes?("unsigned")).should be_true
      ensure
        File.delete(fake_apk) if File.exists?(fake_apk)
      end
    end
  end

  describe "Composite GitHub Action `.github/actions/setup-lapis-android/action.yml`" do
    it "exists and parses as valid composite GitHub Action YAML" do
      action_path = LapisSpecHelper.repo_root.join(".github/actions/setup-lapis-android/action.yml")
      File.exists?(action_path).should be_true
      doc = YAML.parse(File.read(action_path))
      doc["runs"]["using"].as_s.should eq("composite")
      doc["outputs"].as_h.has_key?("crystal-android-bin").should be_true
    end
  end
end
