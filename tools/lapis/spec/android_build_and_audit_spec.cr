require "./spec_helper"
require "../src/commands/android_audit"
require "../src/commands/editor"
require "../src/commands/android_profile"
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

  describe "Physical USB Device Selection & Hardware Profiler Parsers (Editor / AndroidProfile)" do
    it "prefers physical USB-C devices over emulators and flags unauthorized devices cleanly" do
      sample_adb = <<-ADB
      List of devices attached
      emulator-5554          device product:sdk_gphone64_x86_64 model:sdk_gphone64_x86_64 device:emu64xa
      R5CX12345AB            device usb:1-2 product:q5quew model:SM_F946U1 device:q5q transport_id:4
      ADB
      entries = Lapis::Commands::Editor.parse_adb_devices(sample_adb)
      entries.size.should eq(2)
      sel, entry = Lapis::Commands::Editor.select_android_device_serial(entries, prefer_usb: true)
      sel.should eq("R5CX12345AB")
      entry.should_not be_nil
      entry.not_nil!.model.should eq("SM_F946U1")
      entry.not_nil!.is_emulator.should be_false

      unauth_adb = "List of devices attached\nR5CX12345AB            unauthorized usb:1-2 transport_id:5\n"
      unauth_entries = Lapis::Commands::Editor.parse_adb_devices(unauth_adb)
      sel2, entry2 = Lapis::Commands::Editor.select_android_device_serial(unauth_entries, prefer_usb: true)
      sel2.should be_nil
      entry2.not_nil!.state.should eq("unauthorized")
    end

    it "classifies Galaxy Z Fold 5 Cover (2316x904) vs Unfolded Main (2176x1812) displays and parses telemetry" do
      Lapis::Commands::AndroidProfile.classify_display_posture("SM-F946U1", 904, 2316)
        .should eq("Folded Cover Display (2316x904)")
      Lapis::Commands::AndroidProfile.classify_display_posture("SM-F946U1", 1812, 2176)
        .should eq("Unfolded Main Display (2176x1812)")

      ts_sample = <<-TS
      missedFrames = 0
      layerName = SurfaceView[vin.sol.lsdjam2026/com.godot.game.GodotAppLauncher](BLAST)#180
      totalFrames = 240
      droppedFrames = 0
      averageFPS = 119.420
      present2present histogram is as below:
      8ms=180 9ms=55 16ms=5
      latch2present histogram is as below:
      TS
      ts = Lapis::Commands::AndroidProfile.parse_timestats(ts_sample, "vin.sol.lsdjam2026")
      ts.average_fps.should be_close(119.42, 0.01)
      ts.total_frames.should eq(240)
      ts.p50_present_ms.should eq(8.0)
      ts.p95_present_ms.should eq(9.0)

      gfx_sample = <<-GFX
      Total frames rendered: 240
      Janky frames: 3 (1.25%)
      50th percentile: 5ms
      90th percentile: 7ms
      95th percentile: 8ms
      99th percentile: 11ms
      Number Missed Vsync: 0
      50th gpu percentile: 4ms
      90th gpu percentile: 6ms
      95th gpu percentile: 7ms
      99th gpu percentile: 9ms
      GFX
      gfx = Lapis::Commands::AndroidProfile.parse_gfxinfo(gfx_sample)
      gfx.total_frames.should eq(240)
      gfx.janky_pct.should be_close(1.25, 0.01)
      gfx.cpu_p95_ms.should eq(8.0)
      gfx.gpu_p95_ms.should eq(7.0)

      log_sample = <<-LOG
      I/godot   ( 9912): [MobilePerf] {"fps":119.8,"frame_ms_avg":8.34,"frame_ms_p95":8.9,"frame_ms_p99":10.2,"process_ms":1.2,"physics_ms":0.4,"draw_calls":148,"primitives":52400,"objects":210,"vram_mb":92.5,"static_mem_mb":48.2,"gc_heap_mb":24.0,"window_w":2176,"window_h":1812,"viewport_w":1088,"viewport_h":906,"refresh_hz":120.0,"render_scale":0.5,"mobile_fast":true}
      LOG
      eng = Lapis::Commands::AndroidProfile.parse_mobile_perf_jsonl(log_sample)
      eng.samples.should eq(1)
      eng.avg_fps.should be_close(119.8, 0.01)
      eng.draw_calls.should be_close(148.0, 0.01)
      eng.viewport_w.should eq(1088)
      eng.viewport_h.should eq(906)
      eng.refresh_hz.should eq(120.0)

      Lapis::Commands::AndroidProfile.parse_meminfo_pss_mb("        TOTAL PSS:   312320       TOTAL RSS:   450000").should be_close(305.0, 0.1)
      Lapis::Commands::AndroidProfile.parse_battery_temp_c("  level: 85\n  temperature: 342\n").should be_close(34.2, 0.01)
    end
  end

  describe "Godot Android Editor Self-Hosted Compiler (`liblapis_compiler.so`) & Offline SDK" do
    it "stages offline lapis_sdk.zip and Bionic link kits with .gdignore inside addons/crystal_integration/rsrc" do
      root = LapisSpecHelper.repo_root
      ["arm64-v8a", "x86_64"].each do |abi|
        kit = root.join("rsrc/android", abi)
        File.exists?(kit.join("libgc.a")).should be_true
        File.exists?(kit.join("libpcre2-8.a")).should be_true
        File.exists?(kit.join("crystal_bridge.o")).should be_true
        File.exists?(kit.join("sysroot/libc++_static.a")).should be_true
        File.exists?(kit.join("sysroot/libc.so")).should be_true
        File.exists?(kit.join("sysroot/libz.so")).should be_true
      end

      LapisSpecHelper.with_temp_dir("sdk_pack_spec") do |dir|
        rsrc_dir = dir.join("addons/crystal_integration/rsrc")
        sdk_zip = rsrc_dir.join("sdk/lapis_sdk.zip")
        crystal_exe = ENV["CRYSTAL"]?.presence || Process.find_executable("crystal") || "crystal"
        status = Process.run(
          crystal_exe,
          ["run", root.join("scripts/pack_lapis_sdk.cr").to_s, "--", root.to_s, sdk_zip.to_s],
          chdir: root.to_s
        )
        status.success?.should be_true
        File.exists?(rsrc_dir.join(".gdignore")).should be_true
        File.exists?(sdk_zip).should be_true
        File.size(sdk_zip).should be > 500_000
        File.exists?(rsrc_dir.join("sdk/lapis_sdk.sha256")).should be_true
      end
    end

    it "verifies 16KB page alignment and C ABI symbol exports on Android liblapis_compiler.so (arm64-v8a & x86_64) when built" do
      root = LapisSpecHelper.repo_root
      {
        "arm64-v8a" => 183_u16,
        "x86_64"    => 62_u16,
      }.each do |abi, expected_machine|
        comp_so = root.join("addons/crystal_integration/bin/android/#{abi}/liblapis_compiler.so")
        next unless File.exists?(comp_so)

        %w[lapis_compiler_version lapis_compiler_init lapis_compiler_build lapis_compiler_lld].each do |sym|
          res = Lapis::Commands::AndroidAudit.verify_elf_file(comp_so, expected_abi: abi, expected_symbol: sym)
          res.errors.should be_empty
          res.valid.should be_true
          res.machine.should eq(expected_machine)
          res.min_load_align.should be >= 16384_u64
          res.exports_init.should be_true
        end

        # Verify internal LLVM / BoehmGC symbols are hidden by --version-script (zero GPU driver / host symbol leaks)
        leak_check = Lapis::Commands::AndroidAudit.verify_elf_file(comp_so, expected_abi: abi, expected_symbol: "LLVMContextCreate")
        leak_check.exports_init.should be_false

        # Verify PT_GNU_EH_FRAME (0x6474e550) is present on both libplugin.so and liblapis_compiler.so so Crystal rescue blocks unwind cleanly on Android Bionic
        [
          root.join("addons/crystal_integration/bin/android/#{abi}/libplugin.so"),
          comp_so,
        ].each do |so_file|
          next unless File.exists?(so_file)
          has_eh_frame = File.open(so_file, "rb") do |io|
            hdr = Bytes.new(64)
            io.read_fully(hdr)
            phoff = IO::ByteFormat::LittleEndian.decode(UInt64, hdr[32, 8])
            phentsize = IO::ByteFormat::LittleEndian.decode(UInt16, hdr[54, 2])
            phnum = IO::ByteFormat::LittleEndian.decode(UInt16, hdr[56, 2])
            found = false
            phnum.times do |idx|
              io.seek(phoff + idx.to_u64 * phentsize.to_u64)
              ph = Bytes.new(4)
              io.read_fully(ph)
              if IO::ByteFormat::LittleEndian.decode(UInt32, ph) == 0x6474e550_u32
                found = true
                break
              end
            end
            found
          end
          has_eh_frame.should be_true
        end
      end
    end

    it "compiles dual-mode Android libgame.so with multi-module incremental cache reuse, native Zlib/Iconv, and symlink-free source addons" do
      root = LapisSpecHelper.repo_root
      tc = Lapis::Commands::AndroidToolchain.resolve(root)
      next unless Lapis::EmbeddedCompiler.available?(root.to_s) && tc.deps_ready?("x86_64")

      LapisSpecHelper.with_temp_dir("and_mm") do |dir|
        proj = dir.join("mini_game")
        cache_dir = Lapis::Commands::Build.android_cache_dir(proj, "x86_64")
        FileUtils.rm_rf(cache_dir) if Dir.exists?(cache_dir)
        begin
          FileUtils.mkdir_p(proj.join("src"))
          FileUtils.mkdir_p(proj.join("addons/crystal_integration"))
          FileUtils.mkdir_p(proj.join("addons/mini_source_addon/src"))
          File.copy(root.join("addons/crystal_integration/crystal.gdextension").to_s, proj.join("addons/crystal_integration/crystal.gdextension").to_s)
          File.write(proj.join("project.godot"), "config_version=5\n[application]\nconfig/name=\"MiniAndGame\"\nconfig/features=PackedStringArray(\"4.8\")\n")
          File.write(proj.join("godot-version.yml"), "version: \"4.8-stable\"\n")

          # Symlink-free source addon inside addons/<name>/src/<name>.cr (no lib/mini_source_addon symlink!)
          File.write(proj.join("addons/mini_source_addon/src/mini_source_addon.cr"), <<-CR)
            module MiniSourceAddon
              def self.banner(tag : String) : String
                "addon_ok_\#{tag}"
              end
            end
          CR

          # Main entrypoint exercising native Compress::Gzip (-lz), Bionic String#encode (iconv), closure ~proc, and source addon
          main_cr = proj.join("src/main.cr")
          write_main = ->(tag : String) do
            File.write(main_cr, <<-CR)
              require "lapis"
              require "compress/gzip"
              require "mini_source_addon"

              node MiniAndroidProbeNode < Node do
                def _ready : Void
                  fn = ->(s : String) { MiniSourceAddon.banner(s) }
                  io = IO::Memory.new
                  Compress::Gzip::Writer.open(io) { |gz| gz.print(fn.call("#{tag}")) }
                  io.rewind
                  dec = Compress::Gzip::Reader.open(io, &.gets_to_end)
                  u16 = dec.encode("UTF-16LE")
                  Godot.print(String.new(u16, "UTF-16LE"))
                end
              end
            CR
          end
          write_main.call("v1")

          # 1. Cold multi-module debug cross-build -> x86_64 via CLI subprocess
          res1 = LapisSpecHelper.run_lapis(["build", "android", "-p", proj.to_s, "--abi=x86_64"])
          res1.success?.should be_true

          out_so = proj.join("addons/crystal_integration/bin/android/x86_64/libgame.so")
          File.exists?(out_so).should be_true

          # Verify BOTH crystal_library_init (standalone APK) AND crystal_godot_init (Android Editor dlopen) are exported
          elf_lib = Lapis::Commands::AndroidAudit.verify_elf_file(out_so, expected_abi: "x86_64", expected_symbol: "crystal_library_init")
          elf_lib.valid.should be_true
          elf_lib.min_load_align.should be >= 16384_u64
          elf_lib.exports_init.should be_true

          elf_ed = Lapis::Commands::AndroidAudit.verify_elf_file(out_so, expected_abi: "x86_64", expected_symbol: "crystal_godot_init")
          elf_ed.exports_init.should be_true

          # Verify multi-module object cache emitted multiple .o units and incremental edit only re-emits modified module(s)
          cold_objs = Dir.glob(cache_dir.join("**/*.o").to_s.gsub('\\', '/'))
          cold_objs.size.should be > 10

          sleep 50.milliseconds
          inc_mark = Time.utc
          sleep 50.milliseconds
          write_main.call("v2")

          res2 = LapisSpecHelper.run_lapis(["build", "android", "-p", proj.to_s, "--abi=x86_64"])
          res2.success?.should be_true

          reemitted = Dir.glob(cache_dir.join("**/*.o").to_s.gsub('\\', '/')).count do |op|
            (File.info?(op).try(&.modification_time) || Time.unix(0)) >= inc_mark
          end
          reemitted.should be >= 1
          reemitted.should be < (cold_objs.size // 4)
        ensure
          FileUtils.rm_rf(cache_dir) if Dir.exists?(cache_dir) && !cache_dir.to_s.starts_with?(proj.to_s)
        end
      end
    end

    it "strips unbuilt web.* and android.* entries from secondary Crystal sub-addon manifests in unified game projects" do
      LapisSpecHelper.with_temp_dir("unified_subaddon_gdext_spec") do |proj|
        ci_dir = proj.join("addons/crystal_integration")
        sub_dir = proj.join("addons/diorite")
        FileUtils.mkdir_p(ci_dir)
        FileUtils.mkdir_p(sub_dir)
        File.write(ci_dir.join("crystal.gdextension"), "[configuration]\nentry_symbol = \"crystal_library_init\"\n\n[libraries]\nwindows.debug.x86_64 = \"res://addons/crystal_integration/bin/crystal_bridge.dll\"\n")
        File.write(
          sub_dir.join("diorite.gdextension"),
          <<-GDEXT
          [configuration]
          entry_symbol = "crystal_library_init"

          [libraries]
          windows.debug.x86_64 = "res://addons/diorite/bin/crystal_bridge.dll"
          android.release.arm64 = "res://addons/diorite/bin/android/arm64-v8a/libgame.so"
          web.release.wasm32 = "res://addons/diorite/bin/web/game.wasm"
          GDEXT
        )

        Lapis::Commands::Build.ensure_web_gdextension(proj)
        Lapis::Commands::Build.ensure_android_gdextension(proj)

        ci_txt = File.read(ci_dir.join("crystal.gdextension"))
        ci_txt.should contain("web.release.wasm32 = \"res://addons/crystal_integration/bin/web/game.wasm\"")
        ci_txt.should contain("android.release.arm64 = \"res://addons/crystal_integration/bin/android/arm64-v8a/libgame.so\"")

        sub_txt = File.read(sub_dir.join("diorite.gdextension"))
        sub_txt.should contain("windows.debug.x86_64 = \"res://addons/diorite/bin/crystal_bridge.dll\"")
        sub_txt.should_not contain("res://addons/diorite/bin/web/game.wasm")
        sub_txt.should_not contain("res://addons/diorite/bin/android/arm64-v8a/libgame.so")
      end
    end
  end
end
