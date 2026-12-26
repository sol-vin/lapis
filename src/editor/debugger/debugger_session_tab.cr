# =============================================================================
# LibGodot - Crystal radare2 Session Tab UI
# =============================================================================
# Embedded directly into Godot's Debugger bottom dock for each active session
# via EditorDebuggerSession#add_session_tab.
# Provides execution stepping controls, call stack & resolved breakpoints trees,
# hierarchical local/parameter/`self.@ivar` variable inspector, hardware watchpoint
# & non-stopping line tracepoint Variable Trace timeline, source context viewer,
# `pdc` pseudo-C decompiler, `pdf` disassembly, `px` hex memory viewer, CPU
# registers with change deltas, and interactive radare2 console.

require "../../lapis"
require "../../libgodot/debugger/radare_driver"

module Godot
  @[Tool]
  node CrystalRadareSessionTab < VBoxContainer do
    property session_id : Int32 = 0
    property target_pid : Int64 = 0_i64
    property role_name : String = "Instance"
    property lockstep_enabled : Bool = true
  end

  class CrystalRadareSessionTab
    @status_label : Label? = nil
    @role_badge : Label? = nil
    @chk_auto_attach : CheckBox? = nil
    @btn_attach : Button? = nil
    @btn_continue : Button? = nil
    @btn_pause : Button? = nil
    @btn_step_over : Button? = nil
    @btn_step_in : Button? = nil
    @btn_step_out : Button? = nil
    @btn_step_asm : Button? = nil
    @chk_lockstep : CheckBox? = nil

    # Left Column: Stack & Breakpoints
    @stack_tree : Tree? = nil
    @breakpoints_tree : Tree? = nil

    # Center Sub-Tabs & Views
    @tab_container : TabContainer? = nil
    @variables_tree : Tree? = nil
    @watch_var_input : LineEdit? = nil
    @btn_trace_write : Button? = nil
    @btn_trace_rw : Button? = nil
    @btn_add_watch : Button? = nil
    @btn_refresh_vars : Button? = nil

    @active_watches_tree : Tree? = nil
    @trace_history_tree : Tree? = nil
    @tp_file_input : LineEdit? = nil
    @tp_vars_input : LineEdit? = nil
    @btn_add_tp : Button? = nil
    @btn_remove_watch : Button? = nil
    @btn_clear_trace : Button? = nil

    @source_log : RichTextLabel? = nil
    @decompiler_log : RichTextLabel? = nil
    @disasm_log : RichTextLabel? = nil

    @mem_addr_input : LineEdit? = nil
    @btn_mem_read : Button? = nil
    @memory_log : RichTextLabel? = nil

    @console_log : RichTextLabel? = nil
    @command_input : LineEdit? = nil
    @btn_exec_cmd : Button? = nil

    # Right Column: CPU Registers
    @registers_tree : Tree? = nil
    @prev_registers : Hash(String, UInt64) = Hash(String, UInt64).new

    @driver : Debugger::RadareDriver? = nil
    @on_command_callback : Proc(String, Nil)? = nil
    @on_frame_select_callback : Proc(Debugger::StackFrame, Nil)? = nil
    @on_lockstep_toggle_callback : Proc(Bool, Nil)? = nil
    @on_auto_attach_toggle_callback : Proc(Bool, Nil)? = nil
    @on_attach_request : Proc(Nil)? = nil
    @on_watch_request : Proc(String, Debugger::WatchMode, Nil)? = nil
    @on_tracepoint_request : Proc(String, Int32, Array(String), Nil)? = nil
    @on_remove_watch_request : Proc(Int32, Nil)? = nil
    @on_clear_trace_request : Proc(Nil)? = nil
    @on_memory_read_request : Proc(String, Nil)? = nil

    def setup(session_id : Int32, role : String = "Instance", driver : Debugger::RadareDriver? = nil) : Void
      @session_id = session_id
      @role_name = role
      @driver = driver
      self.name = "Crystal radare2"

      call("set_h_size_flags", 3_i64)
      call("set_v_size_flags", 3_i64)

      build_ui
      update_status("Detached", false)
    end

    def set_on_command(&block : String -> Nil) : Void
      @on_command_callback = block
    end

    def set_on_frame_select(&block : Debugger::StackFrame -> Nil) : Void
      @on_frame_select_callback = block
    end

    def set_on_lockstep_toggle(&block : Bool -> Nil) : Void
      @on_lockstep_toggle_callback = block
    end

    def set_on_auto_attach_toggle(&block : Bool -> Nil) : Void
      @on_auto_attach_toggle_callback = block
    end

    def set_on_attach_request(&block : -> Nil) : Void
      @on_attach_request = block
    end

    def set_on_watch_request(&block : String, Debugger::WatchMode -> Nil) : Void
      @on_watch_request = block
    end

    def set_on_tracepoint_request(&block : String, Int32, Array(String) -> Nil) : Void
      @on_tracepoint_request = block
    end

    def set_on_remove_watch_request(&block : Int32 -> Nil) : Void
      @on_remove_watch_request = block
    end

    def set_on_clear_trace_request(&block : -> Nil) : Void
      @on_clear_trace_request = block
    end

    def set_on_memory_read_request(&block : String -> Nil) : Void
      @on_memory_read_request = block
    end

    def set_auto_attach_checked(enabled : Bool) : Void
      @chk_auto_attach.try(&.set_pressed_no_signal(enabled))
    rescue
      @chk_auto_attach.try(&.button_pressed = enabled)
    end

    # Appends text output into the interactive radare2 console
    def append_console(text : String) : Void
      @console_log.try(&.append_text(text))
    end

    # Updates status indicator and button enabled states
    def update_status(status_text : String, is_attached : Bool, is_paused : Bool = false) : Void
      if lbl = @status_label
        icon = is_attached ? (is_paused ? "⏸ " : "▶ ") : "○ "
        lbl.text = "#{icon}#{status_text}"
      end

      @btn_attach.try(&.text = is_attached ? "Detach" : "Attach")
      @btn_continue.try(&.disabled = !is_attached || !is_paused)
      @btn_pause.try(&.disabled = !is_attached || is_paused)
      @btn_step_over.try(&.disabled = !is_attached || !is_paused)
      @btn_step_in.try(&.disabled = !is_attached || !is_paused)
      @btn_step_out.try(&.disabled = !is_attached || !is_paused)
      @btn_step_asm.try(&.disabled = !is_attached || !is_paused)
      @btn_trace_write.try(&.disabled = !is_attached || !is_paused)
      @btn_trace_rw.try(&.disabled = !is_attached || !is_paused)
      @btn_refresh_vars.try(&.disabled = !is_attached || !is_paused)
      @btn_mem_read.try(&.disabled = !is_attached || !is_paused)
    end

    # Updates the multiplayer role badge
    def update_role(role : String, pid : Int64) : Void
      @role_name = role
      @target_pid = pid
      @role_badge.try(&.text = "[#{role.upcase} - PID: #{pid}]")
    end

    # Populates call stack frames tree with module boundary badges
    def update_stack_frames(frames : Array(Debugger::StackFrame)) : Void
      tree = @stack_tree
      return unless tree

      tree.clear
      root = tree.create_item
      return unless root

      frames.each do |frame|
        item = tree.create_item(root)
        next unless item

        badge = if ctx = frame.context
                  case ctx.domain
                  when .game?   then "[Game] "
                  when .addon?  then "[Addon:#{ctx.addon_name}] "
                  when .plugin? then "[Plugin] "
                  when .bridge? then "[Bridge] "
                  else               "[Engine] "
                  end
                elsif frame.file.includes?(".cr") || frame.function.includes?("#")
                  "[Game] "
                elsif frame.function.includes?("godot_") || frame.function.includes?("GDExtension")
                  "[Bridge] "
                else
                  "[Engine] "
                end

        text = "#{badge}##{frame.index} #{frame.function}"
        if !frame.file.empty? && frame.line > 0
          text += " at #{File.basename(frame.file)}:#{frame.line}"
        elsif !frame.address.empty?
          text += " (#{frame.address})"
        end

        item.set_text(0_i64, text)
        item.call("set_metadata", 0, "#{frame.file}::#{frame.line}::#{frame.address}")
      end
    end

    # Populates active breakpoints table with resolved live addresses and hit counts
    def update_breakpoints(bps : Array(Debugger::BreakpointInfo)) : Void
      tree = @breakpoints_tree
      return unless tree

      tree.clear
      root = tree.create_item
      return unless root

      bps.sort_by(&.id).each do |bp|
        item = tree.create_item(root)
        next unless item
        loc_str = "#{File.basename(bp.file)}:#{bp.line}"
        addr_str = if bp.resolved && bp.address > 0_u64
                     extra = bp.addresses.size > 1 ? " (+#{bp.addresses.size - 1})" : ""
                     "0x#{bp.address.to_s(16)}#{extra}"
                   else
                     "Queued"
                   end
        state_str = "#{bp.resolved ? "Resolved" : "Pending"} (hits: #{bp.hit_count})"
        item.set_text(0_i64, loc_str)
        item.set_text(1_i64, addr_str)
        item.set_text(2_i64, state_str)
      end
    end

    # Populates hierarchical variables tree (parameters, locals, and expanded `self.@ivar` children)
    def update_variables(vars : Array(Debugger::VariableInfo)) : Void
      tree = @variables_tree
      return unless tree

      tree.clear
      root = tree.create_item
      return unless root

      vars.each do |v|
        populate_variable_item(tree, root, v, expand_children: v.name == "self")
      end
    end

    private def populate_variable_item(
      tree : Tree,
      parent : TreeItem,
      v : Debugger::VariableInfo,
      expand_children : Bool = false,
    ) : Void
      item = tree.create_item(parent)
      return unless item

      addr_str = v.address > 0_u64 ? "0x#{v.address.to_s(16)}" : "-"
      item.set_text(0_i64, v.name)
      item.set_text(1_i64, v.type_name)
      item.set_text(2_i64, v.value)
      item.set_text(3_i64, addr_str)
      item.call("set_metadata", 0, "#{v.name}::#{addr_str}")

      if !v.children.empty?
        v.children.each do |child|
          populate_variable_item(tree, item, child, expand_children: false)
        end
        item.collapsed = !expand_children
      end
    end

    # Updates active hardware watchpoints & non-stopping tracepoints table
    def update_watches(watches : Array(Debugger::WatchedVariable)) : Void
      tree = @active_watches_tree
      return unless tree

      tree.clear
      root = tree.create_item
      return unless root

      watches.sort_by(&.id).each do |w|
        item = tree.create_item(root)
        next unless item
        addr_s = w.address > 0_u64 ? "0x#{w.address.to_s(16)}" : "-"
        item.set_text(0_i64, w.id.to_s)
        item.set_text(1_i64, "#{w.name} (#{w.type_name})")
        item.set_text(2_i64, w.mode.to_s)
        item.set_text(3_i64, addr_s)
        item.set_text(4_i64, "hits=#{w.hit_count} | val=#{w.last_value}")
        item.call("set_metadata", 0, w.id.to_s)
      end
    end

    # Appends a live variable mutation / tracepoint sample to the Variable Trace timeline
    def append_trace_event(ev : Debugger::VariableTraceEvent) : Void
      tree = @trace_history_tree
      return unless tree

      root = tree.get_root
      root = tree.create_item unless root && !root.pointer.null?
      return unless root

      item = tree.create_item(root)
      return unless item
      item.set_text(0_i64, ev.seq.to_s)
      item.set_text(1_i64, "#{ev.name} (#{ev.type_name})")
      item.set_text(2_i64, ev.old_value)
      item.set_text(3_i64, ev.new_value)
      item.set_text(4_i64, ev.location_label)
      item.set_text(5_i64, ev.trigger)
    end

    def clear_trace_events : Void
      @trace_history_tree.try(&.clear)
    end

    # Updates `.cr` source context view
    def update_source_context(source_text : String) : Void
      if log = @source_log
        log.clear
        log.append_text(source_text)
      end
    end

    # Updates decompiled pseudo-C text in decompiler view
    def update_decompiled_code(code : String) : Void
      if log = @decompiler_log
        log.clear
        log.append_text(code)
      end
    end

    # Updates disassembly text in disassembly view
    def update_disassembly(asm_text : String) : Void
      if log = @disasm_log
        log.clear
        log.append_text(asm_text)
      end
    end

    # Updates hex memory dump view
    def update_memory_hex(hex_text : String, addr_expr : String = "") : Void
      if !addr_expr.empty?
        @mem_addr_input.try do |inp|
          inp.text = addr_expr if inp.text.strip.empty?
        end
      end
      if log = @memory_log
        log.clear
        log.append_text(hex_text)
      end
    end

    # Updates CPU registers table with changed-value `*` markers
    def update_registers(regs : Hash(String, UInt64)) : Void
      tree = @registers_tree
      return unless tree

      tree.clear
      root = tree.create_item
      return unless root

      regs.each do |name, val|
        item = tree.create_item(root)
        next unless item
        changed = @prev_registers.has_key?(name) && @prev_registers[name] != val
        suffix = changed ? " *" : ""
        item.set_text(0_i64, name.upcase)
        item.set_text(1_i64, "0x#{val.to_s(16)}#{suffix}")
      end

      @prev_registers = regs.dup
    end

    private def build_ui : Void
      # -----------------------------------------------------------------------
      # Top Toolbar
      # -----------------------------------------------------------------------
      toolbar = Godot.create(Godot::HBoxContainer)
      return unless toolbar
      toolbar.name = "DebuggerToolbar"
      toolbar.call("add_theme_constant_override", "separation", 6)
      add_child(toolbar)

      badge = Godot.create(Godot::Label)
      if badge
        badge.name = "RoleBadge"
        badge.text = "[#{@role_name.upcase}]"
        toolbar.add_child(badge)
        @role_badge = badge
      end

      status = Godot.create(Godot::Label)
      if status
        status.name = "StatusLabel"
        status.text = "○ Detached"
        toolbar.add_child(status)
        @status_label = status
      end

      sep0 = Godot.create(Godot::VSeparator)
      toolbar.add_child(sep0) if sep0

      chk_auto = Godot.create(Godot::CheckBox)
      if chk_auto
        chk_auto.name = "AutoAttachCheck"
        chk_auto.text = "Auto-Attach"
        chk_auto.button_pressed = true
        chk_auto.tooltip_text = "Automatically attach radare2 before _ready() when .cr breakpoints or watches are set (manual Attach always works on demand)."
        chk_auto.toggled.connect do |val|
          if cb = @on_auto_attach_toggle_callback
            cb.call(val)
          end
        end
        toolbar.add_child(chk_auto)
        @chk_auto_attach = chk_auto
      end

      btn_att = Godot.create(Godot::Button)
      if btn_att
        btn_att.name = "AttachButton"
        btn_att.text = "Attach"
        btn_att.pressed.connect do
          if cb = @on_attach_request
            cb.call
          end
        end
        toolbar.add_child(btn_att)
        @btn_attach = btn_att
      end

      sep1 = Godot.create(Godot::VSeparator)
      toolbar.add_child(sep1) if sep1

      btn_cont = Godot.create(Godot::Button)
      if btn_cont
        btn_cont.name = "ContinueButton"
        btn_cont.text = "Continue (F5)"
        btn_cont.tooltip_text = "Resume target execution (dc)"
        btn_cont.pressed.connect { @driver.try(&.continue_exec) }
        toolbar.add_child(btn_cont)
        @btn_continue = btn_cont
      end

      btn_p = Godot.create(Godot::Button)
      if btn_p
        btn_p.name = "PauseButton"
        btn_p.text = "Pause"
        btn_p.tooltip_text = "Interrupt target execution via debug break"
        btn_p.pressed.connect { @driver.try(&.interrupt_exec) }
        toolbar.add_child(btn_p)
        @btn_pause = btn_p
      end

      btn_so = Godot.create(Godot::Button)
      if btn_so
        btn_so.name = "StepOverButton"
        btn_so.text = "Step Over (F10)"
        btn_so.pressed.connect { @driver.try(&.step_over) }
        toolbar.add_child(btn_so)
        @btn_step_over = btn_so
      end

      btn_si = Godot.create(Godot::Button)
      if btn_si
        btn_si.name = "StepInButton"
        btn_si.text = "Step In (F11)"
        btn_si.pressed.connect { @driver.try(&.step_into) }
        toolbar.add_child(btn_si)
        @btn_step_in = btn_si
      end

      btn_sou = Godot.create(Godot::Button)
      if btn_sou
        btn_sou.name = "StepOutButton"
        btn_sou.text = "Step Out"
        btn_sou.pressed.connect { @driver.try(&.step_out) }
        toolbar.add_child(btn_sou)
        @btn_step_out = btn_sou
      end

      btn_sasm = Godot.create(Godot::Button)
      if btn_sasm
        btn_sasm.name = "StepAsmButton"
        btn_sasm.text = "Step Asm"
        btn_sasm.tooltip_text = "Step single CPU instruction (ds)"
        btn_sasm.pressed.connect { @driver.try(&.step_instruction) }
        toolbar.add_child(btn_sasm)
        @btn_step_asm = btn_sasm
      end

      sep2 = Godot.create(Godot::VSeparator)
      toolbar.add_child(sep2) if sep2

      chk = Godot.create(Godot::CheckBox)
      if chk
        chk.name = "LockstepCheck"
        chk.text = "Lockstep Peers"
        chk.button_pressed = true
        chk.tooltip_text = "When this instance breaks, automatically pause all other multiplayer peers."
        chk.toggled.connect do |val|
          @lockstep_enabled = val
          if cb = @on_lockstep_toggle_callback
            cb.call(val)
          end
        end
        toolbar.add_child(chk)
        @chk_lockstep = chk
      end

      # -----------------------------------------------------------------------
      # Main Area Split (Left: Stack + Breakpoints, Center: SubTabs, Right: Registers)
      # -----------------------------------------------------------------------
      main_split = Godot.create(Godot::HSplitContainer)
      return unless main_split
      main_split.name = "MainDebuggerSplit"
      main_split.call("set_h_size_flags", 3)
      main_split.call("set_v_size_flags", 3)
      add_child(main_split)

      # Left Column: VSplitContainer (Call Stack Frames + Active Breakpoints)
      left_split = Godot.create(Godot::VSplitContainer)
      if left_split
        left_split.name = "LeftStackAndBreakpoints"
        left_split.call("set_custom_minimum_size", Vector2.new(340.0_f32, 120.0_f32))
        left_split.call("set_v_size_flags", 3)
        main_split.add_child(left_split)

        stack_box = Godot.create(Godot::VBoxContainer)
        if stack_box
          stack_box.call("set_v_size_flags", 3)
          left_split.add_child(stack_box)

          lbl_stack = Godot.create(Godot::Label)
          if lbl_stack
            lbl_stack.text = "Call Stack Frames"
            stack_box.add_child(lbl_stack)
          end

          tree = Godot.create(Godot::Tree)
          if tree
            tree.name = "CallStackTree"
            tree.call("set_h_size_flags", 3)
            tree.call("set_v_size_flags", 3)
            tree.hide_root = true
            tree.item_selected.connect { on_tree_item_selected }
            stack_box.add_child(tree)
            @stack_tree = tree
          end
        end

        bp_box = Godot.create(Godot::VBoxContainer)
        if bp_box
          bp_box.call("set_v_size_flags", 3)
          left_split.add_child(bp_box)

          lbl_bps = Godot.create(Godot::Label)
          if lbl_bps
            lbl_bps.text = "Native Breakpoints"
            bp_box.add_child(lbl_bps)
          end

          bp_tree = Godot.create(Godot::Tree)
          if bp_tree
            bp_tree.name = "BreakpointsTree"
            bp_tree.call("set_columns", 3_i64)
            bp_tree.call("set_column_title", 0, "Location")
            bp_tree.call("set_column_title", 1, "Address")
            bp_tree.call("set_column_title", 2, "Status")
            bp_tree.call("set_column_expand_ratio", 0, 3_i64)
            bp_tree.call("set_column_expand_ratio", 1, 2_i64)
            bp_tree.call("set_column_expand_ratio", 2, 2_i64)
            bp_tree.call("set_column_titles_visible", true)
            bp_tree.call("set_h_size_flags", 3)
            bp_tree.call("set_v_size_flags", 3)
            bp_tree.hide_root = true
            bp_box.add_child(bp_tree)
            @breakpoints_tree = bp_tree
          end
        end
      end

      # Right Split: Center SubTabs & Right CPU Registers
      right_split = Godot.create(Godot::HSplitContainer)
      if right_split
        right_split.name = "CenterAndRegistersSplit"
        right_split.call("set_h_size_flags", 3)
        right_split.call("set_v_size_flags", 3)
        main_split.add_child(right_split)

        center_box = Godot.create(Godot::VBoxContainer)
        if center_box
          center_box.call("set_h_size_flags", 3)
          center_box.call("set_v_size_flags", 3)
          right_split.add_child(center_box)

          tab_c = Godot.create(Godot::TabContainer)
          if tab_c
            tab_c.name = "DebuggerSubTabs"
            tab_c.call("set_h_size_flags", 3)
            tab_c.call("set_v_size_flags", 3)
            center_box.add_child(tab_c)
            @tab_container = tab_c

            build_variables_tab(tab_c)
            build_variable_trace_tab(tab_c)
            build_source_tab(tab_c)
            build_decompiler_tab(tab_c)
            build_disassembly_tab(tab_c)
            build_memory_tab(tab_c)
            build_console_tab(tab_c)
          end
        end

        # Right Column: CPU Registers
        reg_box = Godot.create(Godot::VBoxContainer)
        if reg_box
          reg_box.call("set_custom_minimum_size", Vector2.new(200.0_f32, 100.0_f32))
          reg_box.call("set_v_size_flags", 3)
          right_split.add_child(reg_box)

          lbl_regs = Godot.create(Godot::Label)
          if lbl_regs
            lbl_regs.text = "CPU Registers"
            reg_box.add_child(lbl_regs)
          end

          reg_tree = Godot.create(Godot::Tree)
          if reg_tree
            reg_tree.name = "RegistersTree"
            reg_tree.call("set_columns", 2_i64)
            reg_tree.call("set_column_title", 0, "Register")
            reg_tree.call("set_column_title", 1, "Value")
            reg_tree.call("set_column_titles_visible", true)
            reg_tree.call("set_h_size_flags", 3)
            reg_tree.call("set_v_size_flags", 3)
            reg_tree.hide_root = true
            reg_box.add_child(reg_tree)
            @registers_tree = reg_tree
          end
        end
      end
    end

    private def build_variables_tab(tab_c : TabContainer) : Void
      v_box = Godot.create(Godot::VBoxContainer)
      return unless v_box
      v_box.name = "Variables"
      v_box.call("set_h_size_flags", 3)
      v_box.call("set_v_size_flags", 3)
      tab_c.add_child(v_box)

      w_bar = Godot.create(Godot::HBoxContainer)
      if w_bar
        w_bar.call("set_h_size_flags", 3)
        v_box.add_child(w_bar)

        w_in = Godot.create(Godot::LineEdit)
        if w_in
          w_in.name = "WatchVarInput"
          w_in.call("set_h_size_flags", 3)
          w_in.placeholder_text = "Variable, @ivar, or 0xaddr (e.g. @hp, damage)..."
          w_bar.add_child(w_in)
          @watch_var_input = w_in
        end

        btn_w = Godot.create(Godot::Button)
        if btn_w
          btn_w.name = "TraceWriteWatchButton"
          btn_w.text = "Break on Write (dbw)"
          btn_w.tooltip_text = "Arm hardware write watchpoint at variable memory address"
          btn_w.pressed.connect { submit_watch_request(Debugger::WatchMode::Write) }
          w_bar.add_child(btn_w)
          @btn_trace_write = btn_w
        end

        btn_rw = Godot.create(Godot::Button)
        if btn_rw
          btn_rw.name = "TraceReadWriteButton"
          btn_rw.text = "Break on R/W"
          btn_rw.pressed.connect { submit_watch_request(Debugger::WatchMode::ReadWrite) }
          w_bar.add_child(btn_rw)
          @btn_trace_rw = btn_rw
        end

        btn_expr = Godot.create(Godot::Button)
        if btn_expr
          btn_expr.name = "AddWatchExprButton"
          btn_expr.text = "Watch Value"
          btn_expr.pressed.connect { submit_watch_request(Debugger::WatchMode::TraceLog) }
          w_bar.add_child(btn_expr)
          @btn_add_watch = btn_expr
        end

        btn_ref = Godot.create(Godot::Button)
        if btn_ref
          btn_ref.name = "RefreshVarsButton"
          btn_ref.text = "Refresh"
          btn_ref.pressed.connect { @driver.try(&.request_variables) }
          w_bar.add_child(btn_ref)
          @btn_refresh_vars = btn_ref
        end
      end

      v_tree = Godot.create(Godot::Tree)
      if v_tree
        v_tree.name = "VariablesTree"
        v_tree.call("set_columns", 4_i64)
        v_tree.call("set_column_title", 0, "Name")
        v_tree.call("set_column_title", 1, "Type")
        v_tree.call("set_column_title", 2, "Value")
        v_tree.call("set_column_title", 3, "Address")
        v_tree.call("set_column_expand_ratio", 0, 2_i64)
        v_tree.call("set_column_expand_ratio", 1, 2_i64)
        v_tree.call("set_column_expand_ratio", 2, 3_i64)
        v_tree.call("set_column_expand_ratio", 3, 2_i64)
        v_tree.call("set_column_titles_visible", true)
        v_tree.call("set_h_size_flags", 3)
        v_tree.call("set_v_size_flags", 3)
        v_tree.hide_root = true
        v_tree.item_selected.connect { on_variable_item_selected }
        v_box.add_child(v_tree)
        @variables_tree = v_tree
      end
    end

    private def build_variable_trace_tab(tab_c : TabContainer) : Void
      t_box = Godot.create(Godot::VBoxContainer)
      return unless t_box
      t_box.name = "Variable Trace"
      t_box.call("set_h_size_flags", 3)
      t_box.call("set_v_size_flags", 3)
      tab_c.add_child(t_box)

      tp_bar = Godot.create(Godot::HBoxContainer)
      if tp_bar
        tp_bar.call("set_h_size_flags", 3)
        t_box.add_child(tp_bar)

        f_in = Godot.create(Godot::LineEdit)
        if f_in
          f_in.name = "TracepointFileInput"
          f_in.call("set_h_size_flags", 3)
          f_in.placeholder_text = "file.cr:line"
          tp_bar.add_child(f_in)
          @tp_file_input = f_in
        end

        vars_in = Godot.create(Godot::LineEdit)
        if vars_in
          vars_in.name = "TracepointVarsInput"
          vars_in.call("set_h_size_flags", 3)
          vars_in.placeholder_text = "Variables (e.g. @hp, @combo)"
          tp_bar.add_child(vars_in)
          @tp_vars_input = vars_in
        end

        btn_tp = Godot.create(Godot::Button)
        if btn_tp
          btn_tp.name = "AddTracepointButton"
          btn_tp.text = "Add Tracepoint"
          btn_tp.pressed.connect { submit_tracepoint_request }
          tp_bar.add_child(btn_tp)
          @btn_add_tp = btn_tp
        end

        btn_rm = Godot.create(Godot::Button)
        if btn_rm
          btn_rm.name = "RemoveWatchButton"
          btn_rm.text = "Remove Watch"
          btn_rm.pressed.connect { submit_remove_selected_watch }
          tp_bar.add_child(btn_rm)
          @btn_remove_watch = btn_rm
        end

        btn_clr = Godot.create(Godot::Button)
        if btn_clr
          btn_clr.name = "ClearTraceButton"
          btn_clr.text = "Clear History"
          btn_clr.pressed.connect do
            if cb = @on_clear_trace_request
              cb.call
            else
              clear_trace_events
            end
          end
          tp_bar.add_child(btn_clr)
          @btn_clear_trace = btn_clr
        end
      end

      split = Godot.create(Godot::VSplitContainer)
      if split
        split.call("set_h_size_flags", 3)
        split.call("set_v_size_flags", 3)
        t_box.add_child(split)

        aw_tree = Godot.create(Godot::Tree)
        if aw_tree
          aw_tree.name = "ActiveWatchesTree"
          aw_tree.call("set_custom_minimum_size", Vector2.new(100.0_f32, 70.0_f32))
          aw_tree.call("set_columns", 5_i64)
          aw_tree.call("set_column_title", 0, "ID")
          aw_tree.call("set_column_title", 1, "Target")
          aw_tree.call("set_column_title", 2, "Mode")
          aw_tree.call("set_column_title", 3, "Address")
          aw_tree.call("set_column_title", 4, "Telemetry")
          aw_tree.call("set_column_titles_visible", true)
          aw_tree.call("set_h_size_flags", 3)
          aw_tree.call("set_v_size_flags", 3)
          aw_tree.hide_root = true
          split.add_child(aw_tree)
          @active_watches_tree = aw_tree
        end

        th_tree = Godot.create(Godot::Tree)
        if th_tree
          th_tree.name = "TraceHistoryTree"
          th_tree.call("set_columns", 6_i64)
          th_tree.call("set_column_title", 0, "#")
          th_tree.call("set_column_title", 1, "Variable")
          th_tree.call("set_column_title", 2, "Old Value")
          th_tree.call("set_column_title", 3, "New Value")
          th_tree.call("set_column_title", 4, "Location")
          th_tree.call("set_column_title", 5, "Trigger")
          th_tree.call("set_column_titles_visible", true)
          th_tree.call("set_h_size_flags", 3)
          th_tree.call("set_v_size_flags", 3)
          th_tree.hide_root = true
          split.add_child(th_tree)
          @trace_history_tree = th_tree
        end
      end
    end

    private def build_source_tab(tab_c : TabContainer) : Void
      s_box = Godot.create(Godot::VBoxContainer)
      return unless s_box
      s_box.name = "Source"
      s_box.call("set_h_size_flags", 3)
      s_box.call("set_v_size_flags", 3)
      tab_c.add_child(s_box)

      s_log = Godot.create(Godot::RichTextLabel)
      if s_log
        s_log.name = "SourceContextLog"
        s_log.call("set_h_size_flags", 3)
        s_log.call("set_v_size_flags", 3)
        s_log.call("set_selection_enabled", true)
        s_box.add_child(s_log)
        @source_log = s_log
      end
    end

    private def build_decompiler_tab(tab_c : TabContainer) : Void
      d_box = Godot.create(Godot::VBoxContainer)
      return unless d_box
      d_box.name = "Decompiler (pdc)"
      d_box.call("set_h_size_flags", 3)
      d_box.call("set_v_size_flags", 3)
      tab_c.add_child(d_box)

      d_log = Godot.create(Godot::RichTextLabel)
      if d_log
        d_log.name = "DecompilerLog"
        d_log.call("set_h_size_flags", 3)
        d_log.call("set_v_size_flags", 3)
        d_log.call("set_selection_enabled", true)
        d_box.add_child(d_log)
        @decompiler_log = d_log
      end
    end

    private def build_disassembly_tab(tab_c : TabContainer) : Void
      a_box = Godot.create(Godot::VBoxContainer)
      return unless a_box
      a_box.name = "Disassembly (pdf)"
      a_box.call("set_h_size_flags", 3)
      a_box.call("set_v_size_flags", 3)
      tab_c.add_child(a_box)

      a_log = Godot.create(Godot::RichTextLabel)
      if a_log
        a_log.name = "DisassemblyLog"
        a_log.call("set_h_size_flags", 3)
        a_log.call("set_v_size_flags", 3)
        a_log.call("set_selection_enabled", true)
        a_box.add_child(a_log)
        @disasm_log = a_log
      end
    end

    private def build_memory_tab(tab_c : TabContainer) : Void
      m_box = Godot.create(Godot::VBoxContainer)
      return unless m_box
      m_box.name = "Memory (px)"
      m_box.call("set_h_size_flags", 3)
      m_box.call("set_v_size_flags", 3)
      tab_c.add_child(m_box)

      m_bar = Godot.create(Godot::HBoxContainer)
      if m_bar
        m_bar.call("set_h_size_flags", 3)
        m_box.add_child(m_bar)

        m_in = Godot.create(Godot::LineEdit)
        if m_in
          m_in.name = "MemoryAddressInput"
          m_in.call("set_h_size_flags", 3)
          m_in.placeholder_text = "Address or register (e.g. rsp, rcx, 0x...)"
          m_in.text_submitted.connect { |_| submit_memory_read }
          m_bar.add_child(m_in)
          @mem_addr_input = m_in
        end

        btn_m = Godot.create(Godot::Button)
        if btn_m
          btn_m.name = "MemoryReadButton"
          btn_m.text = "Inspect Memory"
          btn_m.pressed.connect { submit_memory_read }
          m_bar.add_child(btn_m)
          @btn_mem_read = btn_m
        end
      end

      m_log = Godot.create(Godot::RichTextLabel)
      if m_log
        m_log.name = "MemoryHexLog"
        m_log.call("set_h_size_flags", 3)
        m_log.call("set_v_size_flags", 3)
        m_log.call("set_selection_enabled", true)
        m_box.add_child(m_log)
        @memory_log = m_log
      end
    end

    private def build_console_tab(tab_c : TabContainer) : Void
      c_box = Godot.create(Godot::VBoxContainer)
      return unless c_box
      c_box.name = "Console"
      c_box.call("set_h_size_flags", 3)
      c_box.call("set_v_size_flags", 3)
      tab_c.add_child(c_box)

      log = Godot.create(Godot::RichTextLabel)
      if log
        log.name = "ConsoleLog"
        log.call("set_h_size_flags", 3)
        log.call("set_v_size_flags", 3)
        log.call("set_scroll_follow", true)
        log.call("set_selection_enabled", true)
        c_box.add_child(log)
        @console_log = log
      end

      input_bar = Godot.create(Godot::HBoxContainer)
      if input_bar
        input_bar.call("set_h_size_flags", 3)
        c_box.add_child(input_bar)

        cmd_line = Godot.create(Godot::LineEdit)
        if cmd_line
          cmd_line.name = "CommandInput"
          cmd_line.call("set_h_size_flags", 3)
          cmd_line.placeholder_text = "Enter radare2 command (e.g. 'drj', 'pdc', 'pdf', 'dbj')..."
          cmd_line.text_submitted.connect { |_| submit_current_command }
          input_bar.add_child(cmd_line)
          @command_input = cmd_line
        end

        btn_send = Godot.create(Godot::Button)
        if btn_send
          btn_send.name = "ExecuteCommandButton"
          btn_send.text = "Execute"
          btn_send.pressed.connect { submit_current_command }
          input_bar.add_child(btn_send)
          @btn_exec_cmd = btn_send
        end
      end
    end

    private def on_variable_item_selected : Void
      tree = @variables_tree
      return unless tree
      sel = tree.get_selected
      return unless sel
      vname = sel.get_text(0_i64).strip
      return if vname.empty? || vname.starts_with?("[")
      @watch_var_input.try(&.text = vname)
    end

    private def submit_watch_request(mode : Debugger::WatchMode) : Void
      target = @watch_var_input.try(&.text.strip) || ""
      if target.empty?
        if sel = @variables_tree.try(&.get_selected)
          target = sel.get_text(0_i64).strip
        end
      end
      return if target.empty?

      if cb = @on_watch_request
        cb.call(target, mode)
      elsif drv = @driver
        drv.watch_variable(target, mode)
        update_watches(drv.tracer.watches.values)
      end
    end

    private def submit_tracepoint_request : Void
      raw_loc = @tp_file_input.try(&.text.strip) || ""
      return if raw_loc.empty?
      r_idx = raw_loc.rindex(':')
      return unless r_idx
      file = raw_loc[0...r_idx].strip
      ln = raw_loc[(r_idx + 1)..].to_i? || 0
      return if file.empty? || ln <= 0

      raw_vars = @tp_vars_input.try(&.text.strip) || ""
      vars = raw_vars.split(',').map(&.strip).reject(&.empty?)
      vars << "self" if vars.empty?

      if cb = @on_tracepoint_request
        cb.call(file, ln, vars)
      elsif drv = @driver
        drv.add_line_tracepoint(file, ln, vars)
        update_watches(drv.tracer.watches.values)
      end
    end

    private def submit_remove_selected_watch : Void
      sel = @active_watches_tree.try(&.get_selected)
      return unless sel
      id = sel.get_text(0_i64).to_i? || 0
      return if id <= 0

      if cb = @on_remove_watch_request
        cb.call(id)
      elsif drv = @driver
        drv.remove_watch(id)
        update_watches(drv.tracer.watches.values)
      end
    end

    private def submit_memory_read : Void
      addr = @mem_addr_input.try(&.text.strip) || "rsp"
      addr = "rsp" if addr.empty?
      if cb = @on_memory_read_request
        cb.call(addr)
      elsif drv = @driver
        update_memory_hex(drv.read_memory_hex(addr, 128), addr)
      end
    end

    private def submit_current_command : Void
      line = @command_input
      return unless line

      cmd = line.text.strip
      return if cmd.empty?

      append_console("[r2] #{cmd}\n")
      line.text = ""

      if cb = @on_command_callback
        cb.call(cmd)
      elsif driver = @driver
        driver.send_command(cmd)
      end
    end

    private def on_tree_item_selected : Void
      tree = @stack_tree
      return unless tree

      selected = tree.get_selected
      return unless selected

      meta = selected.call_str("get_metadata", 0)
      if !meta.empty? && meta.includes?("::")
        parts = meta.split("::")
        file = parts[0]
        line_num = parts[1]?.try(&.to_i32?) || 0
        addr_str = parts[2]? || ""
        frame = Debugger::StackFrame.new(0, selected.get_text(0_i64), file, line_num, addr_str)
        if cb = @on_frame_select_callback
          cb.call(frame)
        end
      end
    end
  end
end
