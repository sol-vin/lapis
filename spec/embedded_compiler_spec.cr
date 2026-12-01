require "spec"
require "file_utils"
require "../src/libgodot/editor/embedded_compiler_client"
require "../tools/lapis/src/commands/android_audit"

describe "Lapis::EmbeddedCompiler (liblapis_compiler + VFS + In-Process LLD)" do
  repo_root = Path.new(__DIR__, "..").expand

  it "loads liblapis_compiler and reports the LLVM 24 + In-Process LLD version banner" do
    if ENV["LAPIS_REQUIRE_EMBEDDED_COMPILER"]? != "1" && !Lapis::EmbeddedCompiler.available?(repo_root.to_s)
      next
    end
    STDERR.puts "[EmbeddedCompilerSpec] [1/4] Loading liblapis_compiler & querying version banner..."
    Lapis::EmbeddedCompiler.available?(repo_root.to_s).should be_true
    banner = Lapis::EmbeddedCompiler.version(repo_root.to_s)
    banner.should_not be_nil
    banner.not_nil!.should contain("Lapis Embedded Crystal")
    banner.not_nil!.should contain("In-Process LLD")
    STDERR.puts "[EmbeddedCompilerSpec] [1/4] Banner OK: #{banner}"
  end

  it "compiles and links a real native shared library with PATH stripped of crystal, make, and cl.exe" do
    next unless Lapis::EmbeddedCompiler.available?(repo_root.to_s)
    STDERR.puts "[EmbeddedCompilerSpec] [2/4] Compiling & linking native shared library with stripped PATH..."
    tmp_dir = Path.new(Dir.tempdir, "lapis_emb_native_#{Time.utc.to_unix_ms}")
    FileUtils.mkdir_p(tmp_dir)
    begin
      entry_cr = tmp_dir.join("mod.cr")
      out_dll = tmp_dir.join(
        {% if flag?(:win32) %}
          "test_embedded_mod.dll"
        {% elsif flag?(:darwin) %}
          "libtest_embedded_mod.dylib"
        {% else %}
          "libtest_embedded_mod.so"
        {% end %}
      )

      File.write(entry_cr, <<-CR)
        fun lapis_embedded_add(a : Int32, b : Int32) : Int32
          a + b
        end
      CR

      link_flags = {% if flag?(:win32) %}
                     "/DLL /ENTRY:_DllMainCRTStartup /EXPORT:lapis_embedded_add"
                   {% elsif flag?(:darwin) %}
                     "-dynamiclib"
                   {% else %}
                     "-shared"
                   {% end %}

      lib_dirs = [] of String
      {% if flag?(:win32) %}
        [repo_root.join("rsrc/windows/libs").to_s].each do |d|
          lib_dirs << d if Dir.exists?(d)
        end
      {% else %}
        [repo_root.join("bin").to_s, repo_root.join("addons/crystal_integration/bin").to_s].each do |d|
          lib_dirs << d if Dir.exists?(d)
        end
      {% end %}

      # Strip PATH and LIB so no external crystal, make, cl.exe, or link.exe can be invoked
      orig_path = ENV["PATH"]?
      orig_lib = ENV["LIB"]?
      stages_seen = [] of String
      res = begin
        {% if flag?(:win32) %}
          ENV["PATH"] = "C:\\Windows\\System32;C:\\Windows"
          ENV.delete("LIB")
        {% else %}
          ENV["PATH"] = "/usr/bin:/bin"
        {% end %}

        spec = Lapis::EmbeddedCompiler::BuildSpec.new(
          entry: entry_cr.to_s,
          output: out_dll.to_s,
          cache_dir: tmp_dir.join("cache").to_s,
          working_dir: tmp_dir.to_s,
          library_paths: lib_dirs,
          flags: ["preview_dll", "without_iconv", "without_openssl", "without_zlib"],
          link_flags: link_flags,
          single_module: true,
          debug: false
        )

        Lapis::EmbeddedCompiler.build(
          spec,
          search_hint: repo_root.to_s,
          on_progress: ->(ev : Lapis::EmbeddedCompiler::StageEvent) {
            stages_seen << ev.stage_name unless stages_seen.includes?(ev.stage_name)
            nil
          }
        )
      ensure
        if orig_path
          ENV["PATH"] = orig_path
        else
          ENV.delete("PATH")
        end
        if orig_lib
          ENV["LIB"] = orig_lib
        else
          ENV.delete("LIB")
        end
      end

      res.success.should be_true
      res.exit_code.should eq(0)
      File.exists?(out_dll).should be_true
      stages_seen.any?(&.includes?("Parse")).should be_true
      stages_seen.any?(&.includes?("Semantic")).should be_true
      stages_seen.any?(&.includes?("Codegen")).should be_true

      # Dynamically load the compiled shared library and execute `lapis_embedded_add(19, 23)` -> 42
      {% if flag?(:win32) %}
        wpath = out_dll.to_s.gsub('/', '\\').to_utf16
        hmod = LibKernel32DynCompiler.load_library_w(wpath.to_unsafe)
        hmod.null?.should be_false
        begin
          fn_ptr = LibKernel32DynCompiler.get_proc_address(hmod, "lapis_embedded_add")
          fn_ptr.null?.should be_false
          add_fn = Proc(Int32, Int32, Int32).new(fn_ptr, Pointer(Void).null)
          add_fn.call(19, 23).should eq(42)
        ensure
          LibKernel32DynCompiler.free_library(hmod)
        end
      {% end %}
    ensure
      FileUtils.rm_rf(tmp_dir) rescue nil
    end
  end

  it "cross-compiles and links a 16KB-aligned Android arm64-v8a ELF64 shared library in-process" do
    next unless Lapis::EmbeddedCompiler.available?(repo_root.to_s)
    deps_dir = repo_root.join("rsrc/android/arm64-v8a")
    next unless Dir.exists?(deps_dir)
    STDERR.puts "[EmbeddedCompilerSpec] [3/4] Cross-compiling & linking 16KB-aligned Android arm64-v8a ELF64..."

    tmp_dir = Path.new(Dir.tempdir, "lapis_emb_android_#{Time.utc.to_unix_ms}")
    FileUtils.mkdir_p(tmp_dir)
    begin
      entry_cr = tmp_dir.join("android_mod.cr")
      out_so = tmp_dir.join("libgame.so")

      File.write(entry_cr, <<-CR)
        fun crystal_godot_init(get_proc : Void*, library : Void*, init_out : Void*) : UInt8
          1_u8
        end
      CR

      sysroot = deps_dir.join("sysroot").to_s.gsub('\\', '/')
      deps_s = deps_dir.to_s.gsub('\\', '/')
      link_args = [
        "ld.lld", "-m", "aarch64linux", "-shared", "-Bsymbolic",
        "-z", "max-page-size=16384", "-z", "common-page-size=16384",
        "-z", "relro", "-z", "now", "-z", "noexecstack",
        "#{sysroot}/crtbegin_so.o", "@OBJECTS",
        "#{deps_s}/libgc.a", "#{deps_s}/libpcre2-8.a",
        "#{sysroot}/libunwind.a", "#{sysroot}/libclang_rt.builtins.a",
        "-L#{sysroot}", "-llog", "-ldl", "-lm", "-lc",
        "#{sysroot}/crtend_so.o", "-o", "@OUTPUT",
      ]

      orig_path = ENV["PATH"]?
      res = begin
        {% if flag?(:win32) %}
          ENV["PATH"] = "C:\\Windows\\System32;C:\\Windows"
        {% else %}
          ENV["PATH"] = "/usr/bin:/bin"
        {% end %}

        spec = Lapis::EmbeddedCompiler::BuildSpec.new(
          entry: entry_cr.to_s,
          output: out_so.to_s,
          cache_dir: tmp_dir.join("cache").to_s,
          working_dir: tmp_dir.to_s,
          target_triple: "aarch64-linux-android29",
          flags: ["android", "android_gdextension", "no_crash_handler", "without_iconv", "without_openssl", "without_zlib"],
          link_args: link_args,
          single_module: true,
          debug: false
        )
        Lapis::EmbeddedCompiler.build(spec, search_hint: repo_root.to_s)
      ensure
        if orig_path
          ENV["PATH"] = orig_path
        else
          ENV.delete("PATH")
        end
      end

      res.success.should be_true
      File.exists?(out_so).should be_true

      elf = Lapis::Commands::AndroidAudit.verify_elf_file(out_so, expected_abi: "arm64-v8a", expected_symbol: "crystal_godot_init")
      elf.valid.should be_true
      elf.machine.should eq(183_u16) # EM_AARCH64
      elf.min_load_align.should be >= 16384_u64
      elf.exports_init.should be_true
      elf.errors.should be_empty
    ensure
      FileUtils.rm_rf(tmp_dir) rescue nil
    end
  end

  it "streams structured JSON diagnostics with file, line, column, and multi-frame type traces on errors" do
    next unless Lapis::EmbeddedCompiler.available?(repo_root.to_s)
    STDERR.puts "[EmbeddedCompilerSpec] [4/4] Verifying structured JSON syntax & type-trace diagnostics..."
    tmp_dir = Path.new(Dir.tempdir, "lapis_emb_diag_#{Time.utc.to_unix_ms}")
    FileUtils.mkdir_p(tmp_dir)
    begin
      # 1. Syntax error
      bad_syntax = tmp_dir.join("bad_syntax.cr")
      File.write(bad_syntax, "def broken(\n  x = 1 +\nend\n")

      syn_diags = [] of Lapis::EmbeddedCompiler::Diagnostic
      syn_res = Lapis::EmbeddedCompiler.build(
        Lapis::EmbeddedCompiler::BuildSpec.new(
          entry: bad_syntax.to_s,
          cache_dir: tmp_dir.join("cache").to_s,
          no_codegen: true
        ),
        search_hint: repo_root.to_s,
        on_diagnostic: ->(d : Lapis::EmbeddedCompiler::Diagnostic) {
          syn_diags << d
          nil
        }
      )
      syn_res.success.should be_false
      syn_diags.should_not be_empty
      syn_diags.first.severity.should eq("error")
      syn_diags.first.file.gsub('\\', '/').should end_with("bad_syntax.cr")
      syn_diags.first.line.should be >= 2

      # 2. Multi-frame type mismatch error (also exercises stdlib `require "http/client"` OpenSSL macro probes)
      bad_type = tmp_dir.join("bad_type.cr")
      File.write(bad_type, <<-CR)
        require "http/client"

        def inner_math(n : Int32) : Int32
          n * 2
        end

        def outer_caller(val)
          inner_math(val)
        end

        outer_caller("not_an_integer")
      CR

      type_diags = [] of Lapis::EmbeddedCompiler::Diagnostic
      type_res = Lapis::EmbeddedCompiler.build(
        Lapis::EmbeddedCompiler::BuildSpec.new(
          entry: bad_type.to_s,
          cache_dir: tmp_dir.join("cache").to_s,
          no_codegen: true
        ),
        search_hint: repo_root.to_s,
        on_diagnostic: ->(d : Lapis::EmbeddedCompiler::Diagnostic) {
          type_diags << d
          nil
        }
      )
      type_res.success.should be_false
      type_diags.should_not be_empty
      d0 = type_diags.first
      d0.file.gsub('\\', '/').should end_with("bad_type.cr")
      d0.line.should be >= 1
      d0.frames.size.should be >= 2
    ensure
      FileUtils.rm_rf(tmp_dir) rescue nil
    end
  end
end
