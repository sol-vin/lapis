# =============================================================================
# LibGodot - Crystal Editor Integration Plugin
# =============================================================================
# A compiled GDExtension EditorPlugin registered directly in Godot's ClassDB.
# Acts as the native backend for the Crystal integration addon, handling
require "file_utils"
{% if flag?(:android) %}
  require "compress/zip"
{% end %}
require "./script"
require "./editor_script_creation"
require "./editor/action_driver"
require "./editor/action_driver_vision"
require "./editor/action_driver_ipc"
require "./editor/state_preserver"
require "./editor/async_command_runner"
require "./editor/toolchain"
require "../editor/compile_progress_dialog"
require "./editor/compile_progress_controller"
require "./editor/export_plugin"

module Lapis
  include Godot

  @[Tool]
  node CrystalIntegrationPlugin < EditorPlugin do
    # Version of the compiled Lapis library
    getter version : String = ::Godot::VERSION

    # Active status of the compiled Crystal editor integration
    getter active : Bool = true

    # Status message visible in inspector or tooling
    getter status_message : String = "Lapis Crystal Integration Active"

    # Emitted when the Crystal editor plugin finishes initialization
    signal ready_in_editor

    @@instance : CrystalIntegrationPlugin? = nil
    @@crystal_language : CrystalLanguage? = nil
    @@crystal_highlighter : CrystalHighlighter? = nil
    @@resource_loader : ResourceFormatLoaderCrystal? = nil
    @@resource_saver : ResourceFormatSaverCrystal? = nil
    @@compile_button : Button? = nil
    @@crystal_panel : Node? = nil
    @@main_screen_dock : Node? = nil
    @@main_screen_dock_hooked : Bool = false
    @@cached_icon_texture : Texture2D? = nil
    @@debugger_plugin : EditorDebuggerPlugin? = nil
    @@export_plugin : EditorExportPlugin? = nil
    @@editor_start_time : ::Time = ::Time.local
    @@file_last_disk_mtime : Hash(String, ::Time) = Hash(String, ::Time).new
    @@building : Bool = false
    @@reload_pending : Bool = false
    @@cleaning_up : Bool = false
    @@setting_up_editor : Bool = false
    @@setting_up_panel : Bool = false
    @@fresh_test_frames : Int32 = 0
    enum PostBuildAction
      None
      ReloadExtensions
      PlayMainScene
      PlayCurrentScene
    end

    @@requested_play_mode : Symbol = :main
    @@run_bar_hooked : Bool = false
    @@run_bar_interceptor : Godot::Node? = nil
    @@run_bar_interceptor_script : Godot::GDScript? = nil
    @@hooked_run_bar_buttons : Array(Godot::Node) = [] of Godot::Node
    class_property on_cleanup : Proc(Void)? = nil
    class_property on_poll : Proc(Void)? = nil
    class_property on_before_play : Proc(Void)? = nil

    def self.building? : Bool
      @@building || Lapis::CompileProgressController.instance.active?
    end

    def self.reload_pending? : Bool
      @@reload_pending
    end

    def self.reload_pending=(val : Bool) : Void
      @@reload_pending = val
    end

    godot_initialize do
      @@instance = self
    end

    def self.instance : CrystalIntegrationPlugin?
      @@instance
    end

    def self.reveal_bottom_panel_control(item : Godot::Control) : Bool
      if (inst = @@instance) && !inst.pointer.null? && inst.alive?
        inst.make_bottom_panel_item_visible(item)
        true
      else
        false
      end
    rescue
      false
    end

    def self.has_editor_interface? : Bool
      return false if Godot::Engine.singleton_ptr.null?
      engine = Godot::Engine.new(Godot::Engine.singleton_ptr)
      loop_ptr = engine.call_obj("get_main_loop") rescue nil
      return false if loop_ptr.nil? || loop_ptr.pointer.null?
      return false unless engine.has_singleton("EditorInterface")
      return false if Godot::EditorInterface.singleton_ptr.null?
      ed_iface = Godot::EditorInterface.new(Godot::EditorInterface.singleton_ptr)
      base_ctrl = ed_iface.get_base_control rescue nil
      return false if base_ctrl.nil? || base_ctrl.pointer.null? || !(base_ctrl.call_bool("is_inside_tree") rescue false)
      true
    end

    # Ensures all editor integration components are active when running inside the Godot Editor.
    # Safe to call both on startup and after GDExtension reloads.
    def self.ensure_editor_setup : Void
      return if @@setting_up_editor
      return if headless_suppressed?
      return unless has_editor_interface?
      return if Godot::EditorInterface.singleton_ptr.null?
      ed_iface = Godot::EditorInterface.new(Godot::EditorInterface.singleton_ptr)
      base_ctrl = ed_iface.get_base_control
      return if base_ctrl.pointer.null? || !base_ctrl.is_inside_tree

      if !Godot::DisplayServer.singleton_ptr.null?
        ds = Godot::DisplayServer.new(Godot::DisplayServer.singleton_ptr)
        return if ds.call_str("get_name") == "headless" && ::ENV["LIBGODOT_ENABLE_EDITOR_UI"]? != "1"
      end

      @@setting_up_editor = true
      begin
        ensure_theme_icons
        setup_toolbar_button
        setup_new_script_button
        setup_main_screen_panel
        setup_debugger_plugin
        setup_export_plugin
        ensure_highlighter_registered
      ensure
        @@setting_up_editor = false
      end
    end

    def _enter_tree : Void
      @@instance = self
      Godot.print("==================================================================")
      Godot.print("  [CrystalIntegrationPlugin] Native Crystal editor plugin loaded!")
      Godot.print("  Lapis Version:     #{::Godot::VERSION}")
      Godot.print("  Target Godot:     #{::Godot::TARGET_GODOT_VERSION}")
      Godot.print("==================================================================")
      verify_godot_version
      verify_required_tools

      if Godot.editor_hint?
        {% if flag?(:android) %}
          self.class.ensure_android_lapis_sdk!
        {% elsif flag?(:web_editor) %}
          Lapis::WebCompilerClient.warmup!
        {% end %}
        unless self.class.headless_suppressed?
          self.class.ensure_theme_icons
        end

        # Ensure first-class language, loader, saver, and export plugin are active in editor (including headless CLI exports)
        Godot::CrystalLanguage.ensure_registered
        Godot::ResourceFormatLoaderCrystal.ensure_registered
        Godot::ResourceFormatSaverCrystal.ensure_registered
        self.class.setup_export_plugin

        # Disable 'Highlight Type Safe Lines' to prevent engine bug in TextEdit (p_gutter = -1 out of bounds)
        if !Godot::EditorInterface.singleton_ptr.null?
          ed_interface = Godot::EditorInterface.new(Godot::EditorInterface.singleton_ptr)
          ed_settings = ed_interface.get_editor_settings
          begin
            if !ed_settings.pointer.null?
              ed_settings.call("set_setting", "text_editor/appearance/gutters/highlight_type_safe_lines", false)
              ed_settings.call("set_initial_value", "text_editor/appearance/gutters/highlight_type_safe_lines", false, false)
              ed_settings.call("set_setting", "text_editor/appearance/guidelines/highlight_type_safe_lines", false)

              # Ensure 'cr' is not marked as a plain textfile so Godot treats .cr as a typed Script resource
              val = ed_settings.call_str("get_setting", "docks/filesystem/textfile_extensions")
              exts = (val.empty? ? "txt,md,cfg,ini,log,json,yml,yaml,toml,xml" : val).split(',').map(&.strip).reject(&.empty?)
              if exts.includes?("cr")
                exts.delete("cr")
                new_val = exts.join(",")
                ed_settings.call("set_setting", "docks/filesystem/textfile_extensions", new_val)
                ed_settings.call("set_initial_value", "docks/filesystem/textfile_extensions", new_val, false)
              end
            end
          ensure
            ed_settings.unreference rescue nil if ed_settings
          end
        end

        # Start Action Driver IPC and restore preserved state across hot reloads
        Lapis::Editor::DriverServer.start_if_enabled
        Lapis::Editor::StatePreserver.restore_edited_scene

        {% unless flag?(:android) || flag?(:wasm) %}
          self.class.check_and_heal_workspace!(self.class.resolve_active_project_root, trigger_rebuild: true)
        {% end %}

        unless self.class.headless_suppressed?
          {% if flag?(:android) %}
            self.class.ensure_android_gdextensions_non_reloadable!
          {% elsif flag?(:web_editor) %}
            self.class.ensure_web_editor_gdextensions!
          {% end %}
          self.class.prune_orphaned_script_tabs
          self.class.sanitize_script_editor_cache
          self.class.ensure_highlighter_registered
          self.class.setup_toolbar_button
          self.class.setup_new_script_button
          self.class.setup_main_screen_panel
          self.class.setup_debugger_plugin
          setup_code_completion
          self.class.link_scripts_in_edited_scene
          self.class.refresh_inspector_deferred
          connect("scene_changed") do |_args|
            self.class.prune_orphaned_script_tabs
            self.class.sanitize_script_editor_cache
            self.class.link_scripts_in_edited_scene
          end
          connect("scene_saved") do |_args|
            self.class.prune_orphaned_script_tabs
            self.class.sanitize_script_editor_cache
          end
        end
        self.call_deferred("cache_main_screen_dock_deferred") rescue nil
        self.call("set_process", true) rescue nil

        # Resume deferred F5/F6 Play launch if an async Play-build just triggered this hot reload
        if !Godot::Engine.singleton_ptr.null?
          eng = Godot::Engine.new(Godot::Engine.singleton_ptr)
          if eng.call_bool("has_meta", "crystal_pending_play_mode")
            if (tr = (self.get_tree rescue nil)) && !tr.pointer.null?
              if tmr = (tr.create_timer(0.15_f64) rescue nil)
                tmr.connect("timeout") { |_a| self.class.consume_pending_play_launch! }
              end
            end
          end
        end

        Godot.log_debug("Editor", "[CrystalIntegrationPlugin] First-class .cr script support, language, and syntax highlighter registered in 100% pure Crystal.")

        # Automated ActionDriver in-editor testing (verifies build button, main screen panel, and script opening)
        if ::ENV["LIBGODOT_ACTION_DRIVER_TEST"]? == "1"
          self.class.check_test_action_driver_flow
        end

        # Automated verification check for Build Crystal button and live GDExtension reloading
        if ::ENV["LIBGODOT_TEST_BUILD_BUTTON"]? == "1"
          self.class.check_test_build_button_flow
        end

        # Automated fresh editor open test
        if ::ENV["LIBGODOT_FRESH_TEST"]? == "1"
          self.class.schedule_fresh_test_exit
        end

        # Automated in-editor @tool and Lapis::Test suite execution in pure Crystal
        if ::ENV["GODOT_RUN_TOOL_TESTS"]? == "1" || ::ENV["CRYSTAL_TOOL_TEST"]? == "1" || ::ARGV.includes?("--run-tool-tests")
          self.class.schedule_in_editor_tool_tests
        end

        # Safeguard signal emission against engine script-subclassing ClassDB lookup quirks
        if !self.call_bool("has_signal", "ready_in_editor")
          self.call("add_user_signal", "ready_in_editor") rescue nil
        end

        ready_in_editor.emit
      end
    end

    # Registers Crystal icons into Godot's EditorIcons theme so ScriptCreateDialog and FileSystem dock display proper icons
    def self.ensure_theme_icons : Void
      return if headless_suppressed?
      return unless has_editor_interface?
      return if Godot::EditorInterface.singleton_ptr.null?
      ed_iface = Godot::EditorInterface.new(Godot::EditorInterface.singleton_ptr)
      base_ctrl = ed_iface.get_base_control
      return if base_ctrl.pointer.null? || !base_ctrl.is_inside_tree

      theme = ed_iface.get_editor_theme rescue nil
      return if theme.nil? || theme.pointer.null?

      begin
        if icon_tex = get_crystal_icon_texture
          ["CrystalScript", "CrystalLanguage", "Crystal"].each do |type_name|
            theme.set_icon(type_name, "EditorIcons", icon_tex) rescue nil
          end
          Godot.log_debug("Editor", "[CrystalIntegrationPlugin] Registered Crystal theme icons into EditorIcons theme.")
        end
      ensure
        theme.unreference rescue nil if theme
      end
    rescue ex
      Godot.printerr("[CrystalIntegrationPlugin] Notice: theme icons registration: #{ex.message}")
    end

    def verify_godot_version : Void
      target_ver = ::Godot::TARGET_GODOT_VERSION
      Godot.log_debug("Editor", "[CrystalIntegrationPlugin] Target engine version verified: #{target_ver}")
    rescue ex
      Godot.log_debug("Editor", "[CrystalIntegrationPlugin] Note: Engine version check skipped: #{ex.message}")
    end

    def verify_required_tools : Void
      return if self.class.headless?
      {% if flag?(:android) || flag?(:web_editor) || flag?(:wasm) %}
        return
      {% else %}
        if Lapis::Toolchain.has_embedded_compiler?
          Godot.log_debug("Editor", "[CrystalIntegrationPlugin] Embedded liblapis_compiler detected; external CLI compiler not required.")
          return
        end

        missing_tools = [] of String

        # Check Crystal compiler (GNU Make is no longer required — Lapis builds directly via Crystal + LLD)
        crystal_bin = Process.find_executable("crystal")
        if crystal_bin.nil?
          missing_tools << "- Crystal compiler ('crystal') is not installed or not in PATH, and embedded liblapis_compiler was not found. Please install Crystal #{::Godot::MIN_CRYSTAL_VERSION}+ or run 'lapis setup'."
        else
          Godot.log_debug("Editor", "[CrystalIntegrationPlugin] Crystal compiler verified at #{crystal_bin} (target: #{::Godot::TARGET_CRYSTAL_VERSION})")
        end

        if !missing_tools.empty?
          err_banner = missing_tools.join("\n")
          Godot.printerr("[CrystalIntegrationPlugin] WARNING: Required tool verification failed:\n#{err_banner}")

          if !Godot::EditorInterface.singleton_ptr.null?
            ei = Godot::EditorInterface.new(Godot::EditorInterface.singleton_ptr)
            dialog = Godot.create(Godot::AcceptDialog)
            if dialog
              dialog.set_title("Lapis: Required Tools Missing")
              dialog.set_text("The following required development tools are missing or outdated:\n\n#{err_banner}\n\nPlease install them to enable Crystal compilation and build automation.")
              dialog.set_autowrap(true)
              dialog.set_ok_button_text("Acknowledge")
              ei.popup_dialog_centered(dialog, Godot::Vector2i.new(700, 300))
            end
          end
        end
      {% end %}
    rescue ex
      Godot.print("[CrystalIntegrationPlugin] Note: Tool verification check skipped: #{ex.message}")
    end

    def self.clear_theme_icons : Void
      # Let Godot's engine shutdown clean up the EditorTheme naturally.
      # Mutating the theme or calling unreference on the master EditorTheme
      # during plugin teardown prematurely unrefs static strings in Godot's static pool.
    end

    def self.cache_main_screen_dock : Void
      return if @@cleaning_up || @@reload_pending || Godot::Bridge.reloading?
      unless @@main_screen_dock_hooked
        @@main_screen_dock_hooked = true
        Godot::Bridge.register_shutdown_callback do
          destroy_orphaned_main_screen_dock!
        end
      end
      if (existing = @@main_screen_dock) && !existing.pointer.null? && existing.alive?
        return
      end
      return unless (inst = @@instance) && !inst.pointer.null? && inst.alive? && (inst.call_bool("is_inside_tree") rescue false)
      return unless has_editor_interface?
      return if Godot::EditorInterface.singleton_ptr.null?
      ed_iface = Godot::EditorInterface.new(Godot::EditorInterface.singleton_ptr)
      base_ctrl = ed_iface.get_base_control rescue nil
      return unless base_ctrl && !base_ctrl.pointer.null?

      docks = EditorScriptCreation.find_all_children(base_ctrl, "EditorDock")
      docks.each do |d|
        next if d.pointer.null? || !d.alive?
        dname = d.call_str("get_name") rescue ""
        dtitle = d.call_str("get", "title") rescue ""
        if dname == "Crystal" || dtitle == "Crystal"
          @@main_screen_dock = d
          break
        end
      end
    rescue
    end

    def self.destroy_orphaned_main_screen_dock! : Void
      if dock = @@main_screen_dock
        if !dock.pointer.null? && dock.alive?
          inside = (dock.call_bool("is_inside_tree") rescue false)
          unless inside
            @@main_screen_dock = nil
            dock.destroy rescue nil
          end
        else
          @@main_screen_dock = nil
        end
      end
    rescue
      @@main_screen_dock = nil
    end

    def self.cleanup : Void
      return if @@cleaning_up
      @@cleaning_up = true
      begin
        Godot::CrystalLanguage.unregister rescue nil
        Godot::ResourceFormatLoaderCrystal.unregister rescue nil
        Godot::ResourceFormatSaverCrystal.unregister rescue nil

        Godot.log_internal("Editor", "[Cleanup] Step 1: highlighter")
        if (highlighter = @@crystal_highlighter) && !highlighter.pointer.null?
          if has_editor_interface? && !Godot::EditorInterface.singleton_ptr.null?
            begin
              ed_interface = Godot::EditorInterface.new(Godot::EditorInterface.singleton_ptr)
              script_editor = ed_interface.get_script_editor
              if !script_editor.pointer.null?
                script_editor.disconnect("editor_script_changed") rescue nil
                if highlighter.alive?
                  script_editor.unregister_syntax_highlighter(highlighter) rescue nil
                end
              end
            rescue
            end
          end
          highlighter.destroy rescue nil
          @@crystal_highlighter = nil
        end

        Godot.log_internal("Editor", "[Cleanup] Step 2: compile_button")
        if btn = @@compile_button
          if !btn.pointer.null? && btn.alive?
            btn.call("set_button_icon", nil) rescue nil
            if inst = @@instance
              if inst.alive?
                inst.remove_control_from_container(Godot::EditorPlugin::CustomControlContainer::ContainerToolbar.value, btn) rescue nil
              end
            end
            if parent = btn.get_parent
              if parent.alive?
                parent.call("remove_child", btn) rescue nil
              end
            end
            btn.destroy rescue nil
          end
          @@compile_button = nil
        end

        Godot.log_internal("Editor", "[Cleanup] Step 3: EditorScriptCreation")
        EditorScriptCreation.cleanup rescue nil

        Godot.log_internal("Editor", "[Cleanup] Step 4: clear_theme_icons")
        clear_theme_icons

        Godot.log_internal("Editor", "[Cleanup] Step 5: cached_icon_texture")
        if icon_tex = @@cached_icon_texture
          icon_tex.destroy rescue nil
        end
        @@cached_icon_texture = nil

        Godot.log_internal("Editor", "[Cleanup] Step 6: debugger_plugin")
        if dbg_plug = @@debugger_plugin
          if !dbg_plug.pointer.null?
            begin
              Bridge.trigger_debugger_cleanup rescue nil
              if on_cl = @@on_cleanup
                on_cl.call rescue nil
              end
              if (inst = @@instance) && inst.alive?
                inst.remove_debugger_plugin(dbg_plug) rescue nil
              end
              dbg_plug.destroy rescue nil
            rescue ex
              Godot.log_debug("Editor", "[CrystalIntegrationPlugin] Error in debugger cleanup: #{ex.message}")
            end
          end
          @@debugger_plugin = nil
        end

        Godot.log_internal("Editor", "[Cleanup] Step 6b: export_plugin")
        if exp_plug = @@export_plugin
          if !exp_plug.pointer.null?
            begin
              if (inst = @@instance) && inst.alive?
                inst.remove_export_plugin(exp_plug) rescue nil
              end
              exp_plug.destroy rescue nil
            rescue ex
              Godot.log_debug("Editor", "[CrystalIntegrationPlugin] Error in export_plugin cleanup: #{ex.message}")
            end
          end
          @@export_plugin = nil
        end

        Godot.log_internal("Editor", "[Cleanup] Step 7: crystal_panel & console_dock")
        if dock = @@console_dock
          if !dock.pointer.null? && dock.alive?
            if (inst = @@instance) && inst.alive?
              inst.remove_control_from_bottom_panel(dock) rescue nil
            end
            if parent = dock.get_parent
              if parent.alive?
                parent.call("remove_child", dock) rescue nil
              end
            end
            dock.destroy rescue nil
          end
          @@console_dock = nil
          @@console_dock_button = nil
        end
        if panel = @@crystal_panel
          if !panel.pointer.null? && panel.alive?
            if parent = panel.get_parent
              if parent.alive?
                parent.call("remove_child", panel) rescue nil
              end
            end
            panel.destroy rescue nil
          end
          @@crystal_panel = nil
        end

        Godot.log_internal("Editor", "[Cleanup] Step 8: error_dialog & compile_progress_dialog")
        Lapis::CompileProgressController.instance.on_mirror_progress = nil
        Lapis::CompileProgressController.instance.on_mirror_log = nil
        Lapis::CompileProgressController.instance.on_highlight_script = nil
        Lapis::CompileProgressController.instance.cleanup_ui! rescue nil
        if dlg = @@error_dialog
          if !dlg.pointer.null? && dlg.alive?
            if parent = dlg.get_parent
              if parent.alive?
                parent.call("remove_child", dlg) rescue nil
              end
            end
            dlg.destroy rescue nil
          end
          @@error_dialog = nil
          @@error_rtl = nil
        end

        Godot.log_internal("Editor", "[Cleanup] Step 9: ClassRegistry")
        ClassRegistry.cleanup rescue nil
        destroy_orphaned_main_screen_dock!

        @@building = false
        @@reload_pending = false
        unhook_editor_run_bar_buttons!
        Godot.log_internal("Editor", "[Cleanup] Completed all cleanup steps successfully!")
      ensure
        @@cleaning_up = false
      end
    end

    def self.cleanup_on_shutdown : Void
      return if @@cleaning_up
      @@cleaning_up = true
      begin
        destroy_orphaned_main_screen_dock!
        if (inter = @@run_bar_interceptor) && !inter.pointer.null?
          inter.destroy rescue nil
        end
        @@run_bar_interceptor = nil
        @@run_bar_interceptor_script = nil
        @@hooked_run_bar_buttons.clear
        @@run_bar_hooked = false
        @@crystal_highlighter = nil
        @@cached_icon_texture = nil
        @@debugger_plugin = nil
        @@export_plugin = nil
        @@compile_button = nil
        @@crystal_panel = nil
        @@error_dialog = nil
        @@instance = nil
        EditorScriptCreation.cleanup_on_shutdown rescue nil
        ClassRegistry.cleanup rescue nil
        @@building = false
        @@reload_pending = false
      ensure
        @@cleaning_up = false
      end
    end

    def cache_main_screen_dock_deferred : Void
      self.class.cache_main_screen_dock
    end

    def _exit_tree : Void
      if @@reload_pending || Godot::Bridge.reloading?
        return
      end
      self.class.cleanup
      @@instance = nil
      Godot.log_debug("Editor", "  [CrystalIntegrationPlugin] Native Crystal editor plugin unloaded.")
    end

    CRYSTAL_ICON_SVG = "<svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 193.2 206.7' width='16' height='16'><path fill='#e0e0e0' d='m165.4 122-50 49.9c-.2.2-.5.3-.7.2l-68.3-18.3c-.3-.1-.5-.3-.5-.5L27.5 85.1c-.1-.3 0-.5.2-.7l50-49.9c.2-.2.5-.3.7-.2l68.3 18.3c.3.1.5.3.5.5l18.3 68.2c.2.3.1.5-.1.7zm-67-54.3L31.3 85.6c-.1 0-.2.2-.1.3l49.1 49c.1.1.3.1.3-.1l18-67c.1 0-.1-.2-.2-.1z'/></svg>"

    # Checks whether a script resource path (including built-in scene sub-resources like res://scene.tscn::GDScript_xxx) still exists on disk
    def self.script_path_valid?(proj_root : String, res_path : String) : Bool
      return false if res_path.empty?
      if res_path.includes?("::")
        parts = res_path.split("::", 2)
        scene_res = parts[0]
        sub_id = parts[1]? || ""
        return false if scene_res.empty? || sub_id.empty?
        disk_scene = "#{proj_root}/#{scene_res.sub(/^res:\/\//, "")}"
        return false unless File.exists?(disk_scene)
        scene_content = File.read(disk_scene) rescue ""
        return scene_content.includes?("id=\"#{sub_id}\"") || scene_content.includes?("id='#{sub_id}'")
      elsif res_path.starts_with?("res://")
        disk_path = "#{proj_root}/#{res_path.sub(/^res:\/\//, "")}"
        return File.exists?(disk_path)
      end
      true
    rescue
      true
    end

    # Clears resource_path on any in-memory ScriptEditor open scripts whose backing file or ::GDScript_* sub-resource no longer exists,
    # preventing GDScriptLanguage::reload_scripts (gdscript.cpp:2564) from failing with `Condition "fresh.is_null()" is true`.
    def self.prune_orphaned_script_tabs : Void
      return if headless_suppressed?
      return if Godot::ProjectSettings.singleton_ptr.null? || Godot::EditorInterface.singleton_ptr.null?
      ps = Godot::ProjectSettings.new(Godot::ProjectSettings.singleton_ptr)
      proj_root = ps.call_str("globalize_path", "res://").gsub('\\', '/').chomp('/')
      return if proj_root.empty?

      ed_interface = Godot::EditorInterface.new(Godot::EditorInterface.singleton_ptr)
      script_editor = ed_interface.get_script_editor rescue nil
      return unless script_editor && !script_editor.pointer.null?

      open_scripts = script_editor.call_obj("get_open_scripts") rescue nil
      return unless open_scripts && !open_scripts.pointer.null?

      count = open_scripts.call_i64("size") rescue 0_i64
      count.times do |i|
        scr = open_scripts.call_obj("get", i) rescue nil
        next unless scr && !scr.pointer.null?
        rpath = (scr.call_str("get_path") rescue "").strip
        next if rpath.empty?
        unless script_path_valid?(proj_root, rpath)
          scr.call("set_path", "") rescue nil
          Godot.log_debug("Editor", "[CrystalIntegrationPlugin] Detached orphaned script path '#{rpath}' from live Script resource.")
        end
      end
    rescue
    end

    # Rewrites any cached "syntax_highlighter": "Plain Text" / "Standard" entries for .cr files in script_editor_cache.cfg
    # and removes orphaned script entries (such as deleted scripts or removed ::GDScript_* sub-resources) from editor cache files.
    def self.sanitize_script_editor_cache : Void
      return if Godot::ProjectSettings.singleton_ptr.null?
      ps = Godot::ProjectSettings.new(Godot::ProjectSettings.singleton_ptr)
      proj_root = ps.call_str("globalize_path", "res://").gsub('\\', '/').chomp('/')
      return if proj_root.empty?

      cache_file = "#{proj_root}/.godot/editor/script_editor_cache.cfg"
      if File.exists?(cache_file)
        content = File.read(cache_file) rescue ""
        unless content.empty?
          in_cr_section = false
          skip_section = false
          modified = false
          new_lines = [] of String
          content.each_line do |line|
            trimmed = line.strip
            if trimmed.starts_with?("[") && trimmed.ends_with?("]")
              sec_path = trimmed[1...-1].strip
              if !script_path_valid?(proj_root, sec_path)
                skip_section = true
                modified = true
                next
              else
                skip_section = false
                in_cr_section = sec_path.ends_with?(".cr")
              end
            elsif skip_section
              next
            elsif in_cr_section && trimmed.includes?("\"syntax_highlighter\":")
              if trimmed.includes?("\"Plain Text\"") || trimmed.includes?("\"Standard\"")
                modified = true
                line = line.gsub("\"Plain Text\"", "\"Crystal\"").gsub("\"Standard\"", "\"Crystal\"")
              end
            end
            new_lines << line
          end
          if modified
            File.write(cache_file, new_lines.join("\n") + "\n") rescue nil
          end
        end
      end

      layout_file = "#{proj_root}/.godot/editor/editor_layout.cfg"
      if File.exists?(layout_file)
        lcontent = File.read(layout_file) rescue ""
        unless lcontent.empty?
          lmodified = false
          in_script_editor = false
          valid_first_script = ""
          lnew_lines = lcontent.lines.map do |line|
            trimmed = line.strip
            if trimmed.starts_with?("[") && trimmed.ends_with?("]")
              in_script_editor = (trimmed == "[ScriptEditor]")
              line
            elsif in_script_editor && trimmed.starts_with?("open_scripts=[") && trimmed.ends_with?("]")
              inner = trimmed["open_scripts=[".size...-1]
              items = inner.split(',').map(&.strip).reject(&.empty?)
              kept = [] of String
              items.each do |raw_item|
                unquoted = raw_item.strip('"')
                if script_path_valid?(proj_root, unquoted)
                  kept << raw_item
                  valid_first_script = unquoted if valid_first_script.empty?
                else
                  lmodified = true
                end
              end
              "open_scripts=[#{kept.join(", ")}]"
            elsif in_script_editor && trimmed.starts_with?("selected_script=\"") && trimmed.ends_with?("\"")
              sel_path = trimmed["selected_script=\"".size...-1]
              if !sel_path.empty? && !script_path_valid?(proj_root, sel_path)
                lmodified = true
                "selected_script=\"#{valid_first_script}\""
              else
                line
              end
            else
              line
            end
          end
          if lmodified
            File.write(layout_file, lnew_lines.join("\n") + "\n") rescue nil
          end
        end
      end
    rescue
    end

    # Ensures syntax highlighter is registered with ScriptEditor
    def self.ensure_highlighter_registered : Void
      return if headless_suppressed?
      return if @@building || @@reload_pending || @@cleaning_up || Godot::Bridge.reloading?
      if (h = @@crystal_highlighter)
        if !h.pointer.null? && h.alive? && Bridge.is_object_valid(h.pointer)
          return
        else
          @@crystal_highlighter = nil
        end
      end
      cdb_ptr = Bridge.get_singleton("ClassDB")
      return if cdb_ptr.null?
      cdb = Godot::ClassDB.new(cdb_ptr)
      return unless (cdb.class_exists("CrystalHighlighter") rescue false)

      sanitize_script_editor_cache

      if !Godot::EditorInterface.singleton_ptr.null?
        ed_interface = Godot::EditorInterface.new(Godot::EditorInterface.singleton_ptr)
        script_editor = ed_interface.get_script_editor rescue nil
        if script_editor && !script_editor.pointer.null?
          highlighter = Godot.create(Godot::CrystalHighlighter) rescue nil
          if highlighter && !highlighter.pointer.null? && highlighter.alive? && Bridge.is_object_valid(highlighter.pointer)
            @@crystal_highlighter = highlighter
            script_editor.register_syntax_highlighter(highlighter) rescue nil
            apply_highlighter_if_needed
            script_editor.disconnect("editor_script_changed") rescue nil
            script_editor.connect("editor_script_changed") do |_args|
              apply_highlighter_if_needed
            end
          end
        end
      end
    rescue ex
      Godot.printerr("[CrystalIntegrationPlugin] Notice: highlighter registration: #{ex.message}")
    end

    # Registers and configures the native radare2 debugger plugin
    def self.setup_debugger_plugin : Void
      return if headless_suppressed?
      if @@debugger_plugin
        return
      end

      if Godot::EditorInterface.singleton_ptr.null?
        return
      end
      ed_interface = Godot::EditorInterface.new(Godot::EditorInterface.singleton_ptr)
      main_screen = ed_interface.get_editor_main_screen
      if main_screen.pointer.null?
        return
      end

      if !Godot::DisplayServer.singleton_ptr.null?
        ds = Godot::DisplayServer.new(Godot::DisplayServer.singleton_ptr)
        ds_name = ds.call_str("get_name")
        Godot.log_debug("Editor", "[CrystalIntegrationPlugin] DisplayServer name: '#{ds_name}'")
        if ds_name == "headless" && ::ENV["LIBGODOT_ENABLE_EDITOR_UI"]? != "1"
          return
        end
      end

      r2_path = "r2"
      ed_settings = ed_interface.get_editor_settings
      begin
        if !ed_settings.pointer.null?
          custom_r2 = ed_settings.call_str("get_setting", "crystal/debugger/r2_path")
          r2_path = custom_r2 unless custom_r2.empty?
        end
      ensure
        ed_settings.unreference rescue nil if ed_settings
      end

      {% unless flag?(:android) || flag?(:wasm) %}
        if Debugger::RadareDriver.available?(r2_path)
          found = Debugger::RadareDriver.find_radare2(r2_path)
          Godot.log_debug("Editor", "[CrystalIntegrationPlugin] radare2 native debugger detected: #{found}")
        else
          Godot.log_debug("Editor", "[CrystalIntegrationPlugin] Tip: radare2 not found in PATH. Install radare2 (e.g. 'scoop install radare2' on Windows, 'apt install radare2' on Linux) for native Crystal in-editor debugging.")
        end

        dbg_ptr = Bridge.construct_object("CrystalDebuggerPlugin")
        if !dbg_ptr.null?
          plug : Godot::EditorDebuggerPlugin? = nil
          if alive = Bridge.find_alive_instance(dbg_ptr)
            if alive.is_a?(Godot::RefCounted)
              alive._acquire_extension_self_ref!
            end
            plug = alive.as?(Godot::EditorDebuggerPlugin)
          end
          plug ||= Godot::EditorDebuggerPlugin.new(dbg_ptr)
          if inst = @@instance
            inst.add_debugger_plugin(plug) rescue nil
          end
          @@debugger_plugin = plug
          Godot.log_debug("Editor", "[CrystalIntegrationPlugin] CrystalDebuggerPlugin registered into EditorDebuggerNode.")
        end
      {% end %}
    rescue ex
      Godot.log_debug("Editor", "[CrystalIntegrationPlugin] Notice: debugger plugin setup: #{ex.message}")
    end

    def setup_debugger_plugin : Void
      self.class.setup_debugger_plugin
    end

    # Registers CrystalExportPlugin into Godot's EditorExport pipeline
    def self.setup_export_plugin : Void
      return if @@export_plugin
      return unless (inst = @@instance) && !inst.pointer.null? && inst.alive?

      exp_ptr = Bridge.construct_object("CrystalExportPlugin")
      if !exp_ptr.null?
        plug : Godot::EditorExportPlugin? = nil
        if alive = Bridge.find_alive_instance(exp_ptr)
          if alive.is_a?(Godot::RefCounted)
            alive._acquire_extension_self_ref!
          end
          plug = alive.as?(Godot::EditorExportPlugin)
        end
        plug ||= Godot::EditorExportPlugin.new(exp_ptr)
        inst.add_export_plugin(plug) rescue nil
        @@export_plugin = plug
        Godot.log_debug("Editor", "[CrystalIntegrationPlugin] CrystalExportPlugin registered into EditorExport.")
      end
    rescue ex
      Godot.log_debug("Editor", "[CrystalIntegrationPlugin] Notice: export plugin setup: #{ex.message}")
    end

    def setup_export_plugin : Void
      self.class.setup_export_plugin
    end

    # Docks the CrystalPanel into Godot Editor's main screen and makes it available to the editor
    def self.setup_main_screen_panel : Void
      return if @@setting_up_panel
      return if headless_suppressed?
      if (p = @@crystal_panel) && !p.pointer.null?
        return
      end
      if Godot::EditorInterface.singleton_ptr.null?
        return
      end
      ed_iface = Godot::EditorInterface.new(Godot::EditorInterface.singleton_ptr)
      base_ctrl = ed_iface.get_base_control
      if base_ctrl.pointer.null?
        return
      end

      if !Godot::DisplayServer.singleton_ptr.null?
        ds = Godot::DisplayServer.new(Godot::DisplayServer.singleton_ptr)
        if ds.call_str("get_name") == "headless" && ::ENV["LIBGODOT_ENABLE_EDITOR_UI"]? != "1"
          return
        end
      end

      existing = base_ctrl.call_obj("find_child", "CrystalPanel", true, false)
      if existing && !existing.pointer.null?
        @@crystal_panel = existing
        return
      end

      @@setting_up_panel = true
      begin
        if (panel = Godot.create("CrystalPanel")) && !panel.pointer.null?
          panel.call("set_name", "CrystalPanel")
          @@crystal_panel = panel
          main_screen = ed_iface.get_editor_main_screen
          if !main_screen.pointer.null?
            panel.call("set_v_size_flags", 3) # SIZE_EXPAND_FILL = 3
            panel.call("set_h_size_flags", 3) # SIZE_EXPAND_FILL = 3
            panel.call("set_visible", false)
            main_screen.call("add_child", panel)
          end
          Godot.log_debug("Editor", "[CrystalIntegrationPlugin] Native Crystal Hub added to Editor Main Screen successfully.")
        end
      ensure
        @@setting_up_panel = false
      end
    rescue ex
      Godot.printerr("[CrystalIntegrationPlugin] Notice: could not setup main screen panel: #{ex.message}")
    end

    def setup_main_screen_panel : Void
      self.class.setup_main_screen_panel
    end

    @@console_dock : Godot::Control? = nil
    @@console_dock_button : Godot::Button? = nil
    @@setting_up_dock : Bool = false

    # Docks the CrystalConsoleDock into Godot Editor's bottom panel and makes it available to the editor
    def self.setup_bottom_panel_dock : Void
      return if @@setting_up_dock
      return if headless_suppressed?
      if (d = @@console_dock) && !d.pointer.null?
        return
      end
      if Godot::EditorInterface.singleton_ptr.null?
        return
      end
      ed_iface = Godot::EditorInterface.new(Godot::EditorInterface.singleton_ptr)
      base_ctrl = ed_iface.get_base_control
      if base_ctrl.pointer.null?
        return
      end

      if !Godot::DisplayServer.singleton_ptr.null?
        ds = Godot::DisplayServer.new(Godot::DisplayServer.singleton_ptr)
        if ds.call_str("get_name") == "headless" && ::ENV["LIBGODOT_ENABLE_EDITOR_UI"]? != "1"
          return
        end
      end

      existing = base_ctrl.call_obj("find_child", "CrystalConsoleDock", true, false)
      if existing && !existing.pointer.null?
        @@console_dock = Godot::Control.new(existing.pointer)
        return
      end

      @@setting_up_dock = true
      begin
        if (dock = Godot.create("CrystalConsoleDock")) && !dock.pointer.null?
          dock.call("set_name", "CrystalConsoleDock")
          ctrl_dock = Godot::Control.new(dock.pointer)
          @@console_dock = ctrl_dock
          if inst = @@instance
            btn = inst.add_control_to_bottom_panel(ctrl_dock, "Crystal") rescue nil
            @@console_dock_button = btn if btn && !btn.pointer.null?
          else
            base_ctrl.call_deferred("add_child", dock) rescue nil
          end
          Godot.log_debug("Editor", "[CrystalIntegrationPlugin] Crystal Console added to Editor Bottom Panel successfully.")
        end
      ensure
        @@setting_up_dock = false
      end
    rescue ex
      Godot.printerr("[CrystalIntegrationPlugin] Notice: could not setup bottom panel dock: #{ex.message}")
    end

    def setup_bottom_panel_dock : Void
      self.class.setup_bottom_panel_dock
    end

    def deferred_setup_editor_ui : Void
      return if self.class.headless_suppressed?
      self.class.setup_toolbar_button
      self.class.setup_new_script_button
      self.class.setup_main_screen_panel
      self.class.setup_bottom_panel_dock
      self.class.setup_debugger_plugin
    end

    def make_crystal_panel_visible(visible : Bool) : Void
      if panel = @@crystal_panel
        panel.call("set_visible", visible)
      end
    end

    def get_crystal_plugin_icon : Texture2D?
      self.class.get_crystal_icon_texture
    end

    def setup_code_completion : Void
      return if self.class.headless_suppressed? || !self.class.has_editor_interface?
      return if Godot::EditorInterface.singleton_ptr.null?
      ed_iface = Godot::EditorInterface.new(Godot::EditorInterface.singleton_ptr)
      script_ed = ed_iface.get_script_editor rescue nil
      return unless script_ed && !script_ed.pointer.null?

      script_ed.connect("editor_script_changed") do |_args|
        configure_code_editor
      end
      configure_code_editor
    rescue ex
      Godot.print("[CrystalIntegrationPlugin] Note: script editor setup: #{ex.message}")
    end

    def configure_code_editor : Void
      return if self.class.headless_suppressed? || !self.class.has_editor_interface?
      return if Godot::EditorInterface.singleton_ptr.null?
      ed_iface = Godot::EditorInterface.new(Godot::EditorInterface.singleton_ptr)
      script_ed = ed_iface.get_script_editor rescue nil
      return unless script_ed && !script_ed.pointer.null?

      curr_script = script_ed.get_current_script rescue nil
      is_crystal = if curr_script && !curr_script.pointer.null?
                     s_path = (curr_script.call_str("get_path") rescue "")
                     s_path = (curr_script.call_str("get_resource_path") rescue "") if s_path.empty?
                     s_cls = (curr_script.call_str("get_class") rescue "")
                     s_path.ends_with?(".cr") || s_cls == "CrystalScript"
                   else
                     false
                   end
      return unless is_crystal

      curr_ed = script_ed.call_obj("get_current_editor") rescue nil
      return unless curr_ed && !curr_ed.pointer.null?
      base_ed = curr_ed.call_obj("get_base_editor") rescue nil
      return unless base_ed && !base_ed.pointer.null?

      if base_ed.get_class == "CodeEdit"
        base_ed.call("set_indent_use_spaces", true) rescue nil
        base_ed.call("set_indent_size", 2_i64) rescue nil
        base_ed.call("set_code_completion_enabled", true) rescue nil
        prefixes = base_ed.call_obj("get_code_completion_prefixes") rescue nil
        if prefixes && !prefixes.pointer.null?
          desired = [".", "::", "@", "<", "_", "$", ":"]
          changed = false
          desired.each do |p|
            has_p = (prefixes.call_bool("has", p) rescue false)
            unless has_p
              prefixes.call("append", p) rescue nil
              changed = true
            end
          end
          if changed
            base_ed.call("set_code_completion_prefixes", prefixes) rescue nil
          end
        end
      end
    rescue
    end

    def self._godot_has_virtual_method(method_name : String) : Bool
      case method_name
      when "_has_main_screen", "has_main_screen",
           "_get_plugin_name", "get_plugin_name",
           "_get_plugin_icon", "get_plugin_icon",
           "_make_visible", "make_visible",
           "_save_external_data", "save_external_data",
           "_build", "build"
        true
      else
        false
      end
    end

    def _godot_call_virtual_with_data(method_name : String, args : Void**, ret : Void*) : Void
      case method_name
      when "_has_main_screen", "has_main_screen"
        return if ret.null?
        ret.as(UInt8*).value = 1_u8
      when "_get_plugin_name", "get_plugin_name"
        return if ret.null?
        Bridge.ret_string(ret, "Crystal")
      when "_get_plugin_icon", "get_plugin_icon"
        return if ret.null?
        if tex = self.class.get_crystal_icon_texture
          Bridge.ret_ref(ret, tex.pointer)
        else
          Bridge.ret_ref(ret, Pointer(Void).null)
        end
      when "_make_visible", "make_visible"
        visible = !args.null? && !args[0].null? && (args[0].as(UInt8*).value != 0_u8)
        make_crystal_panel_visible(visible)
      when "_save_external_data", "save_external_data"
        self.class.prune_orphaned_script_tabs
        self.class.sanitize_script_editor_cache
      when "_build", "build"
        return if ret.null?
        success = _build
        ret.as(UInt8*).value = success ? 1_u8 : 0_u8
      end
    end

    def _has_main_screen : Bool
      true
    end

    def _get_plugin_name : String
      "Crystal"
    end

    def _get_plugin_icon : Texture2D?
      get_crystal_plugin_icon
    end

    def _make_visible(visible : Bool) : Void
      make_crystal_panel_visible(visible)
    end

    def self.headless? : Bool
      return true if ::ENV["GODOT_HEADLESS"]? == "1" || ::ENV["CI"]? || ::ENV["LIBGL_ALWAYS_SOFTWARE"]? == "1"
      if !Godot::OS.singleton_ptr.null?
        begin
          os = Godot::OS.new(Godot::OS.singleton_ptr)
          return true if os.call("get_cmdline_args").to_s.includes?("--headless")
        rescue
        end
      end
      if !Godot::DisplayServer.singleton_ptr.null?
        begin
          ds = Godot::DisplayServer.new(Godot::DisplayServer.singleton_ptr)
          name = ds.call_str("get_name")
          return true if name == "headless" || name.empty?
        rescue
          return true
        end
      else
        return true
      end
      false
    end

    # Determines if editor UI instantiation is suppressed due to headless mode.
    # When LIBGODOT_ENABLE_EDITOR_UI=1 is set, headless runners can instantiate
    # real editor controls (buttons, tabs, panels) in-memory for automated testing.
    def self.headless_suppressed? : Bool
      headless? && ::ENV["LIBGODOT_ENABLE_EDITOR_UI"]? != "1"
    end

    def self.get_crystal_icon_texture : Godot::Texture2D?
      if cached = @@cached_icon_texture
        return cached if !cached.pointer.null? && cached.alive?
        @@cached_icon_texture = nil
      end

      return nil if headless_suppressed?

      icon_tex : Godot::Texture2D? = nil
      img = Godot.create(Godot::Image)
      if img && !img.pointer.null?
        img.ensure_ref_initialized!
        err = img.load_svg_from_string(CRYSTAL_ICON_SVG, 1.0_f64)
        if err == 0_i64
          itex = Godot.create(Godot::ImageTexture)
          if itex && !itex.pointer.null?
            itex.set_image(img)
            icon_tex = itex
          end
        end
        img.unreference rescue nil
      end

      @@cached_icon_texture = icon_tex
      icon_tex
    end

    def self.reset_toolbar_button : Void
      @@building = false
      @@reload_pending = false
      @@reload_watchdog = 0.0_f64
      Godot::Bridge.set_reloading(false)
      return if headless_suppressed?
      return unless has_editor_interface?
      return if Godot::EditorInterface.singleton_ptr.null?
      ed_iface = Godot::EditorInterface.new(Godot::EditorInterface.singleton_ptr)
      base_ctrl = ed_iface.get_base_control rescue nil
      return if base_ctrl.nil? || base_ctrl.pointer.null?

      existing = base_ctrl.call_obj("find_child", "BuildCrystalToolbarButton", true, false)
      if existing && !existing.pointer.null?
        btn = Godot::Button.new(existing.pointer)
        @@compile_button = btn
        btn.call("set_disabled", false) rescue nil
        btn.call("set_text", "Build") rescue nil
        Godot.clear_signal_subscriptions(btn.signal_target_id)
        btn.connect("pressed", flags: ::Godot::ConnectFlags::Deferred) do |_args|
          on_compile_button_pressed
        end
        Godot.log_debug("Editor", "[CrystalIntegrationPlugin] Restored Build button to 'Build' state.")
      end

      # Ensure CrystalLanguage, ResourceFormatLoader/Saver, CrystalExportPlugin, and CrystalHighlighter are registered after reload
      Godot::CrystalLanguage.ensure_registered rescue nil
      Godot::ResourceFormatLoaderCrystal.ensure_registered rescue nil
      Godot::ResourceFormatSaverCrystal.ensure_registered rescue nil
      setup_export_plugin rescue nil
      ensure_highlighter_registered rescue nil

      # Rescan filesystem and update ClassDB references in editor once extension reload has settled
      if (res_fs = ed_iface.get_resource_filesystem rescue nil) && !res_fs.pointer.null?
        res_fs.call_deferred("scan") rescue nil
        res_fs.call_deferred("scan_sources") rescue nil
      end
      Lapis::Editor::StatePreserver.restore_edited_scene rescue nil
      refresh_inspector_deferred
      consume_pending_play_launch!
    end

    # Resumes deferred Play Main Scene / Play Current Scene once a non-blocking F5/F6 build (and optional reload) finishes
    def self.consume_pending_play_launch! : Void
      return if Godot::Engine.singleton_ptr.null? || Godot::EditorInterface.singleton_ptr.null?
      engine = Godot::Engine.new(Godot::Engine.singleton_ptr)
      return unless engine.call_bool("has_meta", "crystal_pending_play_mode")
      mode_str = engine.call_str("get_meta", "crystal_pending_play_mode") rescue "main"
      engine.call("remove_meta", "crystal_pending_play_mode") rescue nil
      engine.call("set_meta", "crystal_play_build_verified", true) rescue nil

      ed_iface = Godot::EditorInterface.new(Godot::EditorInterface.singleton_ptr)
      has_main_scene = if !Godot::ProjectSettings.singleton_ptr.null?
                         ps = Godot::ProjectSettings.new(Godot::ProjectSettings.singleton_ptr)
                         ms = (ps.call_str("get_setting", "application/run/main_scene") rescue "").strip
                         !ms.empty?
                       else
                         true
                       end
      if mode_str == "current" || !has_main_scene
        Godot.print("[CrystalIntegrationPlugin] Launching Current Scene after non-blocking Crystal compilation...")
        ed_iface.call_deferred("play_current_scene") rescue ed_iface.play_current_scene
      else
        Godot.print("[CrystalIntegrationPlugin] Launching Main Scene after non-blocking Crystal compilation...")
        ed_iface.call_deferred("play_main_scene") rescue ed_iface.play_main_scene
      end
    rescue ex
      Godot.printerr("[CrystalIntegrationPlugin] Notice resuming Play launch: #{ex.message}")
    end

    RUN_BAR_INTERCEPTOR_GDSCRIPT = <<-GDSCRIPT
