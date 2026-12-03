require "./spec_helper"
require "../../../src/libgodot/editor/embedded_compiler_client"
require "../../../src/libgodot/editor/async_command_runner"
require "../../../src/libgodot/editor/compile_progress_controller"

describe "Non-Blocking Compile Progress & Cooperative Cancellation" do
  describe "Lapis::CompileProgressMath" do
    it "maps all 14 Crystal compiler stages monotonically from 0% to 99%" do
      ordered_stages = [
        "Parse",
        "Semantic (top level)",
        "Semantic (new)",
        "Semantic (type declarations)",
        "Semantic (abstract def check)",
        "Semantic (restrictions augmenter)",
        "Semantic (ivars initializers)",
        "Semantic (cvars initializers)",
        "Semantic (main)",
        "Semantic (cleanup)",
        "Semantic (recursive struct check)",
        "Codegen (crystal)",
        "Codegen (bc+obj)",
        "Codegen (linking)",
      ]

      prev_hi = 0.0
      ordered_stages.each_with_index do |name, i|
        lo, hi = Lapis::CompileProgressMath.stage_band(name, i + 1, ordered_stages.size)
        lo.should be >= prev_hi
        hi.should be > lo
        prev_hi = hi
      end
      prev_hi.should eq(99.0)
    end

    it "interpolates intra-stage sub-unit counts accurately within stage bands" do
      mid = Lapis::CompileProgressMath.stage_percent("Codegen (bc+obj)", 13, 14, false, 50, 100)
      mid.should be_close(82.0, 0.01)

      done = Lapis::CompileProgressMath.stage_percent("Codegen (bc+obj)", 13, 14, true, 100, 100)
      done.should be_close(92.0, 0.01)
    end

    it "creeps smoothly within a stage band without exceeding 88% of band ceiling" do
      lo = 29.0
      hi = 54.0
      ceiling = lo + (hi - lo) * 0.88
      pct = lo
      40.times do
        nxt = Lapis::CompileProgressMath.creep_within_band(pct, lo, hi, 0.25)
        nxt.should be >= pct
        nxt.should be <= ceiling + 1e-6
        pct = nxt
      end
      pct.should be > 45.0
    end

    it "partitions multi-task pipeline percentages monotonically" do
      p0 = Lapis::CompileProgressMath.pipeline_percent(0, 2, 50.0)
      p1 = Lapis::CompileProgressMath.pipeline_percent(1, 2, 50.0)
      p0.should be_close(25.0, 0.01)
      p1.should be_close(75.0, 0.01)
    end
  end

  describe "Lapis::EmbeddedCompiler.parse_stage_event" do
    it "decodes sub-stage counts, cache hits, and human-readable details cleanly" do
      ev = Lapis::EmbeddedCompiler.parse_stage_event(
        13,
        14,
        "Codegen (bc+obj)|sub=42/105|cached=39|detail=42/105 modules (39 cached)",
        -1.0,
        164.5
      )
      ev.stage_name.should eq("Codegen (bc+obj)")
      ev.sub_current.should eq(42)
      ev.sub_total.should eq(105)
      ev.cached_units.should eq(39)
      ev.detail.should eq("42/105 modules (39 cached)")
      ev.sub_progress?.should be_true
      ev.completed?.should be_false
    end

    it "preserves backward compatibility with plain stage names" do
      ev = Lapis::EmbeddedCompiler.parse_stage_event(1, 14, "Parse", 12.4, 96.0)
      ev.stage_name.should eq("Parse")
      ev.sub_current.should eq(0)
      ev.sub_total.should eq(0)
      ev.completed?.should be_true
      ev.sub_progress?.should be_false
    end
  end

  describe "Embedded liblapis_compiler sub-stage telemetry & cooperative cancellation" do
    it "streams sub-stage events, cancels mid-build cleanly (exit 130), and recovers on the next build" do
      repo = LapisSpecHelper.repo_root.to_s
      next unless Lapis::EmbeddedCompiler.available?(repo)

      LapisSpecHelper.with_temp_dir("embedded_cancel_spec") do |tmp|
        src_file = tmp.join("sample_lib.cr")
        # Generate enough methods/types so semantic & codegen emit multiple sub-stage checkpoints
        io = String::Builder.new
        io << "lib LibSampleExport\nend\n"
        80.times do |i|
          io << "def sample_compute_#{i}(x : Int32) : Int32\n"
          io << "  acc = x + #{i}\n"
          io << "  12.times { |k| acc = (acc &* 31) &+ k }\n"
          io << "  acc\n"
          io << "end\n"
        end
        io << "fun sample_entry(v : Int32) : Int32\n"
        io << "  total = 0\n"
        80.times do |i|
          io << "  total &+= sample_compute_#{i}(v)\n"
        end
        io << "  total\n"
        io << "end\n"
        File.write(src_file, io.to_s)

        ext = {% if flag?(:windows) %}"dll"{% elsif flag?(:darwin) %}"dylib"{% else %}"so"{% end %}
        link_flags = {% if flag?(:windows) %}"/DLL /NOENTRY"{% elsif flag?(:darwin) %}"-dynamiclib"{% else %}"-shared"{% end %}
        lib_dirs = [
          LapisSpecHelper.repo_root.join("rsrc/windows/libs").to_s,
          LapisSpecHelper.repo_root.join("addons/crystal_integration/bin").to_s,
          LapisSpecHelper.repo_root.join("bin").to_s,
          "C:/SolVinCache/tools/llvm-24-wasm/libs",
        ].select { |d| Dir.exists?(d) }

        # 1. Mid-build cooperative cancellation test
        cancelled_out = tmp.join("cancelled_out.#{ext}").to_s
        cancel_spec = Lapis::EmbeddedCompiler::BuildSpec.new(
          entry: src_file.to_s,
          output: cancelled_out,
          working_dir: tmp.to_s,
          library_paths: lib_dirs,
          flags: {% if flag?(:windows) %}[] of String{% else %}["without_mt"]{% end %},
          link_flags: link_flags,
          debug: false
        )

        cancel_triggered = false
        cancel_events = [] of Lapis::EmbeddedCompiler::StageEvent
        cancel_res = Lapis::EmbeddedCompiler.build(
          cancel_spec,
          search_hint: repo,
          on_progress: ->(ev : Lapis::EmbeddedCompiler::StageEvent) {
            cancel_events << ev
            if !cancel_triggered && ev.stage_index >= 2
              cancel_triggered = true
              Lapis::EmbeddedCompiler.cancel
            end
            nil
          }
        )

        cancel_triggered.should be_true
        cancel_res.cancelled?.should be_true
        cancel_res.exit_code.should eq(Lapis::EmbeddedCompiler::EXIT_CANCELLED)
        cancel_res.success.should be_false
        File.exists?(cancelled_out).should be_false

        # 2. Immediate recovery build on the same persistent 32 MB compiler thread
        ok_out = tmp.join("recovered_out.#{ext}").to_s
        ctrl = Lapis::CompileProgressController.instance
        ok_spec = Lapis::EmbeddedCompiler::BuildSpec.new(
          entry: src_file.to_s,
          output: ok_out,
          working_dir: tmp.to_s,
          library_paths: lib_dirs,
          flags: {% if flag?(:windows) %}[] of String{% else %}["without_mt"]{% end %},
          link_flags: link_flags,
          debug: false
        )

        observed_pcts = [] of Float64
        ctrl.on_mirror_progress = ->(pct : Float64, _st : String) : Nil {
          observed_pcts << pct
          nil
        }

        final_outcome : Lapis::CompileProgressController::SessionOutcome? = nil
        started = ctrl.start_pipeline(
          title: "Spec Recovery Build",
          tasks: [Lapis::CompileProgressController::BuildTask.embedded("Sample Lib", ok_spec, search_hint: repo)],
          show_modal: false
        ) do |outcome|
          final_outcome = outcome
        end
        started.should be_true

        deadline = ::Time.instant + 90.seconds
        while ctrl.active? && ::Time.instant < deadline
          ctrl.poll(0.016)
          sleep 10.milliseconds
        end
        ctrl.on_mirror_progress = nil

        outcome = final_outcome.should_not be_nil
        outcome.success.should be_true
        outcome.cancelled.should be_false
        outcome.exit_code.should eq(0)
        File.exists?(ok_out).should be_true
        observed_pcts.should_not be_empty
        observed_pcts.last.should eq(100.0)
      end
    end
  end
end
