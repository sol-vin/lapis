require "./spec_helper"
require "../src/core/crystal_toolchain"

describe Lapis::Core::CrystalToolchain do
  it "resolves fork vs upstream provider configuration from crystal-toolchain.yml and environment overrides" do
    root_manifest = LapisSpecHelper.repo_root.join("crystal-toolchain.yml")
    File.exists?(root_manifest).should be_true

    fork_cfg = Lapis::Core::CrystalToolchain.provider_config("fork", root_manifest, {} of String => String)
    fork_cfg.fork?.should be_true
    fork_cfg.repo.should eq("sol-vin/crystal")
    fork_cfg.ref.should eq("wasm32-emscripten")
    fork_cfg.llvm_major.should eq(24)

    up_cfg = Lapis::Core::CrystalToolchain.provider_config("upstream", root_manifest, {} of String => String)
    up_cfg.upstream?.should be_true
    up_cfg.repo.should eq("crystal-lang/crystal")
    up_cfg.llvm_major.should be >= 20

    # Verify single-env switch to upstream + custom ref override
    switched = Lapis::Core::CrystalToolchain.active_config(
      root_manifest,
      {"LAPIS_CRYSTAL_PROVIDER" => "upstream", "LAPIS_CRYSTAL_REF" => "1.25.0"}
    )
    switched.upstream?.should be_true
    switched.repo.should eq("crystal-lang/crystal")
    switched.ref.should eq("1.25.0")
  end

  it "accurately distinguishes incomplete pre-1.24 stdlib trees from full 6-capability stdlib trees" do
    LapisSpecHelper.with_temp_dir("crystal_cap_probe") do |dir|
      # 1. Incomplete upstream stdlib missing WASM/Android/VFS/DSO capabilities
      partial_src = dir.join("partial/src")
      FileUtils.mkdir_p(partial_src.join("compiler/crystal/codegen"))
      FileUtils.mkdir_p(partial_src.join("compiler/crystal/semantic"))
      FileUtils.mkdir_p(partial_src.join("crystal/system/unix"))
      FileUtils.mkdir_p(partial_src.join("exception/call_stack"))
      File.write(partial_src.join("prelude.cr"), "# prelude\n")
      File.write(partial_src.join("lib_c.cr"), "lib LibC; end\n")
      File.write(partial_src.join("compiler/crystal/compiler.cr"), "class Crystal::Compiler; end\n")
      File.write(partial_src.join("compiler/crystal/codegen/target.cr"), "class Target; end\n")
      File.write(partial_src.join("compiler/crystal/semantic/flags.cr"), "def default_flags; end\n")
      File.write(partial_src.join("crystal/system/unix/dir.cr"), "def tempdir; \"/tmp\"; end\n")
      File.write(partial_src.join("crystal/system/unix/time.cr"), "ANDROID_TZDATA = [] of String\n")
      File.write(partial_src.join("exception/call_stack/elf.cr"), "File.open(\"/proc/self/exe\")\n")

      rep_partial = Lapis::Core::CrystalToolchain.probe_capabilities(nil, partial_src)
      rep_partial.passed_count.should eq(0)
      rep_partial.all_ready?.should be_false
      rep_partial.wasm_ready?.should be_false
      rep_partial.android_ready?.should be_false
      rep_partial.embedded_compiler_ready?.should be_false

      # 2. Complete future upstream stdlib with all 6 capabilities landed
      ready_src = dir.join("ready/src")
      FileUtils.mkdir_p(ready_src.join("compiler/crystal/codegen"))
      FileUtils.mkdir_p(ready_src.join("compiler/crystal/semantic"))
      FileUtils.mkdir_p(ready_src.join("crystal/system/wasm32"))
      FileUtils.mkdir_p(ready_src.join("crystal/system/unix"))
      FileUtils.mkdir_p(ready_src.join("exception/call_stack"))
      File.write(ready_src.join("prelude.cr"), "# prelude\n")
      File.write(ready_src.join("lib_c.cr"), "{% if flag?(\"android_api_29\") %}\n")
      File.write(ready_src.join("compiler/crystal/compiler.cr"), "property custom_linker; property? emit_obj_only; # asyncify\n")
      File.write(ready_src.join("compiler/crystal/virtual_fs.cr"), "module Crystal::VirtualFS; end\n")
      File.write(ready_src.join("compiler/crystal/wasm_gc.cr"), "module Crystal::WasmGC; end\n")
      File.write(ready_src.join("compiler/crystal/codegen/target.cr"), "def emscripten?; true; end\n")
      File.write(ready_src.join("compiler/crystal/semantic/flags.cr"), "flags << \"android_api_29\"\n")
      File.write(ready_src.join("crystal/system/wasm32/fiber.cr"), "# wasm32 fibers\n")
      File.write(ready_src.join("crystal/system/unix/dir.cr"), "# /proc/self/cmdline sandboxed cache\n")
      File.write(ready_src.join("crystal/system/unix/time.cr"), "\"/apex/com.android.i18n/etc/tz/tzdata\"\n")
      File.write(ready_src.join("exception/call_stack/elf.cr"), "LibC.dladdr(pointerof(@@base_address).as(Void*), out dli)\n")

      rep_ready = Lapis::Core::CrystalToolchain.probe_capabilities(nil, ready_src)
      rep_ready.passed_count.should eq(6)
      rep_ready.all_ready?.should be_true
      rep_ready.wasm_ready?.should be_true
      rep_ready.android_ready?.should be_true
      rep_ready.embedded_compiler_ready?.should be_true
    end
  end

  it "verifies local sol-vin/crystal checkout passes all 6 capabilities and 'lapis doctor --crystal-readiness' succeeds" do
    fork_dir = LapisSpecHelper.repo_root.parent.join("crystal/src")
    if Dir.exists?(fork_dir)
      rep = Lapis::Core::CrystalToolchain.probe_capabilities(nil, fork_dir)
      rep.passed_count.should eq(6)
      rep.all_ready?.should be_true
    end

    res = LapisSpecHelper.run_lapis(["doctor", "--crystal-readiness"])
    res.success?.should be_true
    res.output.should contain("Active Provider")
    res.output.should contain("Readiness Score")
  end
end
