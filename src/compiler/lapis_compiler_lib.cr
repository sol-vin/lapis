# =============================================================================
# Lapis Embedded Crystal Compiler + In-Process LLD Shared Library
# =============================================================================
# Compiles into `lapis_compiler.dll` / `liblapis_compiler.so` / `liblapis_compiler.dylib`.
# Runs exclusively on its own persistent 32 MB stack OS thread spawned by
# `lld_bridge.cpp` (`lapis_compiler_engine_loop`), communicating with callers
# over the C++ IPC event queue (`lapis_ipc_*`) so Crystal TLS & BoehmGC state
# stay 100% isolated from `plugin.dll` / `libplugin.so` / `lapis.exe`.
# =============================================================================

require "log"
require "json"
require "file_utils"
require "compiler/requires"

struct Exception::CallStack
  # Never install duplicate process-wide crash/signal handlers (Win32 VEH or POSIX SIGSEGV altstack)
  def self.setup_crash_handler : Nil
  end

  {% if flag?(:win32) %}
    # Never collide on process-wide DbgHelp SymInitializeW(GetCurrentProcess) with the host EXE/DLLs
    private def self.load_debug_info_impl : Nil
    end
  {% end %}
end

{% if flag?(:win32) %}
  struct Crystal::System::Process
    # Never install a duplicate ConsoleCtrlHandler inside a host process
    def self.start_interrupt_loop : Nil
    end
  end
{% else %}
  module Crystal::System::Signal
    # Never overwrite the host process's SIGCHLD/SIGPIPE handlers or spawn a dead signal-loop fiber
    def self.setup_default_handlers : Nil
    end
  end

  {% if flag?(:wasm) %}
    # Emscripten MEMFS inside an isolated single-threaded WebWorker needs no OS file locks
    # or POSIX chmod/chown syscalls (which raise NotImplementedError in Crystal's WASI layer).
    module Crystal::System::FileDescriptor
      private def system_lock(blocking : Bool, exclusive : Bool) : Nil
      end

      private def system_unlock : Nil
      end
    end

    module Crystal::System::File
      def self.chmod(path, mode) : Nil
      end

      def self.chown(path, uid : Int, gid : Int, follow_symlinks) : Nil
      end

      private def system_chown(uid : Int, gid : Int) : Nil
      end
    end

    module Crystal::System::Path
      def self.home : String
        ENV["HOME"]? || "/home/web_user"
      end
    end

    struct Crystal::System::Process
      def self.times
        ::Process::Tms.new(0.0, 0.0, 0.0, 0.0)
      end
    end
  {% else %}
    lib LibPosixPopen
      fun popen(command : LibC::Char*, mode : LibC::Char*) : Void*
      fun fread(ptr : Void*, size : LibC::SizeT, nmemb : LibC::SizeT, stream : Void*) : LibC::SizeT
      fun pclose(stream : Void*) : LibC::Int
    end
  {% end %}
{% end %}

module Crystal::Config
  # Resolve libc flavor at compile time without spawning external `ldd --version`
  def self.linux_runtime_libc : String
    {% if flag?(:musl) %}
      "musl"
    {% else %}
      "gnu"
    {% end %}
  end
end

module Crystal::CrystalLibraryPath
  # Resolve CRYSTAL_LIBRARY_PATH dynamically per build without baking CI host paths
  def self.default_paths : Array(String)
    paths = ENV.fetch("CRYSTAL_LIBRARY_PATH", "").split(Process::PATH_DELIMITER, remove_empty: true)
    CrystalPath.expand_paths(paths)
    paths
  end

  def self.paths : Array(String)
    default_paths
  end
end

class Crystal::Compiler
  # Never spawn external `dsymutil` on macOS debug builds
  private def run_dsymutil(filename) : Nil
  end
end

class Crystal::Program
  # Never spawn external `pkg-config` on POSIX; link flags are resolved directly in-process
  private def pkg_config(mod, static = false) : String?
    nil
  end
end

struct Crystal::CrystalPath
  def find(filename, relative_to = nil) : Array(String)
    LapisEmbeddedCompiler.check_cancel!
    res = previous_def(filename, relative_to)
    cnt = LapisEmbeddedCompiler.inc_files_resolved!(res.size)
    LapisEmbeddedCompiler.emit_subprogress("#{cnt} source files loaded", cnt, 0)
    res
  end
end

class Crystal::ProgressTracker
  def stage(name, &)
    LapisEmbeddedCompiler.check_cancel!
    LapisEmbeddedCompiler.on_stage_enter(@current_stage, STAGES, name)
    res = previous_def(name) do
      yield
    end
    LapisEmbeddedCompiler.check_cancel!
    res
  end

  def stage_progress=(val)
    previous_def(val)
    LapisEmbeddedCompiler.check_cancel!
    if tot = @stage_progress_total
      if tot > 0 && val.is_a?(Int32)
        cached = LapisEmbeddedCompiler.cached_units
        compiled = val - cached
        compiled = 0 if compiled < 0
        force = (val == tot) || (val == 1)
        detail = "#{val}/#{tot} modules (#{cached} cached, #{compiled} compiled)"
        LapisEmbeddedCompiler.emit_subprogress(detail, val, tot, force: force)
      end
    end
  end
end

class Crystal::MainVisitor
  def visit(node : Call)
    if LapisEmbeddedCompiler.tick_semantic_call!
      LapisEmbeddedCompiler.check_cancel!
      calls_k = LapisEmbeddedCompiler.semantic_calls // 1000
      LapisEmbeddedCompiler.emit_subprogress("analyzing call graph (#{calls_k}k dispatches)")
    end
    previous_def(node)
  end
end

