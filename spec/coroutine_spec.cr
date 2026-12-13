require "./spec_helper"

private class CoroutineSpecGrid
  def initialize(@width : Int32, @height : Int32, seed : Int32)
    rng = Random.new(seed)
    @crest = Array(Float64).new(@width * @height) { rng.rand }
    @rock = Array(Float64).new(@width * @height) { rng.rand }
  end

  def sample : Array({Float64, Float64})
    collect_points { |idx| @crest[idx] > 0.72 && @rock[idx] <= 0.48 }
  end

  private def collect_points(&pred : Int32 -> Bool) : Array({Float64, Float64})
    pts = [] of {Float64, Float64}
    (0...@height).step(4) do |y|
      (0...@width).step(3) do |x|
        idx = y * @width + x
        pts << {(x * 2).to_f64, (y * 2).to_f64} if pred.call(idx)
      end
    end
    pts
  end
end

private def run_nested_coroutine_menu(
  grid : CoroutineSpecGrid,
  cache : Hash(UInt64, {Array({Float64, Float64}), Float64}),
  depth : Int32,
) : Bool
  ok = true
  4.times do |iter|
    pts = grid.sample
    sum = pts.sum { |(x, y)| x + y }
    key = grid.object_id
    if prev = cache[key]?
      old_pts, old_sum = prev
      ok = false if old_pts.sum { |(x, y)| x + y } != old_sum
    end
    cache[key] = {pts, sum}
    Godot::Coroutine.yield_frame
    if depth > 0 && iter == 1
      ok = false unless run_nested_coroutine_menu(grid, cache, depth - 1)
    end
  end
  ok
end

