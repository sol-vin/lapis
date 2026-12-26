# =============================================================================
# LibGodot - radare2 Native Debugger Driver
# =============================================================================
# High-performance native debugger driver wrapping cradare2 and radare2.
# Manages process attachment, DWARF/PDB relocated source-line breakpoints,
# hardware read/write variable watchpoints, non-stopping line tracepoints,
# execution controls, worker thread event loops, multiplayer lockstep
# coordination, and four-boundary crash forensics.

require "cradare2"
require "signal"
require "./native_pipe_transport"
require "./pdb_symbol_engine"
require "./variable_tracer"
require "./decompiler"
require "./plugin_forensics"
require "./context_classifier"

module Godot
end

module Lapis
  include Godot

  {% if flag?(:windows) %}
    lib LibKernel32
      fun DebugBreakProcess(process : Void*) : Int32
      fun OpenProcess(desired_access : UInt32, inherit_handle : Int32, process_id : UInt32) : Void*
      fun CloseHandle(object : Void*) : Int32
    end
  {% end %}

  module Debugger
    enum StopReason
      Breakpoint
      Watchpoint
      Tracepoint
      Signal
      Step
      Exception
      UserInterrupt
      Exited
      Unknown
    end

    class StackFrame
      property index : Int32
      property function : String
      property file : String
      property line : Int32
      property address : String
      property module_name : String
      property context : ExecutionContext?

      def initialize(
        @index : Int32,
        @function : String,
        @file : String,
        @line : Int32,
        @address : String = "",
        @module_name : String = "",
        @context : ExecutionContext? = nil,
      )
      end

      def to_s : String
        f = @file.empty? ? "unknown" : @file
        l = @line > 0 ? ":#{@line}" : ""
        ctx_badge = @context ? " #{@context.not_nil!.badge}" : ""
        "#{@index}: #{@function} at #{f}#{l}#{ctx_badge}"
      end
    end

    class BreakpointInfo
      property id : Int32
      property file : String
      property line : Int32
      property hit_count : Int32
      property enabled : Bool
      property resolved : Bool
      property address : UInt64
      property addresses : Array(UInt64)
      property last_attempt_version : UInt64

      def initialize(
        @id : Int32,
        @file : String,
        @line : Int32,
        @hit_count : Int32 = 0,
        @enabled : Bool = true,
        @resolved : Bool = false,
        @address : UInt64 = 0_u64,
        @last_attempt_version : UInt64 = 0_u64,
        @addresses : Array(UInt64) = [] of UInt64,
      )
        if @address > 0_u64 && @addresses.empty?
          @addresses << @address
        end
      end

      def matches_pc?(pc : UInt64) : Bool
        return false if pc == 0_u64
        if !@addresses.empty?
          return @addresses.any? { |a| a != 0_u64 && (a == pc || (pc > a && (pc - a) <= 1_u64)) }
        end
        @address != 0_u64 && (@address == pc || (pc > @address && (pc - @address) <= 1_u64))
      end

      def reset_resolution! : Void
        @resolved = false
        @address = 0_u64
        @addresses.clear
        @last_attempt_version = 0_u64
        @hit_count = 0
      end
    end

    struct DebugStopEvent
      getter tid : Int64
      getter type : String
      getter stopreason : String
      getter signal : Int32
      getter inbp : UInt64
      getter signum : Int32
      getter? has_inbp : Bool

      def initialize(
        @tid : Int64 = 0_i64,
        @type : String = "",
        @stopreason : String = "",
        @signal : Int32 = 0,
        @inbp : UInt64 = 0_u64,
        @signum : Int32 = 0,
        @has_inbp : Bool = false,
      )
      end

      def crash_fault? : Bool
        t = @type.downcase
        sr = @stopreason.downcase
        t.includes?("segfault") || t.includes?("access violation") || t.includes?("sigsegv") ||
          t.includes?("sigbus") || t.includes?("sigabrt") || t.includes?("0xc0000005") ||
          sr.includes?("access violation") || sr.includes?("0xc0000005") || sr.includes?("sigsegv") ||
          @signal == 11 || @signal == 6 || @signal == 7
      end
    end

    struct AttachResult
      getter generation : UInt64
      getter pid : Int64
      getter auto_continue : Bool
      getter success : Bool
      getter client : Cradare2::Client?
      getter decompiler : Decompiler?
      getter error_message : String
      getter on_complete : Proc(Bool, Nil)?

      def initialize(
        @generation : UInt64,
        @pid : Int64,
        @auto_continue : Bool,
        @success : Bool,
        @client : Cradare2::Client? = nil,
        @decompiler : Decompiler? = nil,
        @error_message : String = "",
        @on_complete : Proc(Bool, Nil)? = nil,
      )
      end
    end

    class StopInfo
      property reason : StopReason
      property thread_id : Int32
      property frame : StackFrame?
      property description : String
      property crash_report : CrashReport?

      def initialize(
        @reason : StopReason,
        @thread_id : Int32 = 1,
        @frame : StackFrame? = nil,
        @description : String = "",
        @crash_report : CrashReport? = nil,
      )
      end
    end

    enum DriverState
      Detached
      Attaching
      Running
      Paused
      Terminated
    end

    class RadareDriver
      property state : DriverState = DriverState::Detached
      getter attached_pid : Int64? = nil
      getter breakpoints : Hash(Int32, BreakpointInfo) = Hash(Int32, BreakpointInfo).new
      getter client : Cradare2::Client? = nil
      getter decompiler : Decompiler? = nil
      getter symbol_engine : SymbolEngine = SymbolEngine.new
      getter tracer : VariableTracer = VariableTracer.new
      property project_dir : String = ""
      getter last_variables : Array(VariableInfo) = [] of VariableInfo

      property on_stop : Proc(StopInfo, Nil)? = nil
      property on_continue : Proc(Nil)? = nil
      property on_output : Proc(String, Nil)? = nil
      property on_exit : Proc(Int32, Nil)? = nil
      property on_backtrace : Proc(Array(StackFrame), Nil)? = nil
      property on_variables : Proc(Array(VariableInfo), Nil)? = nil
      property on_trace_event : Proc(VariableTraceEvent, Nil)? = nil
      property on_breakpoints_changed : Proc(Nil)? = nil

      # Indicates whether the current pause was triggered by a cooperative peer lockstep break
      property lockstep_paused_externally : Bool = false

      getter classifier : ContextClassifier = ContextClassifier.new

      DEFAULT_CMD_TIMEOUT = 15.seconds

      @@live_attach_cached : Bool? = nil

      @worker_thread : ::Thread? = nil
      @attach_thread : ::Thread? = nil
      @attach_generation : UInt64 = 0_u64
      @queue_mutex : ::Thread::Mutex = ::Thread::Mutex.new
      @attach_results : Array(AttachResult) = [] of AttachResult
      @dc_wakeups : Array(Tuple(UInt64, Bool, String)) = [] of Tuple(UInt64, Bool, String)
      @stop_queue : Array(StopInfo) = [] of StopInfo
      @trace_queue : Array(VariableTraceEvent) = [] of VariableTraceEvent
      @exit_queue : Array(Int32) = [] of Int32
      @output_queue : Array(String) = [] of String
      @mutex : ::Thread::Mutex = ::Thread::Mutex.new
      @r2_path : String = "r2"
      @next_bp_id : Int32 = 0
      @user_interrupt_requested : Bool = false
      @pending_bp_sync_resume : Bool = false
      @pending_bp_removals : Array(UInt64) = [] of UInt64
      @pending_stop_reason : StopReason? = nil
      @collecting_backtrace : Bool = false
      @backtrace_frames : Array(StackFrame) = [] of StackFrame

      def initialize(r2_path : String = "r2", @project_dir : String = "")
        @r2_path = r2_path
        @symbol_engine.add_project_dir(@project_dir) unless @project_dir.empty?
      end

      # Discovers radare2 executable path on system
      def self.find_radare2(custom_path : String? = nil) : String?
        eff = (custom_path.nil? || custom_path.empty? || custom_path == "r2" || custom_path == "radare2") ? nil : custom_path
        Cradare2::Util::Locator.find_r2(eff) rescue (Cradare2::Util::Locator.find_r2(nil) rescue nil)
      end

      # Returns true if radare2 is installed and functional
      def self.available?(custom_path : String? = nil) : Bool
        !find_radare2(custom_path).nil?
      end

      # Returns true if radare2 is installed AND the host OS security policy
      # (e.g. macOS SIP / Linux Yama ptrace_scope / container capabilities)
      # permits attaching to a live user-owned child process.
      def self.can_attach_live_process?(custom_path : String? = nil) : Bool
        {% if flag?(:wasm) || flag?(:web) || flag?(:android) || flag?(:no_debugger) %}
          false
        {% elsif flag?(:win32) %}
          available?(custom_path)
        {% else %}
          if cached = @@live_attach_cached
            return cached
          end
          r2_bin = find_radare2(custom_path)
          unless r2_bin
            @@live_attach_cached = false
            return false
          end

          allowed = begin
            sleeper = Process.new("sleep", ["3"])
            ok = false
            begin
              out_io = IO::Memory.new
              err_io = IO::Memory.new
              st = Process.run(
                r2_bin,
                ["-N", "-d", "-q0", "-c", "q!", sleeper.pid.to_s],
                output: out_io,
                error: err_io
              )
              combined = (out_io.to_s + "\n" + err_io.to_s).downcase
              ok = st.success? && !combined.includes?("cannot attach") && !combined.includes?("operation not permitted")
            ensure
              sleeper.terminate(graceful: false) rescue nil
              sleeper.wait rescue nil
            end
            ok
          rescue
            false
          end
          @@live_attach_cached = allowed
          allowed
        {% end %}
      end

      # Spawns radare2 session and attaches to target process ID.
      # When `auto_continue` is true, breakpoints and watchpoints are armed immediately
      # while paused on OS attach, and target execution is resumed automatically so the
      # user only stops at genuine `.cr` breakpoints, watchpoints, crashes, or manual pauses.
      def attach(pid : Int64, auto_continue : Bool = false) : Bool
        return false if @state != DriverState::Detached && @state != DriverState::Terminated

        {% if flag?(:wasm) || flag?(:web) || flag?(:android) || flag?(:no_debugger) %}
          return false
        {% else %}
          @state = DriverState::Attaching
          @attached_pid = pid
          @user_interrupt_requested = false
          @attach_generation += 1_u64

          begin
            r2_resolved = self.class.find_radare2(@r2_path) || @r2_path
            transport = NativePipeTransport.attach(pid, r2_path: r2_resolved, timeout: DEFAULT_CMD_TIMEOUT)
            c = Cradare2::Client.new(transport)
            @client = c
            @decompiler = Decompiler.new(c)

            @symbol_engine.add_project_dir(@project_dir) unless @project_dir.empty?
            @symbol_engine.refresh_modules(c)

            # Synchronize queued breakpoints & variable watches/tracepoints
            sync_all_breakpoints
            @tracer.sync_to_client(c, @symbol_engine)

            @state = DriverState::Paused
            if cb = @on_output
              cb.call("[radare2] Attached successfully to PID #{pid}.\n")
            end

            if auto_continue
              continue_exec
            else
              frame = current_stack_frame
              @last_variables = (@symbol_engine.inspect_variables(c) rescue [] of VariableInfo)
              stop_info = StopInfo.new(
                reason: StopReason::Breakpoint,
                thread_id: 1,
                frame: frame,
                description: "Process attached (PID #{pid})"
              )
              enqueue_stop(stop_info)
            end

            true
          rescue ex
            @state = DriverState::Detached
            @attached_pid = nil
            @client.try { |cl| cl.close rescue nil }
            @client = nil
            @decompiler = nil
            @symbol_engine.cleanup
            if cb = @on_output
              cb.call("[radare2 Error] Failed to attach to PID #{pid}: #{ex.message}\n")
            end
            false
          end
        {% end %}
      end

      # Non-blocking background attach for the Godot Editor UI thread.
      # Spawns radare2, loads PDB module headers, and resolves queued breakpoints on an OS worker
      # thread so the Editor main loop never freezes; finalization runs inside `poll()`.
      def attach_async(pid : Int64, auto_continue : Bool = false, &on_complete : Bool -> Nil) : Bool
        attach_async_impl(pid, auto_continue, on_complete)
      end

      def attach_async(pid : Int64, auto_continue : Bool = false) : Bool
        attach_async_impl(pid, auto_continue, nil)
      end

      private def attach_async_impl(
        pid : Int64,
        auto_continue : Bool,
        on_complete : Proc(Bool, Nil)?,
      ) : Bool
        return false if @state != DriverState::Detached && @state != DriverState::Terminated

        {% if flag?(:wasm) || flag?(:web) || flag?(:android) || flag?(:no_debugger) %}
          on_complete.try(&.call(false))
          return false
        {% else %}
          @state = DriverState::Attaching
          @attached_pid = pid
          @user_interrupt_requested = false
          @attach_generation += 1_u64
          gen = @attach_generation
          r2_resolved = self.class.find_radare2(@r2_path) || @r2_path
          proj_dir = @project_dir

          @attach_thread = ::Thread.new do
            c : Cradare2::Client? = nil
            begin
              transport = NativePipeTransport.attach(pid, r2_path: r2_resolved, timeout: DEFAULT_CMD_TIMEOUT)
              client = Cradare2::Client.new(transport)
              c = client
              dec = Decompiler.new(client)

              @symbol_engine.add_project_dir(proj_dir) unless proj_dir.empty?
              @symbol_engine.refresh_modules(client)

              snapshot = @mutex.synchronize { @breakpoints.values.dup }
              snapshot.each do |bp|
                next unless bp.enabled && bp.line > 0
                apply_breakpoint_to_client(client, bp)
              end
              @tracer.sync_to_client(client, @symbol_engine)

              @queue_mutex.synchronize do
                @attach_results << AttachResult.new(
                  generation: gen,
                  pid: pid,
                  auto_continue: auto_continue,
                  success: true,
                  client: client,
                  decompiler: dec,
                  on_complete: on_complete
                )
              end
            rescue ex
              c.try { |cl| cl.close rescue nil }
              @queue_mutex.synchronize do
                @attach_results << AttachResult.new(
                  generation: gen,
                  pid: pid,
                  auto_continue: auto_continue,
                  success: false,
                  error_message: ex.message || ex.class.name,
                  on_complete: on_complete
                )
              end
            end
          end

          true
        {% end %}
      end

      # Detaches radare2 cleanly
      def detach : Void
        return if @state == DriverState::Detached

        was_running = (@state == DriverState::Running)
        @attach_generation += 1_u64
        @state = DriverState::Detached

        if was_running
          send_os_break_signal
          Crystal::System::Thread.sleep(25.milliseconds)
        end

        if c = @client
          c.debug.detach rescue nil
          c.close rescue nil
        end

        @client = nil
        @decompiler = nil
        @symbol_engine.cleanup
        @attached_pid = nil
        @user_interrupt_requested = false
        @pending_bp_sync_resume = false
        @lockstep_paused_externally = false
        @mutex.synchronize do
          @pending_bp_removals.clear
          @breakpoints.each_value(&.reset_resolution!)
        end
        @queue_mutex.synchronize do
          @dc_wakeups.clear
          @stop_queue.clear
          @exit_queue.clear
        end

        if cb = @on_breakpoints_changed
          cb.call
        end

        if cb = @on_output
          cb.call("[radare2] Detached from process.\n")
        end
      end

      # Refresh module symbol tables (e.g. after hot-reload loads a new shadow DLL)
      def refresh_symbols : Void
        c = @client
        return unless c && !c.closed?
        @symbol_engine.add_project_dir(@project_dir) unless @project_dir.empty?
        @symbol_engine.refresh_modules(c)
        sync_all_breakpoints
        @tracer.sync_to_client(c, @symbol_engine)
      end

      # Synchronizes all cached breakpoints to the active radare2 process
      def sync_all_breakpoints : Void
        c = @client
        return unless c && !c.closed?

        snapshot = @mutex.synchronize { @breakpoints.values.dup }
        return if snapshot.empty?

        if @symbol_engine.loaded_module_count == 0
          @symbol_engine.refresh_modules(c)
        end
        snapshot.each do |bp|
          next unless bp.enabled && bp.line > 0
          apply_breakpoint_to_client(c, bp)
        end
      end

      # Sets a breakpoint at the given file and 1-based line
      def set_breakpoint(file : String, line : Int32) : BreakpointInfo
        clean_file = file.gsub('\\', '/')

        existing = @mutex.synchronize do
          @breakpoints.values.find { |b| b.file == clean_file && b.line == line }
        end
        return existing if existing

        bp = @mutex.synchronize do
          @next_bp_id += 1
          id = @next_bp_id
          while @breakpoints.has_key?(id)
            @next_bp_id += 1
            id = @next_bp_id
          end
          b = BreakpointInfo.new(id, clean_file, line, enabled: true, resolved: false)
          @breakpoints[id] = b
          b
        end

        if line > 0 && (c = @client) && !c.closed? && @state != DriverState::Attaching
          if @state == DriverState::Paused
            apply_breakpoint_to_client(c, bp)
            @on_breakpoints_changed.try(&.call)
          elsif @state == DriverState::Running
            request_live_breakpoint_sync!
          end
        end

        bp
      end

      # Removes a breakpoint by ID
      def remove_breakpoint(id : Int32) : Bool
        target_bp = @mutex.synchronize { @breakpoints.delete(id) }
        return false unless target_bp

        addrs = [] of UInt64
        target_bp.addresses.each { |a| addrs << a if a > 0_u64 && !addrs.includes?(a) }
        addrs << target_bp.address if target_bp.address > 0_u64 && !addrs.includes?(target_bp.address)

        if (c = @client) && !c.closed?
          if @state == DriverState::Running
            if !addrs.empty?
              @mutex.synchronize { @pending_bp_removals.concat(addrs) }
              request_live_breakpoint_sync!
            end
          elsif @state == DriverState::Paused
            if !addrs.empty?
              addrs.each { |a| c.debug.remove_breakpoint(a) rescue nil }
            else
              base_name = File.basename(target_bp.file)
              c.cmd("db- #{base_name}:#{target_bp.line}") rescue nil
            end
          end
        end
        true
      end

      # Removes a breakpoint by file and line
      def remove_breakpoint(file : String, line : Int32) : Bool
        clean_file = file.gsub('\\', '/')
        target_id : Int32? = nil
        @mutex.synchronize do
          @breakpoints.each do |id, bp|
            if bp.file == clean_file && bp.line == line
              target_id = id
              break
            end
          end
        end

        if tid = target_id
          remove_breakpoint(tid)
        else
          false
        end
      end

      # Arms a hardware watchpoint (`Write`, `ReadWrite`, `Read`) or watched expression (`TraceLog`)
      def watch_variable(
        var_name : String,
        mode : WatchMode = WatchMode::Write,
        explicit_type : String = "Int32",
        explicit_size : Int32 = 4,
      ) : WatchedVariable?
        w = @tracer.watch_variable(@client, @symbol_engine, var_name, mode, explicit_type, explicit_size)
        if w && (cb = @on_output)
          addr_label = w.address > 0_u64 ? " @ 0x#{w.address.to_s(16)}" : ""
          cb.call("[radare2 Trace] Watching #{w.name} (#{w.type_name}, #{w.mode})#{addr_label} = #{w.last_value}\n")
        end
        w
      end

      # Arms a non-stopping source-line tracepoint that logs `var_names` whenever `(file, line)` executes
      def add_line_tracepoint(file : String, line : Int32, var_names : Array(String)) : WatchedVariable?
        w = @tracer.add_line_tracepoint(@client, @symbol_engine, file, line, var_names)
        if w && (cb = @on_output)
          addr_label = w.tracepoint_address > 0_u64 ? " @ 0x#{w.tracepoint_address.to_s(16)}" : ""
          cb.call("[radare2 Tracepoint] Added non-stop tracepoint #{w.name}#{addr_label}\n")
        end
        w
      end

      def remove_watch(id : Int32) : Bool
        @tracer.remove_watch(id, @client)
      end

      def clear_watches : Void
        @tracer.clear_watches(@client)
      end

      def clear_trace_history : Void
        @tracer.clear_history
      end

      # Resumes execution in the target process asynchronously via worker thread
      def continue_exec : Void
        return unless @state == DriverState::Paused

        @state = DriverState::Running
        @user_interrupt_requested = false
        @lockstep_paused_externally = false

        if cb = @on_continue
          cb.call
        end

        c = @client
        return unless c && !c.closed?

        # Ensure any breakpoint removals or newly queued breakpoints are synced before resuming
        flush_pending_breakpoint_removals(c)
        if sync_pending_unresolved_breakpoints(c)
          @on_breakpoints_changed.try(&.call)
        end

        spawn_dc_worker(c)
      end

      # Interrupts/pauses the target process
      def interrupt_exec : Void
        return unless @state == DriverState::Running
        @user_interrupt_requested = true
        send_os_break_signal
      end

      # Single CPU instruction step (`ds`)
      def step_instruction : Void
        return unless @state == DriverState::Paused
        c = @client
        if c && !c.closed?
          c.debug.step rescue c.cmd("ds")
          info = build_stop_state_and_inspect(c, StopReason::Step)
          enqueue_stop(info)
        end
      end

      # Source-line step over (`dso` until `.cr:line` changes or breakpoint/watchpoint hits)
      def step_over : Void
        return unless @state == DriverState::Paused
        c = @client
        return unless c && !c.closed?

        start_pc = c.debug.registers.pc rescue 0_u64
        start_loc = start_pc > 0_u64 ? @symbol_engine.resolve_address_to_location(start_pc, c) : nil
        start_file = start_loc ? start_loc.file : ""
        start_line = start_loc ? start_loc.line : 0

        48.times do |iter|
          c.debug.step_over rescue c.cmd("dso")
          cur_pc = c.debug.registers.pc rescue 0_u64
          break if cur_pc == 0_u64
          break if user_breakpoint_at?(cur_pc)

          cur_loc = @symbol_engine.resolve_address_to_location(cur_pc, c)
          break if start_line <= 0 # Assembly-only frame: single step-over
          if cur_loc && cur_loc.line > 0
            if cur_loc.line != start_line || cur_loc.file != start_file
              break
            end
          elsif iter >= 12
            break
          end
        end

        info = build_stop_state_and_inspect(c, StopReason::Step)
        enqueue_stop(info)
      end

      # Source-line step into (`ds` until `.cr:line` changes or enters called Crystal frame)
      def step_into : Void
        return unless @state == DriverState::Paused
        c = @client
        return unless c && !c.closed?

        start_pc = c.debug.registers.pc rescue 0_u64
        start_loc = start_pc > 0_u64 ? @symbol_engine.resolve_address_to_location(start_pc, c) : nil
        start_file = start_loc ? start_loc.file : ""
        start_line = start_loc ? start_loc.line : 0

        48.times do |iter|
          c.debug.step rescue c.cmd("ds")
          cur_pc = c.debug.registers.pc rescue 0_u64
          break if cur_pc == 0_u64
          break if user_breakpoint_at?(cur_pc)

          cur_loc = @symbol_engine.resolve_address_to_location(cur_pc, c)
          break if start_line <= 0
          if cur_loc && cur_loc.line > 0
            if cur_loc.line != start_line || cur_loc.file != start_file
              break
            end
          elsif iter >= 16
            break
          end
        end

        info = build_stop_state_and_inspect(c, StopReason::Step)
        enqueue_stop(info)
      end

      protected def self.skip_json_value(pull : ::JSON::PullParser) : Void
        case pull.kind
        when .int?, .float?, .null?, .bool?, .string?
          pull.read_next
        when .begin_array?
          pull.read_array { skip_json_value(pull) }
        when .begin_object?
          pull.read_object { |_k| skip_json_value(pull) }
        else
          pull.read_next
        end
      end

      protected def self.parse_dbtj_caller_pc(raw_bt : String) : UInt64
        clean = raw_bt.strip
        idx = clean.index('[')
        return 0_u64 unless idx
        caller_pc = 0_u64
        frame_idx = 0
        begin
          pull = ::JSON::PullParser.new(clean[idx..-1])
          pull.read_array do
            if frame_idx == 1 && pull.kind.begin_object?
              pc_val = 0_u64
              addr_val = 0_u64
              pull.read_object do |key|
                if (key == "pc" || key == "addr") && (pull.kind.int? || pull.kind.string?)
                  raw = pull.kind.int? ? pull.raw_value : pull.string_value
                  pull.read_next
                  parsed_u64 = if raw.starts_with?("0x") || raw.starts_with?("0X")
                                 raw[2..].to_u64?(16) || 0_u64
                               else
                                 raw.to_u64? || raw.to_i64?.try(&.to_u64!) || 0_u64
                               end
                  if key == "pc"
                    pc_val = parsed_u64
                  else
                    addr_val = parsed_u64
                  end
                else
                  skip_json_value(pull)
                end
              end
              caller_pc = pc_val > 0_u64 ? pc_val : addr_val
            else
              skip_json_value(pull)
            end
            frame_idx += 1
          end
        rescue
        end
        caller_pc
      end

      protected def self.parse_dij_stop_event(raw_dij : String) : DebugStopEvent
        tid = 0_i64
        ev_type = ""
        stopreason = ""
        sig = 0
        inbp = 0_u64
        signum = 0
        has_inbp = false

        clean = raw_dij.strip
        if idx = clean.rindex('{')
          begin
            pull = ::JSON::PullParser.new(clean[idx..-1])
            pull.read_object do |key|
              case key
              when "tid"
                if pull.kind.int?
                  tid = pull.raw_value.to_i64? || pull.raw_value.to_u64?.try(&.to_i64!) || 0_i64
                  pull.read_next
                else
                  skip_json_value(pull)
                end
              when "type"
                if pull.kind.string?
                  ev_type = pull.read_string
                else
                  skip_json_value(pull)
                end
              when "stopreason"
                if pull.kind.string?
                  stopreason = pull.read_string
                elsif pull.kind.int?
                  stopreason = pull.raw_value
                  pull.read_next
                else
                  skip_json_value(pull)
                end
              when "signal"
                if pull.kind.int?
                  sig = pull.raw_value.to_i32? || 0
                  pull.read_next
                elsif pull.kind.string?
                  sig = pull.read_string.to_i32? || 0
                else
                  skip_json_value(pull)
                end
              when "inbp"
                has_inbp = true
                if pull.kind.int?
                  inbp = pull.raw_value.to_u64? || pull.raw_value.to_i64?.try(&.to_u64!) || 0_u64
                  pull.read_next
                elsif pull.kind.bool?
                  inbp = pull.read_bool ? 1_u64 : 0_u64
                elsif pull.kind.string?
                  s = pull.read_string
                  inbp = (s.starts_with?("0x") || s.starts_with?("0X")) ? (s[2..].to_u64?(16) || 0_u64) : (s.to_u64? || 0_u64)
                else
                  skip_json_value(pull)
                end
              when "signum"
                if pull.kind.int?
                  signum = pull.raw_value.to_i32? || 0
                  pull.read_next
                else
                  skip_json_value(pull)
                end
              else
                skip_json_value(pull)
              end
            end
          rescue
          end
        end

        DebugStopEvent.new(
          tid: tid,
          type: ev_type,
          stopreason: stopreason,
          signal: sig,
          inbp: inbp,
          signum: signum,
          has_inbp: has_inbp
        )
      end

      # Step out of current function (`dbtj` caller-frame return breakpoint under `-n` fast-attach, falling back to `dsf`)
      def step_out : Void
        return unless @state == DriverState::Paused
        c = @client
        return unless c && !c.closed?

        caller_pc = self.class.parse_dbtj_caller_pc((c.cmd("dbtj") rescue ""))

        if caller_pc > 0x1000_u64
          had_bp = user_breakpoint_at?(caller_pc) != nil
          (c.debug.breakpoint(caller_pc) rescue nil) unless had_bp
          begin
            loop do
              c.cmd("dc") rescue break
              stop_ev = sync_stopped_thread_and_registers(c)
              cur_pc = c.debug.registers.pc rescue 0_u64
              break if cur_pc == 0_u64 || cur_pc == caller_pc || user_breakpoint_at?(cur_pc) || stop_ev.crash_fault?
              break unless transient_system_break?(c, cur_pc, stop_ev)
            end
          ensure
            (c.debug.remove_breakpoint(caller_pc) rescue nil) unless had_bp
          end
        else
          c.debug.step_out rescue (c.debug.step_over rescue c.cmd("dso"))
        end

        info = build_stop_state_and_inspect(c, StopReason::Step)
        enqueue_stop(info)
      end

      # Evaluates an expression or variable name in the paused frame
      def evaluate(expr : String) : String
        clean = expr.strip
        return "" if clean.empty?
        c = @client
        return "" unless c && !c.closed?

        if !@last_variables.empty?
          if found = @symbol_engine.find_variable(@last_variables, clean)
            return "#{found.value} (#{found.type_name})"
          end
        end

        c.cmd("?v #{clean}").strip rescue ""
      end

      # Requests scoped local variables, parameters, and `self.@ivar` properties for active frame
      def request_variables(frame_index : Int32 = 0) : Array(VariableInfo)
        c = @client
        return [] of VariableInfo unless c && !c.closed?

        vars = @symbol_engine.inspect_variables(c)
        @last_variables = vars
        if cb = @on_variables
          cb.call(vars)
        end
        vars
      rescue
        [] of VariableInfo
      end

      # Reads formatted hex memory dump (`px`) at `address_expr`
      def read_memory_hex(address_expr : String, length : Int32 = 128) : String
        c = @client
        return "" unless c && !c.closed?
        clean_addr = address_expr.strip
        clean_addr = "rip" if clean_addr.empty?
        clamped = length.clamp(16, 2048)
        c.cmd("px #{clamped} @ #{clean_addr}") rescue ""
      end

      # Reads source lines surrounding `(file, line)` with an active-line `=>` cursor marker
      def source_context(file : String, line : Int32, radius : Int32 = 6) : String
        return "" if file.empty? || line <= 0
        disk_path = resolve_source_file_on_disk(file)
        return "" unless disk_path && File.file?(disk_path)

        all_lines = File.read_lines(disk_path)
        return "" if all_lines.empty?

        first_ln = (line - radius).clamp(1, all_lines.size)
        last_ln = (line + radius).clamp(1, all_lines.size)

        String.build do |io|
          io << "# " << disk_path << ":" << line << "\n"
          (first_ln..last_ln).each do |ln|
            prefix = (ln == line) ? "=> " : "   "
            num_str = ln.to_s.rjust(4)
            io << prefix << num_str << " | " << all_lines[ln - 1] << "\n"
          end
        end
      rescue
        ""
      end

      # Requests call stack frames and dispatches on_backtrace
      def request_backtrace : Void
        c = @client
        if c && !c.closed?
          frames = current_backtrace
          if cb = @on_backtrace
            cb.call(frames)
          end
        else
          @collecting_backtrace = true
          @backtrace_frames.clear
        end
      end

      # Sends an interactive raw command string to radare2
      def send_command(command : String) : String
        c = @client
        return "" unless c && !c.closed?
        res = c.cmd(command)
        if cb = @on_output
          cb.call(res + "\n")
        end
        res
      rescue ex
        "[Error] #{ex.message}"
      end

      # Pumps background events non-blockingly on the Godot main thread
      def poll : Void
        Fiber.yield

        # 0. Finalize any completed background `attach_async` handshakes on the main thread
        attaches = @queue_mutex.synchronize do
          if @attach_results.empty?
            nil
          else
            items = @attach_results.dup
            @attach_results.clear
            items
          end
        end

        if attaches
          attaches.each do |res|
            handle_attach_result_on_main_thread(res)
          end
        end

        # 1. Process raw OS-thread `dc` completion wakeups on the main thread
        #    (where ExecutionContext, DbgHelp, and File I/O are 100% safe!)
        wakeups = @queue_mutex.synchronize do
          if @dc_wakeups.empty?
            nil
          else
            items = @dc_wakeups.dup
            @dc_wakeups.clear
            items
          end
        end

        if wakeups
          wakeups.each do |gen, ok, err_msg|
            handle_dc_wakeup_on_main_thread(gen, ok, err_msg)
          end
        end

        # 2. Drain queued console output messages
        outputs = @queue_mutex.synchronize do
          if @output_queue.empty?
            nil
          else
            items = @output_queue.dup
            @output_queue.clear
            items
          end
        end
        if outputs && (ocb = @on_output)
          outputs.each { |msg| ocb.call(msg) }
        end

        # 3. Drain variable trace events
        traces = @queue_mutex.synchronize do
          if @trace_queue.empty?
            nil
          else
            items = @trace_queue.dup
            @trace_queue.clear
            items
          end
        end
        if traces && (tcb = @on_trace_event)
          traces.each { |ev| tcb.call(ev) }
        end

        # 4. Drain stop notifications
        stops = @queue_mutex.synchronize do
          if @stop_queue.empty?
            nil
          else
            items = @stop_queue.dup
            @stop_queue.clear
            items
          end
        end
        if stops
          stops.each do |stop|
            @state = DriverState::Paused
            if cb = @on_stop
              cb.call(stop)
            end
            if vcb = @on_variables
              vcb.call(@last_variables)
            end
          end
        end

        # 5. Drain process exit notifications
        exits = @queue_mutex.synchronize do
          if @exit_queue.empty?
            nil
          else
            items = @exit_queue.dup
            @exit_queue.clear
            items
          end
        end
        if exits
          exits.each do |exit_code|
            if @state != DriverState::Detached && @state != DriverState::Terminated
              @state = DriverState::Terminated
              if ecb = @on_exit
                ecb.call(exit_code)
              end
            end
          end
        end

        if c = @client
          if c.closed? && @state != DriverState::Terminated && @state != DriverState::Detached
            @state = DriverState::Terminated
            if cb = @on_exit
              cb.call(0)
            end
          end
        end
      end

      # Parses stop event string for mock testing
      def parse_stop_info(line : String) : StopInfo
        reason = parse_stop_reason(line)
        frame = parse_frame_line(line)
        StopInfo.new(reason: reason, thread_id: 1, frame: frame, description: line)
      end

      # Processes streaming raw text line for headless testing or mock events
      def process_line(line : String) : Void
        return if line.blank?

        # Filter Windows SEH probe and debugger artifacts
        if line.includes?("DbgBreakPoint") || line.includes?("DbgUiRemoteBreakin")
          return
        end
        if line.includes?("0xc00000fd") || line.includes?("0xC00000FD")
          return
        end
        if line.includes?("Exception 0x80000003")
          return
        end

        if line.includes?("stopped")
          @state = DriverState::Paused
        elsif line.includes?("resuming")
          @state = DriverState::Running
          if cb = @on_continue
            cb.call
          end
          return
        end

        # If collecting backtrace
        if @collecting_backtrace
          if line.includes?("frame #")
            if f = parse_frame_line(line)
              @backtrace_frames << f
            end
            return
          elsif line.includes?("[0x") || line.includes?(">") || line.strip == ""
            @collecting_backtrace = false
            if cb = @on_backtrace
              cb.call(@backtrace_frames.dup)
            end
            return
          end
        end

        # If a frame line arrives and we have a pending stop reason
        if line.includes?("frame #")
          frame = parse_frame_line(line)
          reason = @pending_stop_reason || StopReason::Breakpoint
          @pending_stop_reason = nil
          @state = DriverState::Paused
          info = StopInfo.new(reason: reason, thread_id: 1, frame: frame, description: line)
          if cb = @on_stop
            cb.call(info)
          end
          return
        end

        reason = parse_stop_reason(line)
        if reason != StopReason::Unknown
          if line.includes?("frame #")
            frame = parse_frame_line(line)
            @state = DriverState::Paused
            info = StopInfo.new(reason: reason, thread_id: 1, frame: frame, description: line)
            if cb = @on_stop
              cb.call(info)
            end
          else
            @pending_stop_reason = reason
          end
        end
      end

      def parse_stop_reason(line : String) : StopReason
        lowered = line.downcase
        if lowered.includes?("watchpoint")
          StopReason::Watchpoint
        elsif lowered.includes?("tracepoint")
          StopReason::Tracepoint
        elsif lowered.includes?("breakpoint")
          StopReason::Breakpoint
        elsif lowered.includes?("signal") || lowered.includes?("sig") || lowered.includes?("exception")
          StopReason::Signal
        elsif lowered.includes?("step")
          StopReason::Step
        elsif lowered.includes?("interrupt")
          StopReason::UserInterrupt
        else
          StopReason::Unknown
        end
      end

      def parse_frame_line(line : String) : StackFrame?
        return nil unless line.includes?("frame #")

        idx = 0
        fn = "unknown"
        file = ""
        line_num = 0
        addr = ""

        if match = line.match(/frame #(\d+):\s*(0x[0-9a-fA-F]+)?\s*([^\s]+)(.*)/)
          idx = match[1].to_i32 rescue 0
          addr = match[2]? || ""
          fn = match[3]
          rest = match[4]? || ""

          if at_match = rest.match(/at\s+(.+?):(\d+)(?::\d+)?(?:\s*$|\s+\[)/)
            file = at_match[1].strip.gsub('\\', '/')
            line_num = at_match[2].to_i32 rescue 0
          elsif at_match = rest.match(/at\s+([^:\r\n]+):(\d+)/)
            file = at_match[1].strip.gsub('\\', '/')
            line_num = at_match[2].to_i32 rescue 0
          end
        end

        ctx = @classifier.classify(file, fn, "")
        StackFrame.new(idx, fn, file, line_num, addr, module_name: "", context: ctx)
      end

      private def send_os_break_signal : Void
        pid = @attached_pid
        return unless pid

        {% if flag?(:windows) %}
          handle = LibKernel32.OpenProcess(0x1F0FFF_u32, 0, pid.to_u32)
          if handle && !handle.null?
            LibKernel32.DebugBreakProcess(handle)
            LibKernel32.CloseHandle(handle)
          end
        {% else %}
          Process.signal(::Signal::INT, pid.to_i) rescue nil
        {% end %}
      end

      private def request_live_breakpoint_sync! : Void
        return unless @state == DriverState::Running
        already = @pending_bp_sync_resume
        @pending_bp_sync_resume = true
        send_os_break_signal unless already
      end

      private def flush_pending_breakpoint_removals(c : Cradare2::Client) : Bool
        addrs = @mutex.synchronize do
          if @pending_bp_removals.empty?
            nil
          else
            list = @pending_bp_removals.uniq
            @pending_bp_removals.clear
            list
          end
        end
        return false unless addrs
        addrs.each { |a| c.debug.remove_breakpoint(a) rescue nil }
        true
      end

      private def apply_breakpoint_to_client(c : Cradare2::Client, bp : BreakpointInfo) : Void
        bp.last_attempt_version = @symbol_engine.loaded_bases_version
        resolved_list = @symbol_engine.resolve_line_to_addresses(bp.file, bp.line, c)
        if !resolved_list.empty?
          armed = [] of UInt64
          resolved_list.each do |res|
            next if res.address == 0_u64 || armed.includes?(res.address)
            begin
              c.debug.breakpoint(res.address)
              armed << res.address
            rescue
            end
          end
          bp.addresses = armed
          bp.address = armed.first? || 0_u64
          bp.line = resolved_list.first.line if resolved_list.first.line > 0
          bp.resolved = !armed.empty?
        else
          {% if flag?(:win32) %}
            bp.addresses.clear
            bp.address = 0_u64
            bp.resolved = false
          {% else %}
            base_name = File.basename(bp.file)
            c.cmd("dbl #{base_name}:#{bp.line}") rescue nil
            active_bps = c.debug.breakpoints rescue [] of Cradare2::Model::Breakpoint
            if matched = active_bps.last?
              bp.address = matched.address
              bp.addresses = matched.address > 0_u64 ? [matched.address] : [] of UInt64
              bp.resolved = matched.address > 0_u64
            else
              bp.addresses.clear
              bp.address = 0_u64
              bp.resolved = false
            end
          {% end %}
        end
      end

      private def sync_pending_unresolved_breakpoints(c : Cradare2::Client, force_refresh : Bool = false) : Bool
        pending = @mutex.synchronize { @breakpoints.values.select { |b| b.enabled && !b.resolved } }
        return false if pending.empty?

        if force_refresh || @symbol_engine.loaded_module_count == 0
          @symbol_engine.refresh_modules(c)
        end

        cur_ver = @symbol_engine.loaded_bases_version
        to_try = pending.select { |b| b.last_attempt_version != cur_ver || cur_ver == 0_u64 }
        return false if to_try.empty?

        any_resolved = false
        to_try.each do |bp|
          apply_breakpoint_to_client(c, bp)
          any_resolved = true if bp.resolved
        end
        any_resolved
      end

      private def user_breakpoint_at?(pc : UInt64) : BreakpointInfo?
        return nil if pc == 0_u64
        @mutex.synchronize do
          @breakpoints.values.find { |b| b.enabled && b.matches_pc?(pc) }
        end
      end

      private def transient_system_break?(c : Cradare2::Client, pc : UInt64, stop_ev : DebugStopEvent) : Bool
        return false if pc == 0_u64
        return false if @user_interrupt_requested
        return false if user_breakpoint_at?(pc)
        return false if @tracer.tracepoint_at(pc)
        return false if stop_ev.crash_fault?

        {% if flag?(:win32) %}
          # On Windows, w32 WaitForDebugEvent returns from `dc` on CREATE_THREAD / EXIT_THREAD /
          # LOAD_DLL / UNLOAD_DLL with dij reporting `inbp == 0` and `signum == 0` while the
          # active thread's RIP may sit inside godot.exe, gc.dll, or game.dll. Auto-continue
          # unless an armed hardware watchpoint triggered.
          if pc >= 0x1000_u64 && stop_ev.has_inbp? && stop_ev.inbp == 0_u64 && stop_ev.signum == 0
            if @tracer.watches.empty?
              return true
            else
              any_watch_triggered = @tracer.watches.values.any? do |w|
                next false unless w.enabled && w.mode.hardware? && w.address > 0_u64
                next true if w.mode.read? || w.mode.read_write?
                cur_val = @symbol_engine.read_typed_value_at(c, w.address, w.type_name, w.size)
                !cur_val.empty? && cur_val != w.last_value
              end
              return true unless any_watch_triggered
            end
          end
        {% end %}

        mod = c.debug.module_at(pc) rescue nil
        mod_name = mod ? mod.name.downcase : ""
        if mod_name.includes?("ntdll") || mod_name.includes?("kernelbase") || mod_name.includes?("kernel32")
          return true
        end

        map_info = (c.cmd("dm. @ 0x#{pc.to_s(16)}") rescue "").downcase
        sym_info = (c.cmd("fd @ 0x#{pc.to_s(16)}") rescue "").downcase
        combined = "#{mod_name} #{map_info} #{sym_info}"

        combined.includes?("ntdll") || combined.includes?("kernelbase") ||
          combined.includes?("dbgbreakpoint") || combined.includes?("dbguiremotebreakin")
      end

      private def enqueue_stop(info : StopInfo) : Void
        @queue_mutex.synchronize { @stop_queue << info }
      end

      private def enqueue_trace(ev : VariableTraceEvent) : Void
        @queue_mutex.synchronize { @trace_queue << ev }
      end

      private def enqueue_exit(code : Int32) : Void
        @queue_mutex.synchronize { @exit_queue << code }
      end

      private def enqueue_output(msg : String) : Void
        @queue_mutex.synchronize { @output_queue << msg }
      end

      private def target_process_terminated?(c : Cradare2::Client, pc : UInt64) : Bool
        return true if c.closed?
        {% if flag?(:win32) %}
          if pid = @attached_pid
            handle = LibKernel32.OpenProcess(0x1000_u32, 0, pid.to_u32) # PROCESS_QUERY_LIMITED_INFORMATION
            if handle.null?
              return pc == 0_u64
            end
            exit_code = 0_u32
            ok = LibC.GetExitCodeProcess(handle, pointerof(exit_code))
            LibKernel32.CloseHandle(handle)
            return ok != 0 && exit_code != 259_u32 # STILL_ACTIVE = 259
          end
        {% else %}
          if pid = @attached_pid
            return true unless Process.exists?(pid.to_i)
          end
        {% end %}
        pc == 0_u64
      rescue
        false
      end

      # Launches a minimal ExecutionContext-free OS worker thread that ONLY performs
      # raw pipe `dc` I/O (with no timeout so gameplay can run indefinitely) and appends a wakeup tuple under `@queue_mutex`.
      private def spawn_dc_worker(c : Cradare2::Client) : Void
        gen = @attach_generation
        @worker_thread = ::Thread.new do
          ok = true
          err_msg = ""
          begin
            {% unless flag?(:wasm) || flag?(:web) || flag?(:android) || flag?(:no_debugger) %}
              if tr = c.transport.as?(NativePipeTransport)
                tr.cmd_with_timeout("dc", nil)
              else
                c.cmd("dc")
              end
            {% else %}
              c.cmd("dc")
            {% end %}
          rescue ex
            ok = false
            err_msg = ex.message || "dc transport closed"
          end
          @queue_mutex.synchronize do
            @dc_wakeups << {gen, ok, err_msg}
          end
        end
      end

      # Finalizes a background `attach_async` result on the Godot main thread.
      private def handle_attach_result_on_main_thread(res : AttachResult) : Void
        if res.generation != @attach_generation || @state != DriverState::Attaching
          if stale_c = res.client
            stale_c.debug.detach rescue nil
            stale_c.close rescue nil
          end
          res.on_complete.try(&.call(false))
          return
        end

        if res.success && (c = res.client)
          @client = c
          @decompiler = res.decompiler
          @state = DriverState::Paused
          flush_pending_breakpoint_removals(c)
          sync_pending_unresolved_breakpoints(c)
          @on_breakpoints_changed.try(&.call)
          if cb = @on_output
            cb.call("[radare2] Attached successfully to PID #{res.pid}.\n")
          end

          res.on_complete.try(&.call(true))

          if res.auto_continue
            continue_exec
          else
            frame = current_stack_frame
            @last_variables = (@symbol_engine.inspect_variables(c) rescue [] of VariableInfo)
            stop_info = StopInfo.new(
              reason: StopReason::Breakpoint,
              thread_id: 1,
              frame: frame,
              description: "Process attached (PID #{res.pid})"
            )
            enqueue_stop(stop_info)
          end
        else
          @state = DriverState::Detached
          @attached_pid = nil
          @client = nil
          @decompiler = nil
          @symbol_engine.cleanup
          if cb = @on_output
            cb.call("[radare2 Error] Failed to attach to PID #{res.pid}: #{res.error_message}\n")
          end
          res.on_complete.try(&.call(false))
        end
      end

      # Synchronizes radare2's active thread selection (`dp=<tid>`) and register flags (`.dr*`)
      # with the thread that actually triggered the latest debug stop event (`dij`), and returns
      # the parsed stop event so callers don't need extra pipe round-trips.
      private def sync_stopped_thread_and_registers(c : Cradare2::Client) : DebugStopEvent
        raw_dij = (c.cmd("dij") rescue "")
        stop_ev = self.class.parse_dij_stop_event(raw_dij)
        {% unless flag?(:win32) %}
          if stop_ev.tid > 0_i64
            c.cmd("dp=#{stop_ev.tid}") rescue nil
          end
        {% end %}
        c.cmd(".dr*") rescue nil
        stop_ev
      end

      # Evaluates why `dc` stopped directly on the main thread (100% Fiber / DbgHelp / File safe)
      private def handle_dc_wakeup_on_main_thread(gen : UInt64, dc_ok : Bool, err_msg : String) : Void
        return if gen != @attach_generation
        return if @state == DriverState::Detached || @state == DriverState::Attaching
        c = @client
        unless c && dc_ok && !c.closed?
          enqueue_output("[radare2] Session ended (#{err_msg})\n") unless err_msg.empty?
          enqueue_exit(0)
          return
        end

        stop_ev = sync_stopped_thread_and_registers(c)
        regs = c.debug.registers rescue nil
        pc = regs ? regs.pc : 0_u64

        if target_process_terminated?(c, pc)
          enqueue_exit(0)
          return
        end

        # 0. Transparent live breakpoint sync: arm newly added breakpoints & remove cleared traps
        removed_any = flush_pending_breakpoint_removals(c)
        resolved_any = sync_pending_unresolved_breakpoints(c)
        if removed_any || resolved_any
          @on_breakpoints_changed.try(&.call)
        end

        if @pending_bp_sync_resume
          @pending_bp_sync_resume = false
          if !@user_interrupt_requested && !user_breakpoint_at?(pc) && !@tracer.tracepoint_at(pc) && !stop_ev.crash_fault?
            spawn_dc_worker(c)
            return
          end
        end

        # 1. Auto-continue past Windows injected DbgUiRemoteBreakin / ntdll system stops
        if transient_system_break?(c, pc, stop_ev)
          if sync_pending_unresolved_breakpoints(c)
            @on_breakpoints_changed.try(&.call)
          end
          spawn_dc_worker(c)
          return
        end

        # 2. Non-stopping line tracepoints: sample variables, queue trace event, step past trap & continue!
        if tp = @tracer.tracepoint_at(pc)
          loc = @symbol_engine.resolve_address_to_location(pc, c)
          events = @tracer.record_tracepoint_hit(tp, c, @symbol_engine, pc, loc)
          events.each { |ev| enqueue_trace(ev) }

          c.debug.remove_breakpoint(pc) rescue nil
          c.debug.step rescue c.cmd("ds")
          c.debug.breakpoint(pc) rescue nil
          spawn_dc_worker(c)
          return
        end

        # 3. Genuine stop (breakpoint, hardware watchpoint, manual pause, or crash exception)
        explicit = @user_interrupt_requested ? StopReason::UserInterrupt : nil
        @user_interrupt_requested = false
        info = build_stop_state_and_inspect(c, explicit, stop_ev)
        enqueue_stop(info)
      rescue ex
        enqueue_output("[radare2 Error] Stop inspection exception: #{ex.message}\n")
        enqueue_exit(0) if @state != DriverState::Detached
      end

      # Queries radare2 + SymbolEngine + VariableTracer to construct StopInfo and refresh variable/trace state
      private def build_stop_state_and_inspect(
        c : Cradare2::Client,
        explicit_reason : StopReason? = nil,
        existing_stop_ev : DebugStopEvent? = nil,
      ) : StopInfo
        stop_ev = existing_stop_ev || sync_stopped_thread_and_registers(c)
        regs = c.debug.registers
        pc = regs.pc
        loc = @symbol_engine.resolve_address_to_location(pc, c)
        frame = build_frame_from_pc(c, 0, pc, loc)

        reason = explicit_reason || StopReason::Breakpoint
        if bp = user_breakpoint_at?(pc)
          @mutex.synchronize { bp.hit_count += 1 }
          reason = StopReason::Breakpoint unless explicit_reason
        end

        vars = (@symbol_engine.inspect_variables(c, pc) rescue [] of VariableInfo)
        @last_variables = vars

        trace_events, hit_hw_wp = @tracer.evaluate_on_stop(c, @symbol_engine, pc, loc, vars)
        trace_events.each { |ev| enqueue_trace(ev) }
        if hit_hw_wp && explicit_reason.nil?
          reason = StopReason::Watchpoint
        end

        report : CrashReport? = nil
        if pc < 0x1000_u64 || stop_ev.crash_fault?
          reason = StopReason::Exception
          report = PluginForensics.diagnose_crash(c) rescue nil
        end

        desc = case reason
               when .watchpoint?
                 if last_ev = trace_events.last?
                   "Watchpoint triggered: #{last_ev.summary}"
                 else
                   "Hardware watchpoint triggered at 0x#{pc.to_s(16)}"
                 end
               else
                 base = "Stopped at 0x#{pc.to_s(16)}"
                 if f = frame
                   loc_part = !f.file.empty? && f.line > 0 ? " (#{File.basename(f.file)}:#{f.line})" : ""
                   base += " in #{f.function}#{loc_part}"
                 end
                 base
               end

        StopInfo.new(
          reason: reason,
          thread_id: 1,
          frame: frame,
          description: desc,
          crash_report: report
        )
      end

      private def current_stack_frame : StackFrame?
        c = @client
        return nil unless c

        regs = c.debug.registers
        pc = regs.pc
        return nil if pc == 0_u64

        loc = @symbol_engine.resolve_address_to_location(pc, c)
        build_frame_from_pc(c, 0, pc, loc)
      end

      private def build_frame_from_pc(
        c : Cradare2::Client,
        idx : Int32,
        addr : UInt64,
        loc : ResolvedLocation? = nil,
        fallback_fn : String? = nil,
      ) : StackFrame
        resolved = loc || @symbol_engine.resolve_address_to_location(addr, c)
        file_path = resolved ? resolved.file : ""
        line_num = resolved ? resolved.line : 0

        fn_name = if resolved && !resolved.function.empty? && !resolved.function.starts_with?("0x")
                    resolved.function
                  elsif fallback_fn && !fallback_fn.empty? && fallback_fn != "unknown"
                    fallback_fn
                  else
                    raw_fn = c.cmd("fd @ 0x#{addr.to_s(16)}").strip rescue "0x#{addr.to_s(16)}"
                    Cradare2::Util::Demangler.demangle(raw_fn, c.transport)
                  end

        mod_name = if resolved && !resolved.module_name.empty?
                     resolved.module_name
                   else
                     (c.debug.module_at(addr) rescue nil).try(&.name) || ""
                   end

        ctx = @classifier.classify(file_path, fn_name, mod_name, addr)
        StackFrame.new(idx, fn_name, file_path, line_num, "0x#{addr.to_s(16)}", module_name: mod_name, context: ctx)
      end

      private def current_backtrace : Array(StackFrame)
        c = @client
        return [] of StackFrame unless c

        c.cmd(".dr*") rescue nil
        top = current_stack_frame
        frames = [] of StackFrame
        r2_bt = c.crystal.demangled_backtrace rescue [] of Cradare2::Model::StackFrame

        if r2_bt.empty?
          frames << top if top
          return frames
        end

        top_addr = top ? (top.address.lchop("0x").to_u64?(16) || 0_u64) : 0_u64
        offset_idx = 0
        if t = top
          if r2_bt.first.address != top_addr && top_addr > 0_u64
            frames << t
            offset_idx = 1
          end
        end

        r2_bt.each_with_index do |f, idx|
          if idx == 0 && offset_idx == 0 && (t = top)
            frames << t
          else
            loc = @symbol_engine.resolve_address_to_location(f.address, c)
            frames << build_frame_from_pc(c, idx + offset_idx, f.address, loc, f.function_name)
          end
        end

        frames
      end

      private def resolve_source_file_on_disk(file : String) : String?
        clean = file.strip.gsub('\\', '/')
        return clean if File.file?(clean)

        rel = clean.starts_with?("res://") ? clean.lchop("res://") : clean
        if !@project_dir.empty?
          cand = File.join(@project_dir, rel)
          return cand if File.file?(cand)
        end
        return rel if File.file?(rel)
        nil
      end
    end
  end
end

module Godot
  {% unless Godot.has_constant?(:Debugger) %}
    alias Debugger = ::Lapis::Debugger
  {% end %}
end