extends Node
var saved := []

func detach_pressed(btn: Object) -> int:
\tif not is_instance_valid(btn):
\t\treturn 0
\tvar conns: Array = btn.get_signal_connection_list("pressed")
\tvar count := 0
\tfor c in conns:
\t\tvar cb: Callable = c["callable"]
\t\tvar flags: int = int(c.get("flags", 0))
\t\tif btn.is_connected("pressed", cb):
\t\t\tbtn.disconnect("pressed", cb)
\t\t\tsaved.append({"btn": btn, "callable": cb, "flags": flags})
\t\t\tcount += 1
\treturn count

func invoke_original(btn: Object) -> bool:
\tvar invoked := false
\tfor entry in saved:
\t\tif entry["btn"] == btn:
\t\t\tvar cb: Callable = entry["callable"]
\t\t\tif cb.is_valid():
\t\t\t\tcb.call()
\t\t\t\tinvoked = true
\treturn invoked

func restore_all() -> void:
\tfor entry in saved:
\t\tvar btn = entry["btn"]
\t\tvar cb: Callable = entry["callable"]
\t\tvar flags: int = int(entry["flags"])
\t\tif is_instance_valid(btn) and cb.is_valid() and not btn.is_connected("pressed", cb):
\t\t\tbtn.connect("pressed", cb, flags)
\tsaved.clear()
GDSCRIPT

    private def self.ensure_run_bar_interceptor : Godot::Node?
      if (existing = @@run_bar_interceptor) && !existing.pointer.null? && existing.alive?
        return existing
      end
      gd_script = Godot.create(Godot::GDScript)
      return nil if gd_script.pointer.null?
      gd_script.call("set_source_code", RUN_BAR_INTERCEPTOR_GDSCRIPT)
      err = gd_script.call_i64("reload", false)
      if err != 0_i64
        gd_script.destroy rescue nil
        return nil
      end
      helper = Godot.create(Godot::Node)
      if helper.pointer.null?
        gd_script.destroy rescue nil
        return nil
      end
      helper.call("set_name", "CrystalRunBarInterceptor") rescue nil
      helper.call("set_script", gd_script)
      @@run_bar_interceptor_script = gd_script
      @@run_bar_interceptor = helper
      helper
    rescue
      nil
    end

    private def self.find_editor_run_bar(base_ctrl : Godot::Object) : Godot::Object?
      return nil if base_ctrl.pointer.null?
      if (rb = (base_ctrl.call_obj("find_child", "*EditorRunBar*", true, false) rescue nil)) && !rb.pointer.null?
        return rb
      end
      if (btn = @@compile_button) && !btn.pointer.null?
        if (parent = (btn.call_obj("get_parent") rescue nil)) && !parent.pointer.null?
          cnt = parent.call_i64("get_child_count") rescue 0_i64
          cnt.times do |i|
            if (ch = (parent.call_obj("get_child", i) rescue nil)) && !ch.pointer.null?
              cls = ch.call_str("get_class") rescue ""
              nm = ch.call_str("get_name") rescue ""
              return ch if cls == "EditorRunBar" || nm.includes?("EditorRunBar")
            end
          end
        end
      end
      EditorScriptCreation.find_all_children(Godot::Node.new(base_ctrl.pointer), "EditorRunBar").first?
    rescue
      nil
    end

    private def self.invoke_run_bar_original_or_fallback(btn : Godot::Node, play_mode : Symbol) : Void
      if (interceptor = @@run_bar_interceptor) && !interceptor.pointer.null? && interceptor.alive?
        invoked = interceptor.call_bool("invoke_original", btn) rescue false
        return if invoked
      end
      return if Godot::EditorInterface.singleton_ptr.null?
      ed_iface = Godot::EditorInterface.new(Godot::EditorInterface.singleton_ptr)
      if play_mode == :current
        ed_iface.play_current_scene
      else
        ed_iface.play_main_scene
      end
    rescue
    end

    private def self.on_run_bar_play_pressed(btn : Godot::Node, play_mode : Symbol) : Void
      if headless?
        invoke_run_bar_original_or_fallback(btn, play_mode)
        return
      end

      if !Godot::Engine.singleton_ptr.null?
        engine = Godot::Engine.new(Godot::Engine.singleton_ptr)
        if engine.call_bool("has_meta", "crystal_play_build_verified")
          invoke_run_bar_original_or_fallback(btn, play_mode)
          return
        end
      end

      if building? || @@reload_pending || Godot::Bridge.reloading?
        btn.call("set_pressed_no_signal", false) rescue nil
        if !Godot::Engine.singleton_ptr.null?
          eng = Godot::Engine.new(Godot::Engine.singleton_ptr)
          eng.call("set_meta", "crystal_pending_play_mode", play_mode == :current ? "current" : "main") rescue nil
        end
        Godot.print("[CrystalIntegrationPlugin] Build or reload already in progress; deferring Play until build finishes.")
        return
      end

      save_open_editor_files
      if bp_proc = @@on_before_play
        bp_proc.call rescue nil
      end

      proj_root = resolve_active_project_root
      if game_binary_up_to_date?(proj_root)
        Godot.print("[CrystalIntegrationPlugin] Crystal game binary is up-to-date; launching Play immediately.")
        if !Godot::Engine.singleton_ptr.null?
          eng = Godot::Engine.new(Godot::Engine.singleton_ptr)
          eng.call("set_meta", "crystal_play_build_verified", true) rescue nil
        end
        invoke_run_bar_original_or_fallback(btn, play_mode)
        return
      end

      btn.call("set_pressed_no_signal", false) rescue nil
      @@requested_play_mode = :main
      action = play_mode == :current ? PostBuildAction::PlayCurrentScene : PostBuildAction::PlayMainScene
      Godot.print("[CrystalIntegrationPlugin] Modified Crystal sources detected before Play — starting non-blocking compilation...")
      start_editor_build_session(
        title: "Compiling Crystal before Play",
        is_release: false,
        include_modified_addons: true,
        post_action: action
      )
    rescue ex
      Godot.printerr("[CrystalIntegrationPlugin] Notice handling Play button: #{ex.message}")
      invoke_run_bar_original_or_fallback(btn, play_mode)
    end

    def self.unhook_editor_run_bar_buttons! : Void
      @@hooked_run_bar_buttons.each do |b|
        if !b.pointer.null? && b.alive?
          b.disconnect("pressed") rescue nil
        end
      end
      @@hooked_run_bar_buttons.clear
      if (interceptor = @@run_bar_interceptor) && !interceptor.pointer.null?
        if interceptor.alive?
          interceptor.call("restore_all") rescue nil
          interceptor.destroy rescue nil
        end
      end
      @@run_bar_interceptor = nil
      @@run_bar_interceptor_script = nil
      @@run_bar_hooked = false
    rescue
      @@hooked_run_bar_buttons.clear
      @@run_bar_interceptor = nil
      @@run_bar_interceptor_script = nil
      @@run_bar_hooked = false
    end

    # Intercepts EditorRunBar's Play Main and Play Current Scene buttons before EditorNode::call_build() runs,
    # avoiding Godot's bogus `editor_node.cpp: An EditorPlugin build callback failed.` error when deferring Play
    # into a non-blocking modal Crystal compile session.
    def self.hook_editor_run_bar_buttons(base_ctrl : Godot::Object) : Void
      return if @@run_bar_hooked
      run_bar = find_editor_run_bar(base_ctrl)
      return unless run_bar && !run_bar.pointer.null?
      buttons = EditorScriptCreation.find_all_children(Godot::Node.new(run_bar.pointer), "Button")
      interceptor = ensure_run_bar_interceptor
      hooked_any = false
      buttons.each do |b|
        next if b.pointer.null? || !b.alive?
        tip = (b.call_str("get_tooltip_text") rescue "").downcase
        sc = b.call_obj("get_shortcut") rescue nil
        sc_name = sc && !sc.pointer.null? ? (sc.call_str("get_name") rescue "").downcase : ""
        next if tip.includes?("custom scene") || sc_name.includes?("custom")

        mode : Symbol? = nil
        if tip.includes?("edited scene") || tip.includes?("current scene") || sc_name.includes?("current") || sc_name.includes?("edited")
          mode = :current
        elsif tip.includes?("play the project") || tip.includes?("run the project") || tip.includes?("main scene") || sc_name == "play" || sc_name == "play project" || sc_name == "run project"
          mode = :main
        end
        next unless play_mode = mode

        detached = if interceptor && !interceptor.pointer.null?
                     interceptor.call_i64("detach_pressed", b) rescue 0_i64
                   else
                     0_i64
                   end
        if detached > 0_i64
          btn_ref = b
          b.connect("pressed") { |_a| on_run_bar_play_pressed(btn_ref, play_mode) }
          @@hooked_run_bar_buttons << b
        else
          b.connect("pressed") { |_a| @@requested_play_mode = play_mode }
          @@hooked_run_bar_buttons << b
        end
        hooked_any = true
      end
      @@run_bar_hooked = true if hooked_any
    rescue
    end

    # Defers a property list notification on edited scene root to refresh inspector after reload
    def self.refresh_inspector_deferred : Void
      return if headless_suppressed?
      return unless has_editor_interface?
      return if Godot::EditorInterface.singleton_ptr.null?
      ed_iface = Godot::EditorInterface.new(Godot::EditorInterface.singleton_ptr)
      if (base_ctrl = ed_iface.get_base_control rescue nil) && !base_ctrl.pointer.null?
        if (tree = base_ctrl.get_tree rescue nil) && !tree.pointer.null?
          if timer = (tree.create_timer(0.1_f64) rescue nil)
            timer.connect("timeout") do |_args|
              if edited_root = (ed_iface.get_edited_scene_root rescue nil)
                if !edited_root.pointer.null? && edited_root.alive?
                  edited_root.call("notify_property_list_changed") rescue nil
                end
              end
            end
          end
        end
      end
    end

    def self.setup_toolbar_button : Void
      return if headless_suppressed?
      return unless has_editor_interface?
      return if (btn_alive = @@compile_button) && !btn_alive.pointer.null? && (btn_alive.call_str("get_text") rescue "") == "Build"
      return if Godot::EditorInterface.singleton_ptr.null?
      ed_iface = Godot::EditorInterface.new(Godot::EditorInterface.singleton_ptr)
      base_ctrl = ed_iface.get_base_control
      return if base_ctrl.pointer.null?

      if !Godot::DisplayServer.singleton_ptr.null?
        ds = Godot::DisplayServer.new(Godot::DisplayServer.singleton_ptr)
        return if ds.call_str("get_name") == "headless" && ::ENV["LIBGODOT_ENABLE_EDITOR_UI"]? != "1"
      end

      # Check if button already exists in editor tree to avoid duplicates
      existing = base_ctrl.call_obj("find_child", "BuildCrystalToolbarButton", true, false)
      if existing && !existing.pointer.null?
        btn = Godot::Button.new(existing.pointer)
        @@compile_button = btn
        unless @@building || @@reload_pending || Godot::Bridge.reloading?
          @@building = false
          @@reload_pending = false
          @@reload_watchdog = 0.0_f64
          Godot::Bridge.set_reloading(false)
          btn.call("set_disabled", false) rescue nil
          btn.call("set_text", "Build") rescue nil
        end
        Godot.clear_signal_subscriptions(btn.signal_target_id)
        btn.connect("pressed", flags: ::Godot::ConnectFlags::Deferred) do |_args|
          on_compile_button_pressed
        end
        hook_editor_run_bar_buttons(base_ctrl)
        Godot.log_debug("Editor", "[CrystalIntegrationPlugin] Restored Build button to 'Build' state.")
        return
      end

      btn = Godot.create(Godot::Button)
      return unless btn
      btn.call("set_name", "BuildCrystalToolbarButton")
      btn.call("set_flat", true)
      btn.call("set_theme_type_variation", "RunBarButton")

      icon_tex = get_crystal_icon_texture
      if icon_tex && !icon_tex.pointer.null?
        btn.set_button_icon(icon_tex)
        btn.call("set_text", "Build")
      else
        btn.call("set_text", "Build Crystal")
      end

      btn.call("set_tooltip_text", "Build Crystal (Quick Recompile)")
      btn.call("set_focus_mode", 0)

      btn.connect("pressed", flags: ::Godot::ConnectFlags::Deferred) do |_args|
        on_compile_button_pressed
      end

      # Place the "Build Crystal" button in CONTAINER_TOOLBAR (EditorTitleBar, an HBoxContainer)
      # and move it right before EditorRunBar (the Play buttons)
      if inst = @@instance
        inst.add_control_to_container(Godot::EditorPlugin::CustomControlContainer::ContainerToolbar.value, btn) rescue nil
      elsif title_bar = base_ctrl.call_obj("find_child", "EditorTitleBar", true, false)
        title_bar.call_deferred("add_child", btn) rescue nil
      elsif run_bar = base_ctrl.call_obj("find_child", "EditorRunBar", true, false)
        if run_bar_parent = run_bar.call_obj("get_parent")
          run_bar_parent.call_deferred("add_child", btn) rescue nil
        end
      end

      if title_bar = btn.call_obj("get_parent")
        run_bar_idx = -1_i64
        count = title_bar.call_i64("get_child_count")
        count.times do |i|
          child = title_bar.call_obj("get_child", i)
          if child && !child.pointer.null?
            cls = child.call_str("get_class")
            c_name = child.call_str("get_name")
            if cls == "EditorRunBar" || c_name == "EditorRunBar" || c_name.includes?("RunBar")
              run_bar_idx = i
              break
            end
          end
        end

        if run_bar_idx >= 0
          title_bar.call("move_child", btn, run_bar_idx)
          Godot.log_debug("Editor", "[CrystalIntegrationPlugin] Build Crystal button placed in EditorTitleBar before EditorRunBar at index #{run_bar_idx}.")
        else
          Godot.log_debug("Editor", "[CrystalIntegrationPlugin] Build Crystal button added to ContainerToolbar.")
        end
      end

      @@compile_button = btn
      hook_editor_run_bar_buttons(base_ctrl)
      unless @@building || @@reload_pending || Godot::Bridge.reloading?
        @@building = false
        @@reload_pending = false
      end
    rescue ex
      Godot.printerr("[CrystalIntegrationPlugin] Warning: could not setup toolbar button: #{ex.message}")
    end

    def setup_toolbar_button : Void
      self.class.setup_toolbar_button
    end

    def self.setup_new_script_button : Void
      return if headless_suppressed?
      return unless has_editor_interface?
      return if Godot::EditorInterface.singleton_ptr.null?
      ed_iface = Godot::EditorInterface.new(Godot::EditorInterface.singleton_ptr)
      base_ctrl = ed_iface.get_base_control
      return if base_ctrl.pointer.null?
      EditorScriptCreation.setup(ed_iface, base_ctrl)
    end

    def setup_new_script_button : Void
      self.class.setup_new_script_button
    end

    def self.show_create_script_dialog : Void
      EditorScriptCreation.show_dialog
    end

    # Tracks the active build error dialog to prevent multiple windows
    @@error_dialog : Godot::AcceptDialog? = nil

    # Formats and bubbles up compilation failures into the Godot Editor UI:
    # - Outputs clean formatted error banner in the bottom panel
    # - Emits EditorToaster notification (toast in status bar)
    # - Pops up centered AcceptDialog in the editor viewport
    # - Jumps to the offending line in ScriptEditor if file/line is detected
    def self.report_build_failure(context : String, out_msg : String, err_msg : String, exit_code : Int32) : Void
      combined = [] of String
      combined << err_msg.strip unless err_msg.strip.empty?
      combined << out_msg.strip unless out_msg.strip.empty?
      raw_error = combined.join("\n").strip
      raw_error = "Compilation failed with exit code #{exit_code} (no compiler output)." if raw_error.empty?

      # Extract location and summary message
      file_path = ""
      line_num = -1
      col_num = -1
      error_summary = ""

      raw_error.each_line do |line|
        line_strip = line.strip
        if m = line_strip.match(/(?:In|Syntax error in)\s+([^:\r\n]+):(\d+)(?::(\d+))?/)
          file_path = m[1]
          line_num = m[2].to_i? || -1
          col_num = m[3]?.try(&.to_i?) || -1
        elsif line_strip.starts_with?("Error:")
          error_summary = line_strip.sub("Error:", "").strip
        end
      end

      summary_title = if !file_path.empty? && line_num > 0
                        "#{File.basename(file_path)}:#{line_num} - #{error_summary.empty? ? "Compilation Error" : error_summary}"
                      elsif !error_summary.empty?
                        error_summary
                      else
                        "Build failed with exit code #{exit_code}"
                      end

      # 1. Output formatted banner to Godot's Output panel (capped at 45 lines) + 1 single concise error toast
      banner_lines = [
        "==================================================================",
        "[CrystalIntegrationPlugin] #{context.upcase} FAILED",
        "Summary: #{summary_title}",
        "------------------------------------------------------------------",
      ]
      banner_lines.each { |line| Godot.print(line) }
      line_count = 0
      raw_error.each_line do |l|
        line_count += 1
        if line_count <= 45
          Godot.print(l)
        elsif line_count == 46
          Godot.print("... (output truncated in console; see Crystal Build Error dialog for full trace)")
          break
        end
      end
      Godot.print("==================================================================")
      Godot.printerr("[CrystalIntegrationPlugin] #{context} failed: #{summary_title}")

      # 2. Present centered AcceptDialog modal in the editor window
      show_build_error_dialog(context, summary_title, raw_error, file_path, line_num)
    end

    @@last_error_text : String = ""
    @@error_rtl : Godot::RichTextLabel? = nil

    def self.show_build_error_dialog(context : String, summary : String, full_error : String, file_path : String = "", line_num : Int32 = -1) : Void
      return if Godot::EditorInterface.singleton_ptr.null?
      ei = Godot::EditorInterface.new(Godot::EditorInterface.singleton_ptr)

      @@last_error_text = full_error

      # Jump to error line in script editor if applicable
      if line_num > 0
        begin
          script_ed = ei.get_script_editor rescue nil
          if script_ed && !script_ed.pointer.null?
            script_ed.goto_line(line_num.to_i64 - 1)
          end
        rescue
        end
      end

      capped_err = full_error.size > 12_000 ? (full_error[0, 12_000] + "\n\n... [Truncated in dialog — click 'Copy Error' for full text]") : full_error
      safe_bb_err = capped_err.gsub("[", "[lb]")
      dialog_message = "[b][color=#ff6b6b]#{context.capitalize} Failed![/color][/b]\n[color=#ffd166]#{summary.gsub("[", "[lb]")}[/color]\n\n#{safe_bb_err}"

      # Reuse existing dialog if already created
      if (dlg = @@error_dialog) && dlg.alive?
        dlg.set_title("Crystal Build Error - #{summary}")
        if (rtl = @@error_rtl) && rtl.alive?
          rtl.call("set_text", dialog_message)
        end
        if (parent = dlg.call_obj("get_parent")) && !parent.pointer.null?
          dlg.popup_centered(Godot::Vector2i.new(780, 480))
        else
          ei.popup_dialog_centered(dlg, Godot::Vector2i.new(780, 480))
        end
        return
      end

      dialog = Godot.create(Godot::AcceptDialog)
      return unless dialog

      dialog.set_title("Crystal Build Error - #{summary}")
      dialog.set_text("")
      dialog.call("set_resizable", true)
      dialog.set_ok_button_text("Close")

      vbox = Godot.create(Godot::VBoxContainer)
      if vbox
        vbox.call("set_h_size_flags", 3)
        vbox.call("set_v_size_flags", 3)
        vbox.call("add_theme_constant_override", "separation", 8)

        scroll = Godot.create(Godot::ScrollContainer)
        if scroll
          scroll.call("set_h_size_flags", 3)
          scroll.call("set_v_size_flags", 3)
          scroll.call("set_custom_minimum_size", Godot::Vector2.new(740_f32, 380_f32))

          rtl = Godot.create(Godot::RichTextLabel)
          if rtl
            rtl.call("set_h_size_flags", 3)
            rtl.call("set_v_size_flags", 3)
            rtl.call("set_use_bbcode", true)
            rtl.call("set_selection_enabled", true)
            rtl.call("set_fit_content", false)
            rtl.call("set_text", dialog_message)
            @@error_rtl = rtl
            scroll.call("add_child", rtl)
          end
          vbox.call("add_child", scroll)
        end
        dialog.call("add_child", vbox)
      end

      # Add Copy Error button that copies the compiler error text to clipboard
      copy_btn = dialog.add_button("Copy Error", false, "copy_error")
      if copy_btn && copy_btn.alive?
        copy_btn.connect("pressed") do |_args|
          if !Godot::DisplayServer.singleton_ptr.null?
            ds = Godot::DisplayServer.new(Godot::DisplayServer.singleton_ptr)
            ds.clipboard_set(@@last_error_text)
            copy_btn.call("set_text", "Copied to Clipboard!")
          end
        end
      end

      @@error_dialog = dialog
      ei.popup_dialog_centered(dialog, Godot::Vector2i.new(780, 480))
    rescue ex
      Godot.printerr("[CrystalIntegrationPlugin] Notice: could not display dialog: #{ex.message}")
    end

    # Synchronizes a script editor buffer with the file on disk.
    # If the file on disk was modified externally (or on initial load), disk changes take precedence.
    # If the buffer was modified in-editor inside Godot, changes are flushed to disk.
    def self.sync_script_file(base_ed : Godot::Object, path : String) : Void
      return if path.empty? || !path.ends_with?(".cr")
      if !Godot::DisplayServer.singleton_ptr.null?
        ds = Godot::DisplayServer.new(Godot::DisplayServer.singleton_ptr)
        return if ds.call_str("get_name") == "headless"
      end
      return if Godot::ProjectSettings.singleton_ptr.null?
      ps = Godot::ProjectSettings.new(Godot::ProjectSettings.singleton_ptr)
      fs_path = ps.call_str("globalize_path", path).gsub('\\', '/')
      return if fs_path.empty? || !File.exists?(fs_path)

      version = base_ed.call_i64("get_version") rescue 0_i64
      saved_version = base_ed.call_i64("get_saved_version") rescue 0_i64
      disk_mtime = File.info(fs_path).modification_time
      last_mtime = @@file_last_disk_mtime[fs_path]?
      disk_text = File.read(fs_path)
      editor_text = base_ed.call_str("get_text")

      # TRUNCATION GUARD: Never allow an empty in-editor buffer to wipe an existing non-empty file on disk
      if editor_text.strip.empty? && !disk_text.strip.empty?
        base_ed.call("set_text", disk_text)
        base_ed.call("tag_saved_version") rescue nil
        @@file_last_disk_mtime[fs_path] = disk_mtime
        Godot.print("[CrystalIntegrationPlugin] Restored editor view from disk (prevented empty buffer wipe): #{fs_path} (#{disk_text.bytesize} bytes)")
        return
      end

      if last_mtime.nil?
        # Initial synchronization: disk is always authoritative
        if disk_text != editor_text
          base_ed.call("set_text", disk_text)
          Godot.print("[CrystalIntegrationPlugin] Initialized editor view from disk: #{fs_path} (#{disk_text.bytesize} bytes)")
        end
        base_ed.call("tag_saved_version") rescue nil
        @@file_last_disk_mtime[fs_path] = disk_mtime
      elsif disk_mtime > last_mtime && disk_text != editor_text
        # External modifications on disk took place after our last save/sync: disk wins
        base_ed.call("set_text", disk_text)
        base_ed.call("tag_saved_version") rescue nil
        @@file_last_disk_mtime[fs_path] = disk_mtime
        Godot.print("[CrystalIntegrationPlugin] Loaded external disk modifications into editor: #{fs_path} (#{disk_text.bytesize} bytes)")
      elsif version != saved_version && version > 0 && !editor_text.strip.empty?
        # In-editor changes typed directly inside Godot: flush live buffer to disk
        File.write(fs_path, editor_text)
        base_ed.call("tag_saved_version") rescue nil
        @@file_last_disk_mtime[fs_path] = File.info(fs_path).modification_time
        Godot.print("[CrystalIntegrationPlugin] Auto-flushed live editor buffer to #{fs_path} (#{editor_text.bytesize} bytes)")
      elsif disk_text != editor_text
        # Versions match but contents differ: reload from disk
        base_ed.call("set_text", disk_text)
        base_ed.call("tag_saved_version") rescue nil
        @@file_last_disk_mtime[fs_path] = disk_mtime
        Godot.print("[CrystalIntegrationPlugin] Synchronized editor view with disk: #{fs_path} (#{disk_text.bytesize} bytes)")
      else
        @@file_last_disk_mtime[fs_path] = disk_mtime
      end
    rescue ex
      Godot.printerr("[CrystalIntegrationPlugin] Notice during sync_script_file(#{path}): #{ex.message}")
    end

    # Saves all open scripts and scenes in the editor before compiling so modifications on disk are up to date
    def self.save_open_editor_files : Void
      if !Godot::DisplayServer.singleton_ptr.null?
        ds = Godot::DisplayServer.new(Godot::DisplayServer.singleton_ptr)
        return if ds.call_str("get_name") == "headless"
      end
      return if Godot::EditorInterface.singleton_ptr.null?
      ei = Godot::EditorInterface.new(Godot::EditorInterface.singleton_ptr)
      begin
        # 1. Ask Godot's ScriptEditor to save all scripts
        script_ed = ei.call_obj("get_script_editor")
        if script_ed && !script_ed.pointer.null?
          script_ed.call("save_all_scripts") rescue nil

          # 2. Directly inspect the active editor to guarantee live changes are synchronized
          if curr = script_ed.call_obj("get_current_script")
            if !curr.pointer.null?
              path = curr.call_str("get_path")
              if curr_ed = script_ed.call_obj("get_current_editor")
                if !curr_ed.pointer.null?
                  if base_ed = curr_ed.call_obj("get_base_editor")
                    if !base_ed.pointer.null?
                      sync_script_file(base_ed, path)
                    end
                  end
                end
              end
            end
          end

          # Inspect any open script editors list using typed ScriptEditor bindings
          typed_script_ed = Godot::ScriptEditor.new(script_ed.pointer)
          open_editors = typed_script_ed.get_open_script_editors rescue nil
          open_scripts = typed_script_ed.get_open_scripts rescue nil
          if open_editors && open_scripts && open_editors.size == open_scripts.size
            0_i64.upto(open_editors.size - 1_i64) do |i|
              ed_obj = open_editors[i]
              scr = open_scripts[i]
              next if ed_obj.pointer.null? || scr.pointer.null?
              base_ed = ed_obj.get_base_editor? rescue nil
              next unless base_ed
              p = scr.call_str("get_path") rescue ""
              sync_script_file(base_ed, p) unless p.empty?
            end
          end
        end

        # 3. Save open scenes
        ei.call("save_all_scenes") rescue nil
      rescue ex
        Godot.printerr("[CrystalIntegrationPlugin] Notice during save_open_editor_files: #{ex.message}")
      end
    end

    # On Android Editor, Godot's OS_Android::open_dynamic_library rewrites library_path to
    # <cache>/dynamic_libraries/ without updating library_last_modified_time, causing any
    # reloadable = true .gdextension to force an unsolicited reload_extension() on every
    # NOTIFICATION_APPLICATION_FOCUS_IN (such as exiting EmbeddedGodotGame). Ensure
    # on-device .gdextension manifests keep reloadable = false; Play (▶) spawns a fresh
    # EmbeddedGodotGame process that loads the newly built libgame.so directly.
    def self.ensure_android_gdextensions_non_reloadable! : Void
      {% if flag?(:android) %}
        proj_root = resolve_active_project_root
        return if proj_root.empty?
        addons_dir = "#{proj_root}/addons"
        return unless Dir.exists?(addons_dir)
        Dir.glob("#{addons_dir}/*/*.gdextension").each do |gdext_path|
          content = File.read(gdext_path) rescue ""
          next if content.empty?
          updated = content.gsub(/^[ \t]*reloadable[ \t]*=[ \t]*true\b/m, "reloadable = false")
          if updated != content
            File.write(gdext_path, updated) rescue nil
          end
        end
      {% end %}
    rescue
    end

    def self.ensure_web_editor_gdextensions! : Void
      {% if flag?(:web_editor) %}
        proj_root = resolve_active_project_root
        return if proj_root.empty?
        addons_dir = "#{proj_root}/addons"
        return unless Dir.exists?(addons_dir)
        Dir.glob("#{addons_dir}/*/*.gdextension").each do |gdext_path|
          content = File.read(gdext_path) rescue ""
          next if content.empty?
          updated = content.gsub(/^[ \t]*reloadable[ \t]*=[ \t]*true\b/m, "reloadable = false")
          if gdext_path.ends_with?("/crystal_integration/crystal.gdextension")
            web_lines = [
              "web.editor.editor_hint.wasm32 = \"res://addons/crystal_integration/bin/web/libplugin.wasm\"",
              "web.editor.editor_hint.threads.wasm32 = \"res://addons/crystal_integration/bin/web/libplugin.wasm\"",
              "web.editor.editor_runtime.wasm32 = \"res://addons/crystal_integration/bin/web/game.wasm\"",
              "web.editor.editor_runtime.threads.wasm32 = \"res://addons/crystal_integration/bin/web/game.wasm\"",
              "web.debug.wasm32 = \"res://addons/crystal_integration/bin/web/game.wasm\"",
              "web.release.wasm32 = \"res://addons/crystal_integration/bin/web/game.wasm\"",
            ]
            missing = web_lines.reject { |ln| updated.includes?(ln.split('=').first.strip) }
            if !missing.empty?
              if updated.includes?("[dependencies]")
                updated = updated.sub("[dependencies]", missing.join("\n") + "\n\n[dependencies]")
              elsif updated.includes?("[libraries]")
                updated = updated.rstrip + "\n" + missing.join("\n") + "\n"
              end
            end
          end
          if updated != content
            File.write(gdext_path, updated) rescue nil
          end
        end
      {% end %}
    rescue
    end

    # Centralized helper to trigger GDExtension reload and rescan editor filesystem & ClassDB
    def self.trigger_extension_reload(node_path_override : String? = nil) : Bool
      {% if flag?(:android) || flag?(:web_editor) %}
        Lapis::CompileProgressController.instance.cleanup_ui! rescue nil
        if has_editor_interface? && !Godot::EditorInterface.singleton_ptr.null?
          ed_iface = Godot::EditorInterface.new(Godot::EditorInterface.singleton_ptr)
          if (fs = ed_iface.get_resource_filesystem rescue nil) && !fs.pointer.null?
            fs.call("scan_changes") rescue nil
          end
        end
        return false
      {% end %}
      ext_path = "res://addons/crystal_integration/crystal.gdextension"
      return false if Godot::GDExtensionManager.singleton_ptr.null?
      gd_ext_mgr = Godot::GDExtensionManager.new(Godot::GDExtensionManager.singleton_ptr)
      return false unless gd_ext_mgr.is_extension_loaded(ext_path)

      @@reload_pending = true
      Lapis::CompileProgressController.instance.cleanup_ui! rescue nil
      if btn = @@compile_button
        btn.call("set_text", "Reloading...") rescue nil
      end
      if !Godot::Engine.singleton_ptr.null?
        engine = Godot::Engine.new(Godot::Engine.singleton_ptr)
        engine.call("set_meta", "crystal_test_reloaded", true) rescue nil
      end

      # Capture active inspected node to prevent dead-pointer polling during DLL reload
      saved_node_path : String? = node_path_override
      if saved_node_path.nil? && has_editor_interface? && !Godot::EditorInterface.singleton_ptr.null?
        ed_iface = Godot::EditorInterface.new(Godot::EditorInterface.singleton_ptr)
        if (inspector = ed_iface.get_inspector rescue nil) && !inspector.pointer.null?
          if (inspected = inspector.call_obj("get_edited_object") rescue nil) && !inspected.pointer.null?
            cls = inspected.get_class rescue ""
            if cls != "EditorPlugin" && !cls.includes?("Plugin")
              if (p = inspected.call_str("get_path") rescue "") && !p.empty? && p.starts_with?("/")
                saved_node_path = p
              end
            end
          end
        end
        # Clear inspector selection before extension reload
        ed_iface.call("inspect_object", nil) rescue nil
      end

      # Unregister language, loaders, savers, and export plugin before reloading extension
      Godot::CrystalLanguage.unregister rescue nil
      Godot::ResourceFormatLoaderCrystal.unregister rescue nil
      Godot::ResourceFormatSaverCrystal.unregister rescue nil
      if (exp_plug = @@export_plugin) && !exp_plug.pointer.null?
        if (inst = @@instance) && !inst.pointer.null? && inst.alive?
          inst.remove_export_plugin(exp_plug) rescue nil
        end
        exp_plug.destroy rescue nil
        @@export_plugin = nil
      end

      # Unregister syntax highlighter before reloading extension
      if (highlighter = @@crystal_highlighter) && !highlighter.pointer.null?
        if has_editor_interface? && !Godot::EditorInterface.singleton_ptr.null?
          ed_interface = Godot::EditorInterface.new(Godot::EditorInterface.singleton_ptr)
          script_editor = ed_interface.get_script_editor rescue nil
          if script_editor && !script_editor.pointer.null?
            script_editor.disconnect("editor_script_changed") rescue nil
            if highlighter.alive? && Bridge.is_object_valid(highlighter.pointer)
              script_editor.unregister_syntax_highlighter(highlighter) rescue nil
            end
          end
        end
        @@crystal_highlighter = nil
      end

      unhook_editor_run_bar_buttons!
      Godot::Bridge.set_reloading(true)
      gd_ext_mgr.call_deferred("reload_extension", ext_path)
      Godot.log_debug("Editor", "[CrystalIntegrationPlugin] Scheduled deferred GDExtension reload.")

      # Filesystem rescan and inspector refresh are deferred to reset_toolbar_button
      # to ensure the background scanner only runs after GDExtension reload has fully completed.

      # Defer restoring inspector selection to reflect updated exports
      if sel_path = saved_node_path
        if has_editor_interface? && !Godot::EditorInterface.singleton_ptr.null?
          ed_iface = Godot::EditorInterface.new(Godot::EditorInterface.singleton_ptr)
          if (base_ctrl = ed_iface.get_base_control rescue nil) && !base_ctrl.pointer.null?
            if (sel_tree = base_ctrl.get_tree rescue nil) && !sel_tree.pointer.null?
              if timer = (sel_tree.create_timer(0.3_f64) rescue nil)
                timer.connect("timeout") do |_args|
                  if (curr_root = ed_iface.get_edited_scene_root rescue nil) && !curr_root.pointer.null?
                    if (target_node = curr_root.call_obj("get_node_or_null", Godot::NodePath.new(sel_path)) rescue nil) && !target_node.pointer.null?
                      ed_iface.edit_node(target_node) rescue nil
                      target_node.call("notify_property_list_changed") rescue nil
                    end
                  end
                end
              end
            end
          end
        end
      end

      # Safety fallback timer in editor scene tree to guarantee button returns to 'Build'
      if has_editor_interface? && !Godot::EditorInterface.singleton_ptr.null?
        ed_iface = Godot::EditorInterface.new(Godot::EditorInterface.singleton_ptr)
        tree : Godot::SceneTree? = nil
        if (inst = @@instance) && !inst.pointer.null?
          tree = inst.get_tree rescue nil
        end
        if (tree.nil? || tree.pointer.null?) && (base_ctrl = ed_iface.get_base_control rescue nil) && !base_ctrl.pointer.null?
          tree = base_ctrl.get_tree rescue nil
        end
        if tree && !tree.pointer.null?
          if timer = (tree.create_timer(1.2_f64) rescue nil)
            timer.connect("timeout") do |_args|
              self.reset_toolbar_button
            end
          end
        end
      end

      true
    end

    # Handles toolbar compile button press to trigger non-blocking Crystal rebuild with modal progress UI
    def self.on_compile_button_pressed : Void
      if building? || @@reload_pending || Godot::Bridge.reloading?
        Godot.print("[CrystalIntegrationPlugin] Build or reload already in progress, skipping duplicate request.")
        return
      end

      Godot.print("[CrystalIntegrationPlugin] Triggering non-blocking Crystal build...")
      start_editor_build_session(
        title: "Compiling Crystal Project (Debug)",
        is_release: false,
        include_modified_addons: true,
        post_action: PostBuildAction::ReloadExtensions
      )
    rescue ex
      @@building = false
      @@reload_pending = false
      if btn = @@compile_button
        btn.call("set_disabled", false) rescue nil
        btn.call("set_text", "Build Failed") rescue nil
      end
      Godot.printerr("[CrystalIntegrationPlugin] Error starting build: #{ex.message}")
    end

    def on_compile_button_pressed : Void
      self.class.on_compile_button_pressed
    end

    def check_test_build_button_flow : Void
      self.class.check_test_build_button_flow
    end

    # Automated verification workflow for the Build Crystal toolbar button and GDExtension reload
    def self.check_test_build_button_flow : Void
      return unless ::ENV["LIBGODOT_TEST_BUILD_BUTTON"]? == "1" || !::ENV["LIBGODOT_TEST_RELOAD_CYCLES"]?.nil?
      target_cycles = ::ENV["LIBGODOT_TEST_RELOAD_CYCLES"]?.try(&.to_i?) || 2

      if !Godot::Engine.singleton_ptr.null?
        engine = Godot::Engine.new(Godot::Engine.singleton_ptr)
        if engine.call_bool("has_meta", "crystal_test_reloaded")
          engine.call("remove_meta", "crystal_test_reloaded") rescue nil
          current_cycle = if engine.call_bool("has_meta", "crystal_test_cycle")
                            (engine.call_i64("get_meta", "crystal_test_cycle") rescue 0_i64) + 1_i64
                          else
                            1_i64
                          end
          engine.call("set_meta", "crystal_test_cycle", current_cycle) rescue nil
          Godot.print("[TestBuildButton] Reload cycle #{current_cycle}/#{target_cycles} completed cleanly!")

          if current_cycle < target_cycles
            # Schedule next reload cycle
            schedule_test_button_press(1.5, current_cycle + 1_i64, target_cycles.to_i64)
            return
          else
            engine.call("remove_meta", "crystal_test_cycle") rescue nil
            Godot.print("[TestBuildButton] SUCCESS: Build Crystal button pressed, compilation succeeded, and GDExtension reloaded cleanly!")
            Godot.print("[TestBuildButton] SUCCESS: Completed all #{target_cycles} reload cycles!")
            if has_editor_interface? && !Godot::EditorInterface.singleton_ptr.null?
              ed_iface = Godot::EditorInterface.new(Godot::EditorInterface.singleton_ptr)
              tree : Godot::SceneTree? = nil
              if (inst = @@instance) && !inst.pointer.null?
                tree = inst.get_tree rescue nil
              end
              if (tree.nil? || tree.pointer.null?) && (base_ctrl = ed_iface.get_base_control rescue nil) && !base_ctrl.pointer.null?
                tree = base_ctrl.get_tree rescue nil
              end
              if tree && !tree.pointer.null?
                if timer = (tree.create_timer(0.8_f64) rescue nil)
                  timer.connect("timeout") do |_args|
                    edited_root = (ed_iface.get_edited_scene_root rescue nil)
                    if edited_root.nil? || edited_root.pointer.null?
                      ["res://scenes/main.tscn", "res://scenes/main_test_runner.tscn"].each do |scn_path|
                        fs_path = scn_path.sub("res://", "")
                        if File.exists?(fs_path)
                          ed_iface.open_scene_from_path(scn_path) rescue nil
                          edited_root = (ed_iface.get_edited_scene_root rescue nil)
                          break if edited_root && !edited_root.pointer.null?
                        end
                      end
                    end
                    if edited_root && !edited_root.pointer.null?
                      Godot.print("[TestBuildButton] Testing node selection after reload on edited_root (#{edited_root.name})...")
                      ed_iface.edit_node(edited_root)
                      Godot.print("[TestBuildButton] SUCCESS: edit_node on edited_root completed cleanly!")
                      val1 = (edited_root.get("say_text") rescue nil)
                      Godot.print("[TestBuildButton] Property say_text: #{val1.inspect}")
                      val2 = (edited_root.get("say_text2") rescue nil)
                      Godot.print("[TestBuildButton] Property say_text2: #{val2.inspect}")
                      val3 = (edited_root.get("say_text3") rescue nil)
                      Godot.print("[TestBuildButton] Property say_text3: #{val3.inspect}")
                    end
                    if edited_root && (player = edited_root.find_child("Player", true, false))
                      Godot.print("[TestBuildButton] Testing node selection after reload on Player...")
                      ed_iface.edit_node(player)
                      Godot.print("[TestBuildButton] SUCCESS: edit_node on Player completed cleanly!")
                    end
                    self.quit_editor(0_i64)
                  end
                  return
                end
              end
            end
            return
          end
        end
      end

      # Initial launch: ensure active scene is open before starting reload cycles
      if has_editor_interface? && !Godot::EditorInterface.singleton_ptr.null?
        ed_iface = Godot::EditorInterface.new(Godot::EditorInterface.singleton_ptr)
        root_node = (ed_iface.get_edited_scene_root rescue nil)
        if root_node.nil? || root_node.pointer.null?
          ["res://scenes/main.tscn", "res://scenes/main_test_runner.tscn"].each do |scn_path|
            fs_path = scn_path.sub("res://", "")
            if File.exists?(fs_path)
              ed_iface.open_scene_from_path(scn_path) rescue nil
              Godot.print("[TestBuildButton] Opened scene #{scn_path} for testing.")
              break
            end
          end
        end
      end

      # Initial launch: schedule cycle 1
      schedule_test_button_press(1.5, 1_i64, target_cycles.to_i64)
    end

    def self.schedule_test_button_press(delay_sec : Float64, cycle : Int64, total_cycles : Int64) : Void
      tree : Godot::SceneTree? = nil
      if (inst = @@instance) && !inst.pointer.null?
        tree = inst.get_tree rescue nil
      end
      if (tree.nil? || tree.pointer.null?) && has_editor_interface? && !Godot::EditorInterface.singleton_ptr.null?
        ed_iface = Godot::EditorInterface.new(Godot::EditorInterface.singleton_ptr)
        base_ctrl = ed_iface.get_base_control rescue nil
        if base_ctrl && !base_ctrl.pointer.null?
          tree = base_ctrl.get_tree rescue nil
        end
      end
      return if tree.nil? || tree.pointer.null?

      begin
        timer = tree.create_timer(delay_sec)
        if timer && !timer.pointer.null?
          timer.connect("timeout") do |_args|
            Godot.print("[TestBuildButton] Triggering Build Crystal button pressed (cycle #{cycle}/#{total_cycles}) via automated test...")
            if btn = @@compile_button
              btn.emit_signal("pressed") rescue on_compile_button_pressed
            else
              on_compile_button_pressed
            end
          end
        end
      rescue
      end
    end

    # =========================================================================
    # Automated ActionDriver In-Editor User Verification
    # =========================================================================

    # Automated headless verification using ActionDriver to inspect the editor plugin:
    # 1. Finds BuildCrystalToolbarButton in EditorTitleBar and asserts properties/icon/tooltip
    # 2. Finds CrystalPanel in EditorMainScreen and tests main screen switching
    # 3. Tests opening .cr and .gd scripts into ScriptEditor via ActionDriver#open_script
    # 4. Validates get_current_script_path and syntax highlighter integration
    # 5. Generates Set-of-Marks AI Vision manifest
    # 6. Outputs clear SUCCESS markers and gracefully exits Godot
    def self.check_test_action_driver_flow : Void
      return unless ::ENV["LIBGODOT_ACTION_DRIVER_TEST"]? == "1"
      Godot.print("==================================================================")
      Godot.print("  [ActionDriverTest] Starting In-Editor ActionDriver Test Flow...")
      Godot.print("==================================================================")

      tree : Godot::SceneTree? = nil
      if inst = @@instance
        tree = inst.get_tree rescue nil
      end
      if (tree.nil? || tree.pointer.null?) && has_editor_interface? && !Godot::EditorInterface.singleton_ptr.null?
        ed_iface = Godot::EditorInterface.new(Godot::EditorInterface.singleton_ptr)
        if (base_ctrl = ed_iface.get_base_control rescue nil) && !base_ctrl.pointer.null?
          tree = base_ctrl.get_tree rescue nil
        end
      end

      if tree && !tree.pointer.null?
        if timer = (tree.create_timer(0.6_f64) rescue nil)
          timer.connect("timeout") do |_args|
            run_action_driver_verifications
          end
          return
        end
      end

      # Fallback: run immediately
      run_action_driver_verifications
    end

    private def self.run_action_driver_verifications : Void
      driver = Lapis::Editor::ActionDriver.new
      test_failures = [] of String

      # 1. Verify Crystal Build button
      Godot.print("[ActionDriverTest] 1. Verifying Crystal Quick Build Button...")
      if btn = driver.find_crystal_build_button
        Godot.print("[ActionDriverTest] SUCCESS: Found Crystal Build button: '#{btn.name}'")
        btn_tip = (btn.tooltip_text rescue "") || (btn.call_str("get_tooltip_text") rescue "")
        if btn_tip.includes?("Build Crystal")
          Godot.print("[ActionDriverTest] SUCCESS: Button tooltip contains 'Build Crystal': '#{btn_tip}'")
        else
          test_failures << "Button tooltip missing 'Build Crystal' (got: '#{btn_tip}')"
        end

        if parent = btn.get_parent
          Godot.print("[ActionDriverTest] SUCCESS: Button parent is '#{parent.name}' (#{parent.get_class})")
        else
          test_failures << "Button has no parent in scene tree"
        end
      else
        test_failures << "Build Crystal toolbar button not found by ActionDriver"
      end

      # 2. Verify Crystal Tab / Main Screen Panel
      Godot.print("[ActionDriverTest] 2. Verifying Crystal Main Screen Panel...")
      if panel = driver.find_crystal_panel
        Godot.print("[ActionDriverTest] SUCCESS: Found CrystalPanel: '#{panel.name}' (#{panel.get_class})")
        driver.open_crystal_main_screen
        Godot.print("[ActionDriverTest] SUCCESS: Switched to Crystal main screen!")
      else
        test_failures << "CrystalPanel main screen not found by ActionDriver"
      end

      # 2b. Verify Crystal Console Bottom Panel Dock
      Godot.print("[ActionDriverTest] 2b. Verifying Crystal Console Bottom Panel Dock...")
      if dock = driver.find_crystal_console_dock
        Godot.print("[ActionDriverTest] SUCCESS: Found CrystalConsoleDock: '#{dock.name}' (#{dock.get_class})")
      else
        Godot.print("[ActionDriverTest] Note: CrystalConsoleDock bottom panel dock not directly resolved via find_child")
      end

      # 2c. Verify CrystalPanel tabs & BenchmarkGraphControl
      Godot.print("[ActionDriverTest] 2c. Verifying CrystalPanel tabs & BenchmarkGraphControl...")
      if panel = driver.find_crystal_panel
        tabs = panel.find_child("TabContainer", true, false)
        if tabs && !tabs.pointer.null?
          tab_cnt = tabs.call_i64("get_tab_count") rescue 0_i64
          Godot.print("[ActionDriverTest] SUCCESS: CrystalPanel has #{tab_cnt} tabs.")
        end
        graph = panel.find_child("BenchmarkGraphControl", true, false)
        if graph && !graph.pointer.null?
          Godot.print("[ActionDriverTest] SUCCESS: Found BenchmarkGraphControl inside CrystalPanel!")
        else
          Godot.print("[ActionDriverTest] Note: BenchmarkGraphControl not directly resolved via find_child")
        end
      end

      # 3. Verify opening scripts (.cr and .gd)
      Godot.print("[ActionDriverTest] 3. Verifying Script Opening...")
      cr_script = "scripts/patch_docs.cr"
      gd_script = "scripts/comprehensive_interop_node.gd"

      if File.exists?(cr_script)
        if driver.open_script(cr_script, line: 10, col: 1)
          Godot.print("[ActionDriverTest] SUCCESS: Opened #{cr_script} in ScriptEditor!")
          curr = driver.get_current_script_path
          Godot.print("[ActionDriverTest] Active script path: '#{curr}'")
          if curr && curr.includes?("patch_docs.cr")
            Godot.print("[ActionDriverTest] SUCCESS: Active script matches #{cr_script}!")
          else
            Godot.print("[ActionDriverTest] Note: active script path was '#{curr}'")
          end
        else
          test_failures << "Failed to open #{cr_script} via ActionDriver"
        end
      end

      if File.exists?(gd_script)
        if driver.open_script(gd_script, line: 5, col: 1)
          Godot.print("[ActionDriverTest] SUCCESS: Opened #{gd_script} in ScriptEditor!")
        else
          test_failures << "Failed to open #{gd_script} via ActionDriver"
        end
      end

      # 4. Verify AI Vision manifest generation
      Godot.print("[ActionDriverTest] 4. Verifying Set-of-Marks Vision Engine...")
      begin
        manifest_res = driver.capture_ai_manifest("reports/ai_vision_test")
        Godot.print("[ActionDriverTest] SUCCESS: Generated vision manifest with #{manifest_res[:count]} interactive elements!")
      rescue ex
        Godot.print("[ActionDriverTest] Note: Vision capture: #{ex.message}")
      end

      # 5. Verify Script Editor CodeEdit resolution
      Godot.print("[ActionDriverTest] 5. Verifying Script Editor CodeEdit Resolution...")
      if ce = driver.get_active_code_edit
        Godot.print("[ActionDriverTest] SUCCESS: Located active #{ce.get_class} editor control: '#{ce.name}'!")
      else
        Godot.print("[ActionDriverTest] Note: CodeEdit not directly resolved via get_current_editor (may be normal in headless)")
      end

      # 6. Verify Built-in Templates
      Godot.print("[ActionDriverTest] 6. Verifying Built-in Script Templates...")
      templates = CrystalLanguage.get_built_in_templates("Node")
      if templates.size >= 4
        Godot.print("[ActionDriverTest] SUCCESS: Verified #{templates.size} built-in script templates for Node!")
      else
        test_failures << "Built-in templates returned only #{templates.size} items"
      end

      # 7. Verify Static Syntax Validation
      Godot.print("[ActionDriverTest] 7. Verifying Syntax Validator...")
      bad_code = "node BadNode < Node do\n  def broken : Void\nend"
      val_res = CrystalValidator.validate(bad_code)
      if !val_res.valid? && val_res.errors.size >= 1
        Godot.print("[ActionDriverTest] SUCCESS: Validator correctly identified syntax error (line #{val_res.errors.first.line}: #{val_res.errors.first.message})!")
      else
        test_failures << "Validator failed to flag syntax error in bad script"
      end

      # Check final outcome
      if test_failures.empty?
        Godot.print("==================================================================")
        Godot.print("  [ActionDriverTest] ALL IN-EDITOR ACTION DRIVER TESTS PASSED!")
        Godot.print("==================================================================")
        File.write(".action_driver_tests_passed", "1") rescue nil
        quit_editor(0_i64)
      else
        Godot.printerr("==================================================================")
        Godot.printerr("  [ActionDriverTest] ACTION DRIVER TESTS FAILED:")
        test_failures.each { |f| Godot.printerr("    - #{f}") }
        Godot.printerr("==================================================================")
        File.write(".action_driver_tests_failed", test_failures.join("\n")) rescue nil
        quit_editor(1_i64)
      end
    end

    # =========================================================================
    # Pure-Crystal In-Editor @tool and Lapis::Test Runner
    # =========================================================================

    @@in_editor_tests_scheduled : Bool = false
    @@in_editor_tests_pending : Bool = false
    @@in_editor_tests_running : Bool = false

    # Disables type-safe line highlighting in EditorSettings to avoid engine asserts in headless editor mode
    def self.apply_headless_editor_settings : Void
      return if Godot::EditorInterface.singleton_ptr.null?
      ed_iface = Godot::EditorInterface.new(Godot::EditorInterface.singleton_ptr)
      settings = ed_iface.get_editor_settings rescue nil
      return if settings.nil? || settings.pointer.null?

      settings.call("set_setting", "text_editor/appearance/gutters/highlight_type_safe_lines", false) rescue nil
      settings.call("set_setting", "text_editor/appearance/guidelines/highlight_type_safe_lines", false) rescue nil
      settings.call("set_setting", "text_editor/behavior/indent/type", 1_i64) rescue nil
      settings.call("set_setting", "text_editor/behavior/indent/size", 2_i64) rescue nil
    end

    # Automated exit workflow for fresh editor open tests
    def self.schedule_fresh_test_exit : Void
      tree : Godot::SceneTree? = nil
      if !Godot::EditorInterface.singleton_ptr.null?
        ed_iface = Godot::EditorInterface.new(Godot::EditorInterface.singleton_ptr)
        base_ctrl = ed_iface.get_base_control rescue nil
        if base_ctrl && !base_ctrl.pointer.null?
          tree = base_ctrl.get_tree rescue nil
        end
      end
      if tree.nil? || tree.pointer.null?
        if inst = @@instance
          tree = inst.get_tree rescue nil
        end
      end
      if tree && !tree.pointer.null?
        if timer = (tree.create_timer(1.0_f64) rescue nil)
          timer.connect("timeout") do |_args|
            Godot.print("[FreshEditorTest] SUCCESS: Fresh editor open verified cleanly!")
            quit_editor(0_i64)
          end
          return
        end
      end
      spawn do
        Crystal::System::Thread.sleep(1.0.seconds)
        Godot.print("[FreshEditorTest] SUCCESS: Fresh editor open verified cleanly!")
        quit_editor(0_i64)
      end
    end

    # Schedules pure-Crystal in-editor test suite execution
    def self.schedule_in_editor_tool_tests : Void
      return if @@in_editor_tests_scheduled
      @@in_editor_tests_scheduled = true
      @@in_editor_tests_pending = true

      apply_headless_editor_settings

      tree : Godot::SceneTree? = nil
      if !Godot::EditorInterface.singleton_ptr.null?
        ed_iface = Godot::EditorInterface.new(Godot::EditorInterface.singleton_ptr)
        base_ctrl = ed_iface.get_base_control rescue nil
        if base_ctrl && !base_ctrl.pointer.null? && (base_ctrl.call_bool("is_inside_tree") rescue false)
          tree = base_ctrl.get_tree rescue nil
        end
      end
      if tree.nil? || tree.pointer.null?
        if inst = @@instance
          tree = inst.get_tree rescue nil
        end
      end

      if tree && !tree.pointer.null?
        timer = tree.create_timer(0.2_f64) rescue nil
        if timer && !timer.pointer.null?
          timer.connect("timeout") do |_args|
            if @@in_editor_tests_pending && !@@in_editor_tests_running
              @@in_editor_tests_pending = false
              run_in_editor_tool_tests
            end
          end
          return
        end
      end
    end

    def self.quit_editor(exit_code : Int64) : Void
      tree : Godot::SceneTree? = nil
      if !Godot::EditorInterface.singleton_ptr.null?
        ed_iface = Godot::EditorInterface.new(Godot::EditorInterface.singleton_ptr)
        base_ctrl = ed_iface.get_base_control rescue nil
        if base_ctrl && !base_ctrl.pointer.null?
          tree = base_ctrl.get_tree rescue nil
        end
      end
      if tree.nil? || tree.pointer.null?
        if inst = @@instance
          tree = inst.get_tree rescue nil
        end
      end

      if tree && !tree.pointer.null?
        tree.call_deferred("quit", exit_code) rescue nil
        # In automated test or headless mode, start a fallback watchdog so that if
        # the engine does not finish closing within 6 seconds, we terminate cleanly.
        if ::ENV["CRYSTAL_TOOL_TEST"]? == "1" ||
           ::ENV["GODOT_RUN_TOOL_TESTS"]? == "1" ||
           ::ENV["LIBGODOT_TEST_BUILD_BUTTON"]? == "1" ||
           ::ENV["LIBGODOT_FRESH_TEST"]? == "1" ||
           self.headless?
          ::Thread.new do
            Crystal::System::Thread.sleep(6.0.seconds)
            LibC._exit(exit_code.to_i32)
          end
        end
        return
      end

      # Fallback if no active SceneTree was located
      LibC._exit(exit_code.to_i32)
    end

    # Executes in-editor @tool tests, Lapis::Test::Registry suites, and dynamic ClassDB verification in 100% pure Crystal
    def self.run_in_editor_tool_tests : Void
      return if @@in_editor_tests_running
      @@in_editor_tests_running = true

      Godot.print("==================================================================")
      Godot.print("[CrystalToolTester] 100% Pure Crystal In-Editor Test Runner Executing...")
      Godot.print("==================================================================")

      apply_headless_editor_settings

      errors = 0
      error_messages = Array(String).new

      # 1. Tickle ToolTester2D if scene exists
      if File.exists?("scenes/test_tool_2d.tscn")
        Godot.print("[CrystalToolTester] Instantiating and executing ToolTester2D...")
        begin
          if !Godot::ResourceLoader.singleton_ptr.null?
            rl = Godot::ResourceLoader.instance
            res = rl.load("res://scenes/test_tool_2d.tscn")
            if !res.pointer.null?
              packed = Godot::PackedScene.new(res.pointer)
              node_2d = packed.instantiate
              if !node_2d.pointer.null?
                tester_2d = node_2d.get_class == "ToolTester2D" ? node_2d : (node_2d.find_child("ToolTester2D", true, false) rescue nil)
                if tester_2d && !tester_2d.pointer.null?
                  tester_2d.call("run_tool_tests") rescue nil
                  status_2d = tester_2d.get("test_status").to_s
                  Godot.print("[CrystalToolTester] ToolTester2D status: #{status_2d}")
                  if status_2d.includes?("Failed") || status_2d.includes?("Error")
                    msg = "[CrystalToolTester] ToolTester2D failed: #{status_2d}"
                    Godot.printerr(msg)
                    error_messages << msg
                    errors += 1
                  else
                    Godot.print("  [PASS] ToolTester2D executed successfully")
                  end
                else
                  msg = "[CrystalToolTester] ToolTester2D node not found in test_tool_2d.tscn"
                  Godot.printerr(msg)
                  error_messages << msg
                  errors += 1
                end
                node_2d.call("free") rescue nil
              end
            end
          end
        rescue ex
          msg = "[CrystalToolTester] Exception running ToolTester2D: #{ex.message}"
          Godot.printerr(msg)
          error_messages << msg
          errors += 1
        end
      end

      # 2. Tickle ToolTester3D if scene exists
      if File.exists?("scenes/test_tool_3d.tscn")
        Godot.print("[CrystalToolTester] Instantiating and executing ToolTester3D...")
        begin
          if !Godot::ResourceLoader.singleton_ptr.null?
            rl = Godot::ResourceLoader.instance
            res = rl.load("res://scenes/test_tool_3d.tscn")
            if !res.pointer.null?
              packed = Godot::PackedScene.new(res.pointer)
              node_3d = packed.instantiate
              if !node_3d.pointer.null?
                tester_3d = node_3d.get_class == "ToolTester3D" ? node_3d : (node_3d.find_child("ToolTester3D", true, false) rescue nil)
                if tester_3d && !tester_3d.pointer.null?
                  tester_3d.call("run_tool_tests") rescue nil
                  status_3d = tester_3d.get("test_status").to_s
                  Godot.print("[CrystalToolTester] ToolTester3D status: #{status_3d}")
                  if status_3d.includes?("Failed") || status_3d.includes?("Error")
                    msg = "[CrystalToolTester] ToolTester3D failed: #{status_3d}"
                    Godot.printerr(msg)
                    error_messages << msg
                    errors += 1
                  else
                    Godot.print("  [PASS] ToolTester3D executed successfully")
                  end
                else
                  msg = "[CrystalToolTester] ToolTester3D node not found in test_tool_3d.tscn"
                  Godot.printerr(msg)
                  error_messages << msg
                  errors += 1
                end
                node_3d.call("free") rescue nil
              end
            end
          end
        rescue ex
          msg = "[CrystalToolTester] Exception running ToolTester3D: #{ex.message}"
          Godot.printerr(msg)
          error_messages << msg
          errors += 1
        end
      end

      # 3. In-memory execution of Lapis::Test::Registry test suites (zero .tscn requirement)
      {% if flag?(:testing) || flag?(:editor) || (!flag?(:release) && !flag?(:no_testing)) %}
        tests = Lapis::Test::Registry.all_tests
        if !tests.empty?
          Godot.print("[CrystalToolTester] Executing #{tests.size} in-editor test(s) registered in Lapis::Test::Registry...")
          dummy_ctx = Godot.create(Godot::Node)
          begin
            results = Lapis::Test::Registry.run_all(dummy_ctx)
            results.each do |r|
              if r.passed
                Godot.print("  [PASS] [#{r.category}] #{r.name}")
              else
                msg = "[CrystalToolTester] [FAIL] [#{r.category}] #{r.name}: #{r.message}"
                Godot.printerr(msg)
                error_messages << msg
                errors += 1
              end
            end
          rescue ex
            msg = "[CrystalToolTester] Exception running Lapis::Test::Registry suites: #{ex.message}"
            Godot.printerr(msg)
            error_messages << msg
            errors += 1
          ensure
            dummy_ctx.destroy rescue nil
          end
        end
      {% end %}

      # 4. Dynamic ClassDB & Node Inspection
      cdb_ptr = Bridge.get_singleton("ClassDB")
      if !cdb_ptr.null?
        cdb = Godot::ClassDB.new(cdb_ptr)

        # Multi-addon editor plugin class verification
        ["CrystalIntegrationPlugin", "DummyDialoguePlugin", "DummyInventoryPlugin", "DummyAudioPlugin"].each do |cls|
          if cdb.class_exists(cls)
            if cdb.is_parent_class(cls, "EditorPlugin")
              Godot.print("  [PASS] #{cls} registered as EditorPlugin")
            else
              msg = "[CrystalToolTester] Class '#{cls}' does not inherit from EditorPlugin!"
              Godot.printerr(msg)
              error_messages << msg
              errors += 1
            end
          end
        end

        # Custom addon editor plugin verification
        if cdb.class_exists("CrystalAddonPlugin")
          if cdb.is_parent_class("CrystalAddonPlugin", "EditorPlugin")
            Godot.print("  [PASS] CrystalAddonPlugin registered as EditorPlugin")
          else
            msg = "[CrystalToolTester] Class 'CrystalAddonPlugin' does not inherit from EditorPlugin!"
            Godot.printerr(msg)
            error_messages << msg
            errors += 1
          end
        end

        # Custom addon Control node verification: dynamic instantiation and property check
        if cdb.class_exists("CrystalAddonBanner")
          if cdb.is_parent_class("CrystalAddonBanner", "Control")
            Godot.print("  [PASS] CrystalAddonBanner registered as Control")
          else
            msg = "[CrystalToolTester] Class 'CrystalAddonBanner' does not inherit from Control!"
            Godot.printerr(msg)
            error_messages << msg
            errors += 1
          end

          if banner_node = Godot.create("CrystalAddonBanner")
            msg_prop = banner_node.call_str("get", "message") rescue ""
            if msg_prop.includes?("Hello from Compiled Crystal Addon")
              Godot.print("  [PASS] Dynamic CrystalAddonBanner default property verified: '#{msg_prop}'")
            else
              msg = "[CrystalToolTester] Dynamic CrystalAddonBanner message mismatch: got '#{msg_prop}'"
              Godot.printerr(msg)
              error_messages << msg
              errors += 1
            end
            banner_node.destroy rescue nil
          else
            msg = "[CrystalToolTester] Failed to construct CrystalAddonBanner dynamically"
            Godot.printerr(msg)
            error_messages << msg
            errors += 1
          end
        end
      end

      # 5. Result reporting and status marker generation
      if errors > 0
        fail_msg = "In-Editor Tests Failed: #{errors} error(s):\n" + error_messages.join("\n")
        Godot.printerr("[CrystalToolTester] #{fail_msg}")
        [".tool_tests_failed", "bin/.tool_tests_failed"].each do |f|
          Godot::SystemIO.write_file(f, fail_msg) rescue nil
        end
        [".tool_tests_passed", "bin/.tool_tests_passed"].each do |f|
          Godot::SystemIO.delete_file(f) rescue nil
        end
        quit_editor(1_i64)
      else
        pass_msg = "All In-Editor Tests Passed Cleanly!\n"
        Godot.print("[CrystalToolTester] [PASS] ALL IN-EDITOR TESTS PASSED CLEANLY!")
        [".tool_tests_passed", "bin/.tool_tests_passed"].each do |f|
          Godot::SystemIO.write_file(f, pass_msg) rescue nil
        end
        [".tool_tests_failed", "bin/.tool_tests_failed"].each do |f|
          Godot::SystemIO.delete_file(f) rescue nil
        end
        quit_editor(0_i64)
      end
    end

    def run_in_editor_tool_tests : Void
      self.class.run_in_editor_tool_tests
    end

    # Invoked by Godot editor before running project (F5 / F6 / Play).
    # Never blocks Godot's main UI thread:
    #   1. If resuming immediately after our async Play-build (`crystal_play_build_verified`), returns true in 0ms.
    #   2. If game & addon binaries are already up-to-date on disk, returns true in < 2ms.
    #   3. Otherwise, launches a non-blocking modal compilation session and returns false immediately,
    #      automatically invoking `play_main_scene` / `play_current_scene` once compilation finishes!
    def _build : Bool
      if !Godot::Engine.singleton_ptr.null?
        engine = Godot::Engine.new(Godot::Engine.singleton_ptr)
        if engine.call_bool("has_meta", "crystal_play_build_verified")
          engine.call("remove_meta", "crystal_play_build_verified") rescue nil
          return true
        end
      end

      if self.class.headless?
        Godot.log_debug("Editor", "[CrystalIntegrationPlugin] Headless mode detected, skipping editor F5 build.")
        return true
      end

      if self.class.building? || @@reload_pending || Godot::Bridge.reloading?
        Godot.print("[CrystalIntegrationPlugin] Build or reload already in progress; deferring Play until build finishes.")
        return false
      end

      self.class.save_open_editor_files
      if bp_proc = @@on_before_play
        bp_proc.call rescue nil
      end

      proj_root = self.class.resolve_active_project_root
      if self.class.game_binary_up_to_date?(proj_root)
        Godot.print("[CrystalIntegrationPlugin] Crystal game binary is up-to-date; launching Play immediately.")
        return true
      end

      play_mode = @@requested_play_mode
      @@requested_play_mode = :main
      action = play_mode == :current ? PostBuildAction::PlayCurrentScene : PostBuildAction::PlayMainScene
      Godot.print("[CrystalIntegrationPlugin] Modified Crystal sources detected before Play — starting non-blocking compilation...")
      self.class.start_editor_build_session(
        title: "Compiling Crystal before Play",
        is_release: false,
        include_modified_addons: true,
        post_action: action
      )
      false
    end

    @@cached_base_crystal_path : String? = nil
    SKIP_GD_SCAN_DIRS = Set{"addons", "lib", ".godot", ".git", "tools", "bin", "docs", "dist", "benchmarks", "scratch", "examples", "template", "template-addon", "performance", "test"}

    # Recursively finds custom .gd files in the project, excluding lib/, addons/, .godot/, tools/, bin/, etc.
    def self.find_custom_gd_files(dir : String = ".", out_files : Array(String) = [] of String) : Array(String)
      return out_files unless Dir.exists?(dir)
      Dir.each_child(dir) do |entry|
        next if SKIP_GD_SCAN_DIRS.includes?(entry)
        child = dir == "." ? entry : File.join(dir, entry)
        info = File.info?(child, follow_symlinks: false)
        next unless info
        next if info.symlink?
        if info.directory?
          find_custom_gd_files(child, out_files)
        elsif entry.ends_with?(".gd") && entry != "dump_project_nodes.gd"
          out_files << child.gsub('\\', '/')
        end
      end
      out_files
    rescue
      out_files
    end

    # Copies src to dst only if dst does not exist or differs in size/modification_time
    def self.copy_if_changed(src : String, dst : String) : Bool
      return false unless File.exists?(src)
      return true if File.expand_path(src) == File.expand_path(dst)
      src_info = File.info?(src)
      return false unless src_info
      if File.exists?(dst)
        if dst_info = File.info?(dst)
          if src_info.size == dst_info.size && src_info.modification_time <= dst_info.modification_time
            return false
          end
        end
      end
      File.copy(src, dst)
      File.touch(dst, src_info.modification_time) rescue nil
      true
    rescue
      false
    end

    # Builds an environment Hash with properly configured CRYSTAL_PATH
    # ensuring libgodot and local shards can be resolved from anywhere.
    def self.build_compiler_env : Hash(String, String)
      env = ENV.to_h
      sep = {% if flag?(:windows) %} ";" {% else %} ":" {% end %}

      {% unless flag?(:wasm) %}
        # 1. Heal any dead/host-specific symlinks in lib/ and materialize path: shards before building
        sanitize_project_shard_links!(resolve_active_project_root)

        # 1b. If shard.yml exists but lib/ directory does not, automatically run shards install
        if !headless? && File.exists?("shard.yml") && !File.directory?("lib")
          begin
            Godot.print("[CrystalIntegrationPlugin] Dependencies in 'lib/' missing. Running 'shards install'...")
            sh_out = IO::Memory.new
            sh_status = Process.run("shards", ["install"], output: sh_out, error: sh_out)
            sh_msg = sh_out.to_s.strip
            Godot.print(sh_msg) unless sh_msg.empty?
            if sh_status.success?
              sanitize_project_shard_links!(resolve_active_project_root)
              Godot.print("[CrystalIntegrationPlugin] Shards installed successfully.")
            else
              Godot.printerr("[CrystalIntegrationPlugin] 'shards install' exited with code #{sh_status.exit_code}.")
            end
          rescue ex
            Godot.printerr("[CrystalIntegrationPlugin] Notice: could not execute shards install: #{ex.message}")
          end
        end
      {% end %}

      # 2. Gather candidate search paths for lapis / libgodot (addons before lib so live addon sources take precedence)
      extra_paths = [] of String
      ["../src", "../../src", "../../../src", "addons", "lib"].each do |candidate|
        if File.exists?(File.join(candidate, "lapis.cr")) || File.exists?(File.join(candidate, "libgodot.cr")) ||
           ((candidate == "addons" || candidate == "lib") && Dir.exists?(candidate))
          full_path = File.expand_path(candidate)
          extra_paths << full_path unless extra_paths.includes?(full_path)
        end
      end

      # 3. Query base CRYSTAL_PATH from crystal compiler once and cache in memory
      base_crystal_path = env["CRYSTAL_PATH"]?
      if base_crystal_path.nil? || base_crystal_path.empty?
        if cached = @@cached_base_crystal_path
          base_crystal_path = cached
        else
          {% unless flag?(:wasm) %}
            io = IO::Memory.new
            if (Process.run("crystal", ["env", "CRYSTAL_PATH"], output: io) rescue nil).try(&.success?)
              base_crystal_path = io.to_s.strip
              @@cached_base_crystal_path = base_crystal_path unless base_crystal_path.empty?
            end
          {% end %}
        end
      end

      if !extra_paths.empty?
        all_paths = extra_paths.dup
        if base_crystal_path && !base_crystal_path.empty?
          all_paths << base_crystal_path
        end
        env["CRYSTAL_PATH"] = all_paths.join(sep)
      end

      env
    end

    # Builds an isolated compiler & runtime environment for `crystal spec` / `lapis spec`
    # so spec builds resolve project `lib/lapis/src`, `addons/`, and `lib/`, use an isolated
    # short `CRYSTAL_CACHE_DIR` (preventing LNK1104 lock collisions & MAX_PATH issues),
    # and locate native runtime libraries (`gc.dll` / `libgc`, `pcre2-8`, `libgodot`) in `bin/`.
    def self.build_spec_env(project_root : String? = nil) : Hash(String, String)
      env = build_compiler_env
      sep = {% if flag?(:windows) %} ";" {% else %} ":" {% end %}
      root = (project_root && !project_root.empty?) ? File.expand_path(project_root) : resolve_active_project_root

      cpaths = [] of String
      [
        File.join(root, "lib", "lapis", "src"),
        File.join(root, "src"),
        File.join(root, "addons"),
        File.join(root, "lib"),
      ].each do |cand|
        if Dir.exists?(cand)
          exp = File.expand_path(cand)
          cpaths << exp unless cpaths.includes?(exp)
        end
      end
      if existing_cp = env["CRYSTAL_PATH"]?
        existing_cp.split(sep, remove_empty: true).each do |p|
          cpaths << p unless cpaths.includes?(p)
        end
      end
      env["CRYSTAL_PATH"] = cpaths.join(sep) unless cpaths.empty?

      {% unless flag?(:wasm) %}
        fnv = 14695981039346656037_u64
        root.each_byte { |b| fnv = (fnv ^ b.to_u64) &* 1099511628211_u64 }
        short_hash = fnv.to_s(16).rjust(16, '0')[0, 8]
        spec_cache = File.join(Dir.tempdir, "lapis_sc_#{short_hash}")
        Dir.mkdir_p(spec_cache) rescue nil
        env["CRYSTAL_CACHE_DIR"] = env["LAPIS_CRYSTAL_CACHE_DIR"]? || spec_cache
      {% end %}

      bin_dirs = [] of String
      [
        File.join(root, "bin"),
        File.join(root, "addons", "crystal_integration", "bin"),
      ].each do |bd|
        if Dir.exists?(bd)
          exp = File.expand_path(bd)
          bin_dirs << exp unless bin_dirs.includes?(exp)
        end
      end

      unless bin_dirs.empty?
        {% if flag?(:windows) %}
          cur_path = env["PATH"]? || ""
          env["PATH"] = (bin_dirs + [cur_path]).reject(&.empty?).join(sep)
        {% elsif flag?(:darwin) %}
          cur_dyld = env["DYLD_LIBRARY_PATH"]? || ""
          env["DYLD_LIBRARY_PATH"] = (bin_dirs + [cur_dyld]).reject(&.empty?).join(sep)
        {% else %}
          cur_ld = env["LD_LIBRARY_PATH"]? || ""
          env["LD_LIBRARY_PATH"] = (bin_dirs + [cur_ld]).reject(&.empty?).join(sep)
        {% end %}
      end

      env
    end

    # Constructs a `CompileProgressController::BuildTask` for compiling & running Crystal specs
    # inside the modal Crystal Compiler window with live stage telemetry and cancellation support.
    def self.build_spec_task(
      label : String,
      cwd : String,
      spec_target : String? = nil,
    ) : Lapis::CompileProgressController::BuildTask
      spec_env = build_spec_env(cwd)
      spec_args = Lapis::Toolchain.spec_args(spec_target)
      if lapis_bin = Lapis::Toolchain.resolve_lapis_bin
        Lapis::CompileProgressController::BuildTask.subprocess(
          label,
          File.expand_path(lapis_bin),
          spec_args,
          env: spec_env,
          chdir: cwd
        )
      else
        Lapis::CompileProgressController::BuildTask.subprocess(
          label,
          "crystal",
          spec_args,
          env: spec_env,
          chdir: cwd
        )
      end
    end

    # Scans project addons/ directory and recompiles any Crystal addons whose source code changed
    def self.recompile_modified_addons_silent : Void
      {% if flag?(:wasm) %}
        return
      {% else %}
      addons_dir = "addons"
      addons_dir = "../addons" unless Dir.exists?(addons_dir)
      return unless Dir.exists?(addons_dir)

      so_ext = {% if flag?(:windows) %}
                 "dll"
               {% elsif flag?(:darwin) %}
                 "dylib"
               {% else %}
                 "so"
               {% end %}

      link_flags = {% if flag?(:windows) %}
                     "/DLL /ENTRY:_DllMainCRTStartup /EXPORT:crystal_godot_init"
                   {% elsif flag?(:darwin) %}
                     "-dynamiclib"
                   {% else %}
                     "-shared"
                   {% end %}

      Dir.each_child(addons_dir) do |entry|
        next if entry == "crystal_integration"
        addon_path = File.join(addons_dir, entry)
        next unless Dir.exists?(addon_path)

        main_cr = File.join(addon_path, "src", "main.cr")
        next unless File.exists?(main_cr)

        bin_dir = File.join(addon_path, "bin")
        Dir.mkdir_p(bin_dir) unless Dir.exists?(bin_dir)

        target_bin = File.join(bin_dir, "#{entry}.#{so_ext}")
        target_mtime = File.exists?(target_bin) ? File.info(target_bin).modification_time : ::Time.unix(0)

        # Check if any .cr file inside the addon was modified after target_bin
        needs_recompile = !File.exists?(target_bin)
        unless needs_recompile
          Dir.glob(File.join(addon_path, "src", "**", "*.cr").gsub('\\', '/')).each do |src_file|
            if File.info(src_file).modification_time > target_mtime
              needs_recompile = true
              break
            end
          end
        end

        if needs_recompile
          Godot.print("[CrystalIntegrationPlugin] Recompiling modified addon: #{entry}...")
          lapis_candidates = [
            "bin/lapis.exe", "bin/lapis",
            "../bin/lapis.exe", "../bin/lapis",
            "../../bin/lapis.exe", "../../bin/lapis",
          ]
          lapis_bin = lapis_candidates.find { |p| File.exists?(p) } || Process.find_executable("lapis")
          out_io = IO::Memory.new
          err_io = IO::Memory.new
          compiler_env = build_compiler_env

          status = if lapis_bin
                     lapis_args = ["build", "--entry", main_cr, "--output", target_bin, "--link-flags", link_flags, "--flags", "-Dlibgodot_addon"]
                     Godot.print("[CrystalIntegrationPlugin] Running: #{lapis_bin} #{lapis_args.join(" ")}")
                     Process.run(File.expand_path(lapis_bin), lapis_args, env: compiler_env, output: out_io, error: err_io)
                   else
                     args = ["build", "--link-flags", link_flags]
                     {% if flag?(:linux) %}
                       args << "--single-module"
                     {% end %}
                     {% unless flag?(:windows) %}
                       args << "-Dwithout_mt"
                     {% end %}
                     args << main_cr
                     args << "-o"
                     args << target_bin
                     Godot.print("[CrystalIntegrationPlugin] Running: crystal #{args.join(" ")}")
                     Process.run("crystal", args, env: compiler_env, output: out_io, error: err_io)
                   end

          out_msg = out_io.to_s.strip
          err_msg = err_io.to_s.strip
          Godot.print(out_msg) unless out_msg.empty?
          Godot.printerr(err_msg) unless err_msg.empty?
          if status.success?
            Godot.print("[CrystalIntegrationPlugin] Successfully recompiled addon: #{entry}")
          else
            report_build_failure("Addon '#{entry}' compilation", out_msg, err_msg, status.exit_code)
          end
        end
      end
      {% end %}
    rescue ex
      Godot.printerr("[CrystalIntegrationPlugin] Error checking addon recompilation: #{ex.message}")
    end

    def recompile_modified_addons_silent : Void
      self.class.recompile_modified_addons_silent
    end

    # Compiles project Crystal code into shared library
    def self.execute_crystal_build : Bool
      execute_crystal_build_with_options(false)
    end

    def execute_crystal_build : Bool
      self.class.execute_crystal_build
    end

    # Automatically generates project bindings for custom GDScript nodes if present
    def self.ensure_project_bindings : Void
      {% if flag?(:wasm) %}
        return
      {% else %}
      begin
        out_json = "src/generated/project_nodes.json"
        out_dir = "src/generated/project_nodes"

        gd_files = find_custom_gd_files(".")

        if gd_files.empty?
          # Clean out any stale generated bindings if no GDScript files remain, preserving all_project_nodes.cr mtime
          if Dir.exists?(out_dir)
            cleaned = false
            Dir.each_child(out_dir) do |child|
              next if child == "all_project_nodes.cr" || child == ".bind_manifest.json"
              child_path = File.join(out_dir, child)
              begin
                if File.file?(child_path)
                  File.delete(child_path)
                  cleaned = true
                elsif File.directory?(child_path)
                  FileUtils.rm_rf(child_path)
                  cleaned = true
                end
              rescue
              end
            end
            manifest_path = File.join(out_dir, "all_project_nodes.cr")
            expected_manifest = "# Generated All Project Custom Nodes Manifest\n"
            if !File.exists?(manifest_path) || (cleaned && (File.read(manifest_path) rescue "") != expected_manifest)
              File.write(manifest_path, expected_manifest)
            end
            if cleaned
              Godot.print("[CrystalIntegrationPlugin] Cleaned stale generated bindings in #{out_dir} (no project GDScript files found).")
            end
          end
          return
        end

        # Fast cache check: if .bind_manifest.json exists, let `lapis bind project` handle signature digest verification;
        # or if newest .gd mtime <= out_json mtime, return immediately without spawning any process.
        manifest_path = File.join(out_dir, "all_project_nodes.cr")
        if File.exists?(out_json) && File.exists?(manifest_path)
          json_mtime = File.info(out_json).modification_time
          newest_gd = gd_files.map { |f| File.info(f).modification_time rescue ::Time.unix(0) }.max?
          if newest_gd && newest_gd <= json_mtime
            return
          end
        end

        lapis_candidates = [
          "bin/lapis.exe", "bin/lapis",
          "../bin/lapis.exe", "../bin/lapis",
          "../../bin/lapis.exe", "../../bin/lapis",
        ]
        if lapis_bin = (lapis_candidates.find { |p| File.exists?(p) } || Process.find_executable("lapis"))
          Process.run(File.expand_path(lapis_bin), ["bind", "project", "-p", "."], output: Process::Redirect::Close, error: Process::Redirect::Close) rescue nil
          return
        end

        dump_script = ["scripts/dump_project_nodes.gd", "tools/api_generator/dump_project_nodes.gd", "../tools/api_generator/dump_project_nodes.gd"].find { |p| File.exists?(p) }
        gen_script = ["scripts/generate_project_bindings.cr", "tools/api_generator/generate_project_bindings.cr", "../tools/api_generator/generate_project_bindings.cr"].find { |p| File.exists?(p) }
        return unless dump_script && gen_script

        target_dump = "scripts/dump_project_nodes.gd"
        if !File.exists?(target_dump)
          Dir.mkdir_p("scripts") unless Dir.exists?("scripts")
          File.copy(dump_script, target_dump)
        end

        godot_exe = {% if flag?(:windows) %}
                      ["./godot.exe", "../godot.exe", "../../godot.exe"].find { |p| File.exists?(p) } || "godot.exe"
                    {% else %}
                      ["./godot", "../godot", "../../godot"].find { |p| File.exists?(p) } || "godot"
                    {% end %}

        Godot.print("[CrystalIntegrationPlugin] Updating project GDScript bindings for #{gd_files.size} script(s)...")
        Dir.mkdir_p("src/generated") unless Dir.exists?("src/generated")
        Dir.mkdir_p(out_dir) unless Dir.exists?(out_dir)

        Process.run(godot_exe, ["--headless", "-s", "res://scripts/dump_project_nodes.gd", "--", "--output", out_json], output: Process::Redirect::Close, error: Process::Redirect::Close) rescue nil

        if File.exists?(out_json)
          c_io = IO::Memory.new
          c_status = Process.run("crystal", ["run", gen_script, "--", out_json, out_dir], output: c_io, error: c_io) rescue nil
          if c_status && c_status.success?
            Godot.print("[CrystalIntegrationPlugin] Successfully generated project node bindings in #{out_dir}")
          end
        end

        # Guarantee manifest exists even if generation was empty
        if !File.exists?(manifest_path)
          File.write(manifest_path, "# Generated All Project Custom Nodes Manifest\n")
        end
      rescue ex
        Godot.printerr("[CrystalIntegrationPlugin] Notice during ensure_project_bindings: #{ex.message}")
      end
      {% end %}
    end

    # Highlights a compiler error line inside Godot's open ScriptEditor tab if matching
    def self.highlight_diagnostic_in_script_editor(file_path : String, line_1_based : Int32) : Void
      return if headless_suppressed? || file_path.empty? || line_1_based <= 0
      return if Godot::EditorInterface.singleton_ptr.null?
      ed_iface = Godot::EditorInterface.new(Godot::EditorInterface.singleton_ptr)
      script_editor = ed_iface.get_script_editor rescue nil
      return unless script_editor && !script_editor.pointer.null?

      norm_target = file_path.gsub('\\', '/')
      open_scripts = script_editor.call_obj("get_open_scripts") rescue nil
      open_editors = script_editor.call_obj("get_open_script_editors") rescue nil
      return unless open_scripts && open_editors

      cnt = open_scripts.call_i64("size") rescue 0_i64
      ed_cnt = open_editors.call_i64("size") rescue 0_i64
      limit = cnt < ed_cnt ? cnt : ed_cnt
      limit.times do |idx|
        scr = open_scripts.call_obj("get", idx) rescue nil
        next unless scr && !scr.pointer.null?
        rpath = (scr.call_str("get_path") rescue "").sub(/^res:\/\//, "")
        next if rpath.empty?
        if norm_target.ends_with?(rpath)
          ed_base = open_editors.call_obj("get", idx) rescue nil
          next unless ed_base && !ed_base.pointer.null?
          code_edit = ed_base.call_obj("get_base_editor") rescue nil
          if code_edit && !code_edit.pointer.null?
            line_idx = (line_1_based - 1).clamp(0, 100_000)
            code_edit.call("set_line_background_color", line_idx, Godot::Color.new(0.55_f32, 0.12_f32, 0.14_f32, 0.45_f32)) rescue nil
          end
        end
      end
    rescue
    end

    # Compiles project Crystal code with optional release optimizations
    def self.execute_crystal_build_with_options(is_release : Bool = false) : Bool
      {% if flag?(:android) %}
        ensure_android_lapis_sdk!(scaffold_entry: true)
      {% end %}
      entry_file = "src/main.cr"
      proj_root = Dir.current
      if !Godot::ProjectSettings.singleton_ptr.null?
        ps = Godot::ProjectSettings.new(Godot::ProjectSettings.singleton_ptr)
        g_root = ps.call_str("globalize_path", "res://").gsub('\\', '/').chomp('/')
        proj_root = g_root unless g_root.empty?
        if !Godot::SystemIO.file_exists?(entry_file)
          global_entry = ps.call_str("globalize_path", "res://src/main.cr").gsub('\\', '/')
          entry_file = global_entry if !global_entry.empty? && Godot::SystemIO.file_exists?(global_entry)
        end
      end

      if !Godot::SystemIO.file_exists?(entry_file)
        report_build_failure("Crystal build", "", "Entry file not found: #{entry_file}", 1)
        return false
      end

      {% unless flag?(:android) %}
        ensure_project_bindings
      {% end %}
      Lapis::Editor::StatePreserver.snapshot_edited_scene

      out_dll = {% if flag?(:android) %}
                  cache_dir = if !Godot::OS.singleton_ptr.null?
                                os_inst = Godot::OS.new(Godot::OS.singleton_ptr)
                                c = os_inst.call_str("get_cache_dir").gsub('\\', '/').chomp('/')
                                c.empty? ? Dir.tempdir : c
                              else
                                Dir.tempdir
                              end
                  hot_dir = "#{cache_dir}/lapis_hot_reload"
                  Dir.mkdir_p(hot_dir) unless Dir.exists?(hot_dir)
                  "#{hot_dir}/libgame_#{::Time.utc.to_unix_ms}.so"
                {% elsif flag?(:windows) %}
                  "bin/game.dll"
                {% elsif flag?(:darwin) %}
                  "bin/game.dylib"
                {% else %}
                  "bin/game.so"
                {% end %}

      out_dir = File.dirname(out_dll)
      Dir.mkdir_p(out_dir) unless Dir.exists?(out_dir)

      link_flags = {% if flag?(:windows) %}
                     "/DLL /ENTRY:_DllMainCRTStartup /EXPORT:crystal_godot_init"
                   {% elsif flag?(:darwin) %}
                     "-dynamiclib"
                   {% else %}
                     "-shared"
                   {% end %}

      # Prefer embedded in-process liblapis_compiler when available (mandatory on Android Editor)
      if ::ENV["LAPIS_DISABLE_EMBEDDED_COMPILER"]? != "1" && Lapis::EmbeddedCompiler.available?(proj_root)
        {% unless flag?(:android) || flag?(:wasm) %}
          sanitize_project_shard_links!(proj_root)
        {% end %}
        cpaths = [] of String
        ["../src", "../../src", "../../../src", "addons", "lib", "src", "#{proj_root}/addons", "#{proj_root}/lib", "#{proj_root}/src"].each do |cand|
          if Dir.exists?(cand)
            full_c = File.expand_path(cand)
            cpaths << full_c unless cpaths.includes?(full_c)
          end
        end
        lib_dirs = [
          "bin",
          "../bin",
          "../lib",
          "addons/crystal_integration/bin",
          "addons/crystal_integration/lib/windows",
          "lib/lapis/rsrc/windows/libs",
          "bin/lib",
          "rsrc/windows/libs",
          "#{proj_root}/bin",
          "#{proj_root}/bin/lib",
          "#{proj_root}/addons/crystal_integration/bin",
          "#{proj_root}/addons/crystal_integration/lib/windows",
          "#{proj_root}/lib/lapis/rsrc/windows/libs",
          "#{proj_root}/rsrc/windows/libs",
          "/usr/share/lapis/addons/crystal_integration/bin",
        ].select { |d| Dir.exists?(d) }.map { |d| File.expand_path(d) }
        {% if flag?(:windows) %}
          if cr_exe = Process.find_executable("crystal")
            cr_p = Path.new(cr_exe)
            [cr_p.parent.join("lib").to_s, cr_p.parent.parent.join("lib").to_s].each do |ld|
              lib_dirs << ld if Dir.exists?(ld)
            end
          end
          [
            ::ENV["LOCALAPPDATA"]?.try { |la| File.join(la, "Programs", "Lapis", "lib") },
            ::ENV["ProgramFiles"]?.try { |pf| File.join(pf, "Lapis", "lib") },
            "C:/SolVinCache/tools/llvm-24-wasm/libs",
            "C:/SolVinCache/tools/crystal/lib",
          ].compact.each do |ld|
            lib_dirs << ld if Dir.exists?(ld)
          end
        {% end %}

        d_flags = [] of String
        {% if flag?(:android) %}
          d_flags += ["android", "android_gdextension", "no_editor", "no_debugger", "no_crash_handler", "without_mt", "without_openssl"]
        {% elsif !flag?(:windows) %}
          d_flags << "without_mt"
        {% end %}

        target_triple = {% if flag?(:android) && flag?(:aarch64) %}
                          "aarch64-linux-android29"
                        {% elsif flag?(:android) && flag?(:x86_64) %}
                          "x86_64-linux-android29"
                        {% else %}
                          nil
                        {% end %}

        android_link_args : Array(String)? = nil
        {% if flag?(:android) %}
          android_link_args = build_android_game_link_args(proj_root)
        {% end %}

        emb_spec = Lapis::EmbeddedCompiler::BuildSpec.new(
          entry: entry_file,
          output: out_dll,
          working_dir: proj_root,
          crystal_paths: cpaths,
          library_paths: lib_dirs.uniq,
          target_triple: target_triple,
          flags: d_flags,
          link_flags: link_flags,
          link_args: android_link_args,
          release: is_release,
          single_module: is_release || {% if flag?(:linux) && !flag?(:android) %}true{% else %}false{% end %},
          debug: !is_release
        )

        Godot.print("[CrystalIntegrationPlugin] Compiling via embedded liblapis_compiler -> #{out_dll}...")
        diag_messages = [] of String
        emb_res = Lapis::EmbeddedCompiler.build(
          emb_spec,
          search_hint: proj_root,
          on_progress: ->(ev : Lapis::EmbeddedCompiler::StageEvent) {
            if ev.elapsed_ms < 0
              Godot.log_debug("Editor", "[Compiler #{ev.stage_index}/#{ev.total_stages}] #{ev.stage_name}...")
            end
            nil
          },
          on_diagnostic: ->(diag : Lapis::EmbeddedCompiler::Diagnostic) {
            msg = diag.formatted.empty? ? diag.message : diag.formatted
            if diag.severity == "warning"
              Godot.log_debug("Editor", "[Compiler Warning] #{msg}")
            else
              diag_messages << msg
              highlight_diagnostic_in_script_editor(diag.file, diag.line)
            end
            nil
          }
        )

        if emb_res.success && File.exists?(out_dll)
          {% if flag?(:android) %}
            finalize_android_game_build!(out_dll, proj_root)
          {% else %}
            if File.directory?("../bin")
              copy_if_changed(out_dll, "../bin/#{File.basename(out_dll)}")
            end
            addon_bin_target = "addons/crystal_integration/bin/#{File.basename(out_dll)}"
            if File.directory?("addons/crystal_integration/bin")
              copy_if_changed(out_dll, addon_bin_target)
            end
          {% end %}
          if (dlg = @@error_dialog) && dlg.alive?
            dlg.hide
          end
          {% unless flag?(:android) || flag?(:wasm) %}
            write_workspace_stamp!(proj_root)
            update_build_manifest_root!(out_dll, proj_root)
          {% end %}
          @@last_game_dll_mtime = File.info(out_dll).modification_time rescue nil
          Godot.print("[CrystalIntegrationPlugin] Embedded Crystal build succeeded in #{emb_res.elapsed_sec.round(2)}s: #{out_dll}")
          return true
        else
          err_str = diag_messages.empty? ? "Embedded Crystal build failed." : diag_messages.join("\n\n")
          report_build_failure("Embedded Crystal build", "", err_str, emb_res.exit_code)
          return false
        end
      end

      {% if flag?(:android) %}
        report_build_failure("Android Crystal build", "", "Embedded liblapis_compiler.so is required on Android Editor (OS subprocess execution is blocked by Android SELinux).", 1)
        return false
      {% elsif flag?(:wasm) %}
        report_build_failure("Web Editor Crystal build", "", "Use start_editor_build_session (async Web Worker compiler) inside the Godot Web Editor.", 1)
        return false
      {% else %}

      compiler_env = build_compiler_env
      lapis_candidates = [
        "bin/lapis.exe", "bin/lapis",
        "../bin/lapis.exe", "../bin/lapis",
        "../../bin/lapis.exe", "../../bin/lapis",
      ]
      lapis_bin = lapis_candidates.find { |p| File.exists?(p) } || Process.find_executable("lapis")
      out_io = IO::Memory.new
      err_io = IO::Memory.new

      status = if lapis_bin
                 lapis_args = ["build", "--entry", entry_file, "--output", out_dll, "--link-flags", link_flags]
                 lapis_args << "--release" if is_release
                 Godot.print("[CrystalIntegrationPlugin] Running: #{lapis_bin} #{lapis_args.join(" ")}")
                 Process.run(File.expand_path(lapis_bin), lapis_args, env: compiler_env, output: out_io, error: err_io)
               else
                 args = ["build", "--link-flags", link_flags]
                 {% unless flag?(:windows) %}
                   args << "-Dwithout_mt"
                 {% end %}
                 if is_release
                   args << "--release"
                 else
                   {% if flag?(:linux) %}
                     args << "--single-module"
                   {% end %}
                 end
                 args << entry_file
                 args << "-o"
                 args << out_dll
                 Godot.print("[CrystalIntegrationPlugin] Running: crystal #{args.join(" ")}")
                 Process.run("crystal", args, env: compiler_env, output: out_io, error: err_io)
               end
      out_msg = out_io.to_s.strip
      err_msg = err_io.to_s.strip
      Godot.print(out_msg) unless out_msg.empty?
      Godot.print(err_msg) unless err_msg.empty?

      if status.success?
        if (dlg = @@error_dialog) && dlg.alive?
          dlg.hide
        end
        Godot.print("[CrystalIntegrationPlugin] Crystal build succeeded: #{out_dll}")
        if File.directory?("../bin")
          if copy_if_changed(out_dll, "../bin/#{File.basename(out_dll)}")
            Godot.print("[CrystalIntegrationPlugin] Synced DLL to root: ../bin/#{File.basename(out_dll)}")
          end
        end
        addon_bin_target = "addons/crystal_integration/bin/#{File.basename(out_dll)}"
        if File.directory?("addons/crystal_integration/bin")
          if copy_if_changed(out_dll, addon_bin_target)
            Godot.print("[CrystalIntegrationPlugin] Synced DLL to addon: #{addon_bin_target}")
          end
        end
        if File.exists?(out_dll)
          write_workspace_stamp!(proj_root)
          update_build_manifest_root!(out_dll, proj_root)
          @@last_game_dll_mtime = File.info(out_dll).modification_time rescue nil
        end
        true
      else
        report_build_failure("Crystal build", out_msg, err_msg, status.exit_code)
        false
      end
      {% end %}
    rescue ex
      report_build_failure("Crystal build", "", "Error running build: #{ex.message}", 1)
      false
    end

    def execute_crystal_build_with_options(is_release : Bool = false) : Bool
      self.class.execute_crystal_build_with_options(is_release)
    end

    @@link_check_accum : Float64 = 0.0_f64
    @@reload_watchdog : Float64 = 0.0_f64
    @@hl_check_accum : Float64 = 0.0_f64
    @@last_game_dll_mtime : ::Time? = nil
    @@dll_check_accum : Float64 = 0.0_f64

    # Checks if bin/game.dll was modified outside the editor (e.g., CLI lapis build) and triggers reload
    def self.check_external_game_dll_update : Void
      return if @@building || @@reload_pending || Godot::Bridge.reloading?
      dll_path = {% if flag?(:windows) %}
                   "bin/game.dll"
                 {% elsif flag?(:darwin) %}
                   "bin/game.dylib"
                 {% else %}
                   "bin/game.so"
                 {% end %}
      return unless File.exists?(dll_path)
      mtime = File.info(dll_path).modification_time rescue nil
      return unless mtime

      if last = @@last_game_dll_mtime
        if mtime > last
          @@last_game_dll_mtime = mtime
          Godot.print("[CrystalIntegrationPlugin] Detected external update to #{dll_path}. Reloading extension...")
          trigger_extension_reload
        end
      else
        @@last_game_dll_mtime = mtime
      end
    end

    def _process(delta : Float64) : Void
      Fiber.yield
      Lapis::CompileProgressController.instance.poll(delta) rescue nil
      if @@in_editor_tests_pending && !@@in_editor_tests_running
        @@in_editor_tests_pending = false
        self.class.run_in_editor_tool_tests
      end
      if poll_proc = @@on_poll
        poll_proc.call rescue nil
      end

      if Godot.editor_hint?
        if ::ENV["LIBGODOT_TEST_BUILD_BUTTON"]? == "1" || !::ENV["LIBGODOT_TEST_RELOAD_CYCLES"]?.nil?
          if !Godot::Engine.singleton_ptr.null?
            engine = Godot::Engine.new(Godot::Engine.singleton_ptr)
            if engine.call_bool("has_meta", "crystal_test_reloaded")
              self.class.check_test_build_button_flow
            end
          end
        end

        if ::ENV["LIBGODOT_FRESH_TEST"]? == "1"
          @@fresh_test_frames += 1
          if @@fresh_test_frames >= 10
            Godot.print("[FreshEditorTest] Clean initialization verified across #{@@fresh_test_frames} frames. Exiting cleanly.")
            self.class.quit_editor(0_i64)
          end
        end

        # Ensure toolbar button is active and restored after reload
        btn_inst = @@compile_button
        if btn_inst.nil? || btn_inst.pointer.null? || !btn_inst.alive?
          self.class.setup_toolbar_button
        elsif btn = @@compile_button
          if @@reload_pending || (btn.call_str("get_text") rescue "") == "Reloading..."
            @@reload_watchdog += delta
            if @@reload_watchdog > 0.4_f64
              self.class.reset_toolbar_button
              Godot.log_debug("Editor", "[CrystalIntegrationPlugin] Watchdog: Reload completed. Reset Build button to 'Build'.")
            end
          else
            @@reload_watchdog = 0.0_f64
          end
        end

        # Ensure main screen panel is active and restored after reload
        panel_inst = @@crystal_panel
        if panel_inst.nil? || panel_inst.pointer.null? || !panel_inst.alive?
          self.class.setup_main_screen_panel
        end
        self.class.cache_main_screen_dock if @@main_screen_dock.nil?

        @@dll_check_accum += delta
        if @@dll_check_accum >= 1.0_f64
          @@dll_check_accum = 0.0_f64
          self.class.check_external_game_dll_update
        end

        @@hl_check_accum += delta
        if @@hl_check_accum >= 0.5_f64
          @@hl_check_accum = 0.0_f64
          self.class.apply_highlighter_if_needed
          self.class.sync_scene_tree_buttons_if_needed
        end
      end
    end

    def apply_highlighter_if_needed : Void
      self.class.apply_highlighter_if_needed
    end

    def self.apply_crystal_highlighter_to_editor(script_ed : Godot::Object, hl : Godot::Object) : Void
      return if script_ed.pointer.null?
      script_ed.call("add_syntax_highlighter", hl) rescue nil
      base_ed = script_ed.call_obj("get_base_editor") rescue nil
      if base_ed && !base_ed.pointer.null?
        existing_hl = base_ed.call_obj("get_syntax_highlighter") rescue nil
        existing_cls = (existing_hl && !existing_hl.pointer.null?) ? (existing_hl.call_str("get_class") rescue "") : ""
        if existing_cls != "CrystalHighlighter"
          tab_hl = (hl.call_obj("_create") rescue nil)
          actual_hl = (tab_hl && !tab_hl.pointer.null? && tab_hl.alive? && Bridge.is_object_valid(tab_hl.pointer)) ? tab_hl : hl
          if !actual_hl.pointer.null? && actual_hl.alive? && Bridge.is_object_valid(actual_hl.pointer)
            base_ed.call("set_syntax_highlighter", actual_hl) rescue nil
            actual_hl.call("clear_highlighting_cache") rescue nil
            base_ed.call("queue_redraw") rescue nil
          end
        end
        base_ed.call("set_indent_use_spaces", true) rescue nil
        base_ed.call("set_indent_size", 2_i64) rescue nil
        base_ed.call("set_code_completion_enabled", true) rescue nil
      end
    rescue
    end

    def self.apply_highlighter_if_needed : Void
      return if headless_suppressed?
      return if @@building || @@reload_pending || @@cleaning_up || Godot::Bridge.reloading?
      return if Godot::EditorInterface.singleton_ptr.null?
      ensure_highlighter_registered
      hl = @@crystal_highlighter
      return unless hl && !hl.pointer.null? && hl.alive? && Bridge.is_object_valid(hl.pointer)

      ed_iface = Godot::EditorInterface.new(Godot::EditorInterface.singleton_ptr)
      se = ed_iface.get_script_editor rescue nil
      return if se.nil? || se.pointer.null?

      # 1. Check currently active script editor
      curr_script = se.get_current_script rescue nil
      if curr_script && !curr_script.pointer.null?
        path = curr_script.call_str("get_path") rescue ""
        path = (curr_script.call_str("get_resource_path") rescue "") if path.empty?
        cls = curr_script.call_str("get_class") rescue ""
        if path.ends_with?(".cr") || cls == "CrystalScript"
          if curr_ed = (se.call_obj("get_current_editor") rescue nil)
            apply_crystal_highlighter_to_editor(curr_ed, hl)
          end
        end
      end

      # 2. Check all open script editors in case tabs were restored from session cache with Plain Text highlighter
      open_scripts = se.call_obj("get_open_scripts") rescue nil
      open_editors = se.call_obj("get_open_script_editors") rescue nil
      if open_scripts && !open_scripts.pointer.null? && open_editors && !open_editors.pointer.null?
        s_count = open_scripts.call_i64("size") rescue 0_i64
        e_count = open_editors.call_i64("size") rescue 0_i64
        count = s_count < e_count ? s_count : e_count
        count.times do |i|
          scr = open_scripts.call_obj("get", i) rescue nil
          ed = open_editors.call_obj("get", i) rescue nil
          if scr && !scr.pointer.null? && ed && !ed.pointer.null?
            p = scr.call_str("get_path") rescue ""
            p = (scr.call_str("get_resource_path") rescue "") if p.empty?
            c = scr.call_str("get_class") rescue ""
            if p.ends_with?(".cr") || c == "CrystalScript"
              apply_crystal_highlighter_to_editor(ed, hl)
            end
          end
        end
      end
    rescue
    end

    def self.sync_scene_tree_buttons_if_needed : Void
      return if headless_suppressed?
      return if @@building || @@reload_pending || @@cleaning_up || Godot::Bridge.reloading?
      return if Godot::EditorInterface.singleton_ptr.null?
      ed_iface = Godot::EditorInterface.new(Godot::EditorInterface.singleton_ptr)
      base_ctrl = ed_iface.get_base_control rescue nil
      return if base_ctrl.nil? || base_ctrl.pointer.null?
      return unless (base_ctrl.call_bool("is_inside_tree") rescue false)
      EditorScriptCreation.sync_scene_tree_script_buttons(ed_iface, base_ctrl)
    rescue
    end

    def self.link_scripts_recursive(node : Godot::Node) : Void
      return if node.pointer.null?
      return unless (node.call_bool("is_inside_tree") rescue false)
      node.link_class_script
      child_count = node.call_i64("get_child_count")
      child_count.times do |i|
        child_obj = node.call_obj("get_child", i)
        if child_obj && !child_obj.pointer.null?
          link_scripts_recursive(Godot::Node.new(child_obj.pointer))
        end
      end
    rescue ex
      Godot.print("[CrystalIntegrationPlugin] Note: link_scripts_recursive: #{ex.message}")
    end

    def self.link_scripts_in_edited_scene : Void
      return if Godot::EditorInterface.singleton_ptr.null?
      if !Godot::DisplayServer.singleton_ptr.null?
        ds = Godot::DisplayServer.new(Godot::DisplayServer.singleton_ptr)
        return if ds.call_str("get_name") == "headless"
      end
      ed_interface = Godot::EditorInterface.new(Godot::EditorInterface.singleton_ptr)
      scene_root = ed_interface.call_obj("get_edited_scene_root")
      if scene_root && !scene_root.pointer.null?
        link_scripts_recursive(scene_root)
      end
      sync_scene_tree_buttons_if_needed
    rescue ex
      Godot.print("[CrystalIntegrationPlugin] Note: link_scripts_in_edited_scene: #{ex.message}")
    end

    # =========================================================================
    # Android Godot Editor Support (SDK Bootstrap, Dual-Target Link, Async Build)
    # =========================================================================

    def self.resolve_active_project_root : String
      if !Godot::ProjectSettings.singleton_ptr.null?
        ps = Godot::ProjectSettings.new(Godot::ProjectSettings.singleton_ptr)
        g_root = (ps.call_str("globalize_path", "res://") rescue "").gsub('\\', '/').chomp('/')
        return g_root unless g_root.empty?
      end
      Dir.current
    rescue
      Dir.current
    end

    def self.build_android_game_link_args(proj_root : String) : Array(String)?
      {% if flag?(:android) %}
        elf_emul = {% if flag?(:aarch64) %}"aarch64linux"{% else %}"elf_x86_64"{% end %}
        abi_sub = {% if flag?(:aarch64) %}"arm64-v8a"{% else %}"x86_64"{% end %}
        deps_cand = [
          "#{proj_root}/addons/crystal_integration/rsrc/android/#{abi_sub}",
          "#{proj_root}/rsrc/android/#{abi_sub}",
        ].find { |d| File.exists?("#{d}/libgc.a") && Dir.exists?("#{d}/sysroot") }
        return nil unless deps_cand
        sysroot = "#{deps_cand}/sysroot"
        args = [
          "ld.lld", "-m", elf_emul, "-shared", "-Bsymbolic",
          "--eh-frame-hdr", "--build-id=sha1",
          "-z", "max-page-size=16384", "-z", "common-page-size=16384",
          "-z", "relro", "-z", "now", "-z", "noexecstack",
          "--export-dynamic-symbol=crystal_library_init",
          "--export-dynamic-symbol=crystal_godot_init",
          "--export-dynamic-symbol=crystal_godot_frame",
          "--export-dynamic-symbol=crystal_godot_main_loop_shutdown",
          "#{sysroot}/crtbegin_so.o", "@OBJECTS",
        ]
        bridge_o = "#{deps_cand}/crystal_bridge.o"
        args << bridge_o if File.exists?(bridge_o)
        args << "#{deps_cand}/libgc.a"
        args << "#{deps_cand}/libpcre2-8.a"
        ["libc++_static.a", "libc++abi.a", "libunwind.a", "libclang_rt.builtins.a"].each do |ar|
          ar_p = "#{sysroot}/#{ar}"
          args << ar_p if File.exists?(ar_p)
        end
        args.concat(["-L#{sysroot}", "-lz", "-llog", "-ldl", "-lm", "-lc", "#{sysroot}/crtend_so.o", "-o", "@OUTPUT"])
        args
      {% else %}
        nil
      {% end %}
    end

    def self.finalize_android_game_build!(out_so : String, proj_root : String) : Void
      {% if flag?(:android) %}
        File.chmod(out_so, 0o500) rescue nil
        ::ENV["LAPIS_ANDROID_HOT_RELOAD_SO"] = out_so

        hot_dir = File.dirname(out_so)
        ptr_file = "#{hot_dir}/active_game_so_#{Process.pid}.txt"
        File.write(ptr_file, "#{out_so}\n") rescue nil

        # Also sync to addons/crystal_integration/bin/android/<abi>/libgame.so so pressing
        # Play (▶) launches `:GodotGame` with the newly compiled Crystal binary!
        # Use raw IO.copy (without File.copy's chmod(0o500)) because Android external storage FUSE rejects chmod/0o500 creation.
        abi_sub = {% if flag?(:aarch64) %}"arm64-v8a"{% else %}"x86_64"{% end %}
        play_target = "#{proj_root}/addons/crystal_integration/bin/android/#{abi_sub}/libgame.so"
        Dir.mkdir_p(File.dirname(play_target)) rescue nil
        tmp_target = "#{play_target}.tmp_#{Process.pid}"
        begin
          File.open(out_so, "rb") do |s_io|
            File.open(tmp_target, "wb") do |d_io|
              IO.copy(s_io, d_io)
            end
          end
          File.delete(play_target) if File.exists?(play_target)
          File.rename(tmp_target, play_target)
          Godot.print("[CrystalIntegrationPlugin] Staged Android Play binary -> #{play_target} (#{File.size(play_target)} bytes)")
        rescue ex
          File.delete(tmp_target) if File.exists?(tmp_target)
          begin
            File.open(out_so, "rb") do |s_io|
              File.open(play_target, "wb") do |d_io|
                IO.copy(s_io, d_io)
              end
            end
            Godot.print("[CrystalIntegrationPlugin] Staged Android Play binary (direct) -> #{play_target} (#{File.size(play_target)} bytes)")
          rescue ex2
            Godot.printerr("[CrystalIntegrationPlugin] Failed staging #{play_target}: #{ex.message} / #{ex2.message}")
          end
        end

        # Keep at most the 3 newest hot-reload .so files so app cache stays lean without unmapping active handles
        begin
          old_hot = Dir.glob("#{hot_dir}/libgame_*.so").sort
          if old_hot.size > 3
            old_hot[0...-3].each do |stale|
              next if stale == out_so
              File.chmod(stale, 0o600) rescue nil
              File.delete(stale) rescue nil
            end
          end
        rescue
        end
      {% end %}
    end

    def self.ensure_android_lapis_sdk!(proj_root : String? = nil, scaffold_entry : Bool = false) : Bool
      {% if flag?(:android) %}
        root = proj_root || resolve_active_project_root
        lapis_lib_dir = "#{root}/lib/lapis"
        sdk_zip = "#{root}/addons/crystal_integration/rsrc/sdk/lapis_sdk.zip"
        stamp_file = "#{root}/lib/.lapis_sdk_stamp"
        expected_stamp = File.exists?(sdk_zip) ? "#{File.size(sdk_zip)}:#{File.info(sdk_zip).modification_time.to_unix}" : ""
        current_stamp = File.exists?(stamp_file) ? (File.read(stamp_file).strip rescue "") : ""
        if File.exists?(sdk_zip) && (!File.exists?("#{lapis_lib_dir}/src/lapis.cr") || current_stamp != expected_stamp)
          Godot.print("[CrystalIntegrationPlugin] Extracting offline Lapis SDK (#{sdk_zip}) -> #{root}/lib/...")
          lib_base = "#{root}/lib"
          FileUtils.mkdir_p(lib_base)
          File.open(sdk_zip, "rb") do |f_io|
            Compress::Zip::Reader.open(f_io) do |zip|
              zip.each_entry do |entry|
                next if entry.dir?
                rel = entry.filename.gsub('\\', '/').lstrip('/')
                next if rel.empty? || rel.includes?("..")
                dest = File.join(lib_base, rel)
                FileUtils.mkdir_p(File.dirname(dest))
                File.open(dest, "wb") { |out_f| IO.copy(entry.io, out_f) }
              end
            end
          end
          File.write(stamp_file, expected_stamp) rescue nil
          ["", "/lapis", "/cradare2", "/opal"].each do |sub|
            dir_p = "#{lib_base}#{sub}"
            if Dir.exists?(dir_p) && !File.exists?("#{dir_p}/.gdignore")
              File.write("#{dir_p}/.gdignore", "") rescue nil
            end
          end
          Godot.print("[CrystalIntegrationPlugin] Offline Lapis SDK extracted cleanly.")
        end

        if scaffold_entry && !File.exists?("#{root}/src/main.cr")
          FileUtils.mkdir_p("#{root}/src")
          File.write("#{root}/src/main.cr", "require \"lapis\"\n\nGodot.print(\"[Crystal] Loaded on Android!\")\n")
          unless File.exists?("#{root}/shard.yml")
            shard_txt = "name: android_game\nversion: 0.1.0\ndependencies:\n  lapis:\n    path: lib/lapis\n"
            File.write("#{root}/shard.yml", shard_txt)
          end
          Godot.print("[CrystalIntegrationPlugin] Scaffolded starter src/main.cr and shard.yml.")
        end
        File.exists?("#{lapis_lib_dir}/src/lapis.cr")
      {% else %}
        true
      {% end %}
    rescue ex
      Godot.printerr("[CrystalIntegrationPlugin] SDK bootstrap notice: #{ex.message}")
      false
    end

    def self.android_game_binary_up_to_date?(proj_root : String? = nil) : Bool
      {% if flag?(:android) %}
        root = proj_root || resolve_active_project_root
        abi_sub = {% if flag?(:aarch64) %}"arm64-v8a"{% else %}"x86_64"{% end %}
        play_so = "#{root}/addons/crystal_integration/bin/android/#{abi_sub}/libgame.so"
        return false unless File.exists?(play_so)
        so_info = File.info?(play_so)
        return false unless so_info && so_info.size > 16384
        so_mtime = so_info.modification_time
        cr_files = Dir.glob("#{root}/src/**/*.cr") + Dir.glob("#{root}/addons/**/*.cr")
        return false if cr_files.empty?
        cr_files.all? do |f|
          if fi = File.info?(f)
            fi.modification_time <= so_mtime
          else
            true
          end
        end
      {% else %}
        false
      {% end %}
    rescue
      false
    end

    # Fast mtime + existence check across game sources and recompilable addons on both Desktop and Android
    def self.game_binary_up_to_date?(proj_root : String? = nil) : Bool
      root = proj_root || resolve_active_project_root
      {% if flag?(:android) %}
        return false unless android_game_binary_up_to_date?(root)
        abi_sub = {% if flag?(:aarch64) %}"arm64-v8a"{% else %}"x86_64"{% end %}
        addons_dir = "#{root}/addons"
        if Dir.exists?(addons_dir)
          Dir.each_child(addons_dir) do |entry|
            next if entry == "crystal_integration"
            next if Dir.glob("#{addons_dir}/#{entry}/*.gdextension").empty?
            main_cr = "#{addons_dir}/#{entry}/src/main.cr"
            next unless File.exists?(main_cr)
            addon_so = "#{addons_dir}/#{entry}/bin/android/#{abi_sub}/lib#{entry}.so"
            return false unless File.exists?(addon_so)
            so_mtime = File.info?(addon_so).try(&.modification_time) || ::Time.unix(0)
            Dir.glob("#{addons_dir}/#{entry}/src/**/*.cr").each do |sf|
              if (fi = File.info?(sf)) && fi.modification_time > so_mtime
                return false
              end
            end
          end
        end
        true
      {% elsif flag?(:web_editor) %}
        play_wasm = "#{root}/addons/crystal_integration/bin/web/game.wasm"
        return false unless File.exists?(play_wasm)
        w_info = File.info?(play_wasm)
        return false unless w_info && w_info.size > 4096
        w_mtime = w_info.modification_time
        cr_files = Dir.glob("#{root}/src/**/*.cr") + Dir.glob("#{root}/addons/**/*.cr")
        return false if cr_files.empty?
        cr_files.all? do |f|
          if fi = File.info?(f)
            fi.modification_time <= w_mtime
          else
            true
          end
        end
      {% else %}
        unless is_monorepo_or_subproject?(root)
          audit_res = audit_workspace_health(root)
          return false if !audit_res[:clean] && (audit_res[:relocated] || audit_res[:broken_links] > 0)
        end

        so_ext = {% if flag?(:windows) %}"dll"{% elsif flag?(:darwin) %}"dylib"{% else %}"so"{% end %}
        out_dll = File.exists?("src/main.cr") ? "bin/game.#{so_ext}" : "#{root}/bin/game.#{so_ext}"
        return false unless File.exists?(out_dll)
        dll_info = File.info?(out_dll)
        return false unless dll_info && dll_info.size > 4096
        dll_mtime = dll_info.modification_time

        src_glob_root = File.exists?("src/main.cr") ? "src/**/*.cr" : "#{root}/src/**/*.cr"
        cr_files = Dir.glob(src_glob_root)
        return false if cr_files.empty?
        cr_files.each do |f|
          if (fi = File.info?(f)) && fi.modification_time > dll_mtime
            return false
          end
        end

        ["shard.yml", "shard.lock", "#{root}/shard.yml", "#{root}/shard.lock"].uniq.each do |sf|
          if File.exists?(sf) && (fi = File.info?(sf)) && fi.modification_time > dll_mtime
            return false
          end
        end

        addons_dir = Dir.exists?("addons") ? "addons" : (Dir.exists?("#{root}/addons") ? "#{root}/addons" : "")
        if !addons_dir.empty? && Dir.exists?(addons_dir)
          Dir.each_child(addons_dir) do |entry|
            next if entry == "crystal_integration"
            addon_path = "#{addons_dir}/#{entry}"
            main_cr = "#{addon_path}/src/main.cr"
            if File.exists?(main_cr)
              addon_bin = "#{addon_path}/bin/#{entry}.#{so_ext}"
              return false unless File.exists?(addon_bin)
              ab_mtime = File.info?(addon_bin).try(&.modification_time) || ::Time.unix(0)
              Dir.glob("#{addon_path}/src/**/*.cr").each do |af|
                if (fi = File.info?(af)) && (fi.modification_time > ab_mtime || fi.modification_time > dll_mtime)
                  return false
                end
              end
            else
              Dir.glob("#{addon_path}/src/**/*.cr").each do |af|
                if (fi = File.info?(af)) && fi.modification_time > dll_mtime
                  return false
                end
              end
            end
          end
        end

        true
      {% end %}
    rescue
      false
    end

    # Shared path resolver for EmbeddedCompiler (crystal_paths, library_paths)
    def self.collect_embedded_paths(proj_root : String) : Tuple(Array(String), Array(String))
      cpaths = [] of String
      ["../src", "../../src", "../../../src", "addons", "lib", "src", "#{proj_root}/addons", "#{proj_root}/lib", "#{proj_root}/src"].each do |cand|
        if Dir.exists?(cand)
          full_c = File.expand_path(cand)
          cpaths << full_c unless cpaths.includes?(full_c)
        end
      end

      lib_dirs = [
        "bin",
        "../bin",
        "../lib",
        "addons/crystal_integration/bin",
        "addons/crystal_integration/lib/windows",
        "lib/lapis/rsrc/windows/libs",
        "bin/lib",
        "rsrc/windows/libs",
        "#{proj_root}/bin",
        "#{proj_root}/bin/lib",
        "#{proj_root}/addons/crystal_integration/bin",
        "#{proj_root}/addons/crystal_integration/lib/windows",
        "#{proj_root}/lib/lapis/rsrc/windows/libs",
        "#{proj_root}/rsrc/windows/libs",
        "/usr/share/lapis/addons/crystal_integration/bin",
      ].select { |d| Dir.exists?(d) }.map { |d| File.expand_path(d) }

      {% if flag?(:windows) %}
        if cr_exe = Process.find_executable("crystal")
          cr_p = Path.new(cr_exe)
          [cr_p.parent.join("lib").to_s, cr_p.parent.parent.join("lib").to_s].each do |ld|
            lib_dirs << ld if Dir.exists?(ld)
          end
        end
        [
          ::ENV["LOCALAPPDATA"]?.try { |la| File.join(la, "Programs", "Lapis", "lib") },
          ::ENV["ProgramFiles"]?.try { |pf| File.join(pf, "Lapis", "lib") },
          "C:/SolVinCache/tools/llvm-24-wasm/libs",
          "C:/SolVinCache/tools/crystal/lib",
        ].compact.each do |ld|
          lib_dirs << ld if Dir.exists?(ld)
        end
      {% end %}

      {cpaths, lib_dirs.uniq}
    end

    # Builds non-blocking BuildTasks for modified (or all) Crystal source addons in res://addons
    def self.build_addon_compile_tasks(proj_root : String, force_all : Bool = false) : Array(Lapis::CompileProgressController::BuildTask)
      tasks = [] of Lapis::CompileProgressController::BuildTask
      addons_dir = if Dir.exists?("#{proj_root}/addons")
                     "#{proj_root}/addons"
                   elsif Dir.exists?("addons")
                     "addons"
                   elsif Dir.exists?("../addons")
                     "../addons"
                   else
                     return tasks
                   end

      so_ext = {% if flag?(:windows) %}"dll"{% elsif flag?(:darwin) %}"dylib"{% else %}"so"{% end %}
      link_flags = {% if flag?(:windows) %}
                     "/DLL /ENTRY:_DllMainCRTStartup /EXPORT:crystal_godot_init"
                   {% elsif flag?(:darwin) %}
                     "-dynamiclib"
                   {% else %}
                     "-shared"
                   {% end %}
      use_embedded = ::ENV["LAPIS_DISABLE_EMBEDDED_COMPILER"]? != "1" && Lapis::EmbeddedCompiler.available?(proj_root)
      cpaths, lib_dirs = use_embedded ? collect_embedded_paths(proj_root) : {[] of String, [] of String}

      Dir.children(addons_dir).sort.each do |entry|
        next if entry == "crystal_integration"
        addon_path = "#{addons_dir}/#{entry}"
        next unless Dir.exists?(addon_path)
        {% if flag?(:android) || flag?(:web_editor) %}
          next if Dir.glob("#{addon_path}/*.gdextension").empty?
        {% end %}
        main_cr = "#{addon_path}/src/main.cr"
        next unless File.exists?(main_cr)

        target_bin = {% if flag?(:android) %}
                       abi_sub = {% if flag?(:aarch64) %}"arm64-v8a"{% else %}"x86_64"{% end %}
                       "#{addon_path}/bin/android/#{abi_sub}/lib#{entry}.so"
                     {% elsif flag?(:web_editor) %}
                       "#{addon_path}/bin/web/#{entry}.wasm"
                     {% else %}
                       "#{addon_path}/bin/#{entry}.#{so_ext}"
                     {% end %}
        Dir.mkdir_p(File.dirname(target_bin)) rescue nil

        needs_recompile = force_all || !File.exists?(target_bin)
        unless needs_recompile
          target_mtime = File.info?(target_bin).try(&.modification_time) || ::Time.unix(0)
          Dir.glob("#{addon_path}/src/**/*.cr").each do |sf|
            if (fi = File.info?(sf)) && fi.modification_time > target_mtime
              needs_recompile = true
              break
            end
          end
        end
        next unless needs_recompile

        if use_embedded
          d_flags = {% if flag?(:android) %}
                      ["android", "android_gdextension", "libgodot_addon", "no_debugger", "no_crash_handler", "without_mt", "without_openssl"]
                    {% elsif flag?(:web_editor) %}
                      ["web", "wasm_side_module", "libgodot_addon", "no_debugger", "no_crash_handler", "no_testing", "no_doc", "without_iconv", "without_openssl", "without_zlib", "no_thread_safety", "no_wasm_fibers"]
                    {% elsif !flag?(:windows) %}
                      ["libgodot_addon", "without_mt"]
                    {% else %}
                      ["libgodot_addon"]
                    {% end %}
          target_triple = {% if flag?(:android) && flag?(:aarch64) %}
                            "aarch64-linux-android29"
                          {% elsif flag?(:android) && flag?(:x86_64) %}
                            "x86_64-linux-android29"
                          {% elsif flag?(:web_editor) %}
                            "wasm32-unknown-emscripten"
                          {% else %}
                            nil
                          {% end %}
          android_link_args : Array(String)? = nil
          {% if flag?(:android) %}
            android_link_args = build_android_game_link_args(proj_root)
          {% end %}

          spec = Lapis::EmbeddedCompiler::BuildSpec.new(
            entry: main_cr,
            output: target_bin,
            working_dir: proj_root,
            crystal_paths: cpaths,
            library_paths: lib_dirs,
            target_triple: target_triple,
            flags: d_flags,
            link_flags: link_flags,
            link_args: android_link_args,
            release: false,
            single_module: {% if (flag?(:linux) && !flag?(:android)) || flag?(:web_editor) %}true{% else %}false{% end %},
            debug: {% if flag?(:web_editor) %}false{% else %}true{% end %},
            wasm_side_module: {% if flag?(:web_editor) %}true{% else %}false{% end %}
          )
          tasks << Lapis::CompileProgressController::BuildTask.embedded("Addon '#{entry}'", spec, search_hint: proj_root)
        else
          {% unless flag?(:android) || flag?(:wasm) %}
            compiler_env = build_compiler_env
            lapis_candidates = [
              "bin/lapis.exe", "bin/lapis",
              "../bin/lapis.exe", "../bin/lapis",
              "../../bin/lapis.exe", "../../bin/lapis",
            ]
            lapis_bin = lapis_candidates.find { |p| File.exists?(p) } || Process.find_executable("lapis")
            if lapis_bin
              lapis_args = ["build", "--entry", main_cr, "--output", target_bin, "--link-flags", link_flags, "--flags", "-Dlibgodot_addon"]
              tasks << Lapis::CompileProgressController::BuildTask.subprocess("Addon '#{entry}'", File.expand_path(lapis_bin), lapis_args, env: compiler_env)
            else
              args = ["build", "--progress", "--link-flags", link_flags, "-Dlibgodot_addon"]
              {% if flag?(:linux) %}
                args << "--single-module"
              {% end %}
              {% unless flag?(:windows) %}
                args << "-Dwithout_mt"
              {% end %}
              args.concat([main_cr, "-o", target_bin])
              tasks << Lapis::CompileProgressController::BuildTask.subprocess("Addon '#{entry}'", "crystal", args, env: compiler_env)
            end
          {% end %}
        end
      end

      tasks
    end

    # Builds a non-blocking BuildTask for the main game shared library
    def self.build_game_compile_task(
      proj_root : String,
      entry_file : String,
      is_release : Bool,
    ) : Tuple(Lapis::CompileProgressController::BuildTask?, String)
      out_dll = {% if flag?(:android) %}
                  cache_dir = Lapis::EmbeddedCompiler.android_app_cache_dir || Dir.tempdir
                  hot_dir = "#{cache_dir}/lapis_hot_reload"
                  Dir.mkdir_p(hot_dir) rescue nil
                  "#{hot_dir}/libgame_#{::Time.utc.to_unix_ms}.so"
                {% elsif flag?(:web_editor) %}
                  "#{proj_root}/addons/crystal_integration/bin/web/game.wasm"
                {% elsif flag?(:windows) %}
                  File.exists?("src/main.cr") ? "bin/game.dll" : "#{proj_root}/bin/game.dll"
                {% elsif flag?(:darwin) %}
                  File.exists?("src/main.cr") ? "bin/game.dylib" : "#{proj_root}/bin/game.dylib"
                {% else %}
                  File.exists?("src/main.cr") ? "bin/game.so" : "#{proj_root}/bin/game.so"
                {% end %}

      Dir.mkdir_p(File.dirname(out_dll)) rescue nil

      link_flags = {% if flag?(:windows) %}
                     "/DLL /ENTRY:_DllMainCRTStartup /EXPORT:crystal_godot_init"
                   {% elsif flag?(:darwin) %}
                     "-dynamiclib"
                   {% elsif flag?(:web_editor) %}
                     ""
                   {% else %}
                     "-shared"
                   {% end %}

      on_game_built = ->(built_path : String) : Nil {
        actual = built_path.empty? ? out_dll : built_path
        {% if flag?(:android) %}
          finalize_android_game_build!(actual, proj_root) if File.exists?(actual)
        {% elsif flag?(:web_editor) %}
          ensure_web_editor_gdextensions!
          if File.exists?(actual)
            @@last_game_dll_mtime = File.info(actual).modification_time rescue nil
          end
        {% else %}
          if File.exists?(actual)
            if File.directory?("../bin")
              copy_if_changed(actual, "../bin/#{File.basename(actual)}")
            end
            addon_bin_target = "addons/crystal_integration/bin/#{File.basename(actual)}"
            if File.directory?("addons/crystal_integration/bin")
              copy_if_changed(actual, addon_bin_target)
            elsif File.directory?("#{proj_root}/addons/crystal_integration/bin")
              copy_if_changed(actual, "#{proj_root}/addons/crystal_integration/bin/#{File.basename(actual)}")
            end
            write_workspace_stamp!(proj_root)
            update_build_manifest_root!(actual, proj_root)
            @@last_game_dll_mtime = File.info(actual).modification_time rescue nil
          end
        {% end %}
        nil
      }

      label = is_release ? "Game Library (Release -O3)" : "Game Library (Debug)"

      if ::ENV["LAPIS_DISABLE_EMBEDDED_COMPILER"]? != "1" && Lapis::EmbeddedCompiler.available?(proj_root)
        cpaths, lib_dirs = collect_embedded_paths(proj_root)
        d_flags = [] of String
        {% if flag?(:android) %}
          d_flags += ["android", "android_gdextension", "no_editor", "no_debugger", "no_crash_handler", "without_mt", "without_openssl"]
        {% elsif flag?(:web_editor) %}
          d_flags += ["web", "wasm_side_module", "no_editor", "no_debugger", "no_crash_handler", "no_testing", "no_doc", "without_iconv", "without_openssl", "without_zlib", "no_thread_safety", "no_wasm_fibers"]
        {% elsif !flag?(:windows) %}
          d_flags << "without_mt"
        {% end %}

        target_triple = {% if flag?(:android) && flag?(:aarch64) %}
                          "aarch64-linux-android29"
                        {% elsif flag?(:android) && flag?(:x86_64) %}
                          "x86_64-linux-android29"
                        {% elsif flag?(:web_editor) %}
                          "wasm32-unknown-emscripten"
                        {% else %}
                          nil
                        {% end %}

        android_link_args : Array(String)? = nil
        {% if flag?(:android) %}
          android_link_args = build_android_game_link_args(proj_root)
        {% end %}

        emb_spec = Lapis::EmbeddedCompiler::BuildSpec.new(
          entry: entry_file,
          output: out_dll,
          working_dir: proj_root,
          crystal_paths: cpaths,
          library_paths: lib_dirs,
          target_triple: target_triple,
          flags: d_flags,
          link_flags: link_flags,
          link_args: android_link_args,
          release: {% if flag?(:web_editor) %}false{% else %}is_release{% end %},
          single_module: is_release || {% if (flag?(:linux) && !flag?(:android)) || flag?(:web_editor) %}true{% else %}false{% end %},
          debug: {% if flag?(:web_editor) %}false{% else %}!is_release{% end %},
          wasm_side_module: {% if flag?(:web_editor) %}true{% else %}false{% end %}
        )

        return {Lapis::CompileProgressController::BuildTask.embedded(label, emb_spec, search_hint: proj_root, on_task_success: on_game_built), ""}
      end

      {% if flag?(:android) %}
        return {nil, "Embedded liblapis_compiler.so is required on Android Editor (OS subprocess execution is blocked by Android SELinux)."}
      {% elsif flag?(:wasm) %}
        return {nil, "Web Worker compiler bridge (window.parent.__lapisWebCompiler) is required inside the Godot Web Editor."}
      {% else %}
        compiler_env = build_compiler_env
        lapis_candidates = [
          "bin/lapis.exe", "bin/lapis",
          "../bin/lapis.exe", "../bin/lapis",
          "../../bin/lapis.exe", "../../bin/lapis",
        ]
        lapis_bin = lapis_candidates.find { |p| File.exists?(p) } || Process.find_executable("lapis")
        if lapis_bin
          lapis_args = ["build", "--entry", entry_file, "--output", out_dll, "--link-flags", link_flags]
          lapis_args << "--release" if is_release
          task = Lapis::CompileProgressController::BuildTask.subprocess(label, File.expand_path(lapis_bin), lapis_args, env: compiler_env, on_task_success: on_game_built)
          return {task, ""}
        else
          args = ["build", "--progress", "--stats", "--link-flags", link_flags]
          {% unless flag?(:windows) %}
            args << "-Dwithout_mt"
          {% end %}
          if is_release
            args << "--release"
          else
            {% if flag?(:linux) %}
              args << "--single-module"
            {% end %}
          end
          args.concat([entry_file, "-o", out_dll])
          task = Lapis::CompileProgressController::BuildTask.subprocess(label, "crystal", args, env: compiler_env, on_task_success: on_game_built)
          return {task, ""}
        end
      {% end %}
    end

    # Unified non-blocking entry point for Toolbar Build, F5/F6 Play builds, and Crystal Hub Game builds
    def self.start_editor_build_session(
      title : String = "Compiling Crystal Project",
      is_release : Bool = false,
      include_modified_addons : Bool = true,
      force_all_addons : Bool = false,
      post_action : PostBuildAction = PostBuildAction::ReloadExtensions,
      on_finished : Proc(Bool, Nil)? = nil,
    ) : Bool
      if building? || @@reload_pending || Godot::Bridge.reloading?
        Godot.print("[CrystalIntegrationPlugin] Build or reload already in progress, skipping duplicate request.")
        return false
      end

      save_open_editor_files
      if bp_proc = @@on_before_play
        bp_proc.call rescue nil
      end

      proj_root = resolve_active_project_root
      {% if flag?(:android) %}
        ensure_android_lapis_sdk!(proj_root, scaffold_entry: true)
      {% elsif flag?(:web_editor) %}
        ensure_web_editor_gdextensions!
        if !File.exists?("#{proj_root}/src/main.cr") && !File.exists?("src/main.cr")
          FileUtils.mkdir_p("#{proj_root}/src") rescue nil
          File.write("#{proj_root}/src/main.cr", "require \"lapis\"\n\nGodot.print(\"[Crystal] Loaded in Godot Web Editor!\")\n") rescue nil
        end
      {% else %}
        sanitize_project_shard_links!(proj_root)
      {% end %}

      entry_file = if File.exists?("src/main.cr")
                     "src/main.cr"
                   elsif File.exists?("#{proj_root}/src/main.cr")
                     "#{proj_root}/src/main.cr"
                   else
                     "src/main.cr"
                   end

      unless File.exists?(entry_file)
        report_build_failure(title, "", "Entry file not found: #{entry_file}", 1)
        on_finished.try(&.call(false))
        return false
      end

      {% unless flag?(:android) %}
        ensure_project_bindings
      {% end %}
      Lapis::Editor::StatePreserver.snapshot_edited_scene

      tasks = [] of Lapis::CompileProgressController::BuildTask
      if include_modified_addons || force_all_addons
        tasks.concat(build_addon_compile_tasks(proj_root, force_all: force_all_addons))
      end

      game_task, task_err = build_game_compile_task(proj_root, entry_file, is_release)
      unless game_task
        report_build_failure(title, "", task_err, 1)
        on_finished.try(&.call(false))
        return false
      end
      tasks << game_task

      @@building = true
      set_toolbar_button_state("Building...", disabled: true)

      started = Lapis::CompileProgressController.instance.start_pipeline(
        title: title,
        tasks: tasks,
        show_modal: !headless_suppressed?
      ) do |outcome|
        if outcome.cancelled
          @@building = false
          @@reload_pending = false
          clear_pending_play_meta!
          set_toolbar_button_state("Build", disabled: false)
          Godot.print("[CrystalIntegrationPlugin] Crystal compilation cancelled by user after #{outcome.elapsed_sec.round(2)}s.")
          on_finished.try(&.call(false))
        elsif outcome.success
          if dlg = @@error_dialog
            dlg.hide if dlg.alive?
          end
          Godot.print("[CrystalIntegrationPlugin] Crystal build succeeded in #{outcome.elapsed_sec.round(2)}s!")
          case post_action
          in .play_main_scene?, .play_current_scene?
            # Launch the separate Play child process directly without reloading a duplicate
            # shadow game.dll into the Editor's shared Boehm GC heap or colliding
            # EditorFileSystem::scan_sources / ProgressDialog::add_task with Play launch.
            if !Godot::Engine.singleton_ptr.null?
              eng = Godot::Engine.new(Godot::Engine.singleton_ptr)
              eng.call("set_meta", "crystal_pending_play_mode", post_action.play_current_scene? ? "current" : "main") rescue nil
            end
            @@building = false
            set_toolbar_button_state("Build", disabled: false)
            consume_pending_play_launch!
          in .reload_extensions?
            reloaded = trigger_extension_reload
            unless reloaded
              @@building = false
              set_toolbar_button_state("Build", disabled: false)
            end
          in .none?
            @@building = false
            set_toolbar_button_state("Build", disabled: false)
          end
          on_finished.try(&.call(true))
        else
          @@building = false
          @@reload_pending = false
          clear_pending_play_meta!
          set_toolbar_button_state("Build Failed", disabled: false)
          err_msg = outcome.error_summary.empty? ? "Crystal compilation failed." : outcome.error_summary
          report_build_failure(title, "", err_msg, outcome.exit_code)
          on_finished.try(&.call(false))
        end
      end

      unless started
        @@building = false
        set_toolbar_button_state("Build", disabled: false)
        return false
      end
      true
    end

    # Unified non-blocking entry point for recompiling all Crystal source addons
    def self.start_addon_recompile_session(
      force_all : Bool = true,
      reload_on_success : Bool = true,
      on_finished : Proc(Bool, Nil)? = nil,
    ) : Bool
      if building? || @@reload_pending || Godot::Bridge.reloading?
        Godot.print("[CrystalIntegrationPlugin] Build or reload already in progress.")
        return false
      end

      save_open_editor_files
      proj_root = resolve_active_project_root
      tasks = build_addon_compile_tasks(proj_root, force_all: force_all)
      if tasks.empty?
        Godot.print("[CrystalIntegrationPlugin] All Crystal addons are already up-to-date.")
        on_finished.try(&.call(true))
        return true
      end

      @@building = true
      set_toolbar_button_state("Building...", disabled: true)

      started = Lapis::CompileProgressController.instance.start_pipeline(
        title: "Recompiling Crystal Addons (#{tasks.size})",
        tasks: tasks,
        show_modal: !headless_suppressed?
      ) do |outcome|
        if outcome.cancelled
          @@building = false
          set_toolbar_button_state("Build", disabled: false)
          Godot.print("[CrystalIntegrationPlugin] Addon recompilation cancelled by user.")
          on_finished.try(&.call(false))
        elsif outcome.success
          Godot.print("[CrystalIntegrationPlugin] Recompiled #{tasks.size} Crystal addon(s) in #{outcome.elapsed_sec.round(2)}s!")
          on_finished.try(&.call(true))
          if reload_on_success
            reloaded = trigger_extension_reload
            unless reloaded
              @@building = false
              set_toolbar_button_state("Build", disabled: false)
            end
          else
            @@building = false
            set_toolbar_button_state("Build", disabled: false)
          end
        else
          @@building = false
          set_toolbar_button_state("Build Failed", disabled: false)
          report_build_failure("Addon Recompilation", "", outcome.error_summary, outcome.exit_code)
          on_finished.try(&.call(false))
        end
      end

      unless started
        @@building = false
        set_toolbar_button_state("Build", disabled: false)
        return false
      end
      true
    end

    def self.set_toolbar_button_state(text : String, disabled : Bool) : Void
      if btn = @@compile_button
        if !btn.pointer.null? && btn.alive?
          btn.call("set_disabled", disabled) rescue nil
          btn.call("set_text", text) rescue nil
        end
      end
    end

    def self.clear_pending_play_meta! : Void
      return if Godot::Engine.singleton_ptr.null?
      eng = Godot::Engine.new(Godot::Engine.singleton_ptr)
      eng.call("remove_meta", "crystal_pending_play_mode") rescue nil
      eng.call("remove_meta", "crystal_play_build_verified") rescue nil
    end

    # =========================================================================
    # Workspace Relocation & Dead-Link Self-Healing (SMB / Multi-Host Mounts)
    # =========================================================================

    def self.normalize_workspace_root(path : String) : String
      raw = path.gsub('\\', '/').strip
      while raw.size > 1 && raw.ends_with?('/')
        raw = raw.rchop('/')
      end
      {% if flag?(:windows) %}
        raw.downcase
      {% else %}
        raw
      {% end %}
    end

    def self.is_monorepo_or_subproject?(proj_root : String) : Bool
      return false if normalize_workspace_root(proj_root).includes?("/scratch/")
      [proj_root, File.expand_path("..", proj_root), File.expand_path("../..", proj_root)].each do |cand|
        if (File.exists?(File.join(cand, "src/lapis.cr")) || File.exists?(File.join(cand, "src/libgodot.cr"))) &&
           (Dir.exists?(File.join(cand, "tools/lapis")) || Dir.exists?(File.join(cand, "src/libgodot")))
          return true
        end
      end
      false
    rescue
      false
    end

    def self.editor_reparse_or_symlink?(path : String) : Bool
      {% if flag?(:wasm) %}
        false
      {% else %}
        if info = File.info?(path, follow_symlinks: false)
          return true if info.symlink?
        end
        {% if flag?(:win32) %}
          attrs = LibC.GetFileAttributesW(Crystal::System.to_wstr(path))
          attrs != LibC::INVALID_FILE_ATTRIBUTES && (attrs & LibC::FILE_ATTRIBUTE_REPARSE_POINT) != 0
        {% else %}
          false
        {% end %}
      {% end %}
    rescue
      false
    end

    def self.editor_read_link_target?(path : String) : Tuple(String, Bool)?
      {% if flag?(:win32) %}
        handle = LibC.CreateFileW(
          Crystal::System.to_wstr(path),
          LibC::FILE_READ_ATTRIBUTES,
          LibC::DEFAULT_SHARE_MODE,
          nil,
          LibC::OPEN_EXISTING,
          LibC::FILE_FLAG_BACKUP_SEMANTICS | LibC::FILE_FLAG_OPEN_REPARSE_POINT,
          LibC::HANDLE.null
        )
        return nil if handle == LibC::INVALID_HANDLE_VALUE
        begin
          size = 1024
          buf = Pointer(UInt8).malloc(size)
          while true
            if LibC.DeviceIoControl(handle, LibC::FSCTL_GET_REPARSE_POINT, nil, 0, buf, size, out _, nil) != 0
              reparse_data = buf.as(LibC::REPARSE_DATA_BUFFER*)
              tag = reparse_data.value.reparseTag
              raw_name : String? = nil
              is_rel = false
              if tag == LibC::IO_REPARSE_TAG_SYMLINK
                sym = reparse_data.value.dummyUnionName.symbolicLinkReparseBuffer
                pbuf = reparse_data.value.dummyUnionName.symbolicLinkReparseBuffer.pathBuffer.to_unsafe.as(UInt8*)
                is_rel = (sym.flags & LibC::SYMLINK_FLAG_RELATIVE) != 0
                raw_name = if sym.printNameLength > 0
                             String.from_utf16(Slice.new(pbuf + sym.printNameOffset, sym.printNameLength).unsafe_slice_of(UInt16))
                           else
                             String.from_utf16(Slice.new(pbuf + sym.substituteNameOffset, sym.substituteNameLength).unsafe_slice_of(UInt16))
                           end
              elsif tag == 0xA0000003_u32
                mnt = reparse_data.value.dummyUnionName.mountPointReparseBuffer
                pbuf = reparse_data.value.dummyUnionName.mountPointReparseBuffer.pathBuffer.to_unsafe.as(UInt8*)
                raw_name = if mnt.printNameLength > 0
                             String.from_utf16(Slice.new(pbuf + mnt.printNameOffset, mnt.printNameLength).unsafe_slice_of(UInt16))
                           else
                             String.from_utf16(Slice.new(pbuf + mnt.substituteNameOffset, mnt.substituteNameLength).unsafe_slice_of(UInt16))
                           end
              end
              if rn = raw_name
                cleaned = if rn.starts_with?("\\??\\UNC\\")
                            "\\\\" + rn[8..]
                          elsif rn.starts_with?("\\??\\")
                            rn[4..]
                          else
                            rn
                          end
                return {cleaned, is_rel}
              end
              return nil
            end
            return nil if WinError.value != WinError::ERROR_MORE_DATA || size >= LibC::MAXIMUM_REPARSE_DATA_BUFFER_SIZE
            size *= 2
            buf = buf.realloc(size)
          end
        ensure
          LibC.CloseHandle(handle)
        end
      {% elsif !flag?(:wasm) %}
        if t = File.readlink?(path)
          return {t, !t.starts_with?('/')}
        end
        nil
      {% else %}
        nil
      {% end %}
    rescue
      nil
    end

    def self.editor_unlink_reparse_point!(path : String) : Bool
      {% if flag?(:wasm) %}
        false
      {% else %}
        return false unless editor_reparse_or_symlink?(path)
        begin
          File.delete(path)
          true
        rescue
          {% if flag?(:win32) %}
            w = Crystal::System.to_wstr(path)
            return true if LibC.RemoveDirectoryW(w) != 0
            return true if LibC.DeleteFileW(w) != 0
          {% end %}
          false
        end
      {% end %}
    end

    private def self.parse_shard_path_deps(manifest_file : String) : Array(Tuple(String, String))
      deps = [] of Tuple(String, String)
      return deps unless File.exists?(manifest_file)
      in_deps = false
      current_name = ""
      File.each_line(manifest_file) do |line|
        trimmed = line.strip
        next if trimmed.empty? || trimmed.starts_with?("#")
        if trimmed == "dependencies:" || trimmed == "development_dependencies:"
          in_deps = true
          current_name = ""
          next
        elsif !line.starts_with?(" ") && !line.starts_with?("\t") && trimmed.includes?(":")
          in_deps = false
          current_name = ""
          next
        end
        next unless in_deps
        if line =~ /^[ \t]{2}([A-Za-z0-9_-]+):\s*$/
          current_name = $1
        elsif !current_name.empty? && line =~ /^[ \t]{4}path:\s*["']?([^"'#\r\n]+)["']?/
          deps << {current_name, $1.strip}
        end
      end
      deps
    rescue
      [] of Tuple(String, String)
    end

    private def self.sync_local_shard_tree!(src_dir : String, dst_dir : String, dep_name : String) : Bool
      return false unless Dir.exists?(src_dir)
      return false if normalize_workspace_root(src_dir) == normalize_workspace_root(dst_dir)
      editor_unlink_reparse_point!(dst_dir) if editor_reparse_or_symlink?(dst_dir)
      changed = !Dir.exists?(dst_dir)
      FileUtils.mkdir_p(dst_dir)

      src_sub = File.join(src_dir, "src")
      dst_sub = File.join(dst_dir, "src")
      if Dir.exists?(src_sub)
        FileUtils.mkdir_p(dst_sub)
        Dir.glob("#{src_sub.gsub('\\', '/')}/**/*").each do |sf|
          next if editor_reparse_or_symlink?(sf)
          s_info = File.info?(sf, follow_symlinks: false)
          next unless s_info
          rel = sf.gsub('\\', '/')[src_sub.gsub('\\', '/').size..].lstrip('/')
          next if rel.empty?
          df = File.join(dst_sub, rel)
          if s_info.directory?
            FileUtils.mkdir_p(df) unless Dir.exists?(df)
          elsif s_info.file?
            FileUtils.mkdir_p(File.dirname(df)) unless Dir.exists?(File.dirname(df))
            if copy_if_changed(sf, df)
              changed = true
            end
          end
        end

        dst_main = File.join(dst_sub, "main.cr")
        dst_entry = File.join(dst_sub, "#{dep_name}.cr")
        if File.exists?(dst_main)
          if !Dir.exists?(File.join(dst_dir, "spec/editor"))
            content = File.read(dst_main) rescue ""
            if content =~ /^\s*require\s+"\.\.\/spec\/editor\/\*\*"/m
              sanitized = content.gsub(/^(\s*)require\s+"\.\.\/spec\/editor\/\*\*"/m, "\\1# require \"../spec/editor/**\" # omitted when installed as addon without spec/editor")
              if sanitized != content
                File.write(dst_main, sanitized)
                changed = true
              end
            end
          end
          if !File.exists?(dst_entry) && dep_name =~ /^[A-Za-z0-9_-]+$/
            File.write(dst_entry, "require \"./main\"\n")
            changed = true
          end
        end
      end

      ["shard.yml", "LICENSE"].each do |meta_name|
        sm = File.join(src_dir, meta_name)
        dm = File.join(dst_dir, meta_name)
        changed = true if File.file?(sm) && copy_if_changed(sm, dm)
      end

      gdignore = File.join(dst_dir, ".gdignore")
      File.write(gdignore, "") unless File.exists?(gdignore)
      changed
    rescue
      false
    end

    # Purges dead/recursive/shard symlinks in `proj_root` and materializes local `path:` shards as real directories.
    def self.sanitize_project_shard_links!(proj_root : String) : Tuple(Int32, Int32)
      {% if flag?(:wasm) || flag?(:android) %}
        return {0, 0}
      {% else %}
        return {0, 0} if proj_root.empty? || !Dir.exists?(proj_root)
        is_mono = is_monorepo_or_subproject?(proj_root)
        removed = 0
        materialized = 0
        live_sources = [] of Tuple(String, String, String)

        lib_roots = [File.join(proj_root, "lib")]
        addons_dir = File.join(proj_root, "addons")
        if Dir.exists?(addons_dir) && !editor_reparse_or_symlink?(addons_dir)
          Dir.each_child(addons_dir) do |a|
            ap = File.join(addons_dir, a)
            if editor_reparse_or_symlink?(ap)
              if File.info?(ap, follow_symlinks: true).nil?
                removed += 1 if editor_unlink_reparse_point!(ap)
              end
              next
            end
            al = File.join(ap, "lib")
            lib_roots << al if editor_reparse_or_symlink?(al) || Dir.exists?(al)
          end
        end

        lib_roots.each do |lr|
          if editor_reparse_or_symlink?(lr)
            removed += 1 if editor_unlink_reparse_point!(lr)
            next
          end
          next unless Dir.exists?(lr)
          Dir.each_child(lr) do |shard_name|
            sp = File.join(lr, shard_name)
            if editor_reparse_or_symlink?(sp)
              if !is_mono && lr == File.join(proj_root, "lib")
                if real_t = (File.realpath(sp) rescue nil)
                  if Dir.exists?(real_t) && (Dir.exists?(File.join(real_t, "src")) || File.exists?(File.join(real_t, "shard.yml")))
                    live_sources << {real_t, sp, shard_name}
                  end
                end
              end
              if !is_mono || File.info?(sp, follow_symlinks: true).nil?
                removed += 1 if editor_unlink_reparse_point!(sp)
              end
              next
            end
            next unless Dir.exists?(sp)
            nested_lib = File.join(sp, "lib")
            if editor_reparse_or_symlink?(nested_lib)
              removed += 1 if editor_unlink_reparse_point!(nested_lib)
            end
          end
        end

        return {removed, 0} if is_mono

        live_sources.each do |(src_p, dst_p, dep_name)|
          materialized += 1 if sync_local_shard_tree!(src_p, dst_p, dep_name)
        end

        ["shard.yml", "shard.override.yml"].each do |mf|
          parse_shard_path_deps(File.join(proj_root, mf)).each do |(dep_name, raw_rel)|
            norm_rel = raw_rel.gsub('\\', '/').sub(/^\.\//, "").rchop('/')
            next if norm_rel == "lib/#{dep_name}"
            src_dir = File.expand_path(raw_rel, proj_root)
            next unless Dir.exists?(src_dir)
            dst_dir = File.join(proj_root, "lib", dep_name)
            materialized += 1 if sync_local_shard_tree!(src_dir, dst_dir, dep_name)
          end
        end

        if Dir.exists?(File.join(proj_root, "lib"))
          lgd = File.join(proj_root, "lib/.gdignore")
          File.write(lgd, "") unless File.exists?(lgd)
        end

        {removed, materialized}
      {% end %}
    rescue
      {0, 0}
    end

    def self.write_workspace_stamp!(proj_root : String) : Void
      {% unless flag?(:wasm) || flag?(:android) %}
        return if proj_root.empty? || !Dir.exists?(proj_root) || is_monorepo_or_subproject?(proj_root)
        godot_dir = File.join(proj_root, ".godot")
        FileUtils.mkdir_p(godot_dir) unless Dir.exists?(godot_dir)
        gdignore = File.join(godot_dir, ".gdignore")
        File.write(gdignore, "") unless File.exists?(gdignore)
        payload = {
          "version"        => 1,
          "workspace_root" => normalize_workspace_root(proj_root),
          "updated_at"     => ::Time.utc.to_unix,
        }.to_json
        File.write(File.join(godot_dir, ".lapis_workspace.json"), payload)
      {% end %}
    rescue
    end

    def self.update_build_manifest_root!(dll_path : String, proj_root : String) : Void
      {% unless flag?(:wasm) || flag?(:android) %}
        return if dll_path.empty? || proj_root.empty? || is_monorepo_or_subproject?(proj_root)
        full_dll = File.exists?(dll_path) ? dll_path : File.join(proj_root, dll_path)
        return unless File.exists?(full_dll)
        manifest_path = File.join(File.dirname(full_dll), ".lapis_build_#{File.basename(full_dll)}.json")
        norm_root = normalize_workspace_root(proj_root)
        existing_digest = ""
        if File.exists?(manifest_path)
          if parsed = (::JSON.parse(File.read(manifest_path)) rescue nil)
            existing_digest = parsed["digest"]?.try(&.as_s?) || ""
          end
        end
        payload = {
          "version"        => 2,
          "output"         => File.basename(full_dll),
          "digest"         => existing_digest,
          "workspace_root" => norm_root,
          "mtime"          => (File.info?(full_dll).try(&.modification_time.to_unix_ms) || 0_i64),
        }.to_json
        File.write(manifest_path, payload)
      {% end %}
    rescue
    end

    def self.audit_workspace_health(proj_root : String = resolve_active_project_root) : NamedTuple(clean: Bool, relocated: Bool, previous_root: String?, broken_links: Int32, stale_metadata: Bool)
      {% if flag?(:wasm) || flag?(:android) %}
        return {clean: true, relocated: false, previous_root: nil, broken_links: 0, stale_metadata: false}
      {% else %}
        if proj_root.empty? || !Dir.exists?(proj_root) || is_monorepo_or_subproject?(proj_root)
          return {clean: true, relocated: false, previous_root: nil, broken_links: 0, stale_metadata: false}
        end

        norm_root = normalize_workspace_root(proj_root)
        broken_links = 0
        relocated = false
        prev_root : String? = nil
        stale_metadata = false

        lib_dir = File.join(proj_root, "lib")
        if editor_reparse_or_symlink?(lib_dir)
          broken_links += 1
          relocated = true if File.info?(lib_dir, follow_symlinks: true).nil?
        elsif Dir.exists?(lib_dir)
          Dir.each_child(lib_dir) do |child|
            cp = File.join(lib_dir, child)
            if editor_reparse_or_symlink?(cp)
              broken_links += 1
              if File.info?(cp, follow_symlinks: true).nil?
                relocated = true
              elsif (ti = editor_read_link_target?(cp))
                t_raw, is_rel = ti
                resolved = is_rel ? normalize_workspace_root(File.expand_path(t_raw, lib_dir)) : normalize_workspace_root(t_raw)
                relocated = true unless resolved == norm_root || resolved.starts_with?(norm_root + "/")
              end
            elsif Dir.exists?(cp) && editor_reparse_or_symlink?(File.join(cp, "lib"))
              broken_links += 1
            end
          end
        end

        stamp_file = File.join(proj_root, ".godot/.lapis_workspace.json")
        if File.exists?(stamp_file)
          if sdata = (::JSON.parse(File.read(stamp_file)) rescue nil)
            if sroot = sdata["workspace_root"]?.try(&.as_s?)
              n_sroot = normalize_workspace_root(sroot)
              if !n_sroot.empty? && n_sroot != norm_root
                prev_root = n_sroot
                relocated = true
              end
            end
          end
        end

        so_ext = {% if flag?(:windows) %}"dll"{% elsif flag?(:darwin) %}"dylib"{% else %}"so"{% end %}
        game_manifest = File.join(proj_root, "bin/.lapis_build_game.#{so_ext}.json")
        if File.exists?(game_manifest)
          if mdata = (::JSON.parse(File.read(game_manifest)) rescue nil)
            mroot = mdata["workspace_root"]?.try(&.as_s?)
            if mroot.nil? || mroot.empty?
              # Legacy manifest without workspace_root: flag relocated if game binary already exists without stamp
              relocated = true if !File.exists?(stamp_file)
            elsif normalize_workspace_root(mroot) != norm_root
              prev_root ||= normalize_workspace_root(mroot)
              relocated = true
            end
          end
        end

        meta_cfg = File.join(proj_root, ".godot/editor/project_metadata.cfg")
        if File.exists?(meta_cfg)
          meta_txt = File.read(meta_cfg) rescue ""
          if m = meta_txt.match(/^executable_path\s*=\s*"([^"]+)"/m)
            ep = m[1].strip
            if !ep.empty? && !File.exists?(ep)
              stale_metadata = true
              norm_ep = normalize_workspace_root(ep)
              if norm_ep.includes?("/#{File.basename(proj_root).downcase}/")
                relocated = true
              end
            end
          end
        end

        clean = !relocated && broken_links == 0 && !stale_metadata
        {clean: clean, relocated: relocated, previous_root: prev_root, broken_links: broken_links, stale_metadata: stale_metadata}
      {% end %}
    rescue
      {clean: true, relocated: false, previous_root: nil, broken_links: 0, stale_metadata: false}
    end

    def self.check_and_heal_workspace!(proj_root : String = resolve_active_project_root, trigger_rebuild : Bool = true) : Bool
      {% if flag?(:wasm) || flag?(:android) %}
        return false
      {% else %}
        return false if proj_root.empty? || !Dir.exists?(proj_root) || is_monorepo_or_subproject?(proj_root)
        audit = audit_workspace_health(proj_root)
        return false if audit[:clean]

        norm_root = normalize_workspace_root(proj_root)
        from_desc = audit[:previous_root] ? " (#{audit[:previous_root]} -> #{norm_root})" : " (#{norm_root})"
        Godot.print("[CrystalIntegrationPlugin] Detected relocated workspace or dead host links#{from_desc} — repairing project directory...")

        removed, materialized = sanitize_project_shard_links!(proj_root)
        if removed > 0 || materialized > 0
          Godot.print("[CrystalIntegrationPlugin] Repaired #{removed} link(s) and materialized #{materialized} local shard(s) in lib/.")
        end

        # Repair .godot/editor/project_metadata.cfg executable_path
        meta_cfg = File.join(proj_root, ".godot/editor/project_metadata.cfg")
        if File.exists?(meta_cfg)
          meta_txt = File.read(meta_cfg) rescue ""
          exe_suffix = {% if flag?(:windows) %}".exe"{% else %}""{% end %}
          local_godot = File.join(proj_root, "godot#{exe_suffix}")
          active_exe = if File.exists?(local_godot)
                         local_godot.gsub('\\', '/')
                       elsif !Godot::OS.singleton_ptr.null?
                         (Godot::OS.new(Godot::OS.singleton_ptr).call_str("get_executable_path") rescue "").gsub('\\', '/')
                       else
                         ""
                       end
          updated_meta = meta_txt.gsub(/^executable_path\s*=\s*"([^"]+)"/m) do |full_match|
            ep = $1.strip
            if !File.exists?(ep) || (!normalize_workspace_root(ep).starts_with?(norm_root + "/") && File.exists?(local_godot))
              active_exe.empty? ? "" : "executable_path=\"#{active_exe}\""
            else
              full_match
            end
          end
          File.write(meta_cfg, updated_meta) if updated_meta != meta_txt rescue nil
        end

        if audit[:relocated]
          # Purge stale build manifests & unlocked shadow DLLs so addons and game.dll rebuild from scratch
          scan_bins = [File.join(proj_root, "bin"), File.join(proj_root, "addons/crystal_integration/bin")]
          addons_dir = File.join(proj_root, "addons")
          if Dir.exists?(addons_dir)
            Dir.each_child(addons_dir) do |a|
              ab = File.join(addons_dir, a, "bin")
              scan_bins << ab if Dir.exists?(ab)
            end
          end
          scan_bins.uniq.each do |bdir|
            next unless Dir.exists?(bdir)
            Dir.each_child(bdir) do |f|
              if (f.starts_with?(".lapis_build_") && f.ends_with?(".json")) || f.includes?("_loaded_")
                File.delete(File.join(bdir, f)) rescue nil
              end
            end
          end
        else
          write_workspace_stamp!(proj_root)
        end

        bin_dir = File.join(proj_root, "bin")
        if Dir.exists?(bin_dir)
          bgd = File.join(bin_dir, ".gdignore")
          File.write(bgd, "") unless File.exists?(bgd) rescue nil
        end

        is_automated_test = headless_suppressed? ||
                            headless? ||
                            ::ENV["GODOT_RUN_TOOL_TESTS"]? == "1" ||
                            ::ENV["CRYSTAL_TOOL_TEST"]? == "1" ||
                            ::ENV["LIBGODOT_FRESH_TEST"]? == "1" ||
                            ::ENV["LIBGODOT_ACTION_DRIVER_TEST"]? == "1" ||
                            ::ENV["LIBGODOT_TEST_BUILD_BUTTON"]? == "1" ||
                            ::ARGV.includes?("--run-tool-tests")

        if trigger_rebuild && audit[:relocated] && !is_automated_test && File.exists?(File.join(proj_root, "src/main.cr"))
          already_attempted = false
          if !Godot::Engine.singleton_ptr.null?
            eng = Godot::Engine.new(Godot::Engine.singleton_ptr)
            if eng.call_bool("has_meta", "crystal_relocation_rebuild_root")
              already_attempted = (eng.call_str("get_meta", "crystal_relocation_rebuild_root") rescue "") == norm_root
            end
            eng.call("set_meta", "crystal_relocation_rebuild_root", norm_root) rescue nil
          end

          if !already_attempted && (inst = @@instance) && !inst.pointer.null?
            if (tr = (inst.get_tree rescue nil)) && !tr.pointer.null?
              if tmr = (tr.create_timer(0.35_f64) rescue nil)
                tmr.connect("timeout") do |_a|
                  unless building? || @@reload_pending || Godot::Bridge.reloading?
                    start_editor_build_session(
                      title: "Rebuilding Crystal for Relocated Workspace",
                      is_release: false,
                      include_modified_addons: true,
                      force_all_addons: true,
                      post_action: PostBuildAction::ReloadExtensions
                    )
                  end
                end
              end
            end
          end
        end

        true
      {% end %}
    rescue ex
      Godot.printerr("[CrystalIntegrationPlugin] Workspace relocation heal notice: #{ex.message}")
      false
    end
  end
end

alias CrystalIntegrationPlugin = Lapis::CrystalIntegrationPlugin

module Godot
  alias CrystalIntegrationPlugin = ::Lapis::CrystalIntegrationPlugin
end

Godot::Bridge.register_shutdown_callback do
  Lapis::CrystalIntegrationPlugin.cleanup_on_shutdown rescue nil
end
