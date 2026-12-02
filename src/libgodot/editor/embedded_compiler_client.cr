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

{% if flag?(:win32) %}
  lib LibKernel32DynCompiler
    fun load_library_w = LoadLibraryW(lpLibFileName : UInt16*) : Void*
    fun get_proc_address = GetProcAddress(hModule : Void*, lpProcName : LibC::Char*) : Void*
    fun free_library = FreeLibrary(hLibModule : Void*) : Int32
  end
{% else %}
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
    alias VersionFn = (-> LibC::Char*)
    alias InitFn = (LibC::Char* -> Int32)
    alias BuildFn = (LibC::Char*, Void*, Void*, Void* -> Int32)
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
      heap_mb : Float64

    record CompileResult,
      success : Bool,
      exit_code : Int32,
      elapsed_sec : Float64,
      diagnostics : Array(Diagnostic),
      stages : Array(StageEvent)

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
    @@lld_fn : LldFn? = nil
    @@load_mutex = ::Thread::Mutex.new

    def self.library_filename : String
      {% if flag?(:win32) %}
        "lapis_compiler.dll"
      {% elsif flag?(:darwin) %}
        "liblapis_compiler.dylib"
      {% else %}
        "liblapis_compiler.so"
      {% end %}
    end

    def self.find_library_path(search_hint : String? = nil) : String?
      if (env_p = ::ENV["LAPIS_COMPILER_LIB"]?) && !env_p.empty? && File.exists?(env_p)
        return File.expand_path(env_p)
      end

      fname = library_filename
      candidates = [] of String
      {% if flag?(:android) %}
        abi_sub = {% if flag?(:aarch64) %}"arm64-v8a"{% else %}"x86_64"{% end %}
        if hint = search_hint
          candidates << File.join(hint, "addons/crystal_integration/bin/android", abi_sub, fname)
          candidates << File.join(hint, "bin/android", abi_sub, fname)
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
      if hint = search_hint
        candidates << File.join(hint, "addons/crystal_integration/bin", fname)
        candidates << File.join(hint, "bin", fname)
        {% if flag?(:android) %}
          candidates << File.join(hint, fname)
        {% end %}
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
      {% end %}

      candidates.each do |cand|
        return File.expand_path(cand) if File.exists?(cand)
      end
      nil
    end

    def self.available?(search_hint : String? = nil) : Bool
      return true unless @@handle.null?
      !find_library_path(search_hint).nil?
    end

    def self.ensure_loaded!(cache_dir : String? = nil, search_hint : String? = nil) : Bool
      @@load_mutex.synchronize do
        if !@@handle.null? && @@build_fn
          return true
        end

        lib_path = find_library_path(search_hint)
        return false unless lib_path

        h = Pointer(Void).null
        v_ptr = Pointer(Void).null
        i_ptr = Pointer(Void).null
        b_ptr = Pointer(Void).null
        l_ptr = Pointer(Void).null

        {% if flag?(:win32) %}
          wpath = lib_path.gsub('/', '\\').to_utf16
          h = LibKernel32DynCompiler.load_library_w(wpath.to_unsafe)
          return false if h.null?
          v_ptr = LibKernel32DynCompiler.get_proc_address(h, "lapis_compiler_version")
          i_ptr = LibKernel32DynCompiler.get_proc_address(h, "lapis_compiler_init")
          b_ptr = LibKernel32DynCompiler.get_proc_address(h, "lapis_compiler_build")
          l_ptr = LibKernel32DynCompiler.get_proc_address(h, "lapis_compiler_lld")
        {% else %}
          load_target = lib_path
          {% if flag?(:android) %}
            load_target = stage_android_exec_library(lib_path)
            cdir_pre = cache_dir || default_cache_dir
            tmp_sub = File.join(cdir_pre, "tmp")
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
        @@lld_fn = LldFn.new(l_ptr, Pointer(Void).null) unless l_ptr.null?

        cdir = cache_dir || default_cache_dir
        init_rc = @@init_fn.not_nil!.call(cdir.to_unsafe)
        init_rc == 0
      end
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

    def self.build(
      spec : BuildSpec,
      search_hint : String? = nil,
      on_progress : Proc(StageEvent, Nil)? = nil,
      on_diagnostic : Proc(Diagnostic, Nil)? = nil,
    ) : CompileResult
      t0 = ::Time.instant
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
          ev = StageEvent.new(idx, total, sname, elapsed_ms, heap_mb)
          c.stages << ev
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
      CompileResult.new(exit_code == 0, exit_code, elapsed, ctx.diagnostics, ctx.stages)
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
    end
  end
end