class Crystal::CodeGenVisitor
  def target_def_fun(target_def, self_type, *, direct_call = false)
    if LapisEmbeddedCompiler.tick_codegen_fun!
      LapisEmbeddedCompiler.check_cancel!
      LapisEmbeddedCompiler.emit_subprogress("emitting LLVM IR (#{LapisEmbeddedCompiler.codegen_funs} functions)")
    end
    previous_def(target_def, self_type, direct_call: direct_call)
  end

  {% if flag?(:wasm) %}
    # Iterative worklist for non-closure function body emission so Stage 12 (`Codegen (crystal)`)
    # stays at O(single-AST-depth) instead of recursing O(call-graph-depth) across browser V8's
    # ~1 MB WebWorker native execution call stack.
    private record DeferredFunBody,
      mangled_name : String,
      target_def : Def,
      self_type : Type,
      fun_module_info : ModuleInfo,
      typed_fun : LLVMTypedFunction,
      args : Array(Arg),
      available_externally : Bool

    @lapis_codegen_depth : Int32 = 0
    @lapis_deferred_bodies : Deque(DeferredFunBody)? = nil

    private def lapis_deferred_queue : Deque(DeferredFunBody)
      @lapis_deferred_bodies ||= Deque(DeferredFunBody).new
    end

    def codegen_fun(mangled_name, target_def, self_type, is_exported_fun = false, fun_module_info = type_module(self_type), is_fun_literal = false, is_closure = false, available_externally = false)
      can_defer = !is_closure && !is_fun_literal && !is_exported_fun && !target_def.is_a?(External)
      if can_defer && @lapis_codegen_depth > 0
        old_position = insert_block
        old_llvm_mod = @llvm_mod
        old_llvm_context = @llvm_context
        old_llvm_typer = @llvm_typer
        old_builder = self.builder
        old_debug_location = @current_debug_location
        old_fun = context.fun

        typed_res = with_cloned_context do
          context.type = self_type
          context.vars = LLVMVars.new
          context.block_context = nil
          context.proc_literal_counts = cross_module_inlinable_def?(target_def) ? Hash(UInt64, Int32).new(0) : nil

          @llvm_mod = fun_module_info.mod
          @llvm_context = @llvm_mod.context
          @llvm_typer = fun_module_info.typer
          @builder = fun_module_info.builder

          args = codegen_fun_signature(mangled_name, target_def, self_type, false, false)
          if available_externally
            context.fun.linkage = LLVM::Linkage::AvailableExternally
          end
          tf = LLVMTypedFunction.new(context.fun_type, context.fun)
          lapis_deferred_queue << DeferredFunBody.new(mangled_name, target_def, self_type, fun_module_info, tf, args, available_externally)
          tf
        end

        @last = llvm_nil
        @llvm_mod = old_llvm_mod
        @llvm_context = old_llvm_context
        @llvm_typer = old_llvm_typer
        @builder = old_builder
        position_at_end old_position

        if @debug.line_numbers?
          if old_debug_location
            new_fun = context.fun
            context.fun = old_fun
            set_current_debug_location(old_debug_location)
            context.fun = new_fun
          else
            clear_current_debug_location
          end
        end

        return typed_res
      end

      @lapis_codegen_depth += 1
      res = begin
        previous_def(mangled_name, target_def, self_type, is_exported_fun, fun_module_info, is_fun_literal, is_closure, available_externally)
      ensure
        @lapis_codegen_depth -= 1
      end

      if @lapis_codegen_depth == 0
        lapis_drain_deferred_bodies!
      end
      res
    end

    private def lapis_drain_deferred_bodies! : Nil
      q = @lapis_deferred_bodies
      return unless q && !q.empty?

      saved_last = @last
      saved_sret = @sret_value
      @lapis_codegen_depth += 1
      begin
        while job = q.shift?
          lapis_emit_deferred_body(job)
        end
      ensure
        @lapis_codegen_depth -= 1
        @last = saved_last
        @sret_value = saved_sret
      end
    end

    private def lapis_emit_deferred_body(job : DeferredFunBody) : Nil
      mangled_name = job.mangled_name
      target_def = job.target_def
      self_type = job.self_type
      fun_module_info = job.fun_module_info
      args = job.args

      old_position = insert_block
      old_entry_block = @entry_block
      old_alloca_block = @alloca_block
      old_ensure_exception_handlers = @ensure_exception_handlers
      old_rescue_block = @rescue_block
      old_catch_pad = @catch_pad
      old_llvm_mod = @llvm_mod
      old_llvm_context = @llvm_context
      old_llvm_typer = @llvm_typer
      old_builder = self.builder
      old_debug_location = @current_debug_location
      old_fun = context.fun
      old_needs_value = @needs_value

      with_cloned_context do
        context.type = self_type
        context.vars = LLVMVars.new
        context.block_context = nil
        context.proc_literal_counts = cross_module_inlinable_def?(target_def) ? Hash(UInt64, Int32).new(0) : nil
        context.fun = job.typed_fun.func
        context.fun_type = job.typed_fun.type
        if job.available_externally
          context.fun.linkage = LLVM::Linkage::AvailableExternally
        end

        @llvm_mod = fun_module_info.mod
        @llvm_context = @llvm_mod.context
        @llvm_typer = fun_module_info.typer
        @builder = fun_module_info.builder

        @ensure_exception_handlers = nil
        @rescue_block = nil
        @catch_pad = nil
        @needs_value = true

        if @debug.variables?
          context.fun_debug_params.clear
          if context.fun
            context.add_fun_debug_param(get_debug_type(target_def.type))
            args.each do |arg|
              context.add_fun_debug_param(get_debug_type(arg.type))
            end
          end
        end

        emit_def_debug_metadata target_def unless @debug.none?
        set_current_debug_location target_def if @debug.line_numbers?

        uw_table_kind = @program.codegen_target.aarch64? ? LLVM::UWTableKind::Sync : LLVM::UWTableKind::Async
        context.fun.add_attribute_at(LLVM::AttributeIndex::FunctionIndex, enum_attribute(:uw_table, uw_table_kind.to_u64))

        if @frame_pointers.always?
          context.fun.add_attribute_at(LLVM::AttributeIndex::FunctionIndex, string_attribute("frame-pointer", "all"))
        elsif @program.codegen_target.macos? || @program.codegen_target.solaris?
          context.fun.add_attribute_at(LLVM::AttributeIndex::FunctionIndex, string_attribute("frame-pointer", "all"))
        elsif @frame_pointers.non_leaf?
          context.fun.add_attribute_at(LLVM::AttributeIndex::FunctionIndex, string_attribute("frame-pointer", "non-leaf"))
        end

        if location = target_def.location.try(&.expanded_location)
          context.fun.add_attribute_at(LLVM::AttributeIndex::FunctionIndex, string_attribute("crystal-def", "#{location} #{target_def.name}"))
        else
          context.fun.add_attribute_at(LLVM::AttributeIndex::FunctionIndex, string_attribute("crystal-def", mangled_name))
        end

        new_entry_block
        context.reset_closure

        if self_type.passed_as_self?
          context.vars["self"] = LLVMVar.new(context.fun.params.first, self_type, true)
        end

        set_current_debug_location target_def if @debug.line_numbers?
        alloca_vars target_def.vars, target_def, args, context.closure_parent_context

        create_local_copy_of_fun_args(target_def, self_type, args, false, false)

        if @debug.variables? && !target_def.naked?
          in_alloca_block do
            location = target_def.location
            context.vars.each do |name, var|
              next if var.debug_variable_created

              if name == "self"
                declare_debug_for_function_argument(name, var.type, 1, var.pointer, location)
              elsif args.none? { |arg| arg.name == name }
                declare_variable(name, var.type, var.pointer, location, alloca_block)
              end
            end
          end
        end

        context.return_type = target_def.type?
        context.return_phi = nil

        body = target_def.body
        if body.is_a?(Primitive)
          primitive_params = context.fun.params.to_a
          if args.first.type.is_a?(PrimitiveType)
            primitive_params[0] = load(llvm_type(args.first.type), primitive_params[0])
          end
          codegen_primitive(nil, body, target_def, primitive_params)
        else
          accept target_def.body
        end

        set_epilogue_debug_location target_def.body if @debug.line_numbers?
        codegen_return target_def.body.type?, target_def

        br_from_alloca_to_entry
      end

      @last = llvm_nil
      @llvm_mod = old_llvm_mod
      @llvm_context = old_llvm_context
      @llvm_typer = old_llvm_typer
      @builder = old_builder
      position_at_end old_position

      @ensure_exception_handlers = old_ensure_exception_handlers
      @rescue_block = old_rescue_block
      @catch_pad = old_catch_pad
      @entry_block = old_entry_block
      @alloca_block = old_alloca_block
      @needs_value = old_needs_value

      if @debug.line_numbers?
        if old_debug_location
          new_fun = context.fun
          context.fun = old_fun
          set_current_debug_location(old_debug_location)
          context.fun = new_fun
        else
          clear_current_debug_location
        end
      end
    end
  {% end %}
end

class Crystal::Compiler::CompilationUnit
  def compile(isolate_context = false)
    LapisEmbeddedCompiler.check_cancel!
    previous_def(isolate_context)
    LapisEmbeddedCompiler.record_unit_compiled!(@reused_previous_compilation)
  end
end

