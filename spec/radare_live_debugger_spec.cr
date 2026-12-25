require "./spec_helper"
require "../src/libgodot/debugger/radare_driver"

private def find_target_marker_line(source_file : String, marker : String) : Int32
  File.read_lines(source_file).each_with_index do |line, idx|
    return idx + 1 if line.includes?(marker)
  end
  0
end

private def wait_for_driver_pause(
  driver : Lapis::Debugger::RadareDriver,
  timeout : Time::Span = 15.seconds,
) : Bool
  deadline = Time.instant + timeout
  while Time.instant < deadline
    driver.poll
    return true if driver.state == Lapis::Debugger::DriverState::Paused
    return false if driver.state == Lapis::Debugger::DriverState::Terminated
    sleep 20.milliseconds
  end
  driver.poll
  driver.state == Lapis::Debugger::DriverState::Paused
end

describe "Live radare2 Breakpoints, Symbols & Variable Tracing" do
  it "attaches to a running Godot Crystal game, hits .cr breakpoints, inspects locals/self.@ivar, steps source lines, and traces variables via hardware watchpoints & tracepoints" do
    {% if flag?(:wasm) || flag?(:web) || flag?(:android) || flag?(:no_debugger) %}
      pending! "Native radare2 debugger disabled on this target"
    {% else %}
      unless Lapis::Debugger::RadareDriver.can_attach_live_process?
        pending! "radare2 live process attachment unavailable or restricted on this host"
      end

      workspace_root = File.expand_path("..", __DIR__)
      godot_exe = Lapis::Test::EditorDriver.resolve_godot
      ext = {% if flag?(:win32) %} "dll" {% elsif flag?(:darwin) %} "dylib" {% else %} "so" {% end %}
      bridge_bin = File.join(workspace_root, "addons", "crystal_integration", "bin", "crystal_bridge.#{ext}")

      unless godot_exe && File.exists?(godot_exe) && File.exists?(bridge_bin)
        pending! "Godot binary or built crystal_bridge.#{ext} not staged in workspace"
      end

      temp_proj = File.join(Dir.tempdir, "lapis_live_r2_spec_#{Process.pid}_#{Time.utc.to_unix_ms}")
      staged = Lapis::Test::EditorDriver.stage_debugger_test_project(workspace_root, temp_proj)
      staged[:ok].should be_true, staged[:log]

      src_main = staged[:src_main]
      bp_tick_entry = find_target_marker_line(src_main, "# BP_TICK_ENTRY_LINE")
      bp_tick_tail = find_target_marker_line(src_main, "# BP_TICK_TAIL_LINE")
      bp_tick_entry.should be > 0
      bp_tick_tail.should be > bp_tick_entry

      pid_file = File.join(temp_proj, "target_ready.pid")
      gate_file = File.join(temp_proj, "release_ticks.gate")
      out_io = File.tempfile("live_r2_target_out")
      err_io = File.tempfile("live_r2_target_err")

      driver = Lapis::Debugger::RadareDriver.new(project_dir: temp_proj)
      stops = [] of Lapis::Debugger::StopInfo
      backtraces = [] of Array(Lapis::Debugger::StackFrame)
      trace_events = [] of Lapis::Debugger::VariableTraceEvent
      driver_logs = [] of String

      driver.on_stop = ->(info : Lapis::Debugger::StopInfo) { stops << info; nil }
      driver.on_backtrace = ->(frames : Array(Lapis::Debugger::StackFrame)) { backtraces << frames; nil }
      driver.on_trace_event = ->(ev : Lapis::Debugger::VariableTraceEvent) { trace_events << ev; nil }
      driver.on_output = ->(msg : String) { driver_logs << msg; nil }

      proc : Process? = nil
      begin
        proc = Process.new(
          godot_exe,
          ["--headless", "--audio-driver", "Dummy", "--rendering-driver", "opengl3", "--path", temp_proj, "--quit-after", "3600"],
          chdir: temp_proj,
          env: {
            "LAPIS_DBG_TARGET_PID_FILE" => pid_file,
            "LAPIS_DBG_WAIT_GATE_FILE"  => gate_file,
            "LAPIS_DEBUGGER_NO_WAIT"    => "1",
          },
          output: out_io,
          error: err_io
        )

        wait_pid_deadline = Time.instant + 20.seconds
        while !File.exists?(pid_file) && Time.instant < wait_pid_deadline
          break if proc.not_nil!.terminated?
          sleep 30.milliseconds
        end
        unless File.exists?(pid_file)
          out_io.rewind rescue nil
          err_io.rewind rescue nil
          glog = (out_io.gets_to_end rescue "") + "\n" + (err_io.gets_to_end rescue "")
          fail "Target Godot process exited before writing PID file:\n#{glog}"
        end
        target_pid = File.read(pid_file).strip.to_i64

        # 1. Queue source-line breakpoint BEFORE attach and attach asynchronously with auto_continue
        bp = driver.set_breakpoint(src_main, bp_tick_entry)
        attach_done = false
        attach_ok = false
        started = driver.attach_async(target_pid, auto_continue: true) do |ok|
          attach_ok = ok
          attach_done = true
        end
        started.should be_true
        attach_deadline = Time.instant + 20.seconds
        while !attach_done && Time.instant < attach_deadline
          driver.poll
          sleep 15.milliseconds
        end
        attach_done.should be_true, "driver.attach_async(#{target_pid}) did not finish in time (state=#{driver.state}, logs=#{driver_logs.join})"
        attach_ok.should be_true, "driver.attach_async(#{target_pid}) failed: #{driver_logs.join}"
        bp.resolved.should be_true, "Breakpoint at #{src_main}:#{bp_tick_entry} did not resolve (addr=0x#{bp.address.to_s(16)}, mods=#{(driver.client.try(&.debug.modules.map(&.name)) rescue nil)}, logs=#{driver_logs.join})"
        bp.address.should be > 0_u64
        {% if flag?(:win32) %}
          # On Windows, lazy per-file SymEnumLines only indexes files with breakpoints, never the entire PDB
          driver.symbol_engine.indexed_line_count.should be > 0
          driver.symbol_engine.indexed_line_count.should be < 50_000
        {% end %}

        # Verify unresolved / non-existent file lookup returns nil rapidly without CLj stall
        t_miss = Time.instant
        missing_res = driver.symbol_engine.resolve_line_to_address("Z:/nonexistent/fake_script.gd", 42, driver.client)
        missing_res.should be_nil
        (Time.instant - t_miss).total_seconds.should be < 3.0

        # Release the gate so _process invokes apply_damage_tick(12, 1)
        File.write(gate_file, "go")

        # 2. Verify breakpoint hit at apply_damage_tick
        wait_for_driver_pause(driver, 20.seconds).should be_true, "Timed out waiting for breakpoint pause at 0x#{bp.address.to_s(16)} (state=#{driver.state}, stops=#{stops.size})"
        stops.should_not be_empty
        first_stop = stops.last
        first_stop.reason.should eq(Lapis::Debugger::StopReason::Breakpoint)
        bp.hit_count.should be >= 1

        frame = first_stop.frame
        frame.should_not be_nil
        if f = frame
          f.function.should contain("apply_damage_tick")
          File.basename(f.file).should eq("main.cr")
          f.line.should be_between(bp_tick_entry, bp_tick_entry + 2)
          if ctx = f.context
            ctx.domain.should eq(Lapis::Debugger::ContextDomain::Game)
          end
        end

        # 3. Verify call stack backtrace, CPU registers, pdc decompilation, pdf disassembly, and source context
        driver.request_backtrace
        backtraces.should_not be_empty
        backtraces.last.first.function.should contain("apply_damage_tick")

        client = driver.client
        client.should_not be_nil
        regs = client.not_nil!.debug.registers
        regs.pc.should be > 0_u64
        regs.sp.should be > 0_u64

        if dec = driver.decompiler
          pdc_code = dec.decompile_at(regs.pc)
          pdf_code = dec.disassemble_function(regs.pc)
          pdc_code.strip.should_not be_empty
          pdf_code.strip.should_not be_empty
        end

        src_ctx = driver.source_context(src_main, bp_tick_entry)
        src_ctx.should contain("=>")
        src_ctx.should contain("compute_effective_damage")

        mem_hex = driver.read_memory_hex("rsp", 64)
        mem_hex.strip.should_not be_empty

        # 4. Verify typed parameters, locals, and `self.@ivar` + Godot ObjectDB alive header!
        vars = driver.request_variables
        vars.should_not be_empty

        hp_var = driver.symbol_engine.find_variable(vars, "@hp")
        hp_var.should_not be_nil
        hp_var.not_nil!.value.should eq("100")
        hp_var.not_nil!.address.should be > 0x10000_u64

        hero_name_var = driver.symbol_engine.find_variable(vars, "@hero_name")
        hero_name_var.should_not be_nil
        hero_name_var.not_nil!.value.should contain("CrystalKnight")

        if self_var = vars.find { |v| v.name == "self" }
          godot_hdr = self_var.children.find { |c| c.name == "[Godot Object]" }
          if gh = godot_hdr
            gh.value.should contain("[ALIVE]")
          end
        end

        # 5. Verify source-line Step Over advances to next line in main.cr
        prev_line = frame.not_nil!.line
        stops.clear
        driver.step_over
        driver.poll
        stops.should_not be_empty
        step_stop = stops.last
        step_stop.reason.should eq(Lapis::Debugger::StopReason::Step)
        step_stop.frame.not_nil!.line.should be > prev_line

        # 6. Verify Hardware Write Watchpoint (`dbw`) variable tracing on `@hp`!
        watch = driver.watch_variable("@hp", Lapis::Debugger::WatchMode::Write)
        watch.should_not be_nil
        watch_id = watch.not_nil!.id
        watch.not_nil!.address.should eq(hp_var.not_nil!.address)

        driver.remove_breakpoint(bp.id).should be_true, "remove_breakpoint(#{bp.id}) returned false"

        stops.clear
        driver.continue_exec
        wait_for_driver_pause(driver, 15.seconds).should be_true, "Timed out waiting for 1st @hp hardware watchpoint hit (state=#{driver.state})"
        stops.last.reason.should eq(Lapis::Debugger::StopReason::Watchpoint)
        trace_events.should_not be_empty
        trace_events.last.old_value.should eq("100")
        trace_events.last.new_value.should eq("88")

        stops.clear
        driver.continue_exec
        wait_for_driver_pause(driver, 15.seconds).should be_true, "Timed out waiting for 2nd @hp hardware watchpoint hit (state=#{driver.state})"
        stops.last.reason.should eq(Lapis::Debugger::StopReason::Watchpoint)
        trace_events.last.old_value.should eq("88")
        trace_events.last.new_value.should eq("76")

        # 7. Remove hardware watchpoint and verify non-stopping Line Tracepoint!
        driver.remove_watch(watch_id).should be_true, "remove_watch(#{watch_id}) returned false"
        prev_trace_count = trace_events.size

        tp = driver.add_line_tracepoint(src_main, bp_tick_tail, ["@hp", "@combo"])
        tp.should_not be_nil
        tp.not_nil!.tracepoint_address.should be > 0_u64

        driver.continue_exec
        tp_deadline = Time.instant + 12.seconds
        while Time.instant < tp_deadline
          driver.poll
          break if trace_events.size >= (prev_trace_count + 2)
          sleep 30.milliseconds
        end

        driver.state.should eq(Lapis::Debugger::DriverState::Running)
        trace_events.size.should be >= (prev_trace_count + 2)
        trace_events.any? { |e| e.trigger == "tracepoint" }.should be_true, "Expected tracepoint trigger in #{trace_events.map(&.summary)}"

        driver.detach
        driver.state.should eq(Lapis::Debugger::DriverState::Detached)
      ensure
        driver.detach rescue nil
        if p = proc
          p.terminate(graceful: false) rescue nil
          p.wait rescue nil
        end
        out_io.delete rescue nil
        err_io.delete rescue nil
        sleep 150.milliseconds
        FileUtils.rm_rf(temp_proj) rescue nil
      end
    {% end %}
  end

  it "parses DebugStopEvent crash faults accurately from dij stop reasons" do
    Lapis::Debugger::DebugStopEvent.new(tid: 1_i64, type: "breakpoint", stopreason: "breakpoint", signal: 5).crash_fault?.should be_false
    Lapis::Debugger::DebugStopEvent.new(tid: 1_i64, type: "segfault", stopreason: "", signal: 0).crash_fault?.should be_true
    Lapis::Debugger::DebugStopEvent.new(tid: 1_i64, type: "exception", stopreason: "0xc0000005 access violation", signal: 0).crash_fault?.should be_true
    Lapis::Debugger::DebugStopEvent.new(tid: 1_i64, type: "signal", stopreason: "", signal: 11).crash_fault?.should be_true
  end
end
