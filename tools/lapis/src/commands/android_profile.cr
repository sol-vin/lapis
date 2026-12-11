require "../core/env"
require "../core/logger"
require "../core/process_runner"
require "./editor"
require "./package"
require "./android_audit"
require "option_parser"
require "file_utils"
require "json"
require "base64"
require "opal"

module Lapis
  module Commands
    module AndroidProfile
      record PresetSpec,
        slug : String,
        label : String,
        render_scale : Float64,
        mobile_fast : Bool,
        start_tour : Bool

      struct DeviceHardwareInfo
        include JSON::Serializable

        property serial : String
        property model : String
        property manufacturer : String
        property soc : String
        property android_version : String
        property api_level : String
        property abi : String
        property window_width : Int32
        property window_height : Int32
        property refresh_hz : Float64
        property display_posture : String

        def initialize(
          @serial = "",
          @model = "",
          @manufacturer = "",
          @soc = "",
          @android_version = "",
          @api_level = "",
          @abi = "arm64-v8a",
          @window_width = 0,
          @window_height = 0,
          @refresh_hz = 60.0,
          @display_posture = "Active Display",
        )
        end
      end

      struct TimestatsSummary
        include JSON::Serializable

        property average_fps : Float64 = 0.0
        property total_frames : Int32 = 0
        property dropped_frames : Int32 = 0
        property missed_frames : Int32 = 0
        property p50_present_ms : Float64 = 0.0
        property p95_present_ms : Float64 = 0.0

        def initialize(
          @average_fps = 0.0,
          @total_frames = 0,
          @dropped_frames = 0,
          @missed_frames = 0,
          @p50_present_ms = 0.0,
          @p95_present_ms = 0.0,
        )
        end
      end

      struct GfxInfoSummary
        include JSON::Serializable

        property total_frames : Int32 = 0
        property janky_frames : Int32 = 0
        property janky_pct : Float64 = 0.0
        property cpu_p50_ms : Float64 = 0.0
        property cpu_p90_ms : Float64 = 0.0
        property cpu_p95_ms : Float64 = 0.0
        property cpu_p99_ms : Float64 = 0.0
        property gpu_p50_ms : Float64 = 0.0
        property gpu_p90_ms : Float64 = 0.0
        property gpu_p95_ms : Float64 = 0.0
        property gpu_p99_ms : Float64 = 0.0
        property missed_vsync : Int32 = 0

        def initialize(
          @total_frames = 0,
          @janky_frames = 0,
          @janky_pct = 0.0,
          @cpu_p50_ms = 0.0,
          @cpu_p90_ms = 0.0,
          @cpu_p95_ms = 0.0,
          @cpu_p99_ms = 0.0,
          @gpu_p50_ms = 0.0,
          @gpu_p90_ms = 0.0,
          @gpu_p95_ms = 0.0,
          @gpu_p99_ms = 0.0,
          @missed_vsync = 0,
        )
        end
      end

      struct EnginePerfSummary
        include JSON::Serializable

        property samples : Int32 = 0
        property avg_fps : Float64 = 0.0
        property frame_ms_avg : Float64 = 0.0
        property frame_ms_p95 : Float64 = 0.0
        property frame_ms_p99 : Float64 = 0.0
        property process_ms : Float64 = 0.0
        property physics_ms : Float64 = 0.0
        property draw_calls : Float64 = 0.0
        property primitives : Float64 = 0.0
        property objects : Float64 = 0.0
        property vram_mb : Float64 = 0.0
        property static_mem_mb : Float64 = 0.0
        property gc_heap_mb : Float64 = 0.0
        property viewport_w : Int32 = 0
        property viewport_h : Int32 = 0
        property refresh_hz : Float64 = 0.0
        property render_scale : Float64 = 0.0
        property mobile_fast : Bool = true

        def initialize
        end
      end

      struct ProfileRunResult
        include JSON::Serializable

        property preset_slug : String
        property preset_label : String
        property render_scale : Float64
        property mobile_fast : Bool
        property duration_sec : Int32
        property timestats : TimestatsSummary
        property gfxinfo : GfxInfoSummary
        property engine : EnginePerfSummary
        property gl_thread_cpu_pct : Float64
        property worker_cpu_pct : Float64
        property total_proc_cpu_pct : Float64
        property gpu_busy_pct : Float64?
        property mem_pss_mb : Float64
        property battery_temp_start_c : Float64
        property battery_temp_end_c : Float64
        property screenshot_path : String?
        property perfetto_trace_path : String?

        def initialize(
          @preset_slug : String,
          @preset_label : String,
          @render_scale : Float64,
          @mobile_fast : Bool,
          @duration_sec : Int32,
          @timestats : TimestatsSummary,
          @gfxinfo : GfxInfoSummary,
          @engine : EnginePerfSummary,
          @gl_thread_cpu_pct : Float64,
          @worker_cpu_pct : Float64,
          @total_proc_cpu_pct : Float64,
          @gpu_busy_pct : Float64?,
          @mem_pss_mb : Float64,
          @battery_temp_start_c : Float64,
          @battery_temp_end_c : Float64,
          @screenshot_path : String? = nil,
          @perfetto_trace_path : String? = nil,
        )
        end

        def effective_fps : Float64
          if @timestats.average_fps > 0.1
            @timestats.average_fps
          elsif @engine.avg_fps > 0.1
            @engine.avg_fps
          else
            0.0
          end
        end
      end

      struct FullProfileReport
        include JSON::Serializable

        property generated_at_utc : String
        property package_id : String
        property apk_path : String
        property device : DeviceHardwareInfo
        property runs : Array(ProfileRunResult)

        def initialize(
          @generated_at_utc : String,
          @package_id : String,
          @apk_path : String,
          @device : DeviceHardwareInfo,
          @runs : Array(ProfileRunResult),
        )
        end
      end

      def self.print_help : Void
        puts <<-HELP
        \e[35m=== Lapis: Android Hardware Device Profiler ===\e[0m

        Usage: lapis profile android [options]

        Deploys an Android APK over USB-C (or Wi-Fi ADB), launches the game on your
        connected phone/foldable (e.g. Samsung Galaxy Z Fold 5), and collects real
        hardware frame pacing, Godot engine counters, Adreno/Mali GPU & thread load,
        memory PSS, thermals, screenshots, and optional Perfetto traces.

        Options:
          -p, --path=DIR           Godot/Lapis project directory (default: current project)
          --apk=PATH               Explicit .apk to install (auto-discovers bin/*.apk or dist/*.apk)
          -s, --device=SERIAL      Target ADB device serial (defaults to physical USB-C device)
          -d, --duration=SEC       Benchmark sampling window in seconds per run (default: 15)
          -w, --warmup=SEC         Warmup settle duration before sampling (default: 9)
          --matrix                 Benchmark 4 presets (50%/75%/100% Fast + 50% Desktop Shader)
          --scale=FLOAT            Single-run render scale override (e.g. 0.50, 0.75, 1.00)
          --mobile-fast=BOOL       Single-run mobile fast shader override (true / false)
          --menu-only              Stay on Main Menu instead of auto-entering Tour gameplay
          --perfetto               Capture non-root Perfetto GPU/scheduler trace (.perfetto-trace)
          --skip-install           Skip 'adb install -r' if current APK is already installed
          -F, --force-build        Force rebuild Android release APK before profiling
          -o, --output=DIR         Output directory for .md/.json reports & screenshots
          -h, --help               Show this help screen

        Examples:
          lapis profile android -p .
          lapis profile android -p . --apk bin/lsdjam_2026.apk --matrix --perfetto
          lapis profile android -p . --duration 20 --scale 0.75
        HELP
      end

      def self.classify_display_posture(model : String, width : Int32, height : Int32) : String
        return "Unknown Display" if width <= 0 || height <= 0
        long_side = Math.max(width, height)
        short_side = Math.max(Math.min(width, height), 1)
        aspect = long_side.to_f64 / short_side.to_f64
        up = model.upcase
        is_fold = up.includes?("FOLD") || up.matches?(/SM-F9\d\d/)
        if aspect <= 1.42 && short_side >= 1400
          "Unfolded Main Display (#{long_side}x#{short_side})"
        elsif is_fold && aspect >= 2.20
          "Folded Cover Display (#{long_side}x#{short_side})"
        elsif aspect >= 2.25
          "Ultra-Wide Display (#{long_side}x#{short_side})"
        else
          "Standard Display (#{long_side}x#{short_side})"
        end
      end

      def self.parse_timestats(output : String, pkg_hint : String = "") : TimestatsSummary
        blocks = output.split(/layerName\s*=\s*/)
        chosen : String? = nil
        if !pkg_hint.empty?
          chosen = blocks.find { |b| b.includes?(pkg_hint) && b.includes?("averageFPS") }
          chosen ||= blocks.find { |b| b.includes?(pkg_hint) }
        end
        chosen ||= blocks.find { |b| b.includes?("SurfaceView") && b.includes?("averageFPS") }
        chosen ||= output

        avg_fps = 0.0
        total_f = 0
        dropped_f = 0
        missed_f = 0

        if m = output.match(/missedFrames\s*=\s*(\d+)/)
          missed_f = m[1].to_i? || 0
        end
        if m = chosen.match(/averageFPS\s*=\s*([0-9]+(?:\.[0-9]+)?)/)
          avg_fps = m[1].to_f64? || 0.0
        end
        if m = chosen.match(/totalFrames\s*=\s*(\d+)/)
          total_f = m[1].to_i? || 0
        end
        if m = chosen.match(/droppedFrames\s*=\s*(\d+)/)
          dropped_f = m[1].to_i? || 0
        end

        buckets = [] of Tuple(Float64, Int32)
        if hist_idx = chosen.index("present2present histogram")
          tail = chosen[hist_idx..]
          if end_idx = tail.index("latch2present")
            tail = tail[0...end_idx]
          end
          tail.scan(/(\d+)ms=(\d+)/) do |match|
            ms = match[1].to_f64? || 0.0
            cnt = match[2].to_i? || 0
            buckets << {ms, cnt} if cnt > 0 && ms > 0.0
          end
        end

        p50 = percentile_from_buckets(buckets, 0.50)
        p95 = percentile_from_buckets(buckets, 0.95)
        TimestatsSummary.new(avg_fps, total_f, dropped_f, missed_f, p50, p95)
      end

      private def self.percentile_from_buckets(buckets : Array(Tuple(Float64, Int32)), q : Float64) : Float64
        total = buckets.sum { |(_, c)| c }
        return 0.0 if total <= 0
        sorted = buckets.sort_by { |(ms, _)| ms }
        target = (total.to_f64 * q).ceil.to_i.clamp(1, total)
        acc = 0
        sorted.each do |(ms, cnt)|
          acc += cnt
          return ms if acc >= target
        end
        sorted.last[0]
      end

      def self.parse_gfxinfo(output : String) : GfxInfoSummary
        total = 0
        janky = 0
        janky_pct = 0.0
        cpu50 = 0.0
        cpu90 = 0.0
        cpu95 = 0.0
        cpu99 = 0.0
        gpu50 = 0.0
        gpu90 = 0.0
        gpu95 = 0.0
        gpu99 = 0.0
        missed_vsync = 0

        if m = output.match(/Total frames rendered:\s*(\d+)/)
          total = m[1].to_i? || 0
        end
        if m = output.match(/Janky frames:\s*(\d+)\s*\(([0-9.]+)%?\)/)
          janky = m[1].to_i? || 0
          janky_pct = m[2].to_f64? || 0.0
        end
        if m = output.match(/50th percentile:\s*([0-9.]+)ms/)
          cpu50 = m[1].to_f64? || 0.0
        end
        if m = output.match(/90th percentile:\s*([0-9.]+)ms/)
          cpu90 = m[1].to_f64? || 0.0
        end
        if m = output.match(/95th percentile:\s*([0-9.]+)ms/)
          cpu95 = m[1].to_f64? || 0.0
        end
        if m = output.match(/99th percentile:\s*([0-9.]+)ms/)
          cpu99 = m[1].to_f64? || 0.0
        end
        if m = output.match(/50th gpu percentile:\s*([0-9.]+)ms/)
          gpu50 = m[1].to_f64? || 0.0
        end
        if m = output.match(/90th gpu percentile:\s*([0-9.]+)ms/)
          gpu90 = m[1].to_f64? || 0.0
        end
        if m = output.match(/95th gpu percentile:\s*([0-9.]+)ms/)
          gpu95 = m[1].to_f64? || 0.0
        end
        if m = output.match(/99th gpu percentile:\s*([0-9.]+)ms/)
          gpu99 = m[1].to_f64? || 0.0
        end
        if m = output.match(/Number Missed Vsync:\s*(\d+)/)
          missed_vsync = m[1].to_i? || 0
        end

        if total == 0
          cpu50 = cpu90 = cpu95 = cpu99 = 0.0
          gpu50 = gpu90 = gpu95 = gpu99 = 0.0
        end

        GfxInfoSummary.new(total, janky, janky_pct, cpu50, cpu90, cpu95, cpu99, gpu50, gpu90, gpu95, gpu99, missed_vsync)
      end

      def self.parse_mobile_perf_jsonl(logcat_text : String) : EnginePerfSummary
        summary = EnginePerfSummary.new
        rows = [] of JSON::Any
        logcat_text.each_line do |line|
          idx = line.index("[MobilePerf]")
          next unless idx
          json_part = line[(idx + 12)..].strip
          next unless json_part.starts_with?("{")
          begin
            rows << JSON.parse(json_part)
          rescue
          end
        end
        return summary if rows.empty?

        n = rows.size.to_f64
        summary.samples = rows.size
        summary.avg_fps = rows.sum { |r| r["fps"]?.try(&.as_f?) || 0.0 } / n
        summary.frame_ms_avg = rows.sum { |r| r["frame_ms_avg"]?.try(&.as_f?) || 0.0 } / n
        summary.frame_ms_p95 = rows.max_of { |r| r["frame_ms_p95"]?.try(&.as_f?) || 0.0 }
        summary.frame_ms_p99 = rows.max_of { |r| r["frame_ms_p99"]?.try(&.as_f?) || 0.0 }
        summary.process_ms = rows.sum { |r| r["process_ms"]?.try(&.as_f?) || 0.0 } / n
        summary.physics_ms = rows.sum { |r| r["physics_ms"]?.try(&.as_f?) || 0.0 } / n
        summary.draw_calls = rows.sum { |r| r["draw_calls"]?.try(&.as_f?) || (r["draw_calls"]?.try(&.as_i?) || 0).to_f64 } / n
        summary.primitives = rows.sum { |r| r["primitives"]?.try(&.as_f?) || (r["primitives"]?.try(&.as_i?) || 0).to_f64 } / n
        summary.objects = rows.sum { |r| r["objects"]?.try(&.as_f?) || (r["objects"]?.try(&.as_i?) || 0).to_f64 } / n
        summary.vram_mb = rows.max_of { |r| r["vram_mb"]?.try(&.as_f?) || 0.0 }
        summary.static_mem_mb = rows.max_of { |r| r["static_mem_mb"]?.try(&.as_f?) || 0.0 }
        summary.gc_heap_mb = rows.max_of { |r| r["gc_heap_mb"]?.try(&.as_f?) || 0.0 }

        last = rows.last
        summary.viewport_w = last["viewport_w"]?.try(&.as_i?) || 0
        summary.viewport_h = last["viewport_h"]?.try(&.as_i?) || 0
        summary.refresh_hz = last["refresh_hz"]?.try(&.as_f?) || 0.0
        summary.render_scale = last["render_scale"]?.try(&.as_f?) || 0.0
        if mf = last["mobile_fast"]?
          summary.mobile_fast = mf.as_bool? != false
        end
        summary
      end

      def self.parse_top_threads(output : String) : NamedTuple(gl_cpu: Float64, worker_cpu: Float64, total_cpu: Float64)
        gl_cpu = 0.0
        worker_cpu = 0.0
        total_cpu = 0.0
        output.each_line do |line|
          stripped = line.strip
          next if stripped.empty? || !stripped[0].ascii_number?
          # Android toybox top -H columns: TID USER PR NI VIRT RES SHR S %CPU %MEM TIME+ THREAD PROCESS
          parts = stripped.split(/\s+/)
          next if parts.size < 12
          cpu = parts[8].to_f64? || 0.0
          thread_label = parts[11..].join(" ")
          total_cpu += cpu
          if thread_label.includes?("GLThread") || thread_label.includes?("RenderThread")
            gl_cpu = Math.max(gl_cpu, cpu)
          elsif thread_label.includes?("WorkerThread")
            worker_cpu += cpu
          end
        end
        {gl_cpu: gl_cpu, worker_cpu: worker_cpu.round(1), total_cpu: total_cpu.round(1)}
      end

      def self.parse_meminfo_pss_mb(output : String) : Float64
        if m = output.match(/TOTAL\s+PSS:\s*(\d+)/)
          return ((m[1].to_f64? || 0.0) / 1024.0).round(2)
        end
        if m = output.match(/^\s*TOTAL\s+(\d+)/m)
          return ((m[1].to_f64? || 0.0) / 1024.0).round(2)
        end
        0.0
      end

      def self.parse_battery_temp_c(output : String) : Float64
        if m = output.match(/temperature:\s*(\d+)/)
          return ((m[1].to_f64? || 0.0) / 10.0).round(1)
        end
        0.0
      end

      def self.probe_device_hardware(adb : String, serial : String) : DeviceHardwareInfo
        pfx = ["-s", serial, "shell"]
        model = Core::ProcessRunner.capture(adb, pfx + ["getprop", "ro.product.model"])[:output].strip
        mfg = Core::ProcessRunner.capture(adb, pfx + ["getprop", "ro.product.manufacturer"])[:output].strip
        soc = Core::ProcessRunner.capture(adb, pfx + ["getprop", "ro.soc.model"])[:output].strip
        soc = Core::ProcessRunner.capture(adb, pfx + ["getprop", "ro.board.platform"])[:output].strip if soc.empty?
        aver = Core::ProcessRunner.capture(adb, pfx + ["getprop", "ro.build.version.release"])[:output].strip
        api = Core::ProcessRunner.capture(adb, pfx + ["getprop", "ro.build.version.sdk"])[:output].strip
        abi = Core::ProcessRunner.capture(adb, pfx + ["getprop", "ro.product.cpu.abi"])[:output].strip
        abi = "arm64-v8a" if abi.empty?

        wm_out = Core::ProcessRunner.capture(adb, pfx + ["wm", "size"])[:output]
        win_w = 0
        win_h = 0
        if m = wm_out.match(/Override size:\s*(\d+)x(\d+)/)
          win_w = m[1].to_i? || 0
          win_h = m[2].to_i? || 0
        elsif m = wm_out.match(/Physical size:\s*(\d+)x(\d+)/)
          win_w = m[1].to_i? || 0
          win_h = m[2].to_i? || 0
        end

        disp_out = Core::ProcessRunner.capture(adb, pfx + ["dumpsys", "display"])[:output] rescue ""
        hz = 60.0
        if m = disp_out.match(/mActiveMode=DisplayMode\{[^}]*fps=([0-9.]+)/)
          hz = (m[1].to_f64? || 60.0).round(1)
        elsif m = disp_out.match(/refreshRate=([0-9.]+)/)
          hz = (m[1].to_f64? || 60.0).round(1)
        end
        if m = disp_out.match(/mBaseDisplayInfo=DisplayInfo\{"[^"]*",\s*uniqueId[^,]*,\s*(\d+)\s*x\s*(\d+)/)
          dw = m[1].to_i? || 0
          dh = m[2].to_i? || 0
          if dw > 0 && dh > 0
            win_w = dw
            win_h = dh
          end
        end

        posture = classify_display_posture(model, win_w, win_h)
        DeviceHardwareInfo.new(serial, model, mfg, soc, aver, api, abi, win_w, win_h, hz, posture)
      end

      private def self.read_gpu_busy_pct(adb : String, serial : String) : Float64?
        raw = Core::ProcessRunner.capture(adb, ["-s", serial, "shell", "cat /sys/class/kgsl/kgsl-3d0/gpu_busy_percentage 2>/dev/null"])[:output].strip
        if m = raw.match(/([0-9]+(?:\.[0-9]+)?)\s*%?/)
          return m[1].to_f64?
        end
        nil
      rescue
        nil
      end

      private def self.stage_remote_profile_config(
        adb : String,
        serial : String,
        pkg_id : String,
        preset : PresetSpec,
      ) : Array(String)
        scale_str = sprintf("%.2f", preset.render_scale)
        fast_str = preset.mobile_fast ? "1" : "0"
        tour_str = preset.start_tour ? "1" : "0"
        cfg_text = "profile=1\\nrender_scale=#{scale_str}\\nmobile_fast=#{fast_str}\\nstart_tour=#{tour_str}\\ncamera_sweep=1\\n"
        ext_dir = "/sdcard/Android/data/#{pkg_id}/files"
        Core::ProcessRunner.capture(adb, ["-s", serial, "shell", "mkdir -p #{ext_dir} && printf '#{cfg_text}' > #{ext_dir}/lapis_profile.cfg"])
        [
          "--profile-mobile",
          "--profile-scale=#{scale_str}",
          "--profile-fast=#{fast_str}",
          "--profile-tour=#{tour_str}",
          "--profile-sweep=1",
        ]
      end

      private def self.clear_remote_profile_config(adb : String, serial : String, pkg_id : String) : Void
        ext_dir = "/sdcard/Android/data/#{pkg_id}/files"
        Core::ProcessRunner.capture(adb, ["-s", serial, "shell", "rm -f #{ext_dir}/lapis_profile.cfg"])
      rescue
      end

      private def self.start_perfetto_trace(adb : String, serial : String, duration_sec : Int32) : Process?
        dur_ms = (duration_sec + 2) * 1000
        pbtxt = <<-CFG
        buffers: { size_kb: 32768 fill_policy: RING_BUFFER }
        data_sources: { config { name: "linux.ftrace" ftrace_config { atrace_categories: "gfx" atrace_categories: "view" atrace_categories: "sched" atrace_categories: "freq" } } }
        data_sources: { config { name: "android.surfaceflinger.frametimeline" } }
        duration_ms: #{dur_ms}
        CFG
        encoded = Base64.strict_encode(pbtxt)
        Core::ProcessRunner.capture(adb, ["-s", serial, "shell", "echo '#{encoded}' | base64 -d > /data/local/tmp/lapis_trace.pbtxt && rm -f /data/misc/perfetto-traces/lapis_profile.perfetto-trace"])
        Process.new(
          adb,
          ["-s", serial, "shell", "perfetto --txt -c /data/local/tmp/lapis_trace.pbtxt -o /data/misc/perfetto-traces/lapis_profile.perfetto-trace"],
          output: Process::Redirect::Close,
          error: Process::Redirect::Close
        )
      rescue
        nil
      end

      def self.run(args : Array(String)) : Int32
        sub_args = args.dup
        if sub_args.first? == "android"
          sub_args.shift
        end
        if sub_args.includes?("-h") || sub_args.includes?("--help")
          print_help
          return 0
        end

        proj_path : String? = nil
        apk_arg : String? = nil
        device_arg : String? = nil
        duration_sec = 15
        warmup_sec = 9
        matrix_mode = false
        scale_override : Float64? = nil
        fast_override : Bool? = nil
        menu_only = false
        perfetto_mode = false
        skip_install = false
        force_build = false
        out_dir_arg : String? = nil

        parser = OptionParser.new do |opts|
          opts.banner = "Usage: lapis profile android [options]"
          opts.on("-p DIR", "--path=DIR", "Godot project directory") { |v| proj_path = v }
          opts.on("--apk=PATH", "Explicit APK path") { |v| apk_arg = v }
          opts.on("-s SERIAL", "--device=SERIAL", "Target ADB device serial") { |v| device_arg = v }
          opts.on("-d SEC", "--duration=SEC", "Sampling window in seconds (default: 15)") { |v| duration_sec = (v.to_i? || 15).clamp(3, 300) }
          opts.on("-w SEC", "--warmup=SEC", "Warmup settle window in seconds (default: 9)") { |v| warmup_sec = (v.to_i? || 9).clamp(2, 60) }
          opts.on("--matrix", "Run 4-preset A/B scale & shader comparison matrix") { matrix_mode = true }
          opts.on("--scale=FLOAT", "Single-run render scale (0.50, 0.75, 1.00)") { |v| scale_override = v.to_f64? }
          opts.on("--mobile-fast=BOOL", "Single-run mobile fast shader (true/false)") { |v| fast_override = !["false", "0", "off", "no"].includes?(v.downcase) }
          opts.on("--menu-only", "Profile Main Menu instead of auto-entering Tour") { menu_only = true }
          opts.on("--perfetto", "Capture non-root Perfetto trace (.perfetto-trace)") { perfetto_mode = true }
          opts.on("--skip-install", "Skip reinstalling APK") { skip_install = true }
          opts.on("-F", "--force-build", "Force rebuild release APK first") { force_build = true }
          opts.on("-o DIR", "--output=DIR", "Report output directory") { |v| out_dir_arg = v }
          opts.on("-h", "--help", "Show help") { print_help; exit 0 }
          opts.unknown_args do |before, after|
            rem = before + after
            proj_path ||= rem.first if !rem.empty?
          end
        end
        parser.parse(sub_args)

        root = Core::Env::ROOT_DIR
        target_dir = Editor.resolve_target_dir(proj_path, root)
        unless Dir.exists?(target_dir)
          Core::Logger.error("Project directory not found: #{target_dir}")
          return 1
        end

        tc = AndroidToolchain.resolve(target_dir)
        adb = tc.adb_bin
        unless adb
          Core::Logger.error("Android Debug Bridge ('adb') not found. Run 'lapis setup android' first.")
          return 1
        end

        serial = Editor.wait_for_authorized_android_device(adb, requested: device_arg, prefer_usb: true, timeout_sec: 30)
        unless serial
          Core::Logger.error("No authorized Android device found over USB-C / ADB.")
          Core::Logger.info("On Samsung Galaxy Z Fold 5: disable 'Settings -> Security and privacy -> Auto Blocker', enable 'Developer options -> USB debugging', plug in USB-C, and tap 'Allow'.")
          return 1
        end

        hw = probe_device_hardware(adb, serial)
        Core::Logger.step("Profile", "Connected to #{hw.manufacturer} #{hw.model} (#{hw.serial}) — SoC: #{hw.soc}, Android #{hw.android_version} (API #{hw.api_level}), #{hw.display_posture} @ #{hw.refresh_hz}Hz")

        apk_path = Editor.resolve_existing_android_apk(target_dir, apk_arg)
        if force_build || !File.exists?(apk_path)
          Core::Logger.step("Profile", "Building release Android APK (#{hw.abi}) -> #{apk_path}...")
          pkg_rc = Package.package_android(target_dir, release: true, out_path: apk_path, force_compile: force_build, abi_arg: hw.abi)
          return pkg_rc if pkg_rc != 0
        end

        pkg_id = Editor.detect_android_package_id(target_dir)
        unless skip_install
          sz_mb = (File.size(apk_path).to_f64 / (1024.0 * 1024.0)).round(2)
          Core::Logger.step("Profile", "Uploading & installing #{apk_path.basename} (#{sz_mb} MB) over USB to #{hw.model}...")
          inst = Core::ProcessRunner.run(adb, ["-s", serial, "install", "-r", apk_path.to_s])
          unless inst.success?
            Core::Logger.error("adb install failed on #{serial}. Check Samsung Auto Blocker = Off and available storage.")
            return inst.exit_code? || 1
          end
        end

        presets = if matrix_mode
                    [
                      PresetSpec.new("scale50_fast", "50% Scale + Mobile Fast Shader", 0.50, true, !menu_only),
                      PresetSpec.new("scale75_fast", "75% Scale + Mobile Fast Shader", 0.75, true, !menu_only),
                      PresetSpec.new("scale100_fast", "100% Native + Mobile Fast Shader", 1.00, true, !menu_only),
                      PresetSpec.new("scale50_full", "50% Scale + Full Desktop/WebGL Shader", 0.50, false, !menu_only),
                    ]
                  else
                    sc : Float64 = (s_ov = scale_override) ? s_ov : 0.50
                    mf : Bool = (f_ov = fast_override).nil? ? true : f_ov
                    [PresetSpec.new("custom", "#{(sc * 100.0).round.to_i}% Scale + #{mf ? "Mobile Fast" : "Full WebGL"} Shader", sc, mf, !menu_only)]
                  end

        out_dir = if (od = out_dir_arg) && !od.empty?
                    Path.new(od).expand
                  else
                    target_dir.join("benchmarks/profiles")
                  end
        FileUtils.mkdir_p(out_dir) unless Dir.exists?(out_dir)
        File.write(out_dir.join(".gdignore"), "") unless File.exists?(out_dir.join(".gdignore"))

        stamp = Time.utc.to_s("%Y%m%d_%H%M%S")
        model_slug = (hw.model.empty? ? hw.serial : hw.model).gsub(/[^a-zA-Z0-9_\-]/, "_")
        results = [] of ProfileRunResult

        begin
          presets.each_with_index do |preset, idx|
            Core::Logger.step("Benchmark", "[#{idx + 1}/#{presets.size}] Profiling '#{preset.label}' (#{warmup_sec}s warmup + #{duration_sec}s sample)...")
            Core::ProcessRunner.capture(adb, ["-s", serial, "shell", "am", "force-stop", pkg_id])
            Core::ProcessRunner.capture(adb, ["-s", serial, "logcat", "-c"])
            cmd_args = stage_remote_profile_config(adb, serial, pkg_id, preset)

            batt_before = Core::ProcessRunner.capture(adb, ["-s", serial, "shell", "dumpsys", "battery"])[:output]
            temp_start = parse_battery_temp_c(batt_before)

            esa_joined = cmd_args.join(",")
            launch = Core::ProcessRunner.capture(
              adb,
              ["-s", serial, "shell", "am", "start", "-a", "android.intent.action.MAIN", "-c", "android.intent.category.LAUNCHER", "-n", "#{pkg_id}/com.godot.game.GodotAppLauncher", "--esa", "command_line_params", esa_joined]
            )
            unless launch[:status].success?
              Core::ProcessRunner.capture(adb, ["-s", serial, "shell", "monkey", "-p", pkg_id, "-c", "android.intent.category.LAUNCHER", "1"])
            end

            sleep warmup_sec.seconds

            # Refresh foldable display dimensions/Hz in case user unfolded/folded
            hw = probe_device_hardware(adb, serial)

            Core::ProcessRunner.capture(adb, ["-s", serial, "logcat", "-c"])
            Core::ProcessRunner.capture(adb, ["-s", serial, "shell", "dumpsys", "gfxinfo", pkg_id, "reset"])
            Core::ProcessRunner.capture(adb, ["-s", serial, "shell", "dumpsys", "SurfaceFlinger", "--timestats", "-clear"])
            Core::ProcessRunner.capture(adb, ["-s", serial, "shell", "dumpsys", "SurfaceFlinger", "--timestats", "-enable"])

            perf_proc = (perfetto_mode && idx == 0) ? start_perfetto_trace(adb, serial, Math.min(duration_sec, 12)) : nil

            half_a = duration_sec // 2
            half_b = Math.max(duration_sec - half_a, 1)
            sleep half_a.seconds

            pid_str = Core::ProcessRunner.capture(adb, ["-s", serial, "shell", "pidof", pkg_id])[:output].strip.split(/\s+/).first? || ""
            top_mid = pid_str.empty? ? "" : Core::ProcessRunner.capture(adb, ["-s", serial, "shell", "top -H -b -n 1 -p #{pid_str}"])[:output]
            gpu_mid = read_gpu_busy_pct(adb, serial)

            sleep half_b.seconds

            ts_raw = Core::ProcessRunner.capture(adb, ["-s", serial, "shell", "dumpsys", "SurfaceFlinger", "--timestats", "-dump"])[:output]
            gfx_raw = Core::ProcessRunner.capture(adb, ["-s", serial, "shell", "dumpsys", "gfxinfo", pkg_id])[:output]
            log_raw = Core::ProcessRunner.capture(adb, ["-s", serial, "logcat", "-d", "-v", "brief", "godot:I", "Godot:I", "*:S"])[:output]
            mem_raw = Core::ProcessRunner.capture(adb, ["-s", serial, "shell", "dumpsys", "meminfo", pkg_id])[:output]
            batt_after = Core::ProcessRunner.capture(adb, ["-s", serial, "shell", "dumpsys", "battery"])[:output]

            shot_file = out_dir.join("profile_#{model_slug}_#{preset.slug}_#{stamp}.png")
            Core::ProcessRunner.capture(adb, ["-s", serial, "shell", "screencap", "-p", "/sdcard/lapis_prof_screen.png"])
            pull_shot = Core::ProcessRunner.capture(adb, ["-s", serial, "pull", "/sdcard/lapis_prof_screen.png", shot_file.to_s])
            shot_saved = (pull_shot[:status].success? && File.exists?(shot_file)) ? shot_file.to_s : nil

            trace_saved : String? = nil
            if pp = perf_proc
              pp.wait rescue nil
              trace_out = out_dir.join("trace_#{model_slug}_#{stamp}.perfetto-trace")
              pull_tr = Core::ProcessRunner.capture(adb, ["-s", serial, "pull", "/data/misc/perfetto-traces/lapis_profile.perfetto-trace", trace_out.to_s])
              trace_saved = trace_out.to_s if pull_tr[:status].success? && File.exists?(trace_out) && File.size(trace_out) > 0
            end

            ts_sum = parse_timestats(ts_raw, pkg_id)
            gfx_sum = parse_gfxinfo(gfx_raw)
            eng_sum = parse_mobile_perf_jsonl(log_raw)
            thr = parse_top_threads(top_mid)
            pss_mb = parse_meminfo_pss_mb(mem_raw)
            temp_end = parse_battery_temp_c(batt_after)

            results << ProfileRunResult.new(
              preset_slug: preset.slug,
              preset_label: preset.label,
              render_scale: preset.render_scale,
              mobile_fast: preset.mobile_fast,
              duration_sec: duration_sec,
              timestats: ts_sum,
              gfxinfo: gfx_sum,
              engine: eng_sum,
              gl_thread_cpu_pct: thr[:gl_cpu],
              worker_cpu_pct: thr[:worker_cpu],
              total_proc_cpu_pct: thr[:total_cpu],
              gpu_busy_pct: gpu_mid,
              mem_pss_mb: pss_mb,
              battery_temp_start_c: temp_start,
              battery_temp_end_c: temp_end,
              screenshot_path: shot_saved,
              perfetto_trace_path: trace_saved
            )
          end
        ensure
          clear_remote_profile_config(adb, serial, pkg_id)
        end

        report = FullProfileReport.new(
          generated_at_utc: Time.utc.to_rfc3339,
          package_id: pkg_id,
          apk_path: apk_path.to_s,
          device: hw,
          runs: results
        )

        json_path = out_dir.join("profile_#{model_slug}_#{stamp}.json")
        md_path = out_dir.join("profile_#{model_slug}_#{stamp}.md")
        File.write(json_path, report.to_pretty_json)
        File.write(md_path, render_markdown_report(report))

        print_terminal_summary(report, md_path, json_path)
        0
      end

      def self.render_markdown_report(report : FullProfileReport) : String
        dev = report.device
        active_hz = report.runs.compact_map { |r| r.engine.refresh_hz > 0.0 ? r.engine.refresh_hz : nil }.max? || dev.refresh_hz
        String.build do |io|
          io << "# Android Hardware Performance Profile — #{dev.manufacturer} #{dev.model}\n\n"
          io << "- **Timestamp (UTC)**: `#{report.generated_at_utc}`\n"
          io << "- **Device / Serial**: `#{dev.manufacturer} #{dev.model}` (`#{dev.serial}`)\n"
          io << "- **SoC / ABI**: `#{dev.soc}` (`#{dev.abi}`), Android `#{dev.android_version}` (API `#{dev.api_level}`)\n"
          io << "- **Active Display Posture**: **#{dev.display_posture}** @ **`#{active_hz} Hz`**\n"
          io << "- **Package / APK**: `#{report.package_id}` (`#{File.basename(report.apk_path)}`)\n\n"

          io << "## Summary Matrix\n\n"
          io << "| Preset | Avg FPS | Present P50 / P95 | GPU Load / P50–P95 | Jank % | Viewport | Draw Calls / Tris | GLThread CPU% | PSS RAM | Temp |\n"
          io << "| :--- | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: |\n"
          report.runs.each do |r|
            vp_label = r.engine.viewport_w > 0 ? "`#{r.engine.viewport_w}×#{r.engine.viewport_h}`" : "`#{(dev.window_width * r.render_scale).round.to_i}×#{(dev.window_height * r.render_scale).round.to_i}`"
            draws_label = r.engine.samples > 0 ? "`#{r.engine.draw_calls.round.to_i}` / `#{(r.engine.primitives / 1000.0).round(1)}k`" : "n/a"
            gpu_label = if r.gfxinfo.total_frames > 0
                          "`#{sprintf("%.1f", r.gfxinfo.gpu_p50_ms)}` / `#{sprintf("%.1f", r.gfxinfo.gpu_p95_ms)} ms`"
                        elsif gb = r.gpu_busy_pct
                          "`#{sprintf("%.0f", gb)}% busy`"
                        else
                          "n/a"
                        end
            p50_ms = r.timestats.p50_present_ms > 0.0 ? r.timestats.p50_present_ms : r.engine.frame_ms_avg
            p95_ms = r.timestats.p95_present_ms > 0.0 ? r.timestats.p95_present_ms : r.engine.frame_ms_p95
            io << "| **#{r.preset_label}** | **#{sprintf("%.1f", r.effective_fps)}** | `#{sprintf("%.1f", p50_ms)}` / `#{sprintf("%.1f", p95_ms)} ms` | #{gpu_label} | `#{sprintf("%.1f", r.gfxinfo.janky_pct)}%` | #{vp_label} | #{draws_label} | `#{sprintf("%.1f", r.gl_thread_cpu_pct)}%` | `#{sprintf("%.0f", r.mem_pss_mb)} MB` | `#{sprintf("%.1f", r.battery_temp_end_c)} °C` |\n"
          end
          io << "\n"
          report.runs.each do |r|
            if tr = r.perfetto_trace_path
              io << "- **Perfetto Hardware Trace**: `#{tr}` (open in https://ui.perfetto.dev)\n"
            end
            if sh = r.screenshot_path
              io << "- **Screenshot (`#{r.preset_slug}`)**: `#{sh}`\n"
            end
          end
        end
      end

      private def self.print_terminal_summary(report : FullProfileReport, md_path : Path, json_path : Path) : Void
        dev = report.device
        active_hz = report.runs.compact_map { |r| r.engine.refresh_hz > 0.0 ? r.engine.refresh_hz : nil }.max? || dev.refresh_hz
        puts
        puts "\e[1;36m=== Hardware Profile Summary: #{dev.manufacturer} #{dev.model} (#{dev.display_posture} @ #{active_hz}Hz) ===\e[0m"
        tbl = Opal::UI::Table.new(
          headers: ["Preset", "Avg FPS", "P50/P95 ms", "GPU", "Jank%", "Draws / Tris", "GL CPU%", "PSS MB", "Temp"],
          header_fg: :cyan,
          border_fg: :bright_black
        )
        report.runs.each do |r|
          draws_str = r.engine.samples > 0 ? "#{r.engine.draw_calls.round.to_i} / #{(r.engine.primitives / 1000.0).round(1)}k" : "-"
          gpu_str = if r.gfxinfo.total_frames > 0
                      "#{sprintf("%.1f", r.gfxinfo.gpu_p50_ms)}/#{sprintf("%.1f", r.gfxinfo.gpu_p95_ms)}"
                    elsif gb = r.gpu_busy_pct
                      "#{sprintf("%.0f", gb)}% busy"
                    else
                      "-"
                    end
          p50_ms = r.timestats.p50_present_ms > 0.0 ? r.timestats.p50_present_ms : r.engine.frame_ms_avg
          p95_ms = r.timestats.p95_present_ms > 0.0 ? r.timestats.p95_present_ms : r.engine.frame_ms_p95
          tbl.row([
            r.preset_label,
            sprintf("%.1f", r.effective_fps),
            "#{sprintf("%.1f", p50_ms)}/#{sprintf("%.1f", p95_ms)}",
            gpu_str,
            "#{sprintf("%.1f", r.gfxinfo.janky_pct)}%",
            draws_str,
            "#{sprintf("%.1f", r.gl_thread_cpu_pct)}%",
            sprintf("%.0f", r.mem_pss_mb),
            "#{sprintf("%.1f", r.battery_temp_end_c)}C",
          ])
        end
        cols = begin
          [Opal::Terminal.default_driver.size[0] - 2, 115].max
        rescue
          115
        end
        puts tbl.to_print_s(width: cols)
        puts
        Core::Logger.success("Saved Markdown report: #{md_path}")
        Core::Logger.success("Saved raw JSON data:   #{json_path}")
      end
    end
  end
end
