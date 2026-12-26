# =============================================================================
# LibGodot - Debugger Session Controller
# =============================================================================
# Bridges a Godot EditorDebuggerSession with an external radare2 driver and UI tab.
# Coordinates breakpoint synchronization, script editor line highlighting,
# scoped variable & `self.@ivar` inspection, hardware watchpoint / tracepoint
# variable tracing, live pdc decompilation, and multiplayer lockstep break/resume.

require "../../lapis"
require "../../libgodot/debugger/radare_driver"
require "./debugger_session_tab"

module Godot
  class DebuggerSessionController
    getter session_id : Int32
    getter session : EditorDebuggerSession
    getter driver : Debugger::RadareDriver
    getter tab : CrystalRadareSessionTab? = nil
    getter target_pid : Int64? = nil
    getter role : String = "Peer"
    property lockstep_enabled : Bool = true
    getter active_context : Debugger::ExecutionContext? = nil
    getter rpc_trace_log : Array(String) = [] of String

    # Callback invoked when this session stops or resumes: (origin_session_id, is_paused)
    property on_lockstep_signal : Proc(Int32, Bool, Nil)? = nil
    property on_auto_attach_changed : Proc(Bool, Nil)? = nil

    def initialize(
      @session_id : Int32,
      @session : EditorDebuggerSession,
      r2_path : String = "r2",
      project_dir : String = "",
    )
      @driver = Debugger::RadareDriver.new(r2_path, project_dir: project_dir)
      setup_driver_callbacks
    end

    # Registers an addon for context-aware classification and debugging
    def debug_addon(addon_name : String, binary_name : String? = nil) : Void
      bin_name = binary_name || "#{addon_name}.dll"
      @driver.classifier.register_addon(addon_name, bin_name)
      @tab.try(&.append_console("[Addon Debug] Registered #{addon_name} (#{bin_name}) for context-aware inspection.\n"))
    end

    # Logs a multiplayer RPC event for tracing network activity across sessions
    def log_rpc(sender_id : Int32, method_name : String, args_summary : String = "") : Void
      entry = "[RPC from #{sender_id} -> #{@role} (Session #{@session_id})] #{method_name}(#{args_summary})"
      @rpc_trace_log << entry
      @tab.try(&.append_console("#{entry}\n"))
    end

    # Creates and embeds the session tab into Godot's Debugger bottom dock
    def create_and_add_tab : CrystalRadareSessionTab?
      tab = Godot.create(Godot::CrystalRadareSessionTab)
      return nil unless tab

      tab.setup(@session_id, @role, @driver)

      tab.set_on_command do |cmd|
        @driver.send_command(cmd)
      end

      tab.set_on_frame_select do |frame|
        jump_to_source_frame(frame)
        update_frame_views(frame)
      end

      tab.set_on_lockstep_toggle do |enabled|
        @lockstep_enabled = enabled
      end

      tab.set_on_auto_attach_toggle do |enabled|
        if cb = @on_auto_attach_changed
          cb.call(enabled)
        end
      end

      tab.set_on_attach_request do
        if @driver.state == Debugger::DriverState::Detached || @driver.state == Debugger::DriverState::Terminated
          if pid = @target_pid
            attach_async(pid, auto_continue: false)
          end
        else
          detach
        end
      end

      tab.set_on_watch_request do |var_name, mode|
        if w = @driver.watch_variable(var_name, mode)
          tab.update_watches(@driver.tracer.watches.values)
          tab.append_console("[Variable Trace] Armed #{w.mode} watch on #{w.name} (#{w.type_name}) @ 0x#{w.address.to_s(16)}\n")
        else
          tab.append_console("[Variable Trace] Could not resolve concrete address for '#{var_name}' in current frame.\n")
        end
      end

      tab.set_on_tracepoint_request do |file, ln, vars|
        if w = @driver.add_line_tracepoint(file, ln, vars)
          tab.update_watches(@driver.tracer.watches.values)
          tab.append_console("[Variable Trace] Armed non-stopping tracepoint #{w.name}\n")
        end
      end

      tab.set_on_remove_watch_request do |id|
        @driver.remove_watch(id)
        tab.update_watches(@driver.tracer.watches.values)
      end

      tab.set_on_clear_trace_request do
        @driver.clear_trace_history
        tab.clear_trace_events
      end

      tab.set_on_memory_read_request do |addr_expr|
        tab.update_memory_hex(@driver.read_memory_hex(addr_expr, 128), addr_expr)
      end

      @session.add_session_tab(tab)
      @tab = tab
      tab.update_breakpoints(@driver.breakpoints.values)
      tab
    rescue ex
      Godot.printerr("[CrystalDebuggerPlugin] create_and_add_tab exception: #{ex.message}")
      nil
    end

    # Attaches radare2 synchronously to the target process ID (used by headless specs/CLI)
    def attach(pid : Int64, auto_continue : Bool = false) : Bool
      @target_pid = pid
      success = @driver.attach(pid, auto_continue: auto_continue)
      apply_attach_ui_result(pid, auto_continue, success)
      success
    end

    # Non-blocking background attach for the Godot Editor UI thread
    def attach_async(pid : Int64, auto_continue : Bool = false, &on_done : Bool -> Nil) : Bool
      attach_async_impl(pid, auto_continue, on_done)
    end

    def attach_async(pid : Int64, auto_continue : Bool = false) : Bool
      attach_async_impl(pid, auto_continue, nil)
    end

    private def attach_async_impl(pid : Int64, auto_continue : Bool, on_done : Proc(Bool, Nil)?) : Bool
      @target_pid = pid
      @tab.try(&.update_status("Attaching (PID: #{pid})...", true, is_paused: false))
      started = @driver.attach_async(pid, auto_continue: auto_continue) do |success|
        apply_attach_ui_result(pid, auto_continue, success)
        on_done.try(&.call(success))
      end
      unless started
        on_done.try(&.call(false))
      end
      started
    end

    private def apply_attach_ui_result(pid : Int64, auto_continue : Bool, success : Bool) : Void
      if success
        @tab.try(&.update_breakpoints(@driver.breakpoints.values))
        @tab.try(&.update_watches(@driver.tracer.watches.values))
        if auto_continue
          @tab.try(&.update_status("Running (PID: #{pid})", true, is_paused: false))
        else
          @tab.try(&.update_status("Attached (PID: #{pid})", true, is_paused: true))
        end
        @tab.try(&.append_console("[radare2] Attached successfully to PID #{pid} (auto_continue=#{auto_continue}).\n"))
      else
        @tab.try(&.update_status("Failed to attach", false))
      end
    end

    # Detaches radare2 from the process
    def detach : Void
      @driver.detach
      clear_editor_executing_lines
      @tab.try(&.update_status("Detached", false))
      @tab.try(&.append_console("[radare2] Detached from process.\n"))
    end

    # Updates the detected multiplayer role (e.g. Server, Client 1)
    def update_role(role : String, pid : Int64) : Void
      @role = role
      @target_pid = pid
      @tab.try(&.update_role(role, pid))
    end

    # Synchronizes a breakpoint with this session's radare2 instance
    def set_breakpoint(file : String, line : Int32) : Void
      @driver.set_breakpoint(file, line)
      @tab.try(&.update_breakpoints(@driver.breakpoints.values))
      @tab.try(&.append_console("[radare2] Breakpoint added: #{File.basename(file)}:#{line}\n"))
    end

    # Removes a breakpoint from this session's radare2 instance
    def remove_breakpoint(file : String, line : Int32) : Void
      if @driver.remove_breakpoint(file, line)
        @tab.try(&.update_breakpoints(@driver.breakpoints.values))
        @tab.try(&.append_console("[radare2] Breakpoint removed: #{File.basename(file)}:#{line}\n"))
      end
    end

    # Non-blocking per-frame polling hook
    def poll : Void
      @driver.poll
    end

    # Cooperatively pauses this session due to a peer lockstep break event
    def lockstep_pause : Void
      return unless @driver.state == Debugger::DriverState::Running
      @driver.lockstep_paused_externally = true
      @driver.interrupt_exec
      if @driver.attached_pid.nil?
        @driver.state = Debugger::DriverState::Paused
      end
      @tab.try(&.append_console("[Multiplayer Lockstep] Paused peer instance because another instance hit a breakpoint.\n"))
      @tab.try(&.update_status("Paused (Peer Break)", true, is_paused: true))
    end

    # Cooperatively resumes this session when peer resumes
    def lockstep_resume : Void
      return unless @driver.state == Debugger::DriverState::Paused
      @driver.continue_exec
      if @driver.attached_pid.nil?
        @driver.state = Debugger::DriverState::Running
      end
      @tab.try(&.append_console("[Multiplayer Lockstep] Resumed peer instance in lockstep.\n"))
      @tab.try(&.update_status("Running", true, is_paused: false))
    end

    # Highlights the source file and line in Godot's Script Editor
    private def jump_to_source_frame(frame : Debugger::StackFrame) : Void
      return if frame.file.empty? || frame.line <= 0
      return if Godot::EditorInterface.singleton_ptr.null?

      norm_frame_file = frame.file.gsub('\\', '/')
      # Uppercase Windows drive letter ("c:/..." -> "C:/...") so Godot's case-sensitive localize_path matches
      if norm_frame_file.size >= 2 && norm_frame_file[1] == ':'
        norm_frame_file = norm_frame_file[0].upcase.to_s + norm_frame_file[1..]
      end

      res_path = norm_frame_file
      ps = !Godot::ProjectSettings.singleton_ptr.null? ? Godot::ProjectSettings.new(Godot::ProjectSettings.singleton_ptr) : nil
      if !res_path.starts_with?("res://") && ps
        localized = (ps.call_str("localize_path", norm_frame_file) rescue "")
        res_path = localized if localized.starts_with?("res://")
      end

      ed_iface = Godot::EditorInterface.new(Godot::EditorInterface.singleton_ptr)
      ed_iface.call("set_main_screen_editor", "Script") rescue nil

      # Prefer reusing an already-open Script instance from ScriptEditor so duplicate/unsaved tabs are never created
      existing_script : Godot::Script? = nil
      script_ed = ed_iface.get_script_editor rescue nil
      if script_ed && !script_ed.pointer.null?
        begin
          open_scripts = script_ed.get_open_scripts
          target_down = norm_frame_file.downcase
          res_down = res_path.downcase
          base_down = File.basename(norm_frame_file).downcase
          0_i64.upto(open_scripts.size - 1_i64) do |i|
            sobj = open_scripts[i]
            next if sobj.pointer.null?
            sp = (sobj.call_str("get_path") rescue "")
            next if sp.empty?
            glob_sp = ps ? ((ps.call_str("globalize_path", sp) rescue sp).gsub('\\', '/')) : sp
            if sp.downcase == res_down || glob_sp.downcase == target_down || File.basename(sp).downcase == base_down
              existing_script = sobj
              break
            end
          end
        rescue
        end
      end

      target_script = existing_script
      if target_script.nil? && res_path.starts_with?("res://")
        if loaded = (Godot.load(res_path, "Script") rescue nil)
          target_script = Godot::Script.new(loaded.pointer) unless loaded.pointer.null?
        end
      end

      if scr = target_script
        clear_editor_executing_lines
        # EditorInterface#edit_script expects a 1-based line number (internally calls goto_line(line - 1))
        ed_iface.edit_script(scr, frame.line.to_i64, 0_i64, true)
        # Highlight the active paused line in CodeEdit's gutter (0-based line index)
        if script_ed && !script_ed.pointer.null?
          if curr_ed = (script_ed.get_current_editor? rescue nil)
            if base_ed = (curr_ed.get_base_editor? rescue nil)
              row_0 = (frame.line > 0 ? frame.line - 1 : 0).to_i64
              base_ed.call("clear_executing_lines") rescue nil
              base_ed.call("set_line_as_executing", row_0, true) rescue nil
              base_ed.call("center_viewport_to_caret") rescue nil
            end
          end
        end
      end
    rescue
    end

    # Clears active execution-line gutter highlights across open ScriptEditor tabs
    private def clear_editor_executing_lines : Void
      return if Godot::EditorInterface.singleton_ptr.null?
      ed_iface = Godot::EditorInterface.new(Godot::EditorInterface.singleton_ptr)
      script_ed = ed_iface.get_script_editor rescue nil
      return unless script_ed && !script_ed.pointer.null?

      if curr_ed = (script_ed.get_current_editor? rescue nil)
        if base_ed = (curr_ed.get_base_editor? rescue nil)
          base_ed.call("clear_executing_lines") rescue nil
        end
      end

      open_eds = script_ed.get_open_script_editors rescue nil
      if open_eds
        0_i64.upto(open_eds.size - 1_i64) do |i|
          ed_obj = open_eds[i]
          next if ed_obj.pointer.null?
          if base_ed = (ed_obj.get_base_editor? rescue nil)
            base_ed.call("clear_executing_lines") rescue nil
          end
        end
      end
    rescue
    end

    # Updates source context, pdc decompilation, pdf disassembly, and stack memory preview for `frame`
    private def update_frame_views(frame : Debugger::StackFrame) : Void
      if !frame.file.empty? && frame.line > 0
        src_ctx = @driver.source_context(frame.file, frame.line, radius: 7)
        @tab.try(&.update_source_context(src_ctx)) unless src_ctx.empty?
      end

      if decompiler = @driver.decompiler
        addr = if frame.address.starts_with?("0x") || frame.address.starts_with?("0X")
                 frame.address[2..].to_u64?(16) || 0_u64
               else
                 frame.address.to_u64? || 0_u64
               end

        if addr > 0_u64
          decomp = decompiler.decompile_at(addr)
          disasm = decompiler.disassemble_function(addr)
          @tab.try(&.update_decompiled_code(decomp))
          @tab.try(&.update_disassembly(disasm))
        end
      end

      mem_dump = @driver.read_memory_hex("rsp", 128)
      @tab.try(&.update_memory_hex(mem_dump, "rsp")) unless mem_dump.empty?
    rescue
    end

    # Reveals Godot's bottom "Debugger" panel and activates this session's "Crystal radare2" tab
    def reveal_debugger_tab : Void
      t = @tab
      return unless t && !t.pointer.null? && t.alive?

      # Select "Crystal radare2" on the enclosing EditorDebuggerSession TabContainer
      p = t.get_parent rescue nil
      if p && !p.pointer.null? && (Godot::Bridge.object_is_class(p.pointer, "TabContainer") rescue false)
        tc = Godot::Control.new(p.pointer)
        count = (tc.call_i64("get_tab_count") rescue 0_i64).to_i32
        0.upto(count - 1) do |i|
          title = tc.call_str("get_tab_title", i.to_i64) rescue ""
          if title.includes?("Crystal radare2")
            tc.call("set_current_tab", i.to_i64) rescue nil
            break
          end
        end
      end

      # Walk up to the enclosing Godot 4.8 `EditorDock` (or direct child of `EditorBottomPanel`) and reveal it
      dock_node : Godot::Control? = nil
      curr : Godot::Node? = t
      14.times do
        break unless c_node = curr
        cls = c_node.get_class rescue ""
        if cls == "EditorDock" || (Godot::Bridge.object_is_class(c_node.pointer, "EditorDock") rescue false)
          dock_node = Godot::Control.new(c_node.pointer)
          break
        end
        parent = c_node.get_parent rescue nil
        break unless parent && !parent.pointer.null?
        curr = parent
      end

      if dk = dock_node
        cur_min = dk.custom_minimum_size rescue Vector2.new(0.0_f32, 0.0_f32)
        if cur_min.y < 320.0_f32
          dk.custom_minimum_size = Vector2.new(cur_min.x, 340.0_f32) rescue nil
        end
        if dk.has_method("make_visible")
          dk.call("make_visible") rescue nil
        else
          Godot::CrystalIntegrationPlugin.reveal_bottom_panel_control(dk)
        end
      end

      # Surface the Godot Editor window above the paused game window when a breakpoint hits
      if !Godot::DisplayServer.singleton_ptr.null?
        ds = Godot::DisplayServer.new(Godot::DisplayServer.singleton_ptr)
        ds.window_move_to_foreground(0_i64) rescue nil
      end
    rescue
    end

    private def setup_driver_callbacks : Void
      @driver.on_stop = ->(info : Debugger::StopInfo) {
        @driver.state = Debugger::DriverState::Paused
        reveal_debugger_tab
        status_label = @driver.lockstep_paused_externally ? "Paused (Peer Break)" : "Paused (#{info.reason})"
        @tab.try(&.update_status(status_label, true, is_paused: true))
        @tab.try(&.update_breakpoints(@driver.breakpoints.values))
        @tab.try(&.update_watches(@driver.tracer.watches.values))
        @tab.try(&.append_console("[radare2] #{info.description}\n"))

        if rep = info.crash_report
          @tab.try(&.append_console(rep.summary + "\n"))
        end

        @active_context = info.frame.try(&.context)
        if ctx = @active_context
          @tab.try(&.append_console("#{ctx.badge}\n"))
        end

        if frame = info.frame
          jump_to_source_frame(frame)
          update_frame_views(frame)
          @tab.try(&.update_stack_frames([frame]))
        end

        if client = @driver.client
          regs = client.debug.registers rescue nil
          @tab.try(&.update_registers(regs.values)) if regs
        end

        @driver.request_backtrace

        if @lockstep_enabled && !@driver.lockstep_paused_externally
          if cb = @on_lockstep_signal
            cb.call(@session_id, true)
          end
        end
      }

      @driver.on_variables = ->(vars : Array(Debugger::VariableInfo)) {
        @tab.try(&.update_variables(vars))
      }

      @driver.on_trace_event = ->(ev : Debugger::VariableTraceEvent) {
        @tab.try(&.append_trace_event(ev))
        @tab.try(&.update_watches(@driver.tracer.watches.values))
        @tab.try(&.append_console("#{ev.summary}\n"))
      }

      @driver.on_backtrace = ->(frames : Array(Debugger::StackFrame)) {
        @tab.try(&.update_stack_frames(frames))
      }

      @driver.on_breakpoints_changed = -> {
        @tab.try(&.update_breakpoints(@driver.breakpoints.values))
      }

      @driver.on_continue = -> {
        @driver.state = Debugger::DriverState::Running
        clear_editor_executing_lines
        @tab.try(&.update_status("Running", true, is_paused: false))
        if @lockstep_enabled && !@driver.lockstep_paused_externally
          if cb = @on_lockstep_signal
            cb.call(@session_id, false)
          end
        end
      }

      @driver.on_output = ->(out_text : String) {
        @tab.try(&.append_console(out_text))
      }

      @driver.on_exit = ->(exit_code : Int32) {
        clear_editor_executing_lines
        @tab.try(&.update_status("Terminated (Exit: #{exit_code})", false))
        @tab.try(&.append_console("[radare2] Process terminated with exit code #{exit_code}.\n"))
      }
    end

    # Handles remote four-boundary crash notifications from running game
    def handle_remote_fault(message : String) : Void
      parts = message.split(':')
      pc_str = parts[2]? || "0"
      pc = pc_str.starts_with?("0x") ? (pc_str[2..].to_u64?(16) || 0_u64) : (pc_str.to_u64? || 0_u64)
      diag = if client = @driver.client
               mod = client.debug.module_at(pc)
               origin = mod ? Lapis::Debugger::PluginForensics.classify_module(mod.name) : Lapis::Debugger::ModuleOrigin::Unknown
               "Crash fault at 0x#{pc.to_s(16)} in #{mod ? mod.name : "unknown"} [#{origin}]"
             else
               "Crash fault at 0x#{pc.to_s(16)}"
             end
      @tab.try(&.append_console("\n[LAPIS CRASH FORENSICS] #{diag}\n"))
    end

    # Handles remote dead pointer notification
    def handle_remote_dead_pointer(message : String) : Void
      parts = message.split(':')
      id = parts[2]?.try(&.to_u64?) || 0_u64
      cls = parts[3]? || "Node"
      @tab.try(&.append_console("\n[DEAD POINTER HAZARD] Object ##{id} (#{cls}) was freed but accessed by Crystal without #check_alive!\n"))
    end

    # Handles remote stale vtable notification after hot-reload
    def handle_remote_stale_vtable(message : String) : Void
      parts = message.split(':')
      vtable = parts[2]? || "unknown"
      @tab.try(&.append_console("\n[STALE VTABLE RACE] Access to stale vtable #{vtable} in unloaded shadow DLL after reload!\n"))
    end

    # Cleans up active tab and detaches debugger on session end or plugin unload
    def cleanup : Void
      detach rescue nil
      if t = @tab
        if !t.pointer.null? && t.alive?
          @session.remove_session_tab(t) rescue nil
          t.destroy rescue nil
        end
        @tab = nil
      end
      if !@session.pointer.null?
        @session.unreference rescue nil
      end
    end
  end
end
