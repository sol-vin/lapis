# =============================================================================
# LibGodot - In-Editor Action Driver ("Selenium for Godot Editor")
# =============================================================================
# Programmatic DOM-style UI traversal, synthesized input events, high-level
# editor workflows, and condition waiting for both headless and visual modes.
# =============================================================================

require "../editor"
require "../extensions/node"
require "../types"
require "../testing"

module Lapis
  module Editor
    class ActionDriver
      getter base_control : Godot::Control?
      getter action_log : Array(String) = Array(String).new

      def initialize(base : Godot::Control? = nil)
        @base_control = base || resolve_editor_base_control
      end

      # Resolves the root Control of the Godot Editor
      def resolve_editor_base_control : Godot::Control?
        return nil if Godot::EditorInterface.singleton_ptr.null?
        ed_iface = Godot::EditorInterface.new(Godot::EditorInterface.singleton_ptr)
        ctrl = ed_iface.get_base_control rescue nil
        ctrl && !ctrl.pointer.null? ? ctrl : nil
      end

      def log_action(msg : String) : Void
        timestamp = ::Time.local.to_s("%H:%M:%S")
        entry = "[#{timestamp}] #{msg}"
        @action_log << entry
        Godot.print("[ActionDriver] #{msg}")
      end

      # =======================================================================
      # 1. UI Locators
      # =======================================================================

      # Finds any Control matching predicate recursively
      def find_control_where(root : Godot::Node? = nil, max_depth : Int32 = 12, &predicate : Godot::Control -> Bool) : Godot::Control?
        start_node = root || @base_control
        return nil unless start_node && start_node.active?
        traverse_control(start_node, 0, max_depth, predicate)
      end

      private def traverse_control(node : Godot::Node, current_depth : Int32, max_depth : Int32, predicate : Godot::Control -> Bool) : Godot::Control?
        return nil if current_depth > max_depth || !node.active?

        if node.is_a?(Godot::Control)
          return node if predicate.call(node)
        elsif !node.pointer.null? && Godot::Bridge.object_is_class(node.pointer, "Control")
          ctrl = Godot::Control.new(node.pointer)
          return ctrl if predicate.call(ctrl)
        end

        node.get_children.each do |child|
          if match = traverse_control(child, current_depth + 1, max_depth, predicate)
            return match
          end
        end
        nil
      end

      # Finds a Button by text, tooltip, or node name
      def find_button(text_or_name : String, root : Godot::Node? = nil) : Godot::Button?
        ctrl = find_control_where(root) do |c|
          if c.get_class == "Button" || c.is_a?(Godot::Button)
            btn = c.as?(Godot::Button) || Godot::Button.new(c.pointer)
            btn_text = (btn.get_text rescue "") || (btn.call_str("get_text") rescue "")
            btn_text = btn.name if btn_text.empty?
            btn_name = btn.name
            btn_tip = (btn.tooltip_text rescue "") || (btn.call_str("get_tooltip_text") rescue "")
            btn_text == text_or_name || btn_name == text_or_name || (!btn_tip.empty? && btn_tip.includes?(text_or_name))
          else
            false
          end
        end
        ctrl ? (ctrl.as?(Godot::Button) || Godot::Button.new(ctrl.pointer)) : nil
      end

      # Finds a LineEdit by placeholder text or node name
      def find_line_edit(name_or_placeholder : String, root : Godot::Node? = nil) : Godot::LineEdit?
        ctrl = find_control_where(root) do |c|
          if c.get_class == "LineEdit" || c.is_a?(Godot::LineEdit)
            le = c.as?(Godot::LineEdit) || Godot::LineEdit.new(c.pointer)
            ph = le.call_str("get_placeholder") rescue ""
            c.name == name_or_placeholder || ph.includes?(name_or_placeholder)
          else
            false
          end
        end
        ctrl ? (ctrl.as?(Godot::LineEdit) || Godot::LineEdit.new(ctrl.pointer)) : nil
      end

      # Finds an Editor Dock by title/name (e.g. "Scene", "FileSystem", "Inspector", "CrystalPanel")
      def find_dock(dock_name : String) : Godot::Control?
        find_control_where do |c|
          c.name == dock_name || c.name.includes?(dock_name) || (c.get_class.includes?(dock_name) rescue false)
        end
      end

      # Finds an Inspector EditorProperty control for property name
      def find_inspector_property(prop_name : String) : Godot::Control?
        find_control_where do |c|
          cls = c.get_class rescue ""
          if cls.includes?("EditorProperty")
            p_label = c.call_str("get_edited_property") rescue ""
            p_label == prop_name || c.name.includes?(prop_name)
          else
            false
          end
        end
      end

      # Finds a Tree control by name or class
      def find_tree(name_or_class : String = "Tree", root : Godot::Node? = nil) : Godot::Tree?
        ctrl = find_control_where(root) do |c|
          (c.get_class == "Tree" || c.is_a?(Godot::Tree)) && (c.name.includes?(name_or_class) || name_or_class == "Tree")
        end
        ctrl ? (ctrl.as?(Godot::Tree) || Godot::Tree.new(ctrl.pointer)) : nil
      end

      # Finds a generic Control by CSS/XPath-like selector (e.g. "Button[text='Build']", "LineEdit#Filter", "CrystalPanel")
      def find_control(selector : String, root : Godot::Node? = nil) : Godot::Control?
        if selector.includes?("[text=")
          parts = selector.split("[text=")
          cls = parts[0].strip
          txt = parts[1].rstrip("]").strip('\'').strip('"')
          return find_control_where(root) do |c|
            match_cls = cls.empty? || c.get_class == cls || c.class.name.ends_with?("::#{cls}") || c.class.name == cls
            c_text = (c.call_str("get_text") rescue "")
            c_text = c.name if c_text.empty?
            match_cls && (c_text == txt || c.name == txt)
          end
        elsif selector.starts_with?("#")
          id = selector.lchop("#")
          return find_control_where(root) { |c| c.name == id }
        elsif selector.includes?("#")
          cls, id = selector.split("#", 2)
          return find_control_where(root) do |c|
            match_cls = cls.empty? || c.get_class == cls || c.class.name.ends_with?("::#{cls}") || c.class.name == cls
            match_cls && c.name == id
          end
        else
          # Match by name or class
          find_control_where(root) do |c|
            c.name == selector || c.get_class == selector || c.class.name.ends_with?("::#{selector}") || c.class.name == selector
          end
        end
      end

      # =======================================================================
      # 2. Input Synthesizers
      # =======================================================================

      # Simulates a mouse click (mouse button down + mouse button up) at center of target control
      def click(control : Godot::Control) : Void
        control.check_alive!
        global_pos = control.global_position rescue Godot::Vector2.new(0.0_f32, 0.0_f32)
        size = control.size rescue Godot::Vector2.new(0.0_f32, 0.0_f32)
        cx = global_pos.x.to_f64
        cy = global_pos.y.to_f64
        w = size.x.to_f64
        h = size.y.to_f64

        click_pos = Godot::Vector2.new((cx + w / 2.0).to_f32, (cy + h / 2.0).to_f32)
        log_action("Click on #{control.get_class} '#{control.name}' at #{click_pos}")

        # Dispatch via Button#emit_signal("pressed") if Button, plus gui_input
        if control.has_signal?("pressed")
          control.emit_signal("pressed")
        end

        ev_down = Lapis::Test::InputFactory.mouse_button_down(Godot::MouseButton::Left, click_pos)
        ev_up = Lapis::Test::InputFactory.mouse_button_up(Godot::MouseButton::Left, click_pos)

        if vp = (control.get_viewport rescue nil)
          vp.push_input(ev_down) rescue nil
          vp.push_input(ev_up) rescue nil
        end
      end

      # Simulates a double-click
      def double_click(control : Godot::Control) : Void
        control.check_alive!
        log_action("Double-click on #{control.get_class} '#{control.name}'")
        click(control)
        Fiber.yield
        click(control)
      end

      # Simulates a right-click (secondary mouse button for context menus)
      def right_click(control : Godot::Control) : Void
        control.check_alive!
        global_pos = control.global_position rescue Godot::Vector2.new(0.0_f32, 0.0_f32)
        cx = global_pos.x.to_f64
        cy = global_pos.y.to_f64
        pos = Godot::Vector2.new(cx.to_f32, cy.to_f32)
        log_action("Right-click on #{control.get_class} '#{control.name}'")

        ev_down = Lapis::Test::InputFactory.mouse_button_down(Godot::MouseButton::Right, pos)
        ev_up = Lapis::Test::InputFactory.mouse_button_up(Godot::MouseButton::Right, pos)
        if vp = (control.get_viewport rescue nil)
          vp.push_input(ev_down) rescue nil
          vp.push_input(ev_up) rescue nil
        end
      end

      # Simulates entering text into a LineEdit / TextEdit
      def type_text(control : Godot::Control, text : String) : Void
        control.check_alive!
        log_action("Type text '#{text}' into #{control.get_class} '#{control.name}'")
        control.call("grab_focus") rescue nil
        control.call("set_text", text) rescue nil
        if control.has_signal?("text_changed")
          control.emit_signal("text_changed", text) rescue nil
        end
        if control.has_signal?("text_submitted")
          control.emit_signal("text_submitted", text) rescue nil
        end
      end

      # Switches an Editor TabBar or TabContainer to the named tab or index
      def select_tab(container_or_bar : Godot::Control, tab_name_or_index : String | Int32) : Void
        container_or_bar.check_alive!
        log_action("Select tab '#{tab_name_or_index}' on #{container_or_bar.name}")
        idx = if tab_name_or_index.is_a?(Int32)
                tab_name_or_index
              else
                # Search tab title
                count = (container_or_bar.call_i64("get_tab_count") rescue 0_i64).to_i32
                found_idx = -1
                0.upto(count - 1) do |i|
                  title = container_or_bar.call_str("get_tab_title", i.to_i64) rescue ""
                  if title == tab_name_or_index || title.includes?(tab_name_or_index)
                    found_idx = i
                    break
                  end
                end
                found_idx >= 0 ? found_idx : 0
              end
        container_or_bar.call("set_current_tab", idx.to_i64) rescue nil
        container_or_bar.call("emit_signal", "tab_changed", idx.to_i64) rescue nil
      end

      # =======================================================================
      # 3. High-Level Editor Workflows
      # =======================================================================

      # Switches the Godot Editor Main Screen tab (e.g. "2D", "3D", "Script", "Crystal")
      def switch_to_main_screen(screen_name : String) : Void
        return if Godot::EditorInterface.singleton_ptr.null?
        ed_iface = Godot::EditorInterface.new(Godot::EditorInterface.singleton_ptr)
        log_action("Switch to main screen '#{screen_name}'")
        ed_iface.call("set_main_screen_editor", screen_name) rescue nil
      end

      # Opens a scene in the editor from path
      def open_scene(res_path : String) : Void
        return if Godot::EditorInterface.singleton_ptr.null?
        ed_iface = Godot::EditorInterface.new(Godot::EditorInterface.singleton_ptr)
        log_action("Open scene '#{res_path}'")
        ed_iface.call("open_scene_from_path", res_path) rescue nil
      end

      # Triggers Save Scene (Ctrl+S equivalent)
      def save_scene : Void
        return if Godot::EditorInterface.singleton_ptr.null?
        ed_iface = Godot::EditorInterface.new(Godot::EditorInterface.singleton_ptr)
        log_action("Save current scene")
        ed_iface.call("save_scene") rescue nil
      end

      # Selects an edited scene node by name or path
      def select_node_in_scene(node_name_or_path : String) : Void
        return if Godot::EditorInterface.singleton_ptr.null?
        ed_iface = Godot::EditorInterface.new(Godot::EditorInterface.singleton_ptr)
        root = ed_iface.get_edited_scene_root rescue nil
        return unless root && !root.pointer.null?

        target = if node_name_or_path.starts_with?("%")
                   root.get_unique_node_as(node_name_or_path, Godot::Node)
                 elsif node_name_or_path.includes?("/")
                   root.get_node?(node_name_or_path)
                 else
                   root.find_child?(node_name_or_path)
                 end

        if target && !target.pointer.null?
          log_action("Select node in scene '#{target.name}'")
          ed_iface.edit_node(target) rescue nil
        end
      end

      # Opens a script in the editor's ScriptEditor and jumps to the line/column
      def open_script(path : String, line : Int32 = 1, col : Int32 = 0) : Bool
        return false if Godot::EditorInterface.singleton_ptr.null?
        ed_iface = Godot::EditorInterface.new(Godot::EditorInterface.singleton_ptr)
        res_path = if path.starts_with?("res://")
                     path
                   elsif path.starts_with?("./")
                     "res://#{path[2..-1]}"
                   elsif path.starts_with?("/") || path.includes?(":")
                     proj_dir = Dir.current.gsub('\\', '/')
                     norm_path = path.gsub('\\', '/')
                     if norm_path.starts_with?(proj_dir)
                       rel = norm_path.sub(proj_dir, "").lchop("/")
                       "res://#{rel}"
                     else
                       path
                     end
                   else
                     "res://#{path}"
                   end

        log_action("Open script '#{res_path}' at line #{line}:#{col}")
        return false if Godot::ResourceLoader.singleton_ptr.null?
        rl = Godot::ResourceLoader.instance
        res = rl.load(res_path)
        return false if res.pointer.null?

        if res.is_a?(Godot::Script) || (Godot::Bridge.object_is_class(res.pointer, "Script") rescue false)
          script = res.is_a?(Godot::Script) ? res.as(Godot::Script) : Godot::Script.new(res.pointer)
          ed_iface.edit_script(script, line.to_i64, col.to_i64, true)
          true
        else
          ed_iface.edit_resource(res)
          true
        end
      rescue ex
        log_action("Failed to open script '#{path}': #{ex.message}")
        false
      end

      # Returns the resource path of the currently active script in ScriptEditor, or nil
      def get_current_script_path : String?
        return nil if Godot::EditorInterface.singleton_ptr.null?
        ed_iface = Godot::EditorInterface.new(Godot::EditorInterface.singleton_ptr)
        script_ed = ed_iface.get_script_editor rescue nil
        return nil unless script_ed && !script_ed.pointer.null?
        curr = script_ed.call_obj("get_current_script") rescue nil
        return nil unless curr && !curr.pointer.null?
        path = curr.call_str("get_path") rescue ""
        path = curr.call_str("get_resource_path") if path.empty?
        path.empty? ? nil : path
      end

      # Returns resource paths of all currently open scripts in ScriptEditor
      def get_open_script_paths : Array(String)
        paths = Array(String).new
        return paths if Godot::EditorInterface.singleton_ptr.null?
        ed_iface = Godot::EditorInterface.new(Godot::EditorInterface.singleton_ptr)
        script_ed = ed_iface.get_script_editor rescue nil
        return paths unless script_ed && !script_ed.pointer.null?

        if curr = script_ed.call_obj("get_current_script")
          if !curr.pointer.null?
            p = curr.call_str("get_path") rescue ""
            paths << p unless p.empty?
          end
        end

        open_editors = script_ed.call("get_open_script_editors") rescue nil
        if open_editors.is_a?(Array(Godot::Variant))
          open_editors.each do |ed_var|
            ed_obj = ed_var.as_object rescue nil
            next unless ed_obj && !ed_obj.pointer.null?
            scr = ed_obj.call_obj("get_current_script") rescue nil
            next unless scr && !scr.pointer.null?
            p = scr.call_str("get_path") rescue ""
            paths << p unless p.empty? || paths.includes?(p)
          end
        end
        paths
      end

      # Returns the active CodeEdit control inside ScriptEditor if available
      def get_active_code_edit : Godot::Control?
        return nil if Godot::EditorInterface.singleton_ptr.null?
        ed_iface = Godot::EditorInterface.new(Godot::EditorInterface.singleton_ptr)
        script_ed = ed_iface.get_script_editor rescue nil
        return nil unless script_ed && !script_ed.pointer.null?

        curr_editor = script_ed.call_obj("get_current_editor") rescue nil
        if curr_editor && !curr_editor.pointer.null?
          ce = curr_editor.call_obj("get_base_editor") rescue nil
          if ce && !ce.pointer.null?
            return Godot::Control.new(ce.pointer)
          end
        end

        find_control_where(script_ed) { |c| c.get_class == "CodeEdit" || c.get_class == "TextEdit" }
      end

      # Locates the "Build Crystal" toolbar button
      def find_crystal_build_button : Godot::Button?
        find_button("BuildCrystalToolbarButton") || find_button("Build") || find_button("Build Crystal")
      end

      # Checks whether the "Build Crystal" button exists in the editor UI
      def has_crystal_build_button? : Bool
        !find_crystal_build_button.nil?
      end

      # Locates the "CrystalPanel" main screen hub control
      def find_crystal_panel : Godot::Control?
        find_dock("CrystalPanel") || find_control("CrystalPanel")
      end

      # Checks whether the "CrystalPanel" main screen tab exists in the editor UI
      def has_crystal_panel? : Bool
        !find_crystal_panel.nil?
      end

      # Locates the "CrystalConsoleDock" bottom panel companion control
      def find_crystal_console_dock : Godot::Control?
        find_dock("CrystalConsoleDock") || find_control("CrystalConsoleDock")
      end

      # Checks whether the "CrystalConsoleDock" bottom panel dock exists in the editor UI
      def has_crystal_console_dock? : Bool
        !find_crystal_console_dock.nil?
      end

      # Clicks the "Build Crystal" toolbar button
      def click_crystal_build_button : Bool
        if btn = find_crystal_build_button
          click(btn)
          true
        else
          false
        end
      end

      # Switches the active main screen tab to Crystal
      def open_crystal_main_screen : Bool
        switch_to_main_screen("Crystal")
        true
      rescue
        false
      end

      # Triggers the "Build Crystal" compile button
      def trigger_crystal_build : Void
        btn = find_crystal_build_button
        if btn
          log_action("Triggering Crystal build button")
          click(btn)
        else
          log_action("Notice: Build button not found")
        end
      end

      # =======================================================================
      # 3b. Native Debugger & Game Execution Workflows
      # =======================================================================

      # Opens `path` in ScriptEditor and toggles a 1-based gutter breakpoint in CodeEdit + CrystalDebuggerPlugin
      def set_script_breakpoint(path : String, line : Int32, enabled : Bool = true) : Bool
        target_line = line > 0 ? line : 1
        opened = open_script(path, target_line, 0)
        res_path = normalize_to_res_path(path)

        if ce = get_active_code_edit
          row_0 = (target_line - 1).clamp(0, 1_000_000).to_i64
          ce.call("set_line_as_breakpoint", row_0, enabled) rescue nil
        end

        {% unless flag?(:android) || flag?(:wasm) || flag?(:web) || flag?(:no_debugger) %}
          if dbg = Godot::CrystalDebuggerPlugin.instance
            dbg.handle_breakpoint_toggle(res_path, target_line, enabled)
            dbg.sync_editor_breakpoints rescue nil
          end
        {% end %}

        log_action("#{enabled ? "Set" : "Cleared"} script breakpoint at #{res_path}:#{target_line}")
        opened || !Godot::EditorInterface.singleton_ptr.null?
      rescue ex
        log_action("Failed to set breakpoint at #{path}:#{line}: #{ex.message}")
        false
      end

      # Clears all gutter breakpoints in the active CodeEdit and CrystalDebuggerPlugin
      def clear_script_breakpoints : Void
        if ce = get_active_code_edit
          ce.call("clear_breakpointed_lines") rescue nil
        end
        if !Godot::EditorInterface.singleton_ptr.null?
          ed_iface = Godot::EditorInterface.new(Godot::EditorInterface.singleton_ptr)
          if script_ed = (ed_iface.get_script_editor rescue nil)
            if !script_ed.pointer.null?
              open_eds = script_ed.call("get_open_script_editors") rescue nil
              if open_eds.is_a?(Array(Godot::Variant))
                open_eds.each do |v|
                  if eo = (v.as_object rescue nil)
                    if !eo.pointer.null?
                      if be = (eo.call_obj("get_base_editor") rescue nil)
                        be.call("clear_breakpointed_lines") rescue nil unless be.pointer.null?
                      end
                    end
                  end
                end
              end
            end
          end
        end
        {% unless flag?(:android) || flag?(:wasm) || flag?(:web) || flag?(:no_debugger) %}
          Godot::CrystalDebuggerPlugin.instance.try(&.handle_breakpoints_cleared)
        {% end %}
        log_action("Cleared all script breakpoints")
      end

      # Starts running the project's main scene from the Editor (F5)
      def play_main_scene : Bool
        return false if Godot::EditorInterface.singleton_ptr.null?
        ed_iface = Godot::EditorInterface.new(Godot::EditorInterface.singleton_ptr)
        log_action("Play main scene")
        ed_iface.play_main_scene
        true
      rescue
        false
      end

      # Starts running the currently edited scene from the Editor (F6)
      def play_current_scene : Bool
        return false if Godot::EditorInterface.singleton_ptr.null?
        ed_iface = Godot::EditorInterface.new(Godot::EditorInterface.singleton_ptr)
        log_action("Play current scene")
        ed_iface.play_current_scene
        true
      rescue
        false
      end

      # Starts running a custom scene resource path from the Editor
      def play_custom_scene(res_path : String) : Bool
        return false if Godot::EditorInterface.singleton_ptr.null?
        ed_iface = Godot::EditorInterface.new(Godot::EditorInterface.singleton_ptr)
        norm = normalize_to_res_path(res_path)
        log_action("Play custom scene '#{norm}'")
        ed_iface.play_custom_scene(norm)
        true
      rescue
        false
      end

      # Stops the currently playing game instance from the Editor (F8)
      def stop_playing_scene : Bool
        return false if Godot::EditorInterface.singleton_ptr.null?
        ed_iface = Godot::EditorInterface.new(Godot::EditorInterface.singleton_ptr)
        log_action("Stop playing scene")
        ed_iface.stop_playing_scene
        true
      rescue
        false
      end

      # Returns true if the Editor currently has a running child scene instance
      def is_playing_scene? : Bool
        return false if Godot::EditorInterface.singleton_ptr.null?
        ed_iface = Godot::EditorInterface.new(Godot::EditorInterface.singleton_ptr)
        ed_iface.is_playing_scene
      rescue
        false
      end

      # Opens Godot's bottom "Debugger" panel and switches its outer session TabContainer to "Crystal radare2"
      def open_debugger_dock(session_index : Int32 = 0) : Bool
        {% unless flag?(:android) || flag?(:wasm) || flag?(:web) || flag?(:no_debugger) %}
          if dbg = Godot::CrystalDebuggerPlugin.instance
            if ctrl = (dbg.sessions[session_index]? || dbg.sessions.values.first?)
              ctrl.reveal_debugger_tab
            end
          end

          if tab = find_radare_session_tab(session_index)
            p = tab.get_parent rescue nil
            if p && !p.pointer.null? && (Godot::Bridge.object_is_class(p.pointer, "TabContainer") rescue false)
              tc = Godot::Control.new(p.pointer)
              select_tab(tc, "Crystal radare2")
            end

            dock_node : Godot::Control? = nil
            curr : Godot::Node? = tab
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
              cur_min = dk.custom_minimum_size rescue Godot::Vector2.new(0.0_f32, 0.0_f32)
              if cur_min.y < 320.0_f32
                dk.custom_minimum_size = Godot::Vector2.new(cur_min.x, 340.0_f32) rescue nil
              end
              if dk.has_method("make_visible")
                dk.call("make_visible") rescue nil
              else
                Godot::CrystalIntegrationPlugin.reveal_bottom_panel_control(dk)
              end
            end
            return true
          end
        {% end %}

        if dbg_btn = find_bottom_panel_button("Debugger")
          dbg_btn.button_pressed = true rescue nil
          click(dbg_btn)
          return true
        end
        false
      rescue
        false
      end

      {% unless flag?(:android) || flag?(:wasm) || flag?(:web) || flag?(:no_debugger) %}
        # Locates the embedded CrystalRadareSessionTab for `session_index`
        def find_radare_session_tab(session_index : Int32 = 0) : Godot::CrystalRadareSessionTab?
          if dbg = Godot::CrystalDebuggerPlugin.instance
            if ctrl = dbg.sessions[session_index]?
              if t = ctrl.tab
                return t if !t.pointer.null? && t.alive?
              end
            end
            dbg.sessions.each_value do |c|
              if t = c.tab
                return t if !t.pointer.null? && t.alive?
              end
            end
          end

          if found = find_control("Crystal radare2", root: @base_control)
            return Godot::CrystalRadareSessionTab.new(found.pointer)
          end
          nil
        end
      {% end %}

      # Extracts all rows and columns from a Godot::Tree (recursively traversing nested child items)
      def read_tree_rows(tree : Godot::Tree) : Array(Array(String))
        rows = [] of Array(String)
        return rows if tree.pointer.null? || !tree.alive?
        cols = (tree.call_i64("get_columns") rescue 1_i64).to_i32.clamp(1, 16)
        root = tree.get_root rescue nil
        return rows unless root && !root.pointer.null?

        hide_root = (tree.hide_root rescue true)
        unless hide_root
          row = [] of String
          0.upto(cols - 1) { |c| row << (root.get_text(c.to_i64) rescue "") }
          rows << row
        end

        child = root.get_first_child rescue nil
        while child && !child.pointer.null?
          collect_tree_item_rows(child, cols, 0, rows)
          child = child.get_next rescue nil
        end
        rows
      end

      private def collect_tree_item_rows(
        item : Godot::TreeItem,
        cols : Int32,
        depth : Int32,
        rows : Array(Array(String)),
      ) : Void
        row = [] of String
        0.upto(cols - 1) do |c|
          txt = item.get_text(c.to_i64) rescue ""
          if c == 0 && depth > 0
            txt = ("  " * depth) + txt
          end
          row << txt
        end
        rows << row

        sub = item.get_first_child rescue nil
        while sub && !sub.pointer.null?
          collect_tree_item_rows(sub, cols, depth + 1, rows)
          sub = sub.get_next rescue nil
        end
      end

      # Switches the inner `DebuggerSubTabs` TabContainer inside `CrystalRadareSessionTab`
      def select_debugger_subtab(tab_title : String, session_index : Int32 = 0) : Bool
        {% if flag?(:android) || flag?(:wasm) || flag?(:web) || flag?(:no_debugger) %}
          false
        {% else %}
          tab = find_radare_session_tab(session_index)
          return false unless tab
          open_debugger_dock(session_index)
          if sub_tc = find_control_where(tab, max_depth: 6) { |c| c.name == "DebuggerSubTabs" }
            select_tab(sub_tc, tab_title)
            return true
          end
          false
        {% end %}
      end

      # Clicks a named button inside `CrystalRadareSessionTab` (e.g. "ContinueButton", "StepOverButton")
      def click_debugger_button(button_name : String, session_index : Int32 = 0) : Bool
        {% if flag?(:android) || flag?(:wasm) || flag?(:web) || flag?(:no_debugger) %}
          false
        {% else %}
          tab = find_radare_session_tab(session_index)
          return false unless tab
          if btn = find_button(button_name, root: tab)
            btn.check_alive!
            log_action("Click debugger button '#{btn.name}'")
            btn.emit_signal("pressed")
            return true
          end
          false
        {% end %}
      end

      # Drives the Variables sub-tab UI to arm a hardware watchpoint or watched expression
      def trace_variable_via_ui(var_name : String, mode : String = "write", session_index : Int32 = 0) : Bool
        {% if flag?(:android) || flag?(:wasm) || flag?(:web) || flag?(:no_debugger) %}
          false
        {% else %}
          tab = find_radare_session_tab(session_index)
          return false unless tab
          select_debugger_subtab("Variables", session_index)
          if inp = find_line_edit("WatchVarInput", root: tab)
            type_text(inp, var_name)
          else
            return false
          end

          btn_name = case mode.downcase
                     when "rw", "readwrite", "read_write"
                       "TraceReadWriteButton"
                     when "watch", "trace", "tracelog"
                       "AddWatchExprButton"
                     else
                       "TraceWriteWatchButton"
                     end
          click_debugger_button(btn_name, session_index)
        {% end %}
      end

      # Drives the Variable Trace sub-tab UI to arm a non-stopping line tracepoint
      def add_line_tracepoint_via_ui(file_and_line : String, vars_csv : String, session_index : Int32 = 0) : Bool
        {% if flag?(:android) || flag?(:wasm) || flag?(:web) || flag?(:no_debugger) %}
          false
        {% else %}
          tab = find_radare_session_tab(session_index)
          return false unless tab
          select_debugger_subtab("Variable Trace", session_index)
          f_in = find_line_edit("TracepointFileInput", root: tab)
          v_in = find_line_edit("TracepointVarsInput", root: tab)
          return false unless f_in && v_in
          type_text(f_in, file_and_line)
          type_text(v_in, vars_csv)
          click_debugger_button("AddTracepointButton", session_index)
        {% end %}
      end

      # Captures a structured JSON-ready snapshot of all live controls in `CrystalRadareSessionTab`
      def get_debugger_ui_snapshot(session_index : Int32 = 0) : Hash(String, ::JSON::Any)
        snap = Hash(String, ::JSON::Any).new
        snap["is_playing"] = ::JSON::Any.new(is_playing_scene?)

        {% if flag?(:android) || flag?(:wasm) || flag?(:web) || flag?(:no_debugger) %}
          snap["found_tab"] = ::JSON::Any.new(false)
          return snap
        {% else %}
          tab = find_radare_session_tab(session_index)
          unless tab
            snap["found_tab"] = ::JSON::Any.new(false)
            return snap
          end

          snap["found_tab"] = ::JSON::Any.new(true)
          if dbg = Godot::CrystalDebuggerPlugin.instance
            if ctrl = (dbg.sessions[session_index]? || dbg.sessions.values.first?)
              snap["driver_state"] = ::JSON::Any.new(ctrl.driver.state.to_s)
              snap["target_pid"] = ::JSON::Any.new((ctrl.target_pid || 0_i64))
              snap["attached_pid"] = ::JSON::Any.new((ctrl.driver.attached_pid || 0_i64))
            end
          end

          status_lbl = find_control_where(tab, max_depth: 5) { |c| c.name == "StatusLabel" }
          role_lbl = find_control_where(tab, max_depth: 5) { |c| c.name == "RoleBadge" }
          snap["status_text"] = ::JSON::Any.new(status_lbl ? (status_lbl.call_str("get_text") rescue "") : "")
          snap["role_text"] = ::JSON::Any.new(role_lbl ? (role_lbl.call_str("get_text") rescue "") : "")

          ["ContinueButton", "PauseButton", "StepOverButton", "StepInButton", "StepOutButton", "AttachButton"].each do |bname|
            if btn = find_button(bname, root: tab)
              snap["#{bname}_disabled"] = ::JSON::Any.new((btn.disabled rescue false))
              snap["#{bname}_text"] = ::JSON::Any.new((btn.text rescue ""))
            end
          end

          {
            "stack_rows"         => "CallStackTree",
            "breakpoint_rows"    => "BreakpointsTree",
            "variable_rows"      => "VariablesTree",
            "active_watch_rows"  => "ActiveWatchesTree",
            "trace_history_rows" => "TraceHistoryTree",
            "register_rows"      => "RegistersTree",
          }.each do |json_key, tree_name|
            if tr = find_tree(tree_name, root: tab)
              raw_rows = read_tree_rows(tr)
              json_rows = raw_rows.map do |r|
                ::JSON::Any.new(r.map { |cell| ::JSON::Any.new(cell) })
              end
              snap[json_key] = ::JSON::Any.new(json_rows)
            else
              snap[json_key] = ::JSON::Any.new([] of ::JSON::Any)
            end
          end

          {
            "source_text"      => "SourceContextLog",
            "decompiler_text"  => "DecompilerLog",
            "disassembly_text" => "DisassemblyLog",
            "memory_text"      => "MemoryHexLog",
            "console_text"     => "ConsoleLog",
          }.each do |json_key, rtl_name|
            if rtl = find_control_where(tab, max_depth: 8) { |c| c.name == rtl_name }
              txt = (rtl.call_str("get_parsed_text") rescue "")
              txt = (rtl.call_str("get_text") rescue "") if txt.empty?
              snap[json_key] = ::JSON::Any.new(txt)
            else
              snap[json_key] = ::JSON::Any.new("")
            end
          end

          snap
        {% end %}
      end

      # Cleanly stops any running child game, detaches debugger sessions, and exits the Godot Editor
      def quit_editor(exit_code : Int32 = 0) : Void
        if is_playing_scene?
          stop_playing_scene
        end
        {% unless flag?(:android) || flag?(:wasm) || flag?(:web) || flag?(:no_debugger) %}
          if dbg = Godot::CrystalDebuggerPlugin.instance
            dbg.sessions.each_value { |c| c.detach rescue nil }
          end
        {% end %}
        if ctrl = @base_control
          if ctrl.alive?
            if tree = (ctrl.get_tree rescue nil)
              tree.quit(exit_code.to_i64) rescue nil
            end
          end
        end
      end

      private def find_bottom_panel_button(label : String) : Godot::Button?
        ctrl = find_control_where(@base_control, max_depth: 14) do |c|
          if c.get_class == "Button" || c.is_a?(Godot::Button)
            btxt = (c.call_str("get_text") rescue "")
            p_cls = (c.get_parent.try(&.get_class) rescue "") || ""
            btxt == label && (p_cls.includes?("BottomPanel") || p_cls.includes?("BoxContainer"))
          else
            false
          end
        end
        ctrl ? Godot::Button.new(ctrl.pointer) : find_button(label)
      end

      private def normalize_to_res_path(path : String) : String
        if path.starts_with?("res://")
          path
        elsif path.starts_with?("./")
          "res://#{path[2..]}"
        elsif !Godot::ProjectSettings.singleton_ptr.null? && (path.starts_with?("/") || path.includes?(":"))
          ps = Godot::ProjectSettings.new(Godot::ProjectSettings.singleton_ptr)
          loc = (ps.call_str("localize_path", path) rescue "")
          loc.empty? ? path : loc
        else
          "res://#{path.lchop('/')}"
        end
      end

      # =======================================================================
      # 4. Waiters & Assertions
      # =======================================================================

      # Waits until the condition evaluates to true within timeout_sec
      def wait_until(timeout_sec : Float64 = 5.0, msg : String = "", &condition : -> Bool) : Bool
        start_time = ::Time.instant
        while !condition.call
          if (::Time.instant - start_time).total_seconds >= timeout_sec
            fail_msg = msg.empty? ? "Condition not met after #{timeout_sec}s" : "#{msg} (timed out after #{timeout_sec}s)"
            log_action("WAIT TIMEOUT: #{fail_msg}")
            raise Lapis::Test::TimeoutError.new(fail_msg)
          end
          Fiber.yield
        end
        true
      end

      # Waits until control is visible
      def wait_for_visible(control : Godot::Control, timeout_sec : Float64 = 3.0) : Void
        wait_until(timeout_sec, "Waiting for #{control.name} to become visible") do
          control.alive? && (control.call_bool("is_visible_in_tree") rescue false)
        end
      end

      # =======================================================================
      # 5. DOM Tree Hierarchy & Screenshot Capture
      # =======================================================================

      # Dumps the editor UI hierarchy as an indented text tree
      def dump_dom(root : Godot::Node? = nil, max_depth : Int32 = 6) : String
        start = root || @base_control
        return "Empty or null root" unless start && start.active?
        io = IO::Memory.new
        dump_node_recursive(start, 0, max_depth, io)
        io.to_s
      end

      private def dump_node_recursive(node : Godot::Node, depth : Int32, max_depth : Int32, io : IO) : Void
        return if depth > max_depth || !node.active?
        indent = "  " * depth
        cls = node.get_class rescue "Unknown"
        name = node.name rescue "Unnamed"
        extra = ""
        if node.is_a?(Godot::Control) || (Godot::Bridge.object_is_class(node.pointer, "Control") rescue false)
          ctrl = node.is_a?(Godot::Control) ? node.as(Godot::Control) : Godot::Control.new(node.pointer)
          size = ctrl.size rescue Godot::Vector2.new(0.0_f32, 0.0_f32)
          w = size.x.to_i32
          h = size.y.to_i32
          vis = ctrl.is_visible rescue true
          extra = " [#{w}x#{h}]" + (vis ? "" : " (hidden)")
        end
        io << indent << "• " << cls << " (" << name << ")" << extra << "\n"
        node.get_children.each do |c|
          dump_node_recursive(c, depth + 1, max_depth, io)
        end
      end

      # Captures full editor viewport screenshot and saves to file
      def take_screenshot(output_path : String = "reports/screenshots/editor.png") : String?
        ctrl = @base_control
        return nil unless ctrl && ctrl.alive?
        vp = ctrl.get_viewport rescue nil
        return nil unless vp && !vp.pointer.null?
        tex = vp.get_texture rescue nil
        return nil unless tex && !tex.pointer.null?
        img = tex.get_image rescue nil
        return nil unless img && !img.pointer.null?

        FileUtils.mkdir_p(File.dirname(output_path))
        err = img.save_png(output_path) rescue Godot::Error::Failed
        if err == Godot::Error::Ok || err.value == 0
          log_action("Screenshot saved to #{output_path}")
          output_path
        else
          log_action("Failed to save screenshot to #{output_path}")
          nil
        end
      end
    end
  end
end