describe "Boehm GC Fiber-Root Safety & Godot::Coroutine Headless Specs (Issue #12)" do
  before_each do
    Godot::ThreadSafety.reset!
    Godot::ThreadSafety.record_main_thread!
  end

  after_each do
    Godot::ThreadSafety.reset!
  end

  describe "Idempotent Runtime & Boehm GC Fiber-Root Initialization" do
    it "keeps GC.init and Crystal.lapis_init_runtime idempotent with active fiber-root scanning" do
      5.times do
        GC.init
        Crystal.lapis_init_runtime
      end

      GC.lapis_initialized?.should be_true
      GC.lapis_fiber_roots_active?.should be_true

      # Trigger collections to verify no start_callback self-recursion or corruption occurs
      3.times do
        churn = Array(String).new(256) { |i| "gc-check-#{i}" }
        churn.size.should eq(256)
        GC.collect
      end

      GC.lapis_initialized?.should be_true
      GC.lapis_fiber_roots_active?.should be_true
    end
  end

  describe "Raw Fiber.new Parked-Stack Root Survival (Issue #12 Repro Pattern)" do
    it "preserves stack-only heap allocations on a parked Fiber across host allocations and GC.collect" do
      Crystal.lapis_init_runtime

      host_fiber : Fiber? = nil
      corrupted = false
      done = false
      frames = 0

      game_fiber = Fiber.new("spec-issue12-raw-fiber") do
        cache = {} of UInt64 => {Array({Float64, Float64}), Float64}
        grid = CoroutineSpecGrid.new(120, 80, 11)

        180.times do |step_idx|
          pts = grid.sample
          sum = pts.sum { |(x, y)| x + y }
          key = grid.object_id
          if cached = cache[key]?
            old_pts, old_sum = cached
            corrupted = true if old_pts.sum { |(x, y)| x + y } != old_sum
          end
          cache[key] = {pts, sum}
          cache.shift if cache.size > 24
          grid = CoroutineSpecGrid.new(120, 80, step_idx + 100) if step_idx % 37 == 0

          frames += 1
          host_fiber.try(&.resume)
        end

        done = true
        loop { host_fiber.try(&.resume) }
      end

      sink = 0
      until done
        junk = Array(Array(Int32)).new(400) { |i| Array(Int32).new(32, i) }
        sink &+= junk.size
        GC.collect if frames % 15 == 0
        host_fiber = Fiber.current
        game_fiber.resume
      end

      sink.should be > 0
      frames.should eq(180)
      corrupted.should be_false
    end
  end

  describe "Godot::Coroutine / Lapis::Coroutine Frame-Stepped Lifecycle" do
    it "exposes top-level and Lapis namespace aliases" do
      Lapis::Coroutine.should eq(Godot::Coroutine)
      Coroutine.should eq(Godot::Coroutine)

      co = Lapis.coroutine("alias-check") do
        Coroutine.yield_frame
      end
      co.name.should eq("alias-check")
      co.started?.should be_false
      co.active?.should be_true
      co.step(0.016).should be_true
      co.parked?.should be_true
      co.frames.should eq(1_i64)
      co.step(0.016).should be_false
      co.succeeded?.should be_true
      co.finished?.should be_true
    end

    it "preserves stack-only heap objects across nested blocking loops and returns cleanly on completion" do
      integrity_ok = true
      observed_current_inside = false

      co = Godot.coroutine("nested-menu-stress") do
        observed_current_inside = (Godot::Coroutine.current == Godot::Coroutine.current?)
        cache = {} of UInt64 => {Array({Float64, Float64}), Float64}
        grid = CoroutineSpecGrid.new(96, 64, 7)

        6.times do |turn|
          integrity_ok = false unless run_nested_coroutine_menu(grid, cache, 2)
          grid = CoroutineSpecGrid.new(96, 64, turn + 50) if turn % 2 == 1
        end
      end

      Godot::Coroutine.current?.should be_nil

      steps = 0
      while co.step(1.0 / 60.0)
        steps += 1
        junk = Array(Slice(UInt8)).new(256) { Bytes.new(128, 0x5A_u8) }
        junk.size.should eq(256)
        GC.collect if steps % 12 == 0
      end

      observed_current_inside.should be_true
      Godot::Coroutine.current?.should be_nil
      integrity_ok.should be_true
      co.succeeded?.should be_true
      co.failed?.should be_false
      co.cancelled?.should be_false
      co.frames.should be > 40_i64
      co.step(0.016).should be_false
    end

    it "supports yield_frames and wait_seconds with frame delta accumulation" do
      deltas = [] of Float64
      waited = 0.0

      co = Godot.coroutine("timing-helpers") do
        deltas << Godot::Coroutine.yield_frames(3)
        waited = Godot::Coroutine.wait_seconds(0.045)
      end

      co.step(0.010).should be_true # initial run -> parks on frame 1 of yield_frames(3)
      co.step(0.011).should be_true # resumes frame 1 -> parks on frame 2
      co.step(0.012).should be_true # resumes frame 2 -> parks on frame 3
      co.step(0.013).should be_true # resumes frame 3 (returns 0.013) -> enters wait_seconds(0.045), parks
      deltas.should eq([0.013])

      co.step(0.020).should be_true  # accum = 0.020 < 0.045
      co.step(0.020).should be_true  # accum = 0.040 < 0.045
      co.step(0.010).should be_false # accum = 0.050 >= 0.045 -> finishes!

      waited.should be_close(0.050, 1e-6)
      co.succeeded?.should be_true
      co.elapsed.should be_close(0.096, 1e-6)
    end

    it "reuses .bss-rooted pooled worker fibers across sequential coroutines under aggressive GC.collect" do
      completed_runs = 0

      40.times do |idx|
        co = Godot.coroutine("pool-reuse-#{idx}") do
          local_buf = Array(Int64).new(64) { |i| (idx * 100 + i).to_i64 }
          Godot::Coroutine.yield_frame
          local_buf.sum.should be > 0_i64
        end

        co.step(0.016).should be_true
        GC.collect if idx % 4 == 0
        co.step(0.016).should be_false
        co.succeeded?.should be_true
        completed_runs += 1
      end

      completed_runs.should eq(40)
      Godot::Coroutine.pooled_worker_count.should be >= 1
    end

    it "unwinds nested ensure blocks and returns worker to pool on cancel!" do
      unwound = [] of String

      co = Godot.coroutine("cancel-unwind") do
        begin
          begin
            Godot::Coroutine.yield_frame
            Godot::Coroutine.yield_frame
          ensure
            unwound << "inner"
          end
        ensure
          unwound << "outer"
        end
      end

      co.step(0.016).should be_true
      co.parked?.should be_true
      unwound.should be_empty

      co.cancel!
      unwound.should eq(["inner", "outer"])
      co.cancelled?.should be_true
      co.finished?.should be_true
      co.succeeded?.should be_false
      co.failed?.should be_false
      co.step(0.016).should be_false
    end

    it "captures unhandled exceptions on #error without crashing the caller and keeps worker pool healthy" do
      co = Godot.coroutine("boom", log_errors: false) do
        Godot::Coroutine.yield_frame
        raise ArgumentError.new("expected coroutine failure")
      end

      co.step(0.016).should be_true
      co.failed?.should be_false

      co.step(0.016).should be_false
      co.failed?.should be_true
      co.finished?.should be_true
      co.succeeded?.should be_false
      co.error.should be_a(ArgumentError)
      co.error.try(&.message).should eq("expected coroutine failure")
      co.step(0.016).should be_false

      # Subsequent coroutine on the same thread reuses the recovered worker cleanly
      next_ok = false
      follow_up = Godot.coroutine("after-boom") do
        Godot::Coroutine.yield_frame
        next_ok = true
      end
      follow_up.step(0.016).should be_true
      follow_up.step(0.016).should be_false
      next_ok.should be_true
      follow_up.succeeded?.should be_true
    end

    it "isolates per-thread worker pools on background ExecutionContext threads and guards bare OS threads" do
      {% if !flag?(:without_mt) && !flag?(:preview_mt) || flag?(:execution_context) %}
        bg_pool = Fiber::ExecutionContext::Parallel.new("CoroutineSpecBgPool", maximum: 1)
        done_ch = Channel(NamedTuple(ok: Bool, pooled: Int32)).new(1)

        bg_pool.spawn(name: "bg-coroutine-driver") do
          local_ok = false
          co = Godot.coroutine("bg-ec-co") do
            payload = Array(Int32).new(128, 7)
            Godot::Coroutine.yield_frame
            local_ok = (payload.sum == 128 * 7)
          end
          co.step(0.016)
          GC.collect
          co.step(0.016)
          done_ch.send({ok: local_ok && co.succeeded?, pooled: Godot::Coroutine.pooled_worker_count})
        end

        bg_res = done_ch.receive
        bg_res[:ok].should be_true
        bg_res[:pooled].should be >= 1

        bare_thread_err : Exception? = nil
        t = Thread.new do
          begin
            co = Godot.coroutine("bare-thread") { Godot::Coroutine.yield_frame }
            co.step(0.016)
          rescue ex
            bare_thread_err = ex
          end
        end
        t.join

        bare_thread_err.should be_a(RuntimeError)
        (bare_thread_err.try(&.message) || "").should contain("Fiber::ExecutionContext")
      {% end %}
    end
  end
end