{% unless flag?(:win32) %}
  class Crystal::MacroInterpreter
    # Execute macro backticks / `system(...)` without non-blocking EventLoop or SIGCHLD channels
    def interpret_system(node)
      cmd = node.args.map do |arg|
        arg.accept self
        @last.to_macro_id
      end.join(" ")

      # Zero-subprocess fast-paths for Crystal stdlib pkg-config & platform macro probes
      # (`gc/boehm.cr`, `openssl/lib_crypto.cr`, `openssl/lib_ssl.cr`, `xml/libxml2.cr`, `uname`)
      trimmed_cmd = cmd.strip
      if trimmed_cmd == "uname -m"
        {% if flag?(:aarch64) %}
          @last = MacroId.new("aarch64\n")
        {% elsif flag?(:x86_64) %}
          @last = MacroId.new("x86_64\n")
        {% else %}
          @last = MacroId.new("unknown\n")
        {% end %}
        return @last
      elsif trimmed_cmd == "uname -s" || trimmed_cmd == "uname"
        @last = MacroId.new("Linux\n")
        return @last
      end

      if cmd.includes?("pkg-config")
        if cmd.includes?("bdw-gc") && cmd.includes?("--modversion")
          @last = MacroId.new("8.2.8\n")
          return @last
        elsif cmd.includes?("libxml-2.0") && cmd.includes?("--modversion")
          @last = MacroId.new("2.9.14\n")
          return @last
        elsif cmd.includes?("hash pkg-config") && !cmd.includes?("libcrypto") && !cmd.includes?("libssl")
          @last = MacroId.new("false")
          return @last
        elsif cmd.includes?("libcrypto") || cmd.includes?("libssl")
          if cmd.includes?("--modversion")
            @last = MacroId.new("3.0.0\n")
            return @last
          elsif cmd.includes?("LIBRESSL_VERSION_NUMBER")
            @last = MacroId.new("LIBRESSL_VERSION_NUMBER\n")
            return @last
          elsif cmd.includes?("--variable=includedir") || cmd.includes?("hash pkg-config")
            @last = MacroId.new("false")
            return @last
          end
        end
      end

      {% if flag?(:wasm) %}
        node.raise "error executing command: #{cmd}: external command execution is not supported in WebAssembly"
      {% else %}
        fp = LibPosixPopen.popen(cmd.to_unsafe, "r")
        if fp.null?
          node.raise "error executing command: #{cmd}: popen failed"
        end

        out_str = String.build do |io|
          buf = uninitialized UInt8[4096]
          loop do
            n = LibPosixPopen.fread(buf.to_unsafe.as(Void*), 1, buf.size, fp)
            break if n == 0
            io.write(Slice.new(buf.to_unsafe, n))
          end
        end
        raw_status = LibPosixPopen.pclose(fp)
        # Note: on POSIX, non-zero child exit codes return positive wait status (e.g. 256 for exit 1);
        # pclose returns -1 only when waitpid fails with ECHILD because the host SIGCHLD handler reaped it.
        exit_ok = (raw_status == 0) || (raw_status == -1)
        if exit_ok
          @last = MacroId.new(out_str)
        elsif out_str.empty?
          node.raise "error executing command: #{cmd}, got exit status #{raw_status}"
        else
          node.raise "error executing command: #{cmd}, got exit status #{raw_status}:\n\n#{out_str}\n"
        end
        @last
      {% end %}
    end
  end
{% end %}

class Fiber
  def self.unsafe_each(&)
    ptr = pointerof(@@fibers).as(Pointer(Void*)).value
    return if ptr.null?
    previous_def { |f| yield f }
  end
end

class Thread
  def self.unsafe_each(&)
    ptr = pointerof(@@threads).as(Pointer(Void*)).value
    return if ptr.null?
    previous_def { |t| yield t }
  end
end

{% if !flag?(:gc_none) && !flag?(:interpreted) %}
  module GC
    @@lapis_compiler_gc_initialized : Bool = false
    {% if !flag?(:win32) && !flag?(:wasm) && !flag?(:wasm32) %}
      @@lapis_compiler_prev_start_cb : Void* = Pointer(Void).null
      @@lapis_compiler_own_start_cb : Void* = Pointer(Void).null
    {% end %}

    # Idempotent per-module Boehm GC bootstrap across Crystal <= 1.22.x and >= 1.23;
    # preserves/chains host LibGC.set_start_callback when sharing libgc.so.1 / libgc.dylib.
    def self.init : Nil
      return if @@lapis_compiler_gc_initialized
      @@lapis_compiler_gc_initialized = true
      {% if !flag?(:win32) && !flag?(:wasm) && !flag?(:wasm32) %}
        prev_cb = LibGC.get_start_callback
        previous_def
        prev_ptr = prev_cb.is_a?(Proc) ? prev_cb.pointer : prev_cb
        if !prev_ptr.null? && prev_ptr != @@lapis_compiler_own_start_cb
          @@lapis_compiler_prev_start_cb = prev_ptr
          LibGC.set_start_callback -> : Nil do
            {% unless flag?(:without_mt) %}
              GC.lock_write
            {% end %}
            cb_ptr = @@lapis_compiler_prev_start_cb
            Proc(Nil).new(cb_ptr, Pointer(Void).null).call unless cb_ptr.null?
            nil
          end
          cur_cb = LibGC.get_start_callback
          @@lapis_compiler_own_start_cb = cur_cb.is_a?(Proc) ? cur_cb.pointer : cur_cb
        end
      {% else %}
        previous_def
      {% end %}
    end

    {% if !flag?(:win32) && !flag?(:wasm) && !flag?(:wasm32) && !flag?(:without_mt) %}
      def self.set_stackbottom(thread_handle : Void*, stack_bottom : Void*)
        cur = Thread.current?
        if cur && cur.gc_thread_handler == thread_handle
          if cf = cur.current_fiber?
            local_probe = 0_u64
            sp = pointerof(local_probe).as(Void*)
            return if sp < cf.@stack.pointer || sp > cf.@stack.bottom
          end
        else
          owns_child_fiber = false
          Thread.unsafe_each do |th|
            if th.gc_thread_handler == thread_handle
              if (cf = th.current_fiber?) && cf != th.main_fiber?
                owns_child_fiber = true
              end
              break
            end
          end
          return unless owns_child_fiber
        end
        previous_def(thread_handle, stack_bottom)
      end
    {% end %}
  end
{% end %}

lib LibCrystalCompilerMain
  @[Raises]
  fun __crystal_main(argc : Int32, argv : UInt8**) : Void
end

lib LibLapisCompilerExt
  fun lapis_lld_link(argc : LibC::Int, argv : LibC::Char**, diag_buf : LibC::Char*, diag_cap : LibC::Int) : LibC::Int
  fun lapis_stdlib_vfs_data(out_len : LibC::SizeT*) : UInt8*
  fun lapis_stdlib_vfs_sha256 : LibC::Char*

  fun lapis_ipc_signal_ready(version_banner : LibC::Char*) : Void
  fun lapis_ipc_wait_command(out_payload : LibC::Char**) : LibC::Int
  fun lapis_ipc_push_progress(stage_idx : LibC::Int, total_stages : LibC::Int, stage_name : LibC::Char*, elapsed_ms : Float64, heap_mb : Float64) : Void
  fun lapis_ipc_push_diag(diag_json : LibC::Char*) : Void
  fun lapis_ipc_is_cancelled : LibC::Int
  fun lapis_ipc_complete_command(exit_code : LibC::Int) : Void
end

