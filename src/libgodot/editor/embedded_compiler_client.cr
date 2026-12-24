# =============================================================================
# Lapis Embedded Compiler Dynamic Client (`LibLapisCompiler`)
# =============================================================================
# Dynamically loads `lapis_compiler.dll` / `liblapis_compiler.so` / `.dylib` at
# runtime (keeping `plugin.dll` tiny for sub-second hot reloads while eliminating
# external `crystal`, `make`, and `cl.exe`/`ld` CLI requirements).
#
# Inside `liblapis_compiler`, compilation executes on a dedicated persistent
# 32 MB stack engine thread while callbacks (`on_progress`, `on_diagnostic`)
# are dispatched directly on the caller's own Crystal thread!
# =============================================================================

require "json"
{% if flag?(:darwin) %}
  require "c/dlfcn"
{% end %}
{% if flag?(:web_editor) %}
  require "./web_compiler_client"
{% end %}

# On Linux, when `liblapis_compiler.so` shares `libgc.so.1` with the host (`bin/lapis` or
# `plugin.so`), BoehmGC may invoke pending `IO::FileDescriptor` finalizers (e.g. from closed
# `Process.run` pipes) on the persistent C++ compiler worker thread where `Thread.current?` is nil.
# Close the OS fd directly without touching `Crystal::EventLoop` (`Epoll`/`IoUring` `Thread::Mutex`).
{% if flag?(:linux) && !flag?(:without_mt) && !flag?(:wasm) && !flag?(:interpreted) %}
  class ::IO::FileDescriptor
    def finalize : Nil
      return if closed? || !close_on_finalize?
      if ::Thread.current?.nil?
        file_descriptor_close { }
        return
      end
      previous_def
    end
  end
{% end %}

{% if flag?(:win32) %}
  lib LibKernel32DynCompiler
    fun load_library_w = LoadLibraryW(lpLibFileName : UInt16*) : Void*
    fun get_proc_address = GetProcAddress(hModule : Void*, lpProcName : LibC::Char*) : Void*
    fun free_library = FreeLibrary(hLibModule : Void*) : Int32
  end
{% elsif !flag?(:wasm) %}
  {% if flag?(:android) %}
    @[Link("dl")]
  {% end %}
  lib LibPosixDynCompiler
    RTLD_NOW   = 2
    RTLD_LOCAL = 0

    fun dlopen(filename : LibC::Char*, flags : LibC::Int) : Void*
    fun dlsym(handle : Void*, symbol : LibC::Char*) : Void*
    fun dlclose(handle : Void*) : LibC::Int
    fun dlerror : LibC::Char*
  end
{% end %}

