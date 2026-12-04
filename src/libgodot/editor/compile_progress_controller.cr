# =============================================================================
# LibGodot - Unified Non-Blocking Compilation Progress Controller
# =============================================================================
# Coordinates all interactive Crystal builds (Toolbar Build, F5/F6 Play builds,
# Addon recompilation, Release builds, and Mobile/Web export builds) across
# both `Lapis::EmbeddedCompiler` (in-process 32 MB LLVM+LLD thread) and
# `Lapis::AsyncCommandRunner` (CLI subprocess fallback).
#
# Drives `CompileProgressDialog` (when loaded in editor UI) + `CrystalPanel`
# telemetry at 60 FPS on Godot's main thread without ever blocking UI rendering.
# =============================================================================

require "./embedded_compiler_client"
require "./async_command_runner"

module Lapis
  module CompileProgressMath
    # Empirical wall-clock percentage bands [start_pct, end_pct] for Crystal's 14 stages
    STAGE_BANDS = {
      "Parse"                             => {0.0, 5.0},
      "Semantic (top level)"              => {5.0, 22.0},
      "Semantic (new)"                    => {22.0, 23.0},
      "Semantic (type declarations)"      => {23.0, 25.0},
      "Semantic (abstract def check)"     => {25.0, 26.0},
      "Semantic (restrictions augmenter)" => {26.0, 27.0},
      "Semantic (ivars initializers)"     => {27.0, 28.0},
      "Semantic (cvars initializers)"     => {28.0, 29.0},
      "Semantic (main)"                   => {29.0, 54.0},
      "Semantic (cleanup)"                => {54.0, 56.0},
      "Semantic (recursive struct check)" => {56.0, 58.0},
      "Codegen (crystal)"                 => {58.0, 72.0},
      "Codegen (bc+obj)"                  => {72.0, 92.0},
      "Codegen (linking)"                 => {92.0, 99.0},
      "dsymutil"                          => {99.0, 99.5},
    }

    def self.stage_band(stage_name : String, stage_index : Int32, total_stages : Int32) : Tuple(Float64, Float64)
      if known = STAGE_BANDS[stage_name]?
        return known
      end
      tot = total_stages > 0 ? total_stages.to_f64 : 14.0
      idx = stage_index.clamp(1, total_stages > 0 ? total_stages : 14).to_f64
      lo = ((idx - 1.0) / tot) * 98.0
      hi = (idx / tot) * 98.0
      {lo.clamp(0.0, 98.0), hi.clamp(lo + 1.0, 99.0)}
    end

    def self.stage_percent(
      stage_name : String,
      stage_index : Int32,
      total_stages : Int32,
      completed : Bool,
      sub_current : Int32 = 0,
      sub_total : Int32 = 0,
    ) : Float64
      lo, hi = stage_band(stage_name, stage_index, total_stages)
      return hi if completed
      if sub_total > 0 && sub_current > 0
        ratio = (sub_current.to_f64 / sub_total.to_f64).clamp(0.0, 1.0)
        return lo + (hi - lo) * ratio
      end
      lo
    end

    # Smooth asymptotic creep within a single-pass stage so the bar visibly advances
    # alongside the timer without exceeding 88% of the current stage's band ceiling.
    def self.creep_within_band(current_pct : Float64, band_lo : Float64, band_hi : Float64, delta_sec : Float64) : Float64
      ceiling = band_lo + (band_hi - band_lo) * 0.88
      base = current_pct < band_lo ? band_lo : current_pct
      return base if base >= ceiling || delta_sec <= 0.0
      alpha = 1.0 - Math.exp(-delta_sec / 3.5)
      (base + (ceiling - base) * alpha).clamp(base, ceiling)
    end

    # Maps a task-local [0..100] percentage into a multi-task pipeline [0..100] percentage
    def self.pipeline_percent(task_index : Int32, total_tasks : Int32, task_pct : Float64) : Float64
      tot = total_tasks > 0 ? total_tasks.to_f64 : 1.0
      idx = task_index.clamp(0, (total_tasks > 0 ? total_tasks - 1 : 0)).to_f64
      slice = 100.0 / tot
      (idx * slice + (task_pct.clamp(0.0, 100.0) / 100.0) * slice).clamp(0.0, 99.5)
    end
  end

  class CompileProgressController
    enum TaskKind
      Embedded
      Subprocess
    end

    struct BuildTask
      getter label : String
      getter kind : TaskKind
      getter embedded_spec : EmbeddedCompiler::BuildSpec?
      getter search_hint : String?
      getter command : String
      getter args : Array(String)
      getter env : Process::Env
      getter chdir : String?
      getter on_task_success : Proc(String, Nil)?

      def self.embedded(
        label : String,
        spec : EmbeddedCompiler::BuildSpec,
        search_hint : String? = nil,
        on_task_success : Proc(String, Nil)? = nil,
      ) : BuildTask
        new(label, TaskKind::Embedded, spec, search_hint, "", [] of String, nil, nil, on_task_success)
      end

      def self.subprocess(
        label : String,
        command : String,
        args : Array(String),
        env : Process::Env = nil,
        chdir : String? = nil,
        on_task_success : Proc(String, Nil)? = nil,
      ) : BuildTask
        new(label, TaskKind::Subprocess, nil, nil, command, args, env, chdir, on_task_success)
      end

      def initialize(
        @label : String,
        @kind : TaskKind,
        @embedded_spec : EmbeddedCompiler::BuildSpec?,
        @search_hint : String?,
        @command : String,
        @args : Array(String),
        @env : Process::Env,
        @chdir : String?,
        @on_task_success : Proc(String, Nil)? = nil,
      )
      end
    end

    record SessionOutcome,
      success : Bool,
      cancelled : Bool,
      exit_code : Int32,
      elapsed_sec : Float64,
      output_path : String,
      error_summary : String

    private record QueuedUiUpdate,
      task_pct : Float64?,
      band_lo : Float64?,
      band_hi : Float64?,
      stage_text : String?,
      heap_mb : Float64?,
      diag_bbcode : String?,
      panel_log : Tuple(Symbol, String)?,
      script_highlight : Tuple(String, Int32)?,
      has_sub_total : Bool? = nil

    private record QueuedTaskDone,
      success : Bool,
      cancelled : Bool,
      exit_code : Int32,
      elapsed_sec : Float64,
      output_path : String,
      error_summary : String

    @@instance : CompileProgressController? = nil

    def self.instance : CompileProgressController
      @@instance ||= new
    end

    getter? active : Bool = false
    getter? cancel_requested : Bool = false

    # Optional UI listener hooks wired by CrystalPanel / CompileProgressDialog
    property on_mirror_progress : Proc(Float64, String, Nil)? = nil
    property on_mirror_log : Proc(Symbol, String, Nil)? = nil
    property on_highlight_script : Proc(String, Int32, Nil)? = nil

    @mutex = ::Thread::Mutex.new
    @ui_queue = [] of QueuedUiUpdate
    @task_done : QueuedTaskDone? = nil

    @session_title : String = ""
    @tasks = [] of BuildTask
    @current_task_idx : Int32 = 0
    @session_start : ::Time::Instant = ::Time.instant
    @display_pct : Float64 = 0.0
    @current_task_pct : Float64 = 0.0
    @current_band_lo : Float64 = 0.0
    @current_band_hi : Float64 = 12.0
    @stage_has_sub_total : Bool = false
    @last_output_path : String = ""
    @on_complete : Proc(SessionOutcome, Nil)? = nil

    def elapsed_seconds : Float64
      return 0.0 unless @active
      (::Time.instant - @session_start).total_seconds
    end

    def start_pipeline(
      title : String,
      tasks : Array(BuildTask),
      show_modal : Bool = true,
      &on_complete : SessionOutcome -> Nil
    ) : Bool
      return false if tasks.empty?
      return false if @active

      @active = true
      @cancel_requested = false
      @session_title = title
      @tasks = tasks
      @current_task_idx = 0
      @session_start = ::Time.instant
      @display_pct = 1.0
      @current_task_pct = 1.0
      @current_band_lo = 0.0
      @current_band_hi = 10.0
      @last_output_path = ""
      @on_complete = on_complete
      @mutex.synchronize do
        @ui_queue.clear
        @task_done = nil
      end

      first = tasks[0]
      embedded_label = {% if flag?(:web_editor) %}"Backend: WebWorker LLVM 24 + In-Process wasm-ld (lapis_compiler.wasm)"{% else %}"Backend: Embedded LLVM 24 + In-Process LLD (32 MB thread)"{% end %}
      backend_desc = first.kind.embedded? ? embedded_label : "Backend: Crystal CLI Subprocess"
      step_subtitle = format_step_subtitle(0, tasks.size, first)

      if show_modal
        show_modal_ui(title, step_subtitle, backend_desc)
      end

      launch_task(0)
      true
    end

    def request_cancel : Void
      return unless @active
      @cancel_requested = true
      notify_modal_cancelling
      if task = @tasks[@current_task_idx]?
        case task.kind
        in .embedded?
          EmbeddedCompiler.cancel
        in .subprocess?
          AsyncCommandRunner.instance.cancel
        end
      end
    end

    def cleanup_ui! : Void
      hide_and_destroy_modal_ui
    end

    def poll(delta : Float64) : Void
      AsyncCommandRunner.instance.poll
      EmbeddedCompiler.poll_async!
      return unless @active

      elapsed = elapsed_seconds
      update_modal_timer(elapsed)

      updates = [] of QueuedUiUpdate
      done : QueuedTaskDone? = nil
      @mutex.synchronize do
        unless @ui_queue.empty?
          updates = @ui_queue.dup
          @ui_queue.clear
        end
        done = @task_done
        @task_done = nil
      end

      latest_stage_txt : String? = nil
      latest_heap : Float64? = nil

      updates.each do |u|
        if blo = u.band_lo
          @current_band_lo = blo
        end
        if bhi = u.band_hi
          @current_band_hi = bhi
        end
        if hst = u.has_sub_total
          @stage_has_sub_total = hst
        end
        if tp = u.task_pct
          @current_task_pct = tp if tp > @current_task_pct
        end
        if st = u.stage_text
          latest_stage_txt = st
        end
        if hm = u.heap_mb
          latest_heap = hm
        end
        if bb = u.diag_bbcode
          append_modal_diag(bb)
        end
        if pl = u.panel_log
          @on_mirror_log.try(&.call(pl[0], pl[1]))
        end
        if hl = u.script_highlight
          @on_highlight_script.try(&.call(hl[0], hl[1]))
        end
      end

      unless @cancel_requested
        unless @stage_has_sub_total
          @current_task_pct = CompileProgressMath.creep_within_band(
            @current_task_pct,
            @current_band_lo,
            @current_band_hi,
            delta
          )
        end
        overall = CompileProgressMath.pipeline_percent(@current_task_idx, @tasks.size, @current_task_pct)
        @display_pct = overall if overall > @display_pct
        update_modal_progress(@display_pct, latest_stage_txt, nil, latest_heap)
        if st = latest_stage_txt
          @on_mirror_progress.try(&.call(@display_pct, st))
        end
      end

      if td = done
        handle_task_finished(td)
      end
    end

    private def format_step_subtitle(idx : Int32, total : Int32, task : BuildTask) : String
      target_out = task.embedded_spec.try(&.output) || ""
      short_out = target_out.empty? ? "" : " → #{File.basename(target_out)}"
      if total > 1
        "Step #{idx + 1} of #{total} • #{task.label}#{short_out}"
      else
        "#{task.label}#{short_out}"
      end
    end

    private def launch_task(idx : Int32) : Void
      task = @tasks[idx]
      @current_task_idx = idx
      @current_task_pct = 0.0
      @current_band_lo = 0.0
      @current_band_hi = 10.0
      @stage_has_sub_total = false

      step_sub = format_step_subtitle(idx, @tasks.size, task)
      update_modal_progress(@display_pct, "Starting #{task.label}...", step_sub, nil)
      if idx > 0
        append_modal_diag("[color=#60a5fa]▶ Step #{idx + 1}/#{@tasks.size}: #{task.label}[/color]")
      end

      case task.kind
      in .embedded?
        spec = task.embedded_spec.not_nil!
        out_path = spec.output
        diag_errors = [] of String
        launched = EmbeddedCompiler.start_async_pollable(
          spec,
          search_hint: task.search_hint,
          on_progress: ->(ev : EmbeddedCompiler::StageEvent) {
            tot = ev.total_stages > 0 ? ev.total_stages : 14
            blo, bhi = CompileProgressMath.stage_band(ev.stage_name, ev.stage_index, tot)
            tp = CompileProgressMath.stage_percent(
              ev.stage_name,
              ev.stage_index,
              tot,
              ev.completed?,
              ev.sub_current,
              ev.sub_total
            )
            stage_line = if ev.completed?
                           "Stage #{ev.stage_index}/#{tot} • #{ev.stage_name} (#{ev.elapsed_ms.round(0).to_i} ms)"
                         elsif !ev.detail.empty?
                           "Stage #{ev.stage_index}/#{tot} • #{ev.stage_name} — #{ev.detail}"
                         else
                           "Stage #{ev.stage_index}/#{tot} • #{ev.stage_name}..."
                         end
            bb_line : String? = nil
            if ev.completed?
              idx_pad = sprintf("%02d/%02d", ev.stage_index, tot)
              ms_str = ev.elapsed_ms >= 1000.0 ? "#{(ev.elapsed_ms / 1000.0).round(2)} s" : "#{ev.elapsed_ms.round(0).to_i} ms"
              bb_line = "[color=#4ade80]✓[/color] [color=#94a3b8][#{idx_pad}][/color] #{ev.stage_name} [color=#64748b]— #{ms_str} (#{ev.heap_mb.round(1)} MB)[/color]"
            end
            @mutex.synchronize do
              @ui_queue << QueuedUiUpdate.new(tp, blo, bhi, stage_line, ev.heap_mb, bb_line, nil, nil, ev.sub_total > 0 && !ev.completed?)
            end
            nil
          },
          on_diagnostic: ->(diag : EmbeddedCompiler::Diagnostic) {
            return nil if @cancel_requested
            msg = diag.formatted.empty? ? diag.message : diag.formatted
            short_msg = if !diag.file.empty? && diag.line > 0
                          "#{File.basename(diag.file)}:#{diag.line} — #{diag.message}"
                        else
                          msg.lines.first? || msg
                        end
            is_warn = diag.severity == "warning"
            diag_errors << msg unless is_warn
            safe_line = short_msg[0, Math.min(short_msg.size, 220)].gsub("[", "[lb]")
            bb = is_warn ? "[color=#fbbf24]⚠ #{safe_line}[/color]" : "[color=#f87171]✖ #{safe_line}[/color]"
            hl = (!is_warn && !diag.file.empty? && diag.line > 0) ? {diag.file, diag.line} : nil
            @mutex.synchronize do
              @ui_queue << QueuedUiUpdate.new(nil, nil, nil, nil, nil, bb, {is_warn ? :warn : :error, short_msg}, hl)
            end
            nil
          },
          on_complete: ->(res : EmbeddedCompiler::CompileResult) {
            err_sum = diag_errors.empty? ? (res.diagnostics.map { |d| d.formatted.empty? ? d.message : d.formatted }.join("\n\n")) : diag_errors.join("\n\n")
            ok = res.success && !res.cancelled? && (spec.no_codegen || out_path.empty? || File.exists?(out_path))
            @mutex.synchronize do
              @task_done = QueuedTaskDone.new(ok, res.cancelled?, res.exit_code, res.elapsed_sec, out_path, err_sum)
            end
            nil
          }
        )
        unless launched
          @mutex.synchronize do
            @task_done = QueuedTaskDone.new(false, false, 1, 0.0, out_path, "Embedded liblapis_compiler could not be started.")
          end
        end
      in .subprocess?
        @current_band_lo = 5.0
        @current_band_hi = 94.0
        started = AsyncCommandRunner.instance.run(
          name: task.label,
          command: task.command,
          args: task.args,
          env: task.env,
          chdir: task.chdir,
          on_line: ->(line : String) {
            clean = line.gsub(/\e\[[0-9;]*m/, "").strip
            unless clean.empty?
              tp, blo, bhi, st = parse_cli_progress_line(clean)
              is_err = clean.starts_with?("Error:") || clean.includes?("error:")
              bb = is_err ? "[color=#f87171]#{clean}[/color]" : "[color=#cbd5e1]#{clean}[/color]"
              @mutex.synchronize do
                @ui_queue << QueuedUiUpdate.new(tp, blo, bhi, st || clean[0, 90], nil, bb, {:info, clean}, nil)
              end
            end
            nil
          },
          on_progress: ->(frame : String) {
            clean = frame.gsub(/\e\[[0-9;]*m/, "").strip
            unless clean.empty?
              tp, blo, bhi, st = parse_cli_progress_line(clean)
              @mutex.synchronize do
                @ui_queue << QueuedUiUpdate.new(tp, blo, bhi, st || clean[0, 90], nil, nil, nil, nil)
              end
            end
            nil
          }
        ) do |exit_code, elapsed_s, output_str|
          was_canc = (exit_code == AsyncCommandRunner::EXIT_CANCELLED) || @cancel_requested
          ok = (exit_code == 0) && !was_canc
          @mutex.synchronize do
            @task_done = QueuedTaskDone.new(ok, was_canc, exit_code, elapsed_s, "", ok ? "" : output_str)
          end
        end
        unless started
          @mutex.synchronize do
            @task_done = QueuedTaskDone.new(false, false, 1, 0.0, "", "Another background command (#{AsyncCommandRunner.instance.active_command_name}) is already active.")
          end
        end
      end
    end

    private def parse_cli_progress_line(line : String) : Tuple(Float64?, Float64?, Float64?, String?)
      # Matches `[4/14] Semantic (main)` or `[13/14] [84/210] Codegen (bc+obj)`
      if m = line.match(/^\[(\d+)\/(\d+)\](?:\s*\[(\d+)\/(\d+)\])?\s*(.+)$/)
        s_idx = m[1].to_i? || 1
        s_tot = m[2].to_i? || 14
        sub_c = m[3]?.try(&.to_i?) || 0
        sub_t = m[4]?.try(&.to_i?) || 0
        s_name = m[5].strip.rstrip(':')
        blo, bhi = CompileProgressMath.stage_band(s_name, s_idx, s_tot)
        tp = CompileProgressMath.stage_percent(s_name, s_idx, s_tot, false, sub_c, sub_t)
        label = sub_t > 0 ? "Stage #{s_idx}/#{s_tot} • #{s_name} — #{sub_c}/#{sub_t}" : "Stage #{s_idx}/#{s_tot} • #{s_name}..."
        return {tp, blo, bhi, label}
      end
      {nil, nil, nil, nil}
    end

    private def handle_task_finished(td : QueuedTaskDone) : Void
      current_task = @tasks[@current_task_idx]?
      if td.cancelled || @cancel_requested
        total_sec = elapsed_seconds
        finish_session(SessionOutcome.new(false, true, EmbeddedCompiler::EXIT_CANCELLED, total_sec, td.output_path, "Cancelled by user"))
        return
      end

      unless td.success
        total_sec = elapsed_seconds
        finish_session(SessionOutcome.new(false, false, td.exit_code, total_sec, td.output_path, td.error_summary))
        return
      end

      @last_output_path = td.output_path unless td.output_path.empty?
      if cb = current_task.try(&.on_task_success)
        cb.call(td.output_path) rescue nil
      end

      next_idx = @current_task_idx + 1
      if next_idx < @tasks.size
        @display_pct = CompileProgressMath.pipeline_percent(next_idx, @tasks.size, 0.0)
        launch_task(next_idx)
      else
        total_sec = elapsed_seconds
        @display_pct = 100.0
        update_modal_progress(100.0, "Completed in #{total_sec.round(2)}s!", nil, nil)
        @on_mirror_progress.try(&.call(100.0, "Idle — Last build succeeded in #{total_sec.round(2)}s"))
        finish_session(SessionOutcome.new(true, false, 0, total_sec, @last_output_path, ""))
      end
    end

    private def finish_session(outcome : SessionOutcome) : Void
      cb = @on_complete
      @on_complete = nil
      @active = false
      @cancel_requested = false
      @tasks = [] of BuildTask
      # Always close/detach modal BEFORE running completion callback (which may trigger GDExtension reload or Play launch)
      hide_and_destroy_modal_ui
      cb.try(&.call(outcome))
    end

    # --- Safe conditional bridges to CompileProgressDialog (no-op in pure CLI unit specs) ---

    private def show_modal_ui(title : String, subtitle : String, backend_desc : String) : Void
      {% if Lapis.has_constant?("CompileProgressDialog") %}
        CompileProgressDialog.instance.show(
          title: title,
          subtitle: subtitle,
          backend_name: backend_desc,
          on_cancel: -> {
            request_cancel
            nil
          }
        )
      {% end %}
    end

    private def update_modal_timer(elapsed : Float64) : Void
      {% if Lapis.has_constant?("CompileProgressDialog") %}
        CompileProgressDialog.instance.update_timer(elapsed)
      {% end %}
    end

    private def update_modal_progress(pct : Float64, stage_txt : String?, step_txt : String?, heap_mb : Float64?) : Void
      {% if Lapis.has_constant?("CompileProgressDialog") %}
        CompileProgressDialog.instance.update_progress(pct, stage_txt, step_txt, heap_mb)
      {% end %}
    end

    private def append_modal_diag(bbcode : String) : Void
      {% if Lapis.has_constant?("CompileProgressDialog") %}
        CompileProgressDialog.instance.append_diagnostic_line(bbcode)
      {% end %}
    end

    private def notify_modal_cancelling : Void
      {% if Lapis.has_constant?("CompileProgressDialog") %}
        CompileProgressDialog.instance.mark_cancelling!
      {% end %}
    end

    private def hide_and_destroy_modal_ui : Void
      {% if Lapis.has_constant?("CompileProgressDialog") %}
        CompileProgressDialog.instance.destroy_immediately!
      {% end %}
    end
  end
end