module LapisEmbeddedCompiler
  VERSION_BANNER = "Lapis Embedded Crystal #{Crystal::Config.version} (LLVM #{LLVM.version} + In-Process LLD)"
  EXIT_CANCELLED = 130

  class BuildCancelledError < Exception
  end

  @@default_cache_dir : String = ""
  @@stdlib_src_dir : String? = nil

  @@build_start_instant : Time::Instant = Time.instant
  @@last_sub_emit_ms : Float64 = 0.0
  @@active_stage_idx : Int32 = 1
  @@active_total_stages : Int32 = 14
  @@active_stage_name : String = ""
  @@files_resolved : Int32 = 0
  @@semantic_calls : Int64 = 0_i64
  @@codegen_funs : Int32 = 0
  @@cached_units : Int32 = 0
  @@compiled_units : Int32 = 0

  def self.reset_telemetry! : Nil
    @@build_start_instant = Time.instant
    @@last_sub_emit_ms = 0.0
    @@active_stage_idx = 1
    @@active_total_stages = 14
    @@active_stage_name = ""
    @@files_resolved = 0
    @@semantic_calls = 0_i64
    @@codegen_funs = 0
    @@cached_units = 0
    @@compiled_units = 0
  end

  def self.on_stage_enter(idx : Int32, total : Int32, name : String) : Nil
    @@active_stage_idx = idx
    @@active_total_stages = total
    @@active_stage_name = name
  end

  @[AlwaysInline]
  def self.check_cancel! : Nil
    if LibLapisCompilerExt.lapis_ipc_is_cancelled != 0
      raise BuildCancelledError.new("Compilation cancelled by user")
    end
  end

  def self.inc_files_resolved!(delta : Int32 = 1) : Int32
    @@files_resolved &+= delta
    @@files_resolved
  end

  @[AlwaysInline]
  def self.tick_semantic_call! : Bool
    @@semantic_calls &+= 1
    (@@semantic_calls & 0xFFF_i64) == 0_i64
  end

  def self.semantic_calls : Int64
    @@semantic_calls
  end

  @[AlwaysInline]
  def self.tick_codegen_fun! : Bool
    @@codegen_funs &+= 1
    (@@codegen_funs & 0x1FF) == 0
  end

  def self.codegen_funs : Int32
    @@codegen_funs
  end

  def self.record_unit_compiled!(reused_cache : Bool) : Nil
    if reused_cache
      @@cached_units &+= 1
    else
      @@compiled_units &+= 1
    end
  end

  def self.cached_units : Int32
    @@cached_units
  end

  def self.compiled_units : Int32
    @@compiled_units
  end

  def self.emit_subprogress(detail : String, sub_cur : Int32 = 0, sub_tot : Int32 = 0, force : Bool = false) : Nil
    now_ms = (Time.instant - @@build_start_instant).total_milliseconds
    return if !force && (now_ms - @@last_sub_emit_ms) < 75.0
    @@last_sub_emit_ms = now_ms
    return if @@active_stage_name.empty?
    heap_mb = GC.stats.heap_size / 1024.0 / 1024.0
    encoded = "#{@@active_stage_name}|sub=#{sub_cur}/#{sub_tot}|cached=#{@@cached_units}|detail=#{detail}"
    LibLapisCompilerExt.lapis_ipc_push_progress(@@active_stage_idx, @@active_total_stages, encoded.to_unsafe, -1.0, heap_mb)
  end

  struct BuildRequest
    include JSON::Serializable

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
  end

  def self.ensure_vfs!(cache_dir : String? = nil) : Nil
    if (existing = @@stdlib_src_dir) && Dir.exists?(existing)
      return
    end

    resolved_cache = if !@@default_cache_dir.empty?
                       @@default_cache_dir
                     elsif cd = cache_dir.presence
                       cd
                     else
                       base_tmp = ENV["TMPDIR"]?.presence || ENV["TMP"]?.presence
                       if base_tmp.nil?
                         {% if flag?(:android) %}
                           base_tmp = "/data/local/tmp"
                         {% else %}
                           base_tmp = Dir.tempdir
                         {% end %}
                       end
                       File.join(base_tmp, "lapis_compiler_cache")
                     end
    @@default_cache_dir = resolved_cache
    FileUtils.mkdir_p(resolved_cache)

    # On Android, `/tmp` does not exist on the read-only rootfs; point TMPDIR/TMP
    # inside `resolved_cache/tmp` so both Crystal `Dir.tempdir` and LLVM temp files succeed.
    {% if flag?(:android) || flag?(:wasm) %}
      tmp_sub = File.join(resolved_cache, "tmp")
      FileUtils.mkdir_p(tmp_sub)
      ENV["TMPDIR"] = tmp_sub
      ENV["TMP"] = tmp_sub
    {% end %}

    len = LibC::SizeT.new(0)
    data_ptr = LibLapisCompilerExt.lapis_stdlib_vfs_data(pointerof(len))
    sha_ptr = LibLapisCompilerExt.lapis_stdlib_vfs_sha256
    if !data_ptr.null? && len > 0
      sha_str = sha_ptr.null? ? "embedded" : String.new(sha_ptr)
      Crystal::VirtualFS.register_embedded_stdlib(Slice.new(data_ptr, len.to_i), sha_str)
      @@stdlib_src_dir = Crystal::VirtualFS.ensure_stdlib_dir(resolved_cache)
    end
  end

  def self.invoke_lld(args : Array(String)) : Tuple(Int32, String)
    c_ptrs = Pointer(LibC::Char*).malloc(args.size)
    args.each_with_index do |s, idx|
      c_ptrs[idx] = s.to_unsafe
    end
    diag_buf = Bytes.new(65536)
    rc = LibLapisCompilerExt.lapis_lld_link(
      args.size.to_i32,
      c_ptrs,
      diag_buf.to_unsafe.as(LibC::Char*),
      diag_buf.size.to_i32
    )
    msg_len = diag_buf.index(0_u8) || diag_buf.size
    msg = msg_len > 0 ? String.new(diag_buf[0, msg_len]).strip : ""
    {rc.to_i32, msg}
  end

  private def self.emit_diagnostic(payload : String) : Nil
    LibLapisCompilerExt.lapis_ipc_push_diag(payload.to_unsafe)
  end

  private def self.emit_code_error(err : Crystal::CodeError, severity : String = "error") : Nil
    err.color = false
    # Capture concise last-frame error first (avoiding multi-hundred-KB macro AST dumps
    # that stall Godot's EditorToaster / HarfBuzz paragraph shaper on UI threads)
    err.error_trace = false
    concise_str = err.to_s

    err.error_trace = true
    frames_json = err.to_json
    all_frames = JSON.parse(frames_json).as_a? || [] of JSON::Any
    primary = all_frames.last? || all_frames.first?

    file_str = primary.try(&.["file"]?.try(&.as_s?)) || err.true_filename
    line_num = primary.try(&.["line"]?.try(&.as_i?)) || 1
    col_num = primary.try(&.["column"]?.try(&.as_i?)) || 1
    span_sz = primary.try(&.["size"]?.try(&.as_i?)) || 0
    msg_str = primary.try(&.["message"]?.try(&.as_s?)) || err.message || "Compilation error"

    # Keep at most the 8 innermost instantiation frames in JSON + formatted trace (<= 8 KB)
    tail_frames = all_frames.size > 8 ? all_frames[-8..] : all_frames
    formatted_str = String.build do |sio|
      sio << concise_str.byte_slice(0, Math.min(concise_str.bytesize, 4096))
      if tail_frames.size > 1
        sio << "\n\n--- Call Trace (innermost #{tail_frames.size} of #{all_frames.size} frames) ---"
        tail_frames.each do |fr|
          ff = fr["file"]?.try(&.as_s?) || "?"
          fl = fr["line"]?.try(&.as_i?) || 0
          fm = (fr["message"]?.try(&.as_s?) || "").lines.first? || ""
          sio << "\n  in " << ff << ':' << fl
          sio << " — " << fm[0, Math.min(fm.size, 200)] unless fm.empty?
        end
      end
    end
    capped_frames_json = tail_frames.to_json

    json_str = JSON.build do |jb|
      jb.object do
        jb.field "severity", severity
        jb.field "file", file_str
        jb.field "line", line_num
        jb.field "column", col_num
        jb.field "size", span_sz
        jb.field "message", msg_str[0, Math.min(msg_str.size, 500)]
        jb.field "formatted", formatted_str
        jb.field "frames" do
          jb.raw(capped_frames_json)
        end
      end
    end
    emit_diagnostic(json_str)
  end

  private def self.emit_plain_error(message : String, file : String = "", line : Int32 = 0, severity : String = "error") : Nil
    json_str = JSON.build do |jb|
      jb.object do
        jb.field "severity", severity
        jb.field "file", file
        jb.field "line", line
        jb.field "column", 1
        jb.field "size", 0
        jb.field "message", message
        jb.field "formatted", message
        jb.field "frames" do
          jb.array { }
        end
      end
    end
    emit_diagnostic(json_str)
  end

  private def self.expand_posix_driver_flags_for_lld(tokens : Array(String), macos : Bool = false) : Tuple(Array(String), Bool)
    expanded = [] of String
    is_shared = false
    i = 0
    while i < tokens.size
      tok = tokens[i]
      case tok
      when "-shared"
        is_shared = true
        expanded << (macos ? "-dylib" : "-shared")
      when "-dynamiclib", "-dylib"
        is_shared = true
        expanded << (macos ? "-dylib" : "-shared")
      when "-rdynamic"
        expanded << "--export-dynamic" unless macos
      when "-fPIC", "-fpic", "-pthread"
        if tok == "-pthread" && !macos
          expanded << "-lpthread"
        end
      else
        if tok.starts_with?("-Wl,")
          tok[4..].split(',').each do |sub|
            expanded << sub unless sub.empty?
          end
        elsif tok == "-Xlinker" && (i + 1) < tokens.size
          expanded << tokens[i + 1]
          i += 1
        else
          expanded << tok
        end
      end
      i += 1
    end
    {expanded, is_shared}
  end

  private def self.link_in_process(
    program : Crystal::Program,
    object_names : Array(String),
    output_filename : String,
    req : BuildRequest,
  ) : Nil
    FileUtils.mkdir_p(File.dirname(output_filename))

    if explicit = req.link_args
      lld_argv = [] of String
      explicit.each do |tok|
        case tok
        when "@OBJECTS"
          object_names.each { |o| lld_argv << o }
        when "@OUTPUT"
          lld_argv << output_filename
        else
          lld_argv << tok
        end
      end
      rc, diag = invoke_lld(lld_argv)
      unless rc == 0
        raise Crystal::CompilerError.new("In-process LLD link failed (exit #{rc}):\n#{diag}", :FAILURE)
      end
      return
    end

    target = program.codegen_target
    if target.msvc?
      {% if flag?(:msvc) %}
        _, msvc_sys_args = program.msvc_compiler_and_flags
        raw_flags = msvc_sys_args.dup
        req.library_paths.each { |lp| raw_flags << "/LIBPATH:#{lp}" }
        if env_lp = ENV["CRYSTAL_LIBRARY_PATH"]?.presence
          env_lp.split(';', remove_empty: true).each { |lp| raw_flags << "/LIBPATH:#{lp}" }
        end
        raw_flags.concat Process.parse_arguments_windows(program.lib_flags(false).gsub('\n', ' '))
        if lf = req.link_flags.presence
          raw_flags.concat Process.parse_arguments_windows(lf.gsub('\n', ' '))
        end

        extra_suffix = program.has_flag?("static") ? "-static" : "-dynamic"
        search_res = Crystal::Loader.search_libraries(raw_flags, extra_suffix: extra_suffix)
        if missing = search_res.not_found?
          raise Crystal::CompilerError.new("Cannot locate .lib files for: #{missing.join(", ")}", :FAILURE)
        end

        lld_argv = [
          "lld-link",
          "/NOLOGO",
          "/INCREMENTAL:NO",
          "/STACK:0x800000",
          "/OUT:#{output_filename}",
        ]
        lld_argv << "/DEBUG:FULL" if req.debug && !req.release
        lld_argv.concat(object_names)
        lld_argv.concat(search_res.remaining_args)
        lld_argv.concat(search_res.library_paths)

        rc, diag = invoke_lld(lld_argv)
        unless rc == 0
          raise Crystal::CompilerError.new("lld-link failed (exit #{rc}):\n#{diag}", :FAILURE)
        end
      {% else %}
        raise Crystal::CompilerError.new("MSVC COFF target linking requires explicit link_args when hosted on non-MSVC OS", :FAILURE)
      {% end %}
    elsif target.macos?
      raw_tokens = [] of String
      if lf = req.link_flags.presence
        raw_tokens.concat(Process.parse_arguments(lf))
      end
      sanitized_lib_flags = program.lib_flags(true).gsub(/`([^`]*)`/) do
        subcmd = $1
        if subcmd.includes?("libssl")
          "-lssl"
        elsif subcmd.includes?("libcrypto")
          "-lcrypto"
        else
          ""
        end
      end
      raw_tokens.concat(Process.parse_arguments(sanitized_lib_flags))
      lld_tokens, _is_shared = expand_posix_driver_flags_for_lld(raw_tokens, macos: true)

      arch_name = target.aarch64? ? "arm64" : "x86_64"
      sdk_root = ENV["SDKROOT"]?.presence
      if sdk_root.nil? || !Dir.exists?(sdk_root)
        [
          "/Library/Developer/CommandLineTools/SDKs/MacOSX.sdk",
          "/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk",
        ].each do |cand|
          if Dir.exists?(cand)
            sdk_root = cand
            break
          end
        end
      end
      if sdk_root.nil? || !Dir.exists?(sdk_root.not_nil!)
        (
          Dir.glob("/Library/Developer/CommandLineTools/SDKs/MacOSX*.sdk") +
            Dir.glob("/Applications/Xcode*.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX*.sdk")
        ).sort.reverse_each do |cand|
          if Dir.exists?(cand)
            sdk_root = cand
            break
          end
        end
      end

      lld_argv = [
        "ld64.lld",
        "-arch", arch_name,
        "-platform_version", "macos", "13.0.0", "14.0.0",
        "-o", output_filename,
      ]
      lld_argv << "-adhoc_codesign" if target.aarch64?
      lld_argv << "-rpath" << "@loader_path"
      lld_argv << "-rpath" << "@loader_path/../addons/crystal_integration/bin"
      if sdk = sdk_root
        lld_argv << "-syslibroot" << sdk
        lld_argv << "-L#{sdk}/usr/lib"
        lld_argv << "-F#{sdk}/System/Library/Frameworks"
      end
      # Search caller/bundle library_paths first so staged @rpath/libgc.1.dylib is recorded
      # consistently with bin/lapis & liblapis_compiler.dylib (avoiding dual-inode libgc loads).
      req.library_paths.each { |lp| lld_argv << "-L#{lp}" if Dir.exists?(lp) }
      [
        "/opt/homebrew/opt/bdw-gc/lib",
        "/usr/local/opt/bdw-gc/lib",
      ].each do |gc_dir|
        if Dir.exists?(gc_dir)
          lld_argv << "-L#{gc_dir}"
          lld_argv << "-rpath" << gc_dir
        end
      end
      if env_lp = ENV["CRYSTAL_LIBRARY_PATH"]?.presence
        env_lp.split(':', remove_empty: true).each do |lp|
          next unless Dir.exists?(lp)
          # Never allow Crystal's embedded/lib static libgc.a to shadow shared libgc.dylib on macOS
          next if File.exists?(File.join(lp, "libgc.a")) && !File.exists?(File.join(lp, "libgc.dylib"))
          lld_argv << "-L#{lp}"
        end
      end
      [
        "/opt/homebrew/opt/pcre2/lib",
        "/opt/homebrew/opt/openssl@3/lib",
        "/opt/homebrew/opt/libyaml/lib",
        "/opt/homebrew/opt/libiconv/lib",
        "/opt/homebrew/lib",
        "/usr/local/opt/pcre2/lib",
        "/usr/local/opt/openssl@3/lib",
        "/usr/local/lib",
        "/usr/lib",
      ].each { |lp| lld_argv << "-L#{lp}" if Dir.exists?(lp) }
      lld_argv.concat(object_names)
      lld_argv.concat(lld_tokens)
      lld_argv << "-lSystem" unless lld_argv.includes?("-lSystem")

      rc, diag = invoke_lld(lld_argv)
      unless rc == 0
        raise Crystal::CompilerError.new("ld64.lld failed (exit #{rc}):\n#{diag}", :FAILURE)
      end
    elsif target.wasm?
      if req.wasm_side_module || req.flags.includes?("wasm_side_module")
        wd = req.working_dir.presence || Dir.current
        is_threads = req.flags.includes?("gc_none")
        sub_flavor = is_threads ? "threads" : "nothreads"
        kit_candidates = [] of String
        if wk = req.web_link_kit_dir.presence
          kit_candidates << File.join(wk, sub_flavor)
          kit_candidates << wk
        end
        kit_candidates << "/web_link_kit/#{sub_flavor}"
        kit_candidates << "/web_link_kit"
        kit_candidates << File.join(wd, "addons/crystal_integration/rsrc/web", sub_flavor)
        kit_candidates << File.join(wd, "rsrc/web", sub_flavor)
        kit_candidates.concat(req.library_paths)
        kit_cand = kit_candidates.find { |d| !d.empty? && File.exists?(File.join(d, "crystal_bridge.o")) }

        unless kit_cand
          raise Crystal::CompilerError.new("WebAssembly SIDE_MODULE link kit (crystal_bridge.o) not found for '#{sub_flavor}'", :FAILURE)
        end

        lld_argv = [
          "wasm-ld",
          "-o", output_filename,
          "-Bdynamic",
        ]
        if is_threads
          lld_argv << "--import-memory"
          lld_argv << "--shared-memory"
        end
        lld_argv.concat([
          "--Bsymbolic",
          "--gc-sections",
          "--export=crystal_library_init",
          "--export=crystal_godot_init",
          "--export-if-defined=crystal_godot_frame",
          "--export-if-defined=crystal_godot_main_loop_shutdown",
          "--export=__wasm_call_ctors",
        ])
        lld_argv << "--export=_emscripten_tls_init" if is_threads
        # Preserve WASM name section on single-threaded builds so Binaryen wasm-opt
        # --asyncify-onlylist / --asyncify-removelist match symbols before stripping.
        lld_argv << "--strip-debug" if is_threads && req.release && !req.debug
        lld_argv.concat([
          "--export-if-defined=__start_em_asm",
          "--export-if-defined=__stop_em_asm",
          "--export-if-defined=__start_em_lib_deps",
          "--export-if-defined=__stop_em_lib_deps",
          "--export-if-defined=__start_em_js",
          "--export-if-defined=__stop_em_js",
          "--export-if-defined=main",
          "--export-if-defined=__main_argc_argv",
          "--export-if-defined=fflush",
          "--unresolved-symbols=import-dynamic",
          "-shared",
          "--no-export-dynamic",
          "--stack-first",
          File.join(kit_cand, "crystal_bridge.o"),
        ])
        if is_threads
          crt_mt = File.join(kit_cand, "crtbegin-mt.o")
          lld_argv << crt_mt if File.exists?(crt_mt)
        end
        lld_argv.concat(object_names)
        ar_names = is_threads ? ["libpcre2-8.a", "libz.a"] : ["libgc.a", "libpcre2-8.a", "libz.a"]
        ar_names.each do |ar_name|
          ar_p = File.join(kit_cand, ar_name)
          lld_argv << ar_p if File.exists?(ar_p)
        end
        if lf = req.link_flags.presence
          lld_argv.concat(Process.parse_arguments(lf))
        end
        req.library_paths.each { |lp| lld_argv << "-L#{lp}" if Dir.exists?(lp) }
        lld_argv.concat([
          "-mllvm", "-combiner-global-alias-analysis=false",
          "-mllvm", "-wasm-enable-sjlj",
          "-mllvm", "-wasm-use-legacy-eh",
          "-mllvm", "-disable-lsr",
          "-mllvm", "-exception-model=wasm",
        ])
        rc, diag = invoke_lld(lld_argv)
        unless rc == 0
          raise Crystal::CompilerError.new("wasm-ld (SIDE_MODULE=2) failed (exit #{rc}):\n#{diag}", :FAILURE)
        end
      else
        lld_argv = ["wasm-ld", "-o", output_filename] + object_names
        if lf = req.link_flags.presence
          lld_argv.concat(Process.parse_arguments(lf))
        end
        req.library_paths.each { |lp| lld_argv << "-L#{lp}" }
        rc, diag = invoke_lld(lld_argv)
        unless rc == 0
          raise Crystal::CompilerError.new("wasm-ld failed (exit #{rc}):\n#{diag}", :FAILURE)
        end
      end
    elsif target.android?
      elf_emul = target.aarch64? ? "aarch64linux" : "elf_x86_64"
      abi_sub = target.aarch64? ? "arm64-v8a" : "x86_64"
      wd = req.working_dir.presence || Dir.current
      deps_cand = [
        File.join(wd, "addons/crystal_integration/rsrc/android", abi_sub),
        File.join(wd, "rsrc/android", abi_sub),
      ].concat(req.library_paths).find { |d| File.exists?(File.join(d, "libgc.a")) && Dir.exists?(File.join(d, "sysroot")) }

      unless deps_cand
        raise Crystal::CompilerError.new("Android link kit for #{abi_sub} not found in addons/crystal_integration/rsrc/android/#{abi_sub}", :FAILURE)
      end
      sysroot = File.join(deps_cand, "sysroot")
      lld_argv = [
        "ld.lld", "-m", elf_emul, "-shared", "-Bsymbolic",
        "--eh-frame-hdr", "--build-id=sha1",
        "-z", "max-page-size=16384", "-z", "common-page-size=16384",
        "-z", "relro", "-z", "now", "-z", "noexecstack",
        "--export-dynamic-symbol=crystal_library_init",
        "--export-dynamic-symbol=crystal_godot_init",
        "--export-dynamic-symbol=crystal_godot_frame",
        "--export-dynamic-symbol=crystal_godot_main_loop_shutdown",
        File.join(sysroot, "crtbegin_so.o"),
      ]
      lld_argv.concat(object_names)
      bridge_o = File.join(deps_cand, "crystal_bridge.o")
      lld_argv << bridge_o if File.exists?(bridge_o)
      lld_argv << File.join(deps_cand, "libgc.a")
      lld_argv << File.join(deps_cand, "libpcre2-8.a")
      ["libc++_static.a", "libc++abi.a", "libunwind.a", "libclang_rt.builtins.a"].each do |ar|
        ar_p = File.join(sysroot, ar)
        lld_argv << ar_p if File.exists?(ar_p)
      end
      lld_argv.concat(["-L#{sysroot}", "-lz", "-llog", "-ldl", "-lm", "-lc", File.join(sysroot, "crtend_so.o"), "-o", output_filename])
      rc, diag = invoke_lld(lld_argv)
      unless rc == 0
        raise Crystal::CompilerError.new("ld.lld (Android #{abi_sub}) failed (exit #{rc}):\n#{diag}", :FAILURE)
      end
    else
      raw_tokens = [] of String
      if lf = req.link_flags.presence
        raw_tokens.concat(Process.parse_arguments(lf))
      end
      sanitized_lib_flags = program.lib_flags(true).gsub(/`([^`]*)`/) do
        subcmd = $1
        if subcmd.includes?("libssl")
          "-lssl"
        elsif subcmd.includes?("libcrypto")
          "-lcrypto"
        else
          ""
        end
      end
      raw_tokens.concat(Process.parse_arguments(sanitized_lib_flags))
      lld_tokens, is_shared = expand_posix_driver_flags_for_lld(raw_tokens, macos: false)

      sys_lib_dirs = [
        "/usr/lib/x86_64-linux-gnu",
        "/lib/x86_64-linux-gnu",
        "/usr/lib/aarch64-linux-gnu",
        "/lib/aarch64-linux-gnu",
        "/usr/lib64",
        "/lib64",
        "/usr/lib",
        "/lib",
        "/usr/local/lib",
      ].select { |d| Dir.exists?(d) }

      Dir.glob("/usr/lib/gcc/*/*").each do |gcc_dir|
        sys_lib_dirs << gcc_dir if File.directory?(gcc_dir)
      end

      all_search_dirs = [] of String
      req.library_paths.each { |lp| all_search_dirs << lp if Dir.exists?(lp) }
      if env_lp = ENV["CRYSTAL_LIBRARY_PATH"]?.presence
        env_lp.split(':', remove_empty: true).each { |lp| all_search_dirs << lp if Dir.exists?(lp) }
      end
      if Dir.exists?("/usr/share/lapis/addons/crystal_integration/bin")
        all_search_dirs << "/usr/share/lapis/addons/crystal_integration/bin"
      end
      all_search_dirs.concat(sys_lib_dirs)
      all_search_dirs.uniq!

      lld_argv = [
        "ld.lld",
        "--eh-frame-hdr",
        "--build-id",
        "-o", output_filename,
        "-rpath", "$ORIGIN",
        "-rpath", "$ORIGIN/../addons/crystal_integration/bin",
      ]
      if Dir.exists?("/usr/share/lapis/addons/crystal_integration/bin")
        lld_argv << "-rpath" << "/usr/share/lapis/addons/crystal_integration/bin"
      end

      unless is_shared
        dyn_linker = ["/lib64/ld-linux-x86-64.so.2", "/lib/x86_64-linux-gnu/ld-linux-x86-64.so.2", "/lib/ld-linux-aarch64.so.1"].find { |p| File.exists?(p) }
        lld_argv << "-dynamic-linker" << dyn_linker if dyn_linker
        crt1 = sys_lib_dirs.compact_map { |d| p = File.join(d, "Scrt1.o"); File.exists?(p) ? p : (p2 = File.join(d, "crt1.o"); File.exists?(p2) ? p2 : nil) }.first?
        crti = sys_lib_dirs.compact_map { |d| p = File.join(d, "crti.o"); File.exists?(p) ? p : nil }.first?
        lld_argv << crt1 if crt1
        lld_argv << crti if crti
        lld_argv << "-pie" if crt1 && crt1.ends_with?("Scrt1.o")
      end

      lld_argv.concat(object_names)
      all_search_dirs.each { |lp| lld_argv << "-L#{lp}" }

      # Ensure -lm, -lgcc_s, and -lc are present, then resolve any -l<name> lacking -dev symlinks to versioned .so.*
      merged_tokens = lld_tokens.dup
      merged_tokens << "-lm" unless merged_tokens.includes?("-lm")
      merged_tokens << "-lgcc_s" unless merged_tokens.includes?("-lgcc_s")
      merged_tokens << "-lc" unless merged_tokens.includes?("-lc")

      merged_tokens.each do |tok|
        if tok.starts_with?("-l") && tok.size > 2 && !tok.starts_with?("-l:")
          lib_base = tok[2..]
          has_unversioned = all_search_dirs.any? do |d|
            File.exists?(File.join(d, "lib#{lib_base}.so")) || File.exists?(File.join(d, "lib#{lib_base}.a"))
          end
          if has_unversioned
            lld_argv << tok
          elsif lib_base.in?("pthread", "dl", "rt")
            # Integrated directly into glibc 2.34+ libc.so.6 when standalone .so/.a stubs are absent
            next
          else
            versioned = all_search_dirs.compact_map do |d|
              Dir.glob(File.join(d, "lib#{lib_base}.so.*")).sort.first?
            end.first?
            lld_argv << (versioned || tok)
          end
        else
          lld_argv << tok
        end
      end

      if !is_shared
        crtn = sys_lib_dirs.compact_map { |d| p = File.join(d, "crtn.o"); File.exists?(p) ? p : nil }.first?
        lld_argv << crtn if crtn
      end

      rc, diag = invoke_lld(lld_argv)
      unless rc == 0
        raise Crystal::CompilerError.new("ld.lld failed (exit #{rc}):\n#{diag}", :FAILURE)
      end
    end
  end

  def self.execute_build(req_json : String) : Int32
    req = BuildRequest.from_json(req_json)
    reset_telemetry!
    check_cancel!
    ensure_vfs!(req.cache_dir)

    prev_cpath = ENV["CRYSTAL_PATH"]?
    prev_ccache = ENV["CRYSTAL_CACHE_DIR"]?
    prev_cwd = Dir.current

    begin
      if wd = req.working_dir.presence
        Dir.cd(wd) if Dir.exists?(wd)
      end

      active_cache = req.cache_dir.presence || @@default_cache_dir
      FileUtils.mkdir_p(active_cache) unless active_cache.empty? || Dir.exists?(active_cache)
      ENV["CRYSTAL_CACHE_DIR"] = active_cache
      {% if Crystal::CacheDir.class.has_method?(:instance=) %}
        Crystal::CacheDir.instance = Crystal::CacheDir.new(active_cache)
      {% else %}
        Crystal::CacheDir.instance.reset_for_lapis! if Crystal::CacheDir.instance.responds_to?(:reset_for_lapis!)
      {% end %}

      cpaths = req.crystal_paths.dup
      cpaths << "lib" if cpaths.empty? && Dir.exists?("lib")
      cpaths << "src" if Dir.exists?("src") && !cpaths.includes?("src")
      if vfs_src = @@stdlib_src_dir
        cpaths << vfs_src unless cpaths.includes?(vfs_src)
      end
      ENV["CRYSTAL_PATH"] = cpaths.join(Process::PATH_DELIMITER)

      entry_abs = File.expand_path(req.entry)
      unless File.file?(entry_abs)
        emit_plain_error("Entry file not found: #{entry_abs}", req.entry, 1)
        return 1
      end

      compiler = Crystal::Compiler.new
      compiler.color = false
      compiler.show_error_trace = true
      compiler.cleanup = false
      compiler.n_threads = req.n_threads.clamp(1, 8)
      compiler.no_codegen = req.no_codegen
      compiler.flags.concat(req.flags)
      compiler.link_flags = req.link_flags
      compiler.mcpu = req.mcpu
      compiler.mattr = req.mattr
      {% if flag?(:wasm) %}
        compiler.debug = (req.debug && !req.release) ? Crystal::Debug::Default : Crystal::Debug::None
      {% else %}
        is_non_desktop = if t_str = req.target_triple.presence
                           t_str.includes?("wasm") || t_str.includes?("android")
                         else
                           false
                         end
        compiler.debug = if req.debug && !req.release
                           is_non_desktop ? Crystal::Debug::Default : Crystal::Debug::All
                         else
                           Crystal::Debug::None
                         end
      {% end %}

      if req.release
        compiler.release!
      elsif req.single_module
        compiler.single_module = true
      end

      if triple = req.target_triple.presence
        target = Crystal::Codegen::Target.new(triple)
        compiler.codegen_target = target
        if target != Crystal::Config.host_target && req.emit_obj_only
          compiler.cross_compile = true
          compiler.single_module = true
        end
      end

      out_io = IO::Memory.new
      err_io = IO::Memory.new
      compiler.stdout = out_io
      compiler.stderr = err_io

      compiler.progress_tracker.on_stage = ->(idx : Int32, total : Int32, name : String, elapsed_ms : Float64, heap_mb : Float64) {
        LibLapisCompilerExt.lapis_ipc_push_progress(idx, total, name.to_unsafe, elapsed_ms, heap_mb)
        nil
      }

      if req.emit_obj_only
        compiler.emit_obj_only = true
        compiler.cross_compile = true
        compiler.single_module = true
        compiler.custom_linker = ->(_prog : Crystal::Program, _objs : Array(String), _out_f : String, _out_d : String) {
          nil
        }
      elsif !req.no_codegen
        final_out = File.expand_path(req.output)
        compiler.custom_linker = ->(prog : Crystal::Program, objs : Array(String), _out_f : String, out_d : String) {
          check_cancel!
          obj_ext = prog.codegen_target.object_extension
          resolved_objs = objs.map do |o|
            cand = (Path.new(o).absolute? || out_d.empty?) ? o : File.join(out_d, o)
            if File.file?(cand)
              cand
            elsif File.file?("#{cand}#{obj_ext}")
              "#{cand}#{obj_ext}"
            else
              cand
            end
          end
          emit_subprogress("linking #{resolved_objs.size} object module(s) via LLD", resolved_objs.size, resolved_objs.size, force: true)
          link_in_process(prog, resolved_objs, final_out, req)
          if compiler.emit_obj_only?
            resolved_objs.each { |ro| File.delete(ro) if File.file?(ro) && ro != final_out }
          end
          nil
        }
      end

      source = Crystal::Compiler::Source.new(entry_abs, File.read(entry_abs))
      target_out = if req.no_codegen
                     ""
                   elsif req.emit_obj_only
                     File.expand_path(req.output).rchop(".o").rchop(".obj")
                   else
                     File.expand_path(req.output)
                   end

      compiler.compile(source, target_out)
      if req.emit_obj_only
        expected_out = File.expand_path(req.output)
        if !File.file?(expected_out) && File.file?(target_out)
          File.rename(target_out, expected_out)
        end
      end

      compiler.warnings.infos.each do |warn_msg|
        emit_plain_error(warn_msg, req.entry, 1, "warning")
      end

      0
    rescue ex : BuildCancelledError
      EXIT_CANCELLED
    rescue ex : Crystal::CodeError
      return EXIT_CANCELLED if LibLapisCompilerExt.lapis_ipc_is_cancelled != 0
      emit_code_error(ex, "error")
      1
    rescue ex : Crystal::CompilerError
      return EXIT_CANCELLED if LibLapisCompilerExt.lapis_ipc_is_cancelled != 0
      emit_plain_error(ex.message || "Compiler error", req.entry, 1)
      1
    rescue ex : Exception
      return EXIT_CANCELLED if LibLapisCompilerExt.lapis_ipc_is_cancelled != 0
      emit_plain_error("#{ex.class.name}: #{ex.message}", req.entry, 1)
      1
    ensure
      Dir.cd(prev_cwd) rescue nil
      if prev_cpath
        ENV["CRYSTAL_PATH"] = prev_cpath
      else
        ENV.delete("CRYSTAL_PATH")
      end
      if prev_ccache
        ENV["CRYSTAL_CACHE_DIR"] = prev_ccache
      else
        ENV.delete("CRYSTAL_CACHE_DIR")
      end
      GC.collect rescue nil
    end
  rescue ex : BuildCancelledError
    EXIT_CANCELLED
  rescue ex
    return EXIT_CANCELLED if LibLapisCompilerExt.lapis_ipc_is_cancelled != 0
    emit_plain_error("Fatal compiler exception: #{ex.message}")
    1
  end

  def self.run_engine_loop : Nil
    {% unless flag?(:gc_none) || flag?(:interpreted) %}
      GC.init
    {% end %}
    Crystal.init_runtime
    dummy = "lapis_compiler".to_unsafe
    argv = pointerof(dummy)
    LibCrystalCompilerMain.__crystal_main(1, argv)
    LLVM.init_all_targets

    LibLapisCompilerExt.lapis_ipc_signal_ready(VERSION_BANNER.to_unsafe)

    loop do
      payload_ptr = Pointer(LibC::Char).null
      cmd = LibLapisCompilerExt.lapis_ipc_wait_command(pointerof(payload_ptr))
      payload = payload_ptr.null? ? "" : String.new(payload_ptr)

      rc = case cmd
           when 1 # kCmdInit
             begin
               ensure_vfs!(payload)
               0
             rescue
               1
             end
           when 2 # kCmdBuild
             execute_build(payload)
           else
             1
           end

      LibLapisCompilerExt.lapis_ipc_complete_command(rc)
    end
  end
end

fun lapis_compiler_engine_loop : Void
  LapisEmbeddedCompiler.run_engine_loop
end

{% if flag?(:wasm) %}
  module LapisEmbeddedCompiler
    @@wasm_runtime_initialized : Bool = false

    def self.ensure_wasm_runtime! : Nil
      return if @@wasm_runtime_initialized
      {% unless flag?(:gc_none) || flag?(:interpreted) %}
        GC.init
      {% end %}
      Crystal.init_runtime
      dummy = "lapis_compiler".to_unsafe
      argv = pointerof(dummy)
      LibCrystalCompilerMain.__crystal_main(1, argv)
      LLVM.init_all_targets
      @@wasm_runtime_initialized = true
    end
  end

  fun lapis_compiler_wasm_init_impl(cache_dir : LibC::Char*) : Int32
    LapisEmbeddedCompiler.ensure_wasm_runtime!
    dir_str = cache_dir.null? ? "" : String.new(cache_dir)
    LapisEmbeddedCompiler.ensure_vfs!(dir_str)
    0
    rescue ex
      STDERR.puts "[LapisCompilerWasm] init failed: #{ex.message}"
      1
  end

  fun lapis_compiler_wasm_build_impl(payload : LibC::Char*) : Int32
    LapisEmbeddedCompiler.ensure_wasm_runtime!
    req_str = payload.null? ? "" : String.new(payload)
    LapisEmbeddedCompiler.execute_build(req_str)
  end
{% end %}