module Lapis
  module EmbeddedCompiler
    EXIT_CANCELLED = 130

    alias VersionFn = (-> LibC::Char*)
    alias InitFn = (LibC::Char* -> Int32)
    alias BuildFn = (LibC::Char*, Void*, Void*, Void* -> Int32)
    alias CancelFn = (-> Void)
    alias StartBuildFn = (LibC::Char* -> Int32)
    alias PollFn = (Void*, Void*, Void*, Int32* -> Int32)
    alias LldFn = (Int32, LibC::Char**, LibC::Char*, Int32 -> Int32)

    struct DiagnosticFrame
      include ::JSON::Serializable

      property file : String = ""
      property line : Int32? = nil
      property column : Int32? = nil
      property size : Int32? = nil
      property message : String? = nil
    end

    struct Diagnostic
      include ::JSON::Serializable

      property severity : String = "error"
      property file : String = ""
      property line : Int32 = 1
      property column : Int32 = 1
      property size : Int32 = 0
      property message : String = ""
      property formatted : String = ""
      property frames : Array(DiagnosticFrame) = [] of DiagnosticFrame
    end

    record StageEvent,
      stage_index : Int32,
      total_stages : Int32,
      stage_name : String,
      elapsed_ms : Float64,
      heap_mb : Float64,
      sub_current : Int32 = 0,
      sub_total : Int32 = 0,
      cached_units : Int32 = 0,
      detail : String = "" do
      def started? : Bool
        @elapsed_ms < 0.0 && @sub_current == 0 && @detail.empty?
      end

      def completed? : Bool
        @elapsed_ms >= 0.0
      end

      def sub_progress? : Bool
        @elapsed_ms < 0.0 && (@sub_current > 0 || !@detail.empty?)
      end
    end

    record CompileResult,
      success : Bool,
      exit_code : Int32,
      elapsed_sec : Float64,
      diagnostics : Array(Diagnostic),
      stages : Array(StageEvent),
      cancelled : Bool = false do
      def cancelled? : Bool
        @cancelled || @exit_code == EXIT_CANCELLED
      end
    end

    struct BuildSpec
      include ::JSON::Serializable

      property entry : String
      property output : String = ""
      property cache_dir : String? = nil
      property working_dir : String? = nil
      property crystal_paths : Array(String) = [] of String
      property library_paths : Array(String) = [] of String
      property target_triple : String? = nil
      property flags : Array(String) = [] of String
      property link_flags : String? = nil
      property link_args : Array(String)? = nil
      property mcpu : String? = nil
      property mattr : String? = nil
      property release : Bool = false
      property single_module : Bool = false
      property no_codegen : Bool = false
      property emit_obj_only : Bool = false
      property debug : Bool = true
      property n_threads : Int32 = 1
      property wasm_side_module : Bool = false
      property web_link_kit_dir : String? = nil

      def initialize(
        @entry : String,
        @output : String = "",
        @cache_dir : String? = nil,
        @working_dir : String? = nil,
        @crystal_paths : Array(String) = [] of String,
        @library_paths : Array(String) = [] of String,
        @target_triple : String? = nil,
        @flags : Array(String) = [] of String,
        @link_flags : String? = nil,
        @link_args : Array(String)? = nil,
        @mcpu : String? = nil,
        @mattr : String? = nil,
        @release : Bool = false,
        @single_module : Bool = false,
        @no_codegen : Bool = false,
        @emit_obj_only : Bool = false,
        @debug : Bool = true,
        @n_threads : Int32 = 1,
        @wasm_side_module : Bool = false,
        @web_link_kit_dir : String? = nil,
      )
      end
    end

    private class BuildCallContext
      property on_progress : Proc(StageEvent, Nil)?
      property on_diagnostic : Proc(Diagnostic, Nil)?
      property diagnostics = [] of Diagnostic
      property stages = [] of StageEvent

      def initialize(
        @on_progress : Proc(StageEvent, Nil)? = nil,
        @on_diagnostic : Proc(Diagnostic, Nil)? = nil,
      )
      end
    end

    @@handle : Void* = Pointer(Void).null
    @@loaded_path : String? = nil
    @@version_fn : VersionFn? = nil
    @@init_fn : InitFn? = nil
    @@build_fn : BuildFn? = nil
    @@cancel_fn : CancelFn? = nil
    @@start_build_fn : StartBuildFn? = nil
    @@poll_fn : PollFn? = nil
    @@lld_fn : LldFn? = nil
    @@cancel_requested = Atomic(Int32).new(0)
    # Lock-free atomic spinlock (never OS-thread-affine `PTHREAD_MUTEX_ERRORCHECK`, so
    # Crystal 1.22+ `ExecutionContext::Parallel` fiber thread-migrations never raise EPERM).
    @@load_lock = Atomic(Int32).new(0)
    @@poll_active : Bool = false

    private def self.with_load_lock(&)
      while @@load_lock.swap(1, :acquire) != 0
        Intrinsics.pause
      end
      begin
        yield
      ensure
        @@load_lock.set(0, :release)
      end
    end

    @@active_poll_start : ::Time::Instant = ::Time.instant
    @@active_poll_ctx : BuildCallContext? = nil
    @@active_poll_complete : Proc(CompileResult, Nil)? = nil

    def self.library_filename : String
      {% if flag?(:win32) %}
        "lapis_compiler.dll"
      {% elsif flag?(:darwin) %}
        "liblapis_compiler.dylib"
      {% else %}
        "liblapis_compiler.so"
      {% end %}
    end

    {% if flag?(:darwin) %}
      # On macOS, BoehmGC's Darwin world-stopper (`task_threads(mach_task_self())`)
      # requires all Crystal modules in a process to share a single `libgc.1.dylib`.
      # `bin/lapis`, `libplugin.dylib`, and `liblapis_compiler.dylib` all link
      # shared `@rpath/libgc.1.dylib`, whereas bare `crystal spec` binaries from
      # upstream Crystal tarballs statically bake `libgc.a` unless `-L.../bdw-gc/lib`
      # is passed. Skip in-process `dlopen` when the host statically linked `libgc.a`.
      def self.darwin_gc_compatible? : Bool
        sym = LibC.dlsym(LibC::RTLD_DEFAULT, "GC_malloc")
        return false if sym.null?
        return false if LibC.dladdr(sym, out info) == 0
        return false if info.dli_fname.null?
        host_gc_path = String.new(info.dli_fname)
        fname = File.basename(host_gc_path)
        fname.starts_with?("libgc.") || fname.starts_with?("libgc-")
      end
    {% end %}

    def self.find_library_path(search_hint : String? = nil) : String?
      {% if flag?(:wasm) %}
        return nil
      {% else %}
      if (env_p = ::ENV["LAPIS_COMPILER_LIB"]?) && !env_p.empty? && File.exists?(env_p)
        return File.expand_path(env_p)
      end

      fname = library_filename
      candidates = [] of String
      hints = [] of String
      if hint = search_hint
        hint.split(Process::PATH_DELIMITER, remove_empty: true).each do |part|
          cleaned = part.strip
          hints << cleaned unless cleaned.empty?
        end
      end
      if (env_lp = ::ENV["LIBGODOT_PATH"]? || ::ENV["LAPIS_PATH"]?) && !env_lp.empty?
        hints << env_lp
      end

      {% if flag?(:android) %}
        abi_sub = {% if flag?(:aarch64) %}"arm64-v8a"{% else %}"x86_64"{% end %}
        hints.each do |h|
          candidates << File.join(h, "addons/crystal_integration/bin/android", abi_sub, fname)
          candidates << File.join(h, "bin/android", abi_sub, fname)
        end
        candidates << "addons/crystal_integration/bin/android/#{abi_sub}/#{fname}"
        candidates << "../addons/crystal_integration/bin/android/#{abi_sub}/#{fname}"
        candidates << "bin/android/#{abi_sub}/#{fname}"
        if acache = android_app_cache_dir
          candidates << File.join(acache, "lapis_exec", fname)
        end
      {% end %}
      if exe_p = Process.executable_path
        exe_dir = File.dirname(exe_p)
        candidates << File.join(exe_dir, fname)
        candidates << File.join(exe_dir, "addons/crystal_integration/bin", fname)
      end
      hints.each do |h|
        candidates << File.join(h, "addons/crystal_integration/bin", fname)
        candidates << File.join(h, "bin", fname)
        candidates << File.join(h, "lib/lapis/addons/crystal_integration/bin", fname)
        candidates << File.join(h, "lib/lapis/bin", fname)
        candidates << File.join(h, fname)
      end
      if exe_p = Process.executable_path
        exe_dir = File.dirname(exe_p)
        candidates << File.join(exe_dir, "../addons/crystal_integration/bin", fname)
        candidates << File.join(exe_dir, "../share/lapis/addons/crystal_integration/bin", fname)
        candidates << File.join(exe_dir, "../bin", fname)
      end
      candidates << "addons/crystal_integration/bin/#{fname}"
      candidates << "../addons/crystal_integration/bin/#{fname}"
      candidates << "bin/#{fname}"
      candidates << "../bin/#{fname}"

      {% unless flag?(:android) %}
        runtime_vers = [] of String
        (hints + ["."]).each do |dir_h|
          gv = File.join(dir_h, "godot-version.yml")
          if File.exists?(gv)
            if (File.read(gv) rescue "") =~ /version:\s*["']?([^"'\r\n]+)["']?/
              v = $1.strip.gsub(/[^a-zA-Z0-9._\-]/, "_")
              runtime_vers << v unless v.empty? || runtime_vers.includes?(v)
            end
          end
        end
        runtime_vers << "4.8-stable" unless runtime_vers.includes?("4.8-stable")

        runtime_roots = [] of String
        {% if flag?(:win32) %}
          if local_app = (::ENV["LOCALAPPDATA"]? || ::ENV["APPDATA"]?)
            runtime_roots << File.join(local_app, "lapis", "runtime")
            runtime_roots << File.join(local_app, "Lapis", "runtime")
          end
        {% elsif flag?(:darwin) %}
          if home = ::ENV["HOME"]?
            runtime_roots << File.join(home, "Library", "Caches", "lapis", "runtime")
          end
        {% else %}
          if (xdg = ::ENV["XDG_CACHE_HOME"]?) && !xdg.empty?
            runtime_roots << File.join(xdg, "lapis", "runtime")
          elsif home = ::ENV["HOME"]?
            runtime_roots << File.join(home, ".cache", "lapis", "runtime")
          end
        {% end %}

        runtime_roots.uniq.each do |rt_root|
          next unless Dir.exists?(rt_root)
          runtime_vers.each do |rv|
            candidates << File.join(rt_root, rv, fname)
          end
          (Dir.children(rt_root).sort.reverse rescue [] of String).each do |sub|
            candidates << File.join(rt_root, sub, fname)
          end
        end
      {% end %}

      {% if flag?(:win32) %}
        if local_app = ::ENV["LOCALAPPDATA"]?
          candidates << File.join(local_app, "Programs", "Lapis", "bin", fname)
          candidates << File.join(local_app, "Programs", "Lapis", "addons", "crystal_integration", "bin", fname)
        end
        if pf = ::ENV["ProgramFiles"]?
          candidates << File.join(pf, "Lapis", "bin", fname)
          candidates << File.join(pf, "Lapis", "addons", "crystal_integration", "bin", fname)
        end
      {% elsif !flag?(:android) %}
        candidates << "/usr/share/lapis/addons/crystal_integration/bin/#{fname}"
        candidates << "/usr/local/share/lapis/addons/crystal_integration/bin/#{fname}"
        if home = ::ENV["HOME"]?
          candidates << File.join(home, ".local/share/lapis/addons/crystal_integration/bin", fname)
        end
      {% end %}

      candidates.each do |cand|
        return File.expand_path(cand) if File.exists?(cand)
      end
      nil
      {% end %}
    end

    def self.available?(search_hint : String? = nil) : Bool
      {% if flag?(:web_editor) %}
        return WebCompilerClient.available?
      {% elsif flag?(:wasm) %}
        return false
      {% else %}
        return true unless @@handle.null?
        lp = find_library_path(search_hint)
        return false unless lp
        {% if flag?(:darwin) %}
          return false unless darwin_gc_compatible?
        {% end %}
        true
      {% end %}
    end

    def self.ensure_loaded!(cache_dir : String? = nil, search_hint : String? = nil) : Bool
      {% if flag?(:web_editor) %}
        return WebCompilerClient.available?
      {% elsif flag?(:wasm) %}
        return false
      {% else %}
      if !@@handle.null? && @@build_fn
        return true
      end

      # Resolve filesystem paths outside the critical section so blocking file syscalls
      # (`File.read("godot-version.yml")`, `Dir.children`) never execute under a lock.
      lib_path = find_library_path(search_hint)
      return false unless lib_path
      {% if flag?(:darwin) %}
        return false unless darwin_gc_compatible?
      {% end %}
      resolved_cdir = cache_dir || default_cache_dir

      with_load_lock do
        if !@@handle.null? && @@build_fn
          return true
        end

        h = Pointer(Void).null
        v_ptr = Pointer(Void).null
        i_ptr = Pointer(Void).null
        b_ptr = Pointer(Void).null
        c_ptr = Pointer(Void).null
        sb_ptr = Pointer(Void).null
        pl_ptr = Pointer(Void).null
        l_ptr = Pointer(Void).null

        {% if flag?(:win32) %}
          # Pre-initialize the host module's DbgHelp SymInitializeW / CallStack state
          # before mapping the 85+ MB LLVM/LLD compiler DLL into the process.
          ::Exception::CallStack.new
          wpath = lib_path.gsub('/', '\\').to_utf16
          h = LibKernel32DynCompiler.load_library_w(wpath.to_unsafe)
          return false if h.null?
          v_ptr = LibKernel32DynCompiler.get_proc_address(h, "lapis_compiler_version")
          i_ptr = LibKernel32DynCompiler.get_proc_address(h, "lapis_compiler_init")
          b_ptr = LibKernel32DynCompiler.get_proc_address(h, "lapis_compiler_build")
          c_ptr = LibKernel32DynCompiler.get_proc_address(h, "lapis_compiler_cancel")
          sb_ptr = LibKernel32DynCompiler.get_proc_address(h, "lapis_compiler_start_build")
          pl_ptr = LibKernel32DynCompiler.get_proc_address(h, "lapis_compiler_poll")
          l_ptr = LibKernel32DynCompiler.get_proc_address(h, "lapis_compiler_lld")
        {% else %}
          load_target = lib_path
          {% if flag?(:android) %}
            load_target = stage_android_exec_library(lib_path)
            tmp_sub = File.join(resolved_cdir, "tmp")
            Dir.mkdir_p(tmp_sub) rescue nil
            ::ENV["TMPDIR"] = tmp_sub
            ::ENV["TMP"] = tmp_sub
          {% end %}
          # Clear any stale dlerror state first
          LibPosixDynCompiler.dlerror
          h = LibPosixDynCompiler.dlopen(load_target.to_unsafe, LibPosixDynCompiler::RTLD_NOW | LibPosixDynCompiler::RTLD_LOCAL)
          if h.null?
            err_ptr = LibPosixDynCompiler.dlerror
            err_msg = err_ptr.null? ? "unknown dlopen error" : String.new(err_ptr)
            STDERR.puts "[EmbeddedCompiler] dlopen(#{load_target}) failed: #{err_msg}"
            return false
          end
          v_ptr = LibPosixDynCompiler.dlsym(h, "lapis_compiler_version")
          i_ptr = LibPosixDynCompiler.dlsym(h, "lapis_compiler_init")
          b_ptr = LibPosixDynCompiler.dlsym(h, "lapis_compiler_build")
          c_ptr = LibPosixDynCompiler.dlsym(h, "lapis_compiler_cancel")
          sb_ptr = LibPosixDynCompiler.dlsym(h, "lapis_compiler_start_build")
          pl_ptr = LibPosixDynCompiler.dlsym(h, "lapis_compiler_poll")
          l_ptr = LibPosixDynCompiler.dlsym(h, "lapis_compiler_lld")
        {% end %}

        if i_ptr.null? || b_ptr.null?
          return false
        end

        @@handle = h
        @@loaded_path = lib_path
        @@version_fn = VersionFn.new(v_ptr, Pointer(Void).null) unless v_ptr.null?
        @@init_fn = InitFn.new(i_ptr, Pointer(Void).null)
        @@build_fn = BuildFn.new(b_ptr, Pointer(Void).null)
        @@cancel_fn = CancelFn.new(c_ptr, Pointer(Void).null) unless c_ptr.null?
        @@start_build_fn = StartBuildFn.new(sb_ptr, Pointer(Void).null) unless sb_ptr.null?
        @@poll_fn = PollFn.new(pl_ptr, Pointer(Void).null) unless pl_ptr.null?
        @@lld_fn = LldFn.new(l_ptr, Pointer(Void).null) unless l_ptr.null?

        init_rc = @@init_fn.not_nil!.call(resolved_cdir.to_unsafe)
        init_rc == 0
      end
      {% end %}
    end

    def self.android_app_cache_dir : String?
      {% if flag?(:android) %}
        if (ec = ::ENV["LAPIS_ANDROID_CACHE_DIR"]?) && !ec.empty? && Dir.exists?(ec)
          return ec.chomp('/')
        end
        {% if @top_level.has_constant?("Godot") %}
          if !Godot::OS.singleton_ptr.null?
            os_inst = Godot::OS.new(Godot::OS.singleton_ptr)
            gd_cache = (os_inst.call_str("get_cache_dir") rescue "").gsub('\\', '/').chomp('/')
            return gd_cache if !gd_cache.empty? && Dir.exists?(gd_cache)
          end
        {% end %}
        if File.exists?("/proc/self/cmdline")
          raw = (File.read("/proc/self/cmdline") rescue "")
          pkg = raw.split('\0').first?.try(&.split(':').first?) || ""
          if !pkg.empty? && !pkg.includes?('/')
            ["/data/user/0/#{pkg}/cache", "/data/data/#{pkg}/cache"].each do |cand|
              return cand if Dir.exists?(cand)
            end
          end
        end
      {% end %}
      nil
    end

    {% if flag?(:android) %}
      private def self.stage_android_exec_library(src_path : String) : String
        return src_path if src_path.starts_with?("/data/")
        acache = android_app_cache_dir
        return src_path unless acache
        exec_dir = File.join(acache, "lapis_exec")
        Dir.mkdir_p(exec_dir) rescue nil
        dst = File.join(exec_dir, File.basename(src_path))
        meta = "#{dst}.meta"
        if info = File.info?(src_path)
          stamp = "#{info.size}:#{info.modification_time.to_unix}"
          if File.exists?(dst) && File.exists?(meta) && ((File.read(meta) rescue "") == stamp)
            File.chmod(dst, 0o500) rescue nil
            return dst
          end
          File.chmod(dst, 0o600) rescue nil
          File.delete(dst) if File.exists?(dst)
          File.copy(src_path, dst)
          File.chmod(dst, 0o500) rescue nil
          File.write(meta, stamp) rescue nil
          return dst
        end
        src_path
      rescue
        src_path
      end
    {% end %}

    def self.default_cache_dir : String
      {% if flag?(:win32) %}
        base = ::ENV["LOCALAPPDATA"]? || Dir.tempdir
        File.join(base, "lapis", "compiler_cache")
      {% elsif flag?(:android) %}
        base = android_app_cache_dir || ::ENV["TMPDIR"]? || "/data/local/tmp"
        File.join(base, "lapis_compiler_cache")
      {% else %}
        base = ::ENV["XDG_CACHE_HOME"]? || File.join(::ENV["HOME"]? || Dir.tempdir, ".cache")
        File.join(base, "lapis", "compiler_cache")
      {% end %}
    end

    def self.version(search_hint : String? = nil) : String?
      return nil unless ensure_loaded!(search_hint: search_hint)
      if vfn = @@version_fn
        ptr = vfn.call
        return String.new(ptr) unless ptr.null?
      end
      nil
    end

    def self.link(args : Array(String), search_hint : String? = nil) : Tuple(Int32, String)
      unless ensure_loaded!(search_hint: search_hint) && (lfn = @@lld_fn)
        return {1, "liblapis_compiler LLD entry point unavailable"}
      end
      c_ptrs = Pointer(LibC::Char*).malloc(args.size)
      args.each_with_index { |a, i| c_ptrs[i] = a.to_unsafe }
      diag_buf = Bytes.new(65536)
      rc = lfn.call(args.size.to_i32, c_ptrs, diag_buf.to_unsafe.as(LibC::Char*), diag_buf.size.to_i32)
      n = diag_buf.index(0_u8) || diag_buf.size
      {rc, n > 0 ? String.new(diag_buf[0, n]).strip : ""}
    end

    def self.cancel : Void
      @@cancel_requested.set(1)
      {% if flag?(:web_editor) %}
        WebCompilerClient.cancel
      {% else %}
        if cfn = @@cancel_fn
          cfn.call
        end
      {% end %}
    end

    def self.cancel_requested? : Bool
      {% if flag?(:web_editor) %}
        WebCompilerClient.cancel_requested? || @@cancel_requested.get != 0
      {% else %}
        @@cancel_requested.get != 0
      {% end %}
    end

    def self.parse_stage_event(idx : Int32, total : Int32, raw_name : String, elapsed_ms : Float64, heap_mb : Float64) : StageEvent
      return StageEvent.new(idx, total, raw_name, elapsed_ms, heap_mb) unless raw_name.includes?('|')
      parts = raw_name.split('|')
      base_name = parts[0]
      sub_cur = 0
      sub_tot = 0
      cached = 0
      detail = ""
      parts[1..].each do |seg|
        if seg.starts_with?("sub=")
          nums = seg[4..].split('/', 2)
          sub_cur = nums[0]?.try(&.to_i?) || 0
          sub_tot = nums[1]?.try(&.to_i?) || 0
        elsif seg.starts_with?("cached=")
          cached = seg[7..].to_i? || 0
        elsif seg.starts_with?("detail=")
          detail = seg[7..]
        end
      end
      StageEvent.new(idx, total, base_name, elapsed_ms, heap_mb, sub_cur, sub_tot, cached, detail)
    end

    def self.build(
      spec : BuildSpec,
      search_hint : String? = nil,
      on_progress : Proc(StageEvent, Nil)? = nil,
      on_diagnostic : Proc(Diagnostic, Nil)? = nil,
    ) : CompileResult
      t0 = ::Time.instant
      @@cancel_requested.set(0)
      unless ensure_loaded!(cache_dir: spec.cache_dir, search_hint: search_hint) && (bfn = @@build_fn)
        diag = Diagnostic.from_json(%({"severity":"error","message":"Embedded liblapis_compiler could not be loaded."}))
        return CompileResult.new(false, 1, 0.0, [diag], [] of StageEvent)
      end

      ctx = BuildCallContext.new(on_progress, on_diagnostic)
      boxed = Box.box(ctx)
      req_json = spec.to_json

      prog_cb = ->(idx : Int32, total : Int32, name_ptr : LibC::Char*, elapsed_ms : Float64, heap_mb : Float64, ud : Void*) {
        if !ud.null?
          c = Box(BuildCallContext).unbox(ud)
          sname = name_ptr.null? ? "" : String.new(name_ptr)
          ev = Lapis::EmbeddedCompiler.parse_stage_event(idx, total, sname, elapsed_ms, heap_mb)
          c.stages << ev unless ev.sub_progress?
          c.on_progress.try(&.call(ev))
        end
        nil
      }

      diag_cb = ->(json_ptr : LibC::Char*, ud : Void*) {
        if !ud.null? && !json_ptr.null?
          c = Box(BuildCallContext).unbox(ud)
          raw = String.new(json_ptr)
          if d = (Diagnostic.from_json(raw) rescue nil)
            c.diagnostics << d
            c.on_diagnostic.try(&.call(d))
          end
        end
        nil
      }

      exit_code = bfn.call(req_json.to_unsafe, prog_cb.pointer, diag_cb.pointer, boxed)
      elapsed = (::Time.instant - t0).total_seconds
      was_cancelled = (exit_code == EXIT_CANCELLED) || cancel_requested?
      effective_code = was_cancelled ? EXIT_CANCELLED : exit_code
      CompileResult.new(exit_code == 0 && !was_cancelled, effective_code, elapsed, ctx.diagnostics, ctx.stages, was_cancelled)
    end

    # Zero-thread non-blocking dispatch + main-thread poll (`_process`):
    # Wakes the persistent 32 MB C++ compiler thread directly without spawning any
    # secondary Crystal/BoehmGC thread inside `plugin.dll` / `libplugin.so`.
    def self.start_async_pollable(
      spec : BuildSpec,
      search_hint : String? = nil,
      on_progress : Proc(StageEvent, Nil)? = nil,
      on_diagnostic : Proc(Diagnostic, Nil)? = nil,
      on_complete : Proc(CompileResult, Nil)? = nil,
    ) : Bool
      {% if flag?(:web_editor) %}
        return WebCompilerClient.start_async(spec, on_progress: on_progress, on_diagnostic: on_diagnostic, on_complete: on_complete)
      {% else %}
        return false if @@poll_active
        unless ensure_loaded!(cache_dir: spec.cache_dir, search_hint: search_hint)
          if cb = on_complete
            diag = Diagnostic.from_json(%({"severity":"error","message":"Embedded liblapis_compiler could not be loaded."}))
            cb.call(CompileResult.new(false, 1, 0.0, [diag], [] of StageEvent))
          end
          return false
        end

        if (sfn = @@start_build_fn) && @@poll_fn
          @@cancel_requested.set(0)
          ctx = BuildCallContext.new(on_progress, on_diagnostic)
          @@active_poll_start = ::Time.instant
          @@active_poll_ctx = ctx
          @@active_poll_complete = on_complete
          req_json = spec.to_json
          rc = sfn.call(req_json.to_unsafe)
          if rc != 0
            @@active_poll_ctx = nil
            @@active_poll_complete = nil
            return false
          end
          @@poll_active = true
          return true
        end

        # Fallback for older `liblapis_compiler` binaries without `lapis_compiler_start_build`
        build_async(spec, search_hint: search_hint, on_progress: on_progress, on_diagnostic: on_diagnostic, on_complete: on_complete)
      {% end %}
    end

    # Drains any queued stage/diagnostic events on the caller's main thread without blocking.
    def self.poll_async! : Void
      {% if flag?(:web_editor) %}
        WebCompilerClient.poll!
      {% else %}
        return unless @@poll_active
        pfn = @@poll_fn
        ctx = @@active_poll_ctx
        return unless pfn && ctx

        boxed = Box.box(ctx)
        prog_cb = ->(idx : Int32, total : Int32, name_ptr : LibC::Char*, elapsed_ms : Float64, heap_mb : Float64, ud : Void*) {
          if !ud.null?
            c = Box(BuildCallContext).unbox(ud)
            sname = name_ptr.null? ? "" : String.new(name_ptr)
            ev = Lapis::EmbeddedCompiler.parse_stage_event(idx, total, sname, elapsed_ms, heap_mb)
            c.stages << ev unless ev.sub_progress?
            c.on_progress.try(&.call(ev))
          end
          nil
        }

        diag_cb = ->(json_ptr : LibC::Char*, ud : Void*) {
          if !ud.null? && !json_ptr.null?
            c = Box(BuildCallContext).unbox(ud)
            raw = String.new(json_ptr)
            if d = (Diagnostic.from_json(raw) rescue nil)
              c.diagnostics << d
              c.on_diagnostic.try(&.call(d))
            end
          end
          nil
        }

        out_exit = 1_i32
        done_flag = pfn.call(prog_cb.pointer, diag_cb.pointer, boxed, pointerof(out_exit))
        if done_flag != 0
          elapsed = (::Time.instant - @@active_poll_start).total_seconds
          complete_cb = @@active_poll_complete
          @@poll_active = false
          @@active_poll_ctx = nil
          @@active_poll_complete = nil
          was_cancelled = (out_exit == EXIT_CANCELLED) || cancel_requested?
          effective_code = was_cancelled ? EXIT_CANCELLED : out_exit
          res = CompileResult.new(out_exit == 0 && !was_cancelled, effective_code, elapsed, ctx.diagnostics, ctx.stages, was_cancelled)
          complete_cb.try(&.call(res))
        end
      {% end %}
    end

    # Launches an embedded build asynchronously on a native Crystal thread so
    # Godot Editor's main UI loop stays responsive while streaming live progress.
    def self.build_async(
      spec : BuildSpec,
      search_hint : String? = nil,
      on_progress : Proc(StageEvent, Nil)? = nil,
      on_diagnostic : Proc(Diagnostic, Nil)? = nil,
      on_complete : Proc(CompileResult, Nil)? = nil,
    ) : Bool
      {% if flag?(:web_editor) %}
        return WebCompilerClient.start_async(spec, on_progress: on_progress, on_diagnostic: on_diagnostic, on_complete: on_complete)
      {% elsif flag?(:wasm) %}
        return false
      {% else %}
        unless available?(search_hint)
          if cb = on_complete
            diag = Diagnostic.from_json(%({"severity":"error","message":"Embedded liblapis_compiler could not be found."}))
            cb.call(CompileResult.new(false, 1, 0.0, [diag], [] of StageEvent))
          end
          return false
        end

        ::Thread.new(name: "lapis-embedded-compiler") do
          res = build(spec, search_hint: search_hint, on_progress: on_progress, on_diagnostic: on_diagnostic)
          on_complete.try(&.call(res))
        end
        true
      {% end %}
    end
  end
end
