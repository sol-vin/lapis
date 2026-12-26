# =============================================================================
# LibGodot - Modal Compilation Progress Dialog (`CompileProgressDialog`)
# =============================================================================
# Presents an editor-blocking modal popup (`AcceptDialog` with `exclusive = true`
# and hidden OK button) during all interactive Crystal compilations on Desktop
# and Android Godot Editors.
#
# Features:
#   - 60 FPS live ticking Compile Timer (`⏱ 00:04.2s`) proving main-loop liveness
#   - Smooth percentage `ProgressBar` across single or multi-step pipelines
#   - Active compiler stage, intra-stage sub-unit counters, and BoehmGC heap MB
#   - Scrollable per-stage split timing & diagnostic feed
#   - Interactive `Cancel Compilation` button (and window-close hook)
#   - Reload-safe `destroy_immediately!` teardown before GDExtension reloads
# =============================================================================

module Lapis
  class CompileProgressDialog
    @@instance : CompileProgressDialog? = nil

    def self.instance : CompileProgressDialog
      @@instance ||= new
    end

    @dialog : Godot::AcceptDialog? = nil
    @title_label : Godot::Label? = nil
    @timer_label : Godot::Label? = nil
    @step_label : Godot::Label? = nil
    @progress_bar : Godot::ProgressBar? = nil
    @stage_label : Godot::Label? = nil
    @heap_label : Godot::Label? = nil
    @diag_log : Godot::RichTextLabel? = nil
    @backend_label : Godot::Label? = nil
    @cancel_button : Godot::Button? = nil
    @on_cancel : Proc(Nil)? = nil
    @cancelling : Bool = false
    @last_timer_tenths : Int64 = -1_i64

    def self.format_elapsed(seconds : Float64) : String
      clamped = seconds < 0.0 ? 0.0 : seconds
      mins = (clamped / 60.0).floor.to_i
      rem = clamped - (mins * 60.0)
      whole_sec = rem.floor.to_i
      tenths = ((rem - whole_sec) * 10.0).floor.to_i.clamp(0, 9)
      sprintf("⏱ %02d:%02d.%ds", mins, whole_sec, tenths)
    end

    def visible? : Bool
      if (dlg = @dialog) && !dlg.pointer.null? && dlg.alive?
        (dlg.call_bool("is_visible") rescue false)
      else
        false
      end
    end

    def show(
      title : String,
      subtitle : String,
      backend_name : String,
      on_cancel : Proc(Nil)? = nil,
    ) : Void
      return if CrystalIntegrationPlugin.headless_suppressed?
      return unless CrystalIntegrationPlugin.has_editor_interface?
      return if Godot::EditorInterface.singleton_ptr.null?

      @on_cancel = on_cancel
      @cancelling = false
      @last_timer_tenths = -1_i64
      ensure_dialog_created!

      dlg = @dialog
      return unless dlg && !dlg.pointer.null? && dlg.alive?

      dlg.set_title("Crystal Compiler — #{title}") rescue nil
      @title_label.try { |l| l.call("set_text", title) rescue nil }
      @timer_label.try { |l| l.call("set_text", self.class.format_elapsed(0.0)) rescue nil }
      @step_label.try { |l| l.call("set_text", subtitle) rescue nil }
      @progress_bar.try { |b| b.call("set_value", 1.0) rescue nil }
      @stage_label.try { |l| l.call("set_text", "Initializing compiler pipeline...") rescue nil }
      @heap_label.try { |l| l.call("set_text", "") rescue nil }
      @backend_label.try { |l| l.call("set_text", backend_name) rescue nil }
      @diag_log.try do |rtl|
        rtl.call("clear") rescue nil
        rtl.call("append_text", "[color=#94a3b8]▶ Starting #{title}...[/color]\n") rescue nil
      end
      @cancel_button.try do |btn|
        btn.call("set_disabled", false) rescue nil
        btn.call("set_text", "✕ Cancel Compilation") rescue nil
      end

      ei = Godot::EditorInterface.new(Godot::EditorInterface.singleton_ptr)
      min_sz = {% if flag?(:android) %}Godot::Vector2i.new(560, 360){% else %}Godot::Vector2i.new(620, 380){% end %}
      if (parent = dlg.call_obj("get_parent") rescue nil) && !parent.pointer.null?
        dlg.call("popup_centered_clamped", min_sz, 0.88_f32) rescue dlg.popup_centered(min_sz)
      else
        ei.call("popup_dialog_centered_clamped", dlg, min_sz, 0.88_f32) rescue ei.popup_dialog_centered(dlg, min_sz)
      end
    rescue ex
      Godot.log_debug("Editor", "[CompileProgressDialog] Notice showing modal: #{ex.message}")
    end

    def update_timer(elapsed_sec : Float64) : Void
      return unless visible?
      tenths_key = ((elapsed_sec < 0.0 ? 0.0 : elapsed_sec) * 10.0).floor.to_i64
      return if tenths_key == @last_timer_tenths
      @last_timer_tenths = tenths_key
      if lbl = @timer_label
        lbl.call("set_text", self.class.format_elapsed(elapsed_sec)) rescue nil
      end
    end

    def update_progress(
      percent : Float64,
      stage_text : String? = nil,
      step_text : String? = nil,
      heap_mb : Float64? = nil,
    ) : Void
      return unless visible?
      if bar = @progress_bar
        bar.call("set_value", percent.clamp(0.0, 100.0)) rescue nil
      end
      if (st = stage_text) && !@cancelling
        @stage_label.try { |l| l.call("set_text", st) rescue nil }
      end
      if step = step_text
        @step_label.try { |l| l.call("set_text", step) rescue nil }
      end
      if (hm = heap_mb) && hm > 0.0
        @heap_label.try { |l| l.call("set_text", "Heap: #{hm.round(1)} MB") rescue nil }
      end
    end

    def append_diagnostic_line(bbcode_line : String) : Void
      return unless visible?
      if rtl = @diag_log
        rtl.call("append_text", bbcode_line.ends_with?("\n") ? bbcode_line : "#{bbcode_line}\n") rescue nil
      end
    end

    def mark_cancelling! : Void
      @cancelling = true
      @cancel_button.try do |btn|
        btn.call("set_disabled", true) rescue nil
        btn.call("set_text", "Cancelling...") rescue nil
      end
      @stage_label.try do |lbl|
        lbl.call("set_text", "Cancelling compilation at next safe checkpoint...") rescue nil
      end
      append_diagnostic_line("[color=#fbbf24]⏹ Cancellation requested — unwinding compiler state...[/color]")
    end

    def hide : Void
      if (dlg = @dialog) && !dlg.pointer.null? && dlg.alive?
        dlg.hide rescue nil
      end
    end

    def destroy_immediately! : Void
      @on_cancel = nil
      @cancelling = false
      if dlg = @dialog
        if !dlg.pointer.null? && dlg.alive?
          dlg.call("set_exclusive", false) rescue nil
          dlg.call("set_transient", false) rescue nil
          dlg.hide rescue nil
          if Godot::Bridge.reloading?
            if (parent = dlg.get_parent rescue nil) && parent.alive?
              parent.call("remove_child", dlg) rescue nil
            end
            dlg.destroy rescue nil
          else
            dlg.call_deferred("free") rescue (dlg.queue_free rescue nil)
          end
        end
      end
      @dialog = nil
      @title_label = nil
      @timer_label = nil
      @step_label = nil
      @progress_bar = nil
      @stage_label = nil
      @heap_label = nil
      @diag_log = nil
      @backend_label = nil
      @cancel_button = nil
    rescue
      @dialog = nil
    end

    private def trigger_cancel : Void
      return if @cancelling
      mark_cancelling!
      if cb = @on_cancel
        cb.call
      end
    end

    private def ensure_dialog_created! : Void
      if (existing = @dialog) && !existing.pointer.null? && existing.alive?
        return
      end

      dialog = Godot.create(Godot::AcceptDialog)
      return unless dialog

      dialog.set_title("Compiling Crystal...")
      dialog.set_text("")
      dialog.call("set_exclusive", true) rescue nil
      dialog.call("set_transient", true) rescue nil
      dialog.call("set_resizable", true) rescue nil
      dialog.call("set_close_on_escape", false) rescue nil

      # Hide AcceptDialog's default OK button so only Cancel or completion closes the modal
      if (ok_btn = dialog.call_obj("get_ok_button") rescue nil) && !ok_btn.pointer.null?
        ok_btn.call("set_visible", false) rescue nil
      end

      dialog.connect("close_requested", flags: ::Godot::ConnectFlags::Deferred) do |_args|
        trigger_cancel
      end
      dialog.connect("canceled", flags: ::Godot::ConnectFlags::Deferred) do |_args|
        trigger_cancel
      end

      root_vbox = Godot.create(Godot::VBoxContainer)
      if root_vbox
        root_vbox.call("set_h_size_flags", 3)
        root_vbox.call("set_v_size_flags", 3)
        root_vbox.call("add_theme_constant_override", "separation", 10)

        # 1. Header Row: Icon + Title + Live Compile Timer
        header_row = Godot.create(Godot::HBoxContainer)
        if header_row
          header_row.call("add_theme_constant_override", "separation", 10)

          if icon_tex = CrystalIntegrationPlugin.get_crystal_icon_texture
            icon_rect = Godot.create(Godot::TextureRect)
            if icon_rect
              icon_rect.call("set_texture", icon_tex) rescue nil
              icon_rect.call("set_stretch_mode", 5) rescue nil # STRETCH_KEEP_ASPECT_CENTERED
              icon_rect.call("set_custom_minimum_size", Godot::Vector2.new(22_f32, 22_f32))
              header_row.call("add_child", icon_rect)
            end
          end

          title_lbl = Godot.create(Godot::Label)
          if title_lbl
            title_lbl.call("set_text", "Compiling Crystal...")
            title_lbl.call("set_h_size_flags", 3)
            title_lbl.call("add_theme_font_size_override", "font_size", 16)
            title_lbl.call("add_theme_color_override", "font_color", Godot::Color.new(1.0_f32, 1.0_f32, 1.0_f32, 1.0_f32))
            @title_label = title_lbl
            header_row.call("add_child", title_lbl)
          end

          timer_lbl = Godot.create(Godot::Label)
          if timer_lbl
            timer_lbl.call("set_text", "⏱ 00:00.0s")
            timer_lbl.call("add_theme_font_size_override", "font_size", 16)
            timer_lbl.call("add_theme_color_override", "font_color", Godot::Color.new(0.36_f32, 0.88_f32, 0.92_f32, 1.0_f32))
            @timer_label = timer_lbl
            header_row.call("add_child", timer_lbl)
          end

          root_vbox.call("add_child", header_row)
        end

        # 2. Step / Target Subtitle
        step_lbl = Godot.create(Godot::Label)
        if step_lbl
          step_lbl.call("set_text", "")
          step_lbl.call("add_theme_font_size_override", "font_size", 13)
          step_lbl.call("add_theme_color_override", "font_color", Godot::Color.new(0.75_f32, 0.82_f32, 0.92_f32, 1.0_f32))
          @step_label = step_lbl
          root_vbox.call("add_child", step_lbl)
        end

        # 3. Main Progress Bar
        pbar = Godot.create(Godot::ProgressBar)
        if pbar
          pbar.call("set_min", 0.0)
          pbar.call("set_max", 100.0)
          pbar.call("set_step", 0.1)
          pbar.call("set_value", 0.0)
          pbar.call("set_show_percentage", true) rescue nil
          bar_h = {% if flag?(:android) %}30_f32{% else %}24_f32{% end %}
          pbar.call("set_custom_minimum_size", Godot::Vector2.new(0_f32, bar_h))
          @progress_bar = pbar
          root_vbox.call("add_child", pbar)
        end

        # 4. Active Stage & Memory Telemetry Row
        stage_row = Godot.create(Godot::HBoxContainer)
        if stage_row
          stage_row.call("add_theme_constant_override", "separation", 8)

          stage_lbl = Godot.create(Godot::Label)
          if stage_lbl
            stage_lbl.call("set_text", "Preparing...")
            stage_lbl.call("set_h_size_flags", 3)
            stage_lbl.call("set_clip_text", true) rescue nil
            stage_lbl.call("add_theme_color_override", "font_color", Godot::Color.new(0.92_f32, 0.95_f32, 1.0_f32, 1.0_f32))
            @stage_label = stage_lbl
            stage_row.call("add_child", stage_lbl)
          end

          heap_lbl = Godot.create(Godot::Label)
          if heap_lbl
            heap_lbl.call("set_text", "")
            heap_lbl.call("add_theme_color_override", "font_color", Godot::Color.new(0.65_f32, 0.85_f32, 0.75_f32, 1.0_f32))
            @heap_label = heap_lbl
            stage_row.call("add_child", heap_lbl)
          end

          root_vbox.call("add_child", stage_row)
        end

        # 5. Live Stage Timing & Diagnostic Log Box
        log_panel = Godot.create(Godot::PanelContainer)
        if log_panel
          log_panel.call("set_h_size_flags", 3)
          log_panel.call("set_v_size_flags", 3)
          log_panel.call("set_custom_minimum_size", Godot::Vector2.new(520_f32, 145_f32))

          rtl = Godot.create(Godot::RichTextLabel)
          if rtl
            rtl.call("set_h_size_flags", 3)
            rtl.call("set_v_size_flags", 3)
            rtl.call("set_use_bbcode", true)
            rtl.call("set_scroll_following", true) rescue nil
            rtl.call("set_selection_enabled", true)
            rtl.call("add_theme_font_size_override", "normal_font_size", 12) rescue nil
            rtl.call("add_theme_color_override", "default_color", Godot::Color.new(0.88_f32, 0.91_f32, 0.96_f32, 1.0_f32))
            @diag_log = rtl
            log_panel.call("add_child", rtl)
          end

          root_vbox.call("add_child", log_panel)
        end

        # 6. Footer Row: Backend Info + Cancel Button
        footer_row = Godot.create(Godot::HBoxContainer)
        if footer_row
          footer_row.call("add_theme_constant_override", "separation", 10)

          backend_lbl = Godot.create(Godot::Label)
          if backend_lbl
            backend_lbl.call("set_text", "")
            backend_lbl.call("set_h_size_flags", 3)
            backend_lbl.call("add_theme_font_size_override", "font_size", 12)
            backend_lbl.call("add_theme_color_override", "font_color", Godot::Color.new(0.62_f32, 0.68_f32, 0.78_f32, 1.0_f32))
            @backend_label = backend_lbl
            footer_row.call("add_child", backend_lbl)
          end

          cancel_btn = Godot.create(Godot::Button)
          if cancel_btn
            cancel_btn.call("set_text", "✕ Cancel Compilation")
            btn_h = {% if flag?(:android) %}42_f32{% else %}34_f32{% end %}
            cancel_btn.call("set_custom_minimum_size", Godot::Vector2.new(180_f32, btn_h))
            cancel_btn.call("add_theme_color_override", "font_color", Godot::Color.new(1.0_f32, 0.55_f32, 0.55_f32, 1.0_f32))
            cancel_btn.call("add_theme_color_override", "font_hover_color", Godot::Color.new(1.0_f32, 0.72_f32, 0.72_f32, 1.0_f32))
            cancel_btn.connect("pressed", flags: ::Godot::ConnectFlags::Deferred) do |_args|
              trigger_cancel
            end
            @cancel_button = cancel_btn
            footer_row.call("add_child", cancel_btn)
          end

          root_vbox.call("add_child", footer_row)
        end

        dialog.call("add_child", root_vbox)
      end

      @dialog = dialog
    end
  end
end
