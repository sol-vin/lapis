# =============================================================================
# LibGodot - Crystal Editor Debugger Plugin
# =============================================================================
# Native EditorDebuggerPlugin registered into Godot's ClassDB.
# Captures breakpoints set in Godot's Script Editor gutter, performs a pre-`_ready`
# startup handshake with child game instances, attaches radare2 sessions with
# relocated PDB/DWARF breakpoints and hardware variable watchpoints, manages
# multi-session tabs for multiplayer, and enforces lockstep pause/continue.

require "json"
require "../../lapis"
require "./session_controller"

module Godot
  @[Tool]
  node CrystalDebuggerPlugin < EditorDebuggerPlugin do
    property auto_attach : Bool = false
    property r2_path : String = "r2"
  end

  class CrystalDebuggerPlugin
    @@instance : CrystalDebuggerPlugin? = nil

    getter sessions : Hash(Int32, DebuggerSessionController) = Hash(Int32, DebuggerSessionController).new
    getter active_breakpoints : Hash(String, Set(Int32)) = Hash(String, Set(Int32)).new
    @handled_handshake_pids : Set(Int64) = Set(Int64).new
    @handshake_poll_counter : Int32 = 0
    @manifest_refresh_counter : Int32 = 0
    @breakpoints_explicitly_cleared : Bool = false
    @cached_script_cache_sig : Tuple(Int64, Int64)? = nil
    @cached_script_cache_bps : Hash(String, Set(Int32)) = Hash(String, Set(Int32)).new

    godot_initialize do
      @@instance = self
      if !Godot::EditorInterface.singleton_ptr.null?
        @auto_attach = resolve_editor_auto_attach_default
        configure_editor_native_debug_window_mode
        write_session_handshake_manifest
      end

      cleanup_proc = -> {
        if inst = @@instance
          @@instance = nil
          inst.cleanup rescue nil
        end
      }
      CrystalIntegrationPlugin.on_cleanup = cleanup_proc
      CrystalIntegrationPlugin.on_poll = -> {
        if inst = @@instance
          inst.poll
        end
      }
      Bridge.set_debugger_cleanup(cleanup_proc)
    end

    def self.instance : CrystalDebuggerPlugin?
      @@instance
    end

    def set_auto_attach(enabled : Bool) : Void
      @auto_attach = enabled
      @sessions.each_value do |ctrl|
        ctrl.tab.try(&.set_auto_attach_checked(enabled))
      end
      write_session_handshake_manifest
    end

    # Virtual method check for GDExtension dispatch
    def self._godot_has_virtual_method(method_name : String) : Bool
      norm = method_name.starts_with?('_') ? method_name : "_#{method_name}"
      case norm
      when "_capture", "_has_capture", "_setup_session",
           "_breakpoints_cleared_in_tree", "_breakpoint_set_in_tree", "_goto_script_line"
        true
      else
        false
      end
    end

    # Dispatches virtual method calls from Godot engine
    def _godot_call_virtual_with_data(method_name : String, args : Void**, ret : Void*) : Void
      norm = method_name.starts_with?('_') ? method_name : "_#{method_name}"
      case norm
      when "_has_capture"
        return if ret.null? || args.null? || args[0].null?
        cap = Bridge.arg_to_string(args[0])
        ret.as(UInt8*).value = (cap == "crystal_debugger" || cap == "lapis" || cap == "godot") ? 1_u8 : 0_u8
      when "_capture"
        return if ret.null? || args.null?
        msg = Bridge.arg_to_string(args[0])
        sess_id = args[2].as(Int32*).value
        handled = handle_capture(msg, sess_id)
        ret.as(UInt8*).value = handled ? 1_u8 : 0_u8
      when "_setup_session"
        return if args.null? || args[0].null?
        sess_id = args[0].as(Int32*).value
        sync_editor_breakpoints rescue nil
        setup_session_controller(sess_id)
      when "_breakpoint_set_in_tree"
        return if args.null?
        script_ptr = Bridge.ref_get_object(args[0])
        if script_ptr.null? && !args[0].null?
          script_ptr = args[0].as(Void**).value rescue Pointer(Void).null
        end
        line = args[1].as(Int32*).value
        enabled = args[2].as(UInt8*).value != 0_u8
        if !script_ptr.null?
          script = Godot::Script.new(script_ptr)
          path = script.call_str("get_path") rescue ""
          handle_breakpoint_toggle(path, line, enabled) unless path.empty?
        end
        sync_editor_breakpoints rescue nil
      when "_breakpoints_cleared_in_tree"
        handle_breakpoints_cleared
      when "_goto_script_line"
        return if args.null?
        script_ptr = Bridge.ref_get_object(args[0])
        if script_ptr.null? && !args[0].null?
          script_ptr = args[0].as(Void**).value rescue Pointer(Void).null
        end
        line = args[1].as(Int32*).value
        if !script_ptr.null?
          script = Godot::Script.new(script_ptr)
          path = script.call_str("get_path") rescue ""
          Godot.log_debug("Debugger", "[CrystalDebuggerPlugin] Navigated to script: #{path}:#{line}")
        end
      end
    end

    # Called whenever Godot creates a new debug session (e.g. Session 0 for Server, Session 1 for Client)
    def setup_session_controller(session_id : Int32, explicit_session : EditorDebuggerSession? = nil) : DebuggerSessionController?
      sync_editor_breakpoints rescue nil
      write_session_handshake_manifest

      session = explicit_session || (get_session(session_id.to_i64) rescue nil)
      return nil unless session && !session.pointer.null?

      proj_dir = resolve_project_dir
      controller = DebuggerSessionController.new(session_id, session, @r2_path, project_dir: proj_dir)
      controller.create_and_add_tab
      controller.tab.try(&.set_auto_attach_checked(@auto_attach))

      controller.on_auto_attach_changed = ->(enabled : Bool) {
        set_auto_attach(enabled)
      }

      # Setup lockstep multiplayer callback
      controller.on_lockstep_signal = ->(origin_id : Int32, is_paused : Bool) {
        broadcast_lockstep(origin_id, is_paused)
      }

      # Push existing project breakpoints to this new session
      @active_breakpoints.each do |file, lines|
        lines.each do |line|
          controller.set_breakpoint(file, line)
        end
      end

      session.connect("started") do |_args|
        sync_editor_breakpoints rescue nil
        write_session_handshake_manifest
      end rescue nil

      # Hook session stopped signal to clean up
      session.connect("stopped") do |_args|
        if ctrl = @sessions[session_id]?
          if old_pid = ctrl.target_pid
            @handled_handshake_pids.delete(old_pid)
            delete_handshake_files_for_pid(old_pid)
          end
          ctrl.detach
        end
      end rescue nil

      @sessions[session_id] = controller
      Godot.log_debug("Debugger", "[CrystalDebuggerPlugin] Initialized radare2 Debugger Session #{session_id}")
      controller
    end

    # Directly registers a controller into plugin (ideal for headless specs, multi-peer tests, & mocks)
    def register_session_controller(controller : DebuggerSessionController) : Void
      sid = controller.session_id
      controller.on_lockstep_signal = ->(origin_id : Int32, is_paused : Bool) {
        broadcast_lockstep(origin_id, is_paused)
      }
      @active_breakpoints.each do |file, lines|
        lines.each do |line|
          controller.set_breakpoint(file, line)
        end
      end
      @sessions[sid] = controller
    end

    # Broadcasts lockstep pause or resume across all peer sessions
    def broadcast_lockstep(origin_id : Int32, is_paused : Bool) : Void
      @sessions.each do |sid, peer_ctrl|
        next if sid == origin_id
        if is_paused
          peer_ctrl.lockstep_pause
        else
          peer_ctrl.lockstep_resume
        end
      end
    end

    def broadcast_lockstep_pause(origin_id : Int32) : Void
      broadcast_lockstep(origin_id, true)
    end

    def broadcast_lockstep_resume(origin_id : Int32) : Void
      broadcast_lockstep(origin_id, false)
    end

    # Returns the session acting as the multiplayer Server/Host
    def server_session : DebuggerSessionController?
      @sessions.values.find { |s| s.role.downcase.includes?("server") || s.role.downcase.includes?("host") }
    end

    # Returns all sessions acting as multiplayer Clients
    def client_sessions : Array(DebuggerSessionController)
      @sessions.values.select { |s| s.role.downcase.includes?("client") }
    end

    # Returns all sessions matching a specific role name
    def sessions_for_role(role : String) : Array(DebuggerSessionController)
      @sessions.values.select { |s| s.role.downcase == role.downcase }
    end

    def all_sessions_paused? : Bool
      return false if @sessions.empty?
      @sessions.values.all? { |s| s.driver.state == Debugger::DriverState::Paused }
    end

    def all_sessions_running? : Bool
      return false if @sessions.empty?
      @sessions.values.all? { |s| s.driver.state == Debugger::DriverState::Running }
    end

    # Registers an addon across all active sessions for smart context-aware inspection
    def register_addon(addon_name : String, binary_name : String? = nil) : Void
      @sessions.each_value do |ctrl|
        ctrl.debug_addon(addon_name, binary_name)
      end
    end

    # Handles incoming TCP messages from running game instances
    def handle_capture(message : String, session_id : Int32) : Bool
      if message.starts_with?("crystal_debugger:ready:") || message.starts_with?("lapis:ready:")
        parts = message.split(':')
        pid = parts[2]?.try(&.to_i64?) || 0_i64
        role = parts[3]? || "Instance"

        if ctrl = @sessions[session_id]?
          ctrl.update_role(role, pid)
          if pid > 0 && !ctrl.session.pointer.null?
            if !@handled_handshake_pids.includes?(pid)
              if should_auto_attach_now? &&
                 (ctrl.driver.state == Debugger::DriverState::Detached || ctrl.driver.state == Debugger::DriverState::Terminated)
                @handled_handshake_pids.add(pid)
                sync_editor_breakpoints rescue nil
                push_breakpoints_to_controller(ctrl)
                ctrl.attach_async(pid, auto_continue: true) do |_ok|
                  write_handshake_ack(pid)
                end
              else
                write_handshake_ack(pid)
              end
            else
              write_handshake_ack(pid)
            end
          end
        end
        return true
      elsif message.starts_with?("crystal_debugger:role:") || message.starts_with?("lapis:role:")
        parts = message.split(':')
        pid = parts[2]?.try(&.to_i64?) || 0_i64
        role = parts[3]? || "Instance"

        if ctrl = @sessions[session_id]?
          ctrl.update_role(role, pid)
        end
        return true
      elsif message.starts_with?("lapis:rpc:")
        payload = message.lchop("lapis:rpc:")
        parts = payload.split(':', 3)
        sender_id = parts[0]?.try(&.to_i32?) || 0
        method_name = parts[1]? || "unknown_rpc"
        args_summary = parts[2]? || ""

        if ctrl = @sessions[session_id]?
          ctrl.log_rpc(sender_id, method_name, args_summary)
        end
        return true
      elsif message.starts_with?("lapis:addon:")
        payload = message.lchop("lapis:addon:")
        parts = payload.split(':', 2)
        addon_name = parts[0]? || ""
        bin_name = parts[1]? || "#{addon_name}.dll"
        if !addon_name.empty?
          register_addon(addon_name, bin_name)
        end
        return true
      elsif message.starts_with?("lapis:fault:") || message.starts_with?("godot:fault:")
        if ctrl = @sessions[session_id]?
          ctrl.handle_remote_fault(message)
        end
        return true
      elsif message.starts_with?("lapis:dead_pointer:")
        if ctrl = @sessions[session_id]?
          ctrl.handle_remote_dead_pointer(message)
        end
        return true
      elsif message.starts_with?("lapis:stale_vtable:")
        if ctrl = @sessions[session_id]?
          ctrl.handle_remote_stale_vtable(message)
        end
        return true
      end
      false
    end

    # Returns true if `path` is a Crystal source file eligible for native PDB/DWARF breakpoints
    def self.crystal_source_path?(path : String) : Bool
      path.strip.downcase.ends_with?(".cr")
    end

    # Returns true if Auto-Attach should actively spawn radare2 on Play.
    # By default, only attaches automatically when at least one `.cr` breakpoint or variable watch/tracepoint
    # is armed so 0-breakpoint playtests incur zero Windows DebugActiveProcess startup pause.
    # Set `LAPIS_DEBUGGER_AUTO_ATTACH=always` to force unconditional auto-attach even with 0 breakpoints.
    def should_auto_attach_now? : Bool
      return false unless @auto_attach
      return true if ENV["LAPIS_DEBUGGER_AUTO_ATTACH"]?.try(&.downcase) == "always"
      return true if @active_breakpoints.any? { |_, lines| !lines.empty? }
      return true if @sessions.values.any? { |s| !s.driver.tracer.watches.empty? }
      false
    end

    # Handles gutter breakpoint click events from Godot's Script Editor (1-based line numbers)
    def handle_breakpoint_toggle(res_path : String, line : Int32, enabled : Bool) : Void
      clean_path = globalize_res_path(res_path)
      return unless self.class.crystal_source_path?(clean_path)

      lines = @active_breakpoints[clean_path] ||= Set(Int32).new
      target_line = line > 0 ? line : 1

      if enabled
        @breakpoints_explicitly_cleared = false
        lines.add(target_line)
        @sessions.each_value do |ctrl|
          ctrl.set_breakpoint(clean_path, target_line)
        end
        Godot.log_trace("Debugger", "[CrystalDebuggerPlugin] Breakpoint set: #{File.basename(clean_path)}:#{target_line}")
      else
        lines.delete(target_line)
        @active_breakpoints.delete(clean_path) if lines.empty?
        @sessions.each_value do |ctrl|
          ctrl.remove_breakpoint(clean_path, target_line)
        end
        Godot.log_trace("Debugger", "[CrystalDebuggerPlugin] Breakpoint cleared: #{File.basename(clean_path)}:#{target_line}")
      end
      write_session_handshake_manifest
    end

    # Clears all breakpoints across all active sessions
    def handle_breakpoints_cleared : Void
      @breakpoints_explicitly_cleared = true
      @active_breakpoints.each do |file, lines|
        lines.each do |line|
          @sessions.each_value do |ctrl|
            ctrl.remove_breakpoint(file, line)
          end
        end
      end
      @active_breakpoints.clear
      write_session_handshake_manifest
      Godot.log_debug("Debugger", "[CrystalDebuggerPlugin] All native breakpoints cleared.")
    end

    @poll_counter : Int32 = 0

    # Polling hook called from plugin _process
    def poll : Void
      @sessions.each_value(&.poll)

      if @auto_attach
        @handshake_poll_counter += 1
        if @handshake_poll_counter >= 6
          @handshake_poll_counter = 0
          poll_handshake_ready_files
        end
      end

      @poll_counter += 1
      if @poll_counter >= 60
        @poll_counter = 0
        sync_editor_breakpoints rescue nil
      end

      @manifest_refresh_counter += 1
      if @manifest_refresh_counter >= 300
        @manifest_refresh_counter = 0
        write_session_handshake_manifest
      end
    end

    # Harmonizes breakpoints between Godot's ScriptEditor/CodeEdit and radare2 active breakpoints
    def sync_editor_breakpoints : Void
      return if Godot::EditorInterface.singleton_ptr.null?
      ed_interface = Godot::EditorInterface.new(Godot::EditorInterface.singleton_ptr)
      script_ed = ed_interface.get_script_editor rescue nil
      return if script_ed.nil? || script_ed.pointer.null?

      found_bps = Hash(String, Set(Int32)).new
      open_global_paths = Set(String).new

      # 1. Query ScriptEditor get_breakpoints (returns 1-based "res://path.cr:29" entries)
      raw_bps = script_ed.call_str("get_breakpoints") rescue ""
      if !raw_bps.empty? && raw_bps != "[]"
        clean_raw = raw_bps.strip.lchop('[').rchop(']')
        clean_raw.split(',').each do |item|
          token = item.strip.strip('"').strip('\'')
          next if token.empty?
          if r_idx = token.rindex(':')
            res_path = token[0...r_idx].strip
            next unless self.class.crystal_source_path?(res_path)
            if l = token[(r_idx + 1)..-1].to_i?
              clean_path = globalize_res_path(res_path)
              (found_bps[clean_path] ||= Set(Int32).new).add(l > 0 ? l : 1)
            end
          end
        end
      end

      # 2. Directly inspect current + ALL open script editor tabs (CodeEdit controls)
      begin
        editors_to_scan = [] of Godot::Object
        if current_ed = (script_ed.call_obj("get_current_editor") rescue nil)
          editors_to_scan << current_ed unless current_ed.pointer.null?
        end

        open_eds = script_ed.call("get_open_script_editors") rescue nil
        if open_eds.is_a?(Array(Godot::Variant))
          open_eds.each do |ed_var|
            if ed_obj = (ed_var.as_object rescue nil)
              if !ed_obj.pointer.null? && editors_to_scan.none? { |e| e.pointer == ed_obj.pointer }
                editors_to_scan << ed_obj
              end
            end
          end
        end

        open_scripts = script_ed.call("get_open_scripts") rescue nil
        script_paths_by_idx = [] of String
        if open_scripts.is_a?(Array(Godot::Variant))
          open_scripts.each do |s_var|
            if s_obj = (s_var.as_object rescue nil)
              sp = (!s_obj.pointer.null? ? (s_obj.call_str("get_path") rescue "") : "")
              script_paths_by_idx << sp
            end
          end
        end

        editors_to_scan.each_with_index do |ed_obj, idx|
          res_path = ""
          if script_res = (ed_obj.call_obj("get_edited_resource") rescue nil)
            if !script_res.pointer.null?
              res_path = script_res.call_str("get_path") rescue ""
            end
          end
          if res_path.empty? && idx < script_paths_by_idx.size
            res_path = script_paths_by_idx[idx]
          end
          next if res_path.empty?
          next unless self.class.crystal_source_path?(res_path)
          clean_path = globalize_res_path(res_path)
          open_global_paths.add(clean_path)

          if base_ed = (ed_obj.call_obj("get_base_editor") rescue nil)
            if !base_ed.pointer.null?
              lines_str = base_ed.call_str("get_breakpointed_lines") rescue ""
              lines_str.scan(/\d+/).each do |match|
                if line_0 = match[0].to_i?
                  (found_bps[clean_path] ||= Set(Int32).new).add(line_0 + 1)
                end
              end
            end
          end
        end
      rescue
      end

      # 3. Read cached `.cr` breakpoints from .godot/editor/script_editor_cache.cfg ONLY for unopened scripts
      #    when breakpoints have not been explicitly cleared in the current session, caching by (mtime, size).
      if !@breakpoints_explicitly_cleared
        begin
          proj_dir = resolve_project_dir
          cache_file = proj_dir.empty? ? ".godot/editor/script_editor_cache.cfg" : File.join(proj_dir, ".godot", "editor", "script_editor_cache.cfg")
          if (fi = File.info?(cache_file))
            sig = {fi.modification_time.to_unix_ms, fi.size.to_i64}
            if @cached_script_cache_sig != sig
              @cached_script_cache_sig = sig
              parsed_cache = Hash(String, Set(Int32)).new
              curr_sec = ""
              File.each_line(cache_file) do |cline|
                sline = cline.strip
                if sline.starts_with?('[') && sline.ends_with?(']')
                  curr_sec = sline[1...-1]
                elsif curr_sec.starts_with?("res://") && self.class.crystal_source_path?(curr_sec) && sline.includes?("\"breakpoints\":")
                  clean_path = globalize_res_path(curr_sec)
                  if bp_match = sline.match(/\"breakpoints\"\s*:\s*(?:PackedInt32Array|Array)?\s*[\(\[]([^\)\]]*)[\)\]]/)
                    bp_match[1].scan(/\d+/).each do |match|
                      if l0 = match[0].to_i?
                        (parsed_cache[clean_path] ||= Set(Int32).new).add(l0 + 1)
                      end
                    end
                  end
                end
              end
              @cached_script_cache_bps = parsed_cache
            end

            @cached_script_cache_bps.each do |clean_path, lines|
              next if open_global_paths.includes?(clean_path)
              target = found_bps[clean_path] ||= Set(Int32).new
              lines.each { |ln| target.add(ln) }
            end
          end
        rescue
        end
      end

      changed = false

      # Add newly discovered breakpoints
      found_bps.each do |path, lines|
        existing = @active_breakpoints[path] ||= Set(Int32).new
        lines.each do |line|
          unless existing.includes?(line)
            existing.add(line)
            changed = true
            @sessions.each_value do |ctrl|
              ctrl.set_breakpoint(path, line)
            end
            Godot.log_trace("Debugger", "[CrystalDebuggerPlugin] Synced editor breakpoint: #{File.basename(path)}:#{line}")
          end
        end
      end

      # Remove cleared breakpoints
      empty_paths = [] of String
      @active_breakpoints.each do |path, existing|
        found = found_bps[path]? || Set(Int32).new
        to_remove = existing - found
        to_remove.each do |line|
          existing.delete(line)
          changed = true
          @sessions.each_value do |ctrl|
            ctrl.remove_breakpoint(path, line)
          end
          Godot.log_trace("Debugger", "[CrystalDebuggerPlugin] Cleared editor breakpoint: #{File.basename(path)}:#{line}")
        end
        empty_paths << path if existing.empty?
      end
      empty_paths.each { |p| @active_breakpoints.delete(p) }

      write_session_handshake_manifest if changed
    end

    private def push_breakpoints_to_controller(ctrl : DebuggerSessionController) : Void
      @active_breakpoints.each do |file, lines|
        lines.each do |line|
          ctrl.set_breakpoint(file, line)
        end
      end
    end

    private def poll_handshake_ready_files : Void
      {% unless flag?(:wasm) || flag?(:web) || flag?(:android) || flag?(:no_debugger) %}
        dot_godot = resolve_dot_godot_dir
        return unless dot_godot && Dir.exists?(dot_godot)

        Dir.glob(File.join(dot_godot, "crystal_debugger_ready_*.json").gsub('\\', '/')).each do |ready_path|
          parsed = ::JSON.parse(File.read(ready_path)) rescue nil
          next unless parsed

          pid = parsed["pid"]?.try(&.as_i64?) || 0_i64
          next if pid <= 0_i64
          if @handled_handshake_pids.includes?(pid)
            write_handshake_ack(pid)
            next
          end

          role = parsed["role"]?.try(&.as_s?) || "Game Instance"
          ctrl = find_unattached_session_controller(pid)
          if ctrl
            @handled_handshake_pids.add(pid)
            sync_editor_breakpoints rescue nil
            if should_auto_attach_now?
              push_breakpoints_to_controller(ctrl)
              ctrl.update_role(role, pid)
              ctrl.attach_async(pid, auto_continue: true) do |_ok|
                write_handshake_ack(pid)
              end
            else
              ctrl.update_role(role, pid)
              write_handshake_ack(pid)
            end
          end
        end
      {% end %}
    rescue
    end

    private def find_unattached_session_controller(pid : Int64) : DebuggerSessionController?
      if exact = @sessions.values.find { |s| s.target_pid == pid }
        return exact
      end
      @sessions.values.find do |s|
        !s.session.pointer.null? &&
          (s.driver.state == Debugger::DriverState::Detached || s.driver.state == Debugger::DriverState::Terminated)
      end
    end

    private def write_session_handshake_manifest : Void
      {% unless flag?(:wasm) || flag?(:web) || flag?(:android) || flag?(:no_debugger) %}
        return if Godot::EditorInterface.singleton_ptr.null?
        dot_godot = resolve_dot_godot_dir
        return unless dot_godot
        Dir.mkdir_p(dot_godot) unless Dir.exists?(dot_godot)

        manifest_path = File.join(dot_godot, "crystal_debugger_session.json")
        enabled = should_auto_attach_now? && Debugger::RadareDriver.available?(@r2_path)
        payload = {
          "auto_attach"     => enabled,
          "has_breakpoints" => @active_breakpoints.any? { |_, lines| !lines.empty? },
          "editor_pid"      => Process.pid.to_i64,
          "timestamp_ms"    => ::Time.utc.to_unix_ms,
        }.to_json
        File.write(manifest_path, payload)
      {% end %}
    rescue
    end

    private def write_handshake_ack(pid : Int64) : Void
      {% unless flag?(:wasm) || flag?(:web) || flag?(:android) || flag?(:no_debugger) %}
        dot_godot = resolve_dot_godot_dir
        return unless dot_godot && Dir.exists?(dot_godot)
        ack_path = File.join(dot_godot, "crystal_debugger_ack_#{pid}")
        File.write(ack_path, "ok")
      {% end %}
    rescue
    end

    private def delete_handshake_files_for_pid(pid : Int64) : Void
      {% unless flag?(:wasm) || flag?(:web) || flag?(:android) || flag?(:no_debugger) %}
        dot_godot = resolve_dot_godot_dir
        return unless dot_godot && Dir.exists?(dot_godot)
        ready_p = File.join(dot_godot, "crystal_debugger_ready_#{pid}.json")
        ack_p = File.join(dot_godot, "crystal_debugger_ack_#{pid}")
        File.delete(ready_p) if File.exists?(ready_p)
        File.delete(ack_p) if File.exists?(ack_p)
      {% end %}
    rescue
    end

    private def cleanup_all_handshake_files : Void
      {% unless flag?(:wasm) || flag?(:web) || flag?(:android) || flag?(:no_debugger) %}
        dot_godot = resolve_dot_godot_dir
        return unless dot_godot && Dir.exists?(dot_godot)
        sess_p = File.join(dot_godot, "crystal_debugger_session.json")
        File.delete(sess_p) if File.exists?(sess_p)
        Dir.glob(File.join(dot_godot, "crystal_debugger_ready_*.json").gsub('\\', '/')).each do |f|
          File.delete(f) rescue nil
        end
        Dir.glob(File.join(dot_godot, "crystal_debugger_ack_*").gsub('\\', '/')).each do |f|
          File.delete(f) rescue nil
        end
      {% end %}
    rescue
    end

    # Disables Win32 cross-process game window embedding when native radare2 auto-attach is active,
    # preventing Editor/Game HWND input-thread coupling (`AttachThreadInput`) during native process pauses.
    private def configure_editor_native_debug_window_mode : Void
      return unless @auto_attach
      return if Godot::EditorInterface.singleton_ptr.null?
      ed = Godot::EditorInterface.new(Godot::EditorInterface.singleton_ptr)
      if settings = (ed.call_obj("get_editor_settings") rescue nil)
        if !settings.pointer.null?
          if (settings.call_bool("has_setting", "run/window_placement/game_embed_mode") rescue false)
            settings.call("set_setting", "run/window_placement/game_embed_mode", -1_i64) rescue nil
          end
        end
      end
    rescue
    end

    private def resolve_editor_auto_attach_default : Bool
      return false if ENV["LAPIS_DEBUGGER_AUTO_ATTACH"]? == "0"
      return false unless Debugger::RadareDriver.available?(@r2_path)

      if !Godot::EditorInterface.singleton_ptr.null?
        ed = Godot::EditorInterface.new(Godot::EditorInterface.singleton_ptr)
        if settings = (ed.call_obj("get_editor_settings") rescue nil)
          if !settings.pointer.null? && (settings.call_bool("has_setting", "crystal/debugger/auto_attach") rescue false)
            return settings.call_bool("get_setting", "crystal/debugger/auto_attach")
          end
        end
      end
      true
    rescue
      Debugger::RadareDriver.available?(@r2_path)
    end

    private def resolve_project_dir : String
      if !Godot::ProjectSettings.singleton_ptr.null?
        ps = Godot::ProjectSettings.new(Godot::ProjectSettings.singleton_ptr)
        glob = (ps.call_str("globalize_path", "res://") rescue "").strip
        return glob.gsub('\\', '/').rstrip('/') unless glob.empty?
      end
      ""
    rescue
      ""
    end

    private def resolve_dot_godot_dir : String?
      proj_dir = resolve_project_dir
      return nil if proj_dir.empty?
      File.join(proj_dir, ".godot")
    end

    private def globalize_res_path(res_path : String) : String
      clean = res_path.gsub('\\', '/')
      if clean.starts_with?("res://") && !Godot::ProjectSettings.singleton_ptr.null?
        ps = Godot::ProjectSettings.new(Godot::ProjectSettings.singleton_ptr)
        glob = ps.call_str("globalize_path", clean)
        return glob.gsub('\\', '/') unless glob.empty?
      end
      clean
    end

    # Cleans up all active debugger sessions and resets singleton
    def cleanup : Void
      CrystalIntegrationPlugin.on_poll = nil
      cleanup_all_handshake_files unless Godot::EditorInterface.singleton_ptr.null?
      @sessions.each_value do |ctrl|
        ctrl.cleanup rescue nil
      end
      @sessions.clear
      @active_breakpoints.clear
      @handled_handshake_pids.clear
      @@instance = nil
    end
  end
end
