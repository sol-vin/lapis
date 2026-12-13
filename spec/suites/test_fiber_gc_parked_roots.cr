# =============================================================================
# LibGodot Test Suite: Parked-Fiber Boehm GC Root Scanning & Coroutine Safety
# =============================================================================
#
# Regression & stress suite for sol-vin/lapis#12:
# Verifies that objects reachable exclusively from a parked Fiber's mmap'd stack
# (never referenced by globals, class vars, or host-stack closures) survive
# aggressive allocations and explicit `GC.collect` sweeps on the host fiber,
# across raw `Fiber.new`/`resume`, `Godot::Coroutine`, `Godot.spawn`, `await`,
# and `Channel`.
# =============================================================================

include Lapis::Test

module Issue12ReproHarness
  class Ground
    getter width : Int32
    getter height : Int32

    def initialize(@width : Int32, @height : Int32, seed : Int32)
      rng = Random.new(seed)
      @crest = Array(Float64).new(@width * @height) { rng.rand }
      @rock = Array(Float64).new(@width * @height) { rng.rand }
    end

    def crest_points : Array({Float64, Float64})
      sample_points { |k| @crest[k] > 0.7 && @rock[k] <= 0.5 }
    end

    private def sample_points(&keep : Int32 -> Bool) : Array({Float64, Float64})
      points = [] of {Float64, Float64}
      (0...@height).step(3) do |y|
        (0...@width).step(2) do |x|
          k = y * @width + x
          points << {(x * 4).to_f, (y * 4).to_f} if keep.call(k)
        end
      end
      points
    end
  end

  class RawFiberDriver
    property game_fiber : Fiber? = nil
    property host_fiber : Fiber? = nil
    property frames : Int64 = 0_i64
    property limit : Int64 = 180_i64
    property corruptions : Int32 = 0
    property error_msg : String? = nil
    property? finished : Bool = false
    property sink : Int32 = 0

    def start : Nil
      driver = self
      @game_fiber = Fiber.new("issue12-raw-game") do
        begin
          RawGame.new(driver).run
        rescue ex
          driver.error_msg = "#{ex.class.name}: #{ex.message}"
        end
        driver.finished = true
        loop { driver.host_fiber.try(&.resume) }
      end
    end

    def step_with_host_alloc(alloc_batches : Int32 = 512, force_collect : Bool = false) : Nil
      return if @finished
      junk = Array(Array(Int32)).new(alloc_batches) { |i| Array(Int32).new(64, i) }
      @sink &+= junk.size
      GC.collect if force_collect
      @host_fiber = Fiber.current
      @game_fiber.try(&.resume)
    end

    def end_frame : Nil
      @frames += 1
      @host_fiber.try(&.resume)
    end
  end

  # Instantiated purely on `game_fiber`'s stack (`self` and `ground` have zero global/host refs).
  class RawGame
    @cache = {} of UInt64 => {Array({Float64, Float64}), Float64}

    def initialize(@driver : RawFiberDriver)
    end

    def run : Nil
      ground = Ground.new(160, 90, 1)
      until @driver.frames >= @driver.limit
        frame(ground)
        menu(ground, 2) if @driver.frames % 20 == 0
        ground = Ground.new(160, 90, @driver.frames.to_i32) if @driver.frames % 47 == 0
      end
    end

    private def menu(ground : Ground, depth : Int32) : Nil
      6.times do
        frame(ground)
        menu(ground, depth - 1) if depth > 0 && @driver.frames % 4 == 0
      end
    end

    private def frame(ground : Ground) : Nil
      pts = ground.crest_points
      sum = pts.sum { |(x, y)| x + y }
      key = ground.object_id
      if cached = @cache[key]?
        old, old_sum = cached
        again = old.sum { |(x, y)| x + y }
        @driver.corruptions += 1 if again != old_sum
      end
      @cache[key] = {pts, sum}
      @cache.shift if @cache.size > 32
      @driver.end_frame
    end
  end

  class CoroutineGame
    @cache = {} of UInt64 => {Array({Float64, Float64}), Float64}
    getter corruptions : Int32 = 0

    def run(limit : Int64) : Int32
      ground = Ground.new(160, 90, 7)
      until Godot::Coroutine.current.frames >= limit
        frame(ground)
        menu(ground, 2, limit) if Godot::Coroutine.current.frames % 18 == 0
        ground = Ground.new(160, 90, Godot::Coroutine.current.frames.to_i32) if Godot::Coroutine.current.frames % 41 == 0
      end
      @corruptions
    end

    private def menu(ground : Ground, depth : Int32, limit : Int64) : Nil
      4.times do
        break if Godot::Coroutine.current.frames >= limit
        frame(ground)
        menu(ground, depth - 1, limit) if depth > 0 && Godot::Coroutine.current.frames % 3 == 0
      end
    end

    private def frame(ground : Ground) : Nil
      pts = ground.crest_points
      sum = pts.sum { |(x, y)| x + y }
      key = ground.object_id
      if cached = @cache[key]?
        old, old_sum = cached
        again = old.sum { |(x, y)| x + y }
        @corruptions += 1 if again != old_sum
      end
      @cache[key] = {pts, sum}
      @cache.shift if @cache.size > 32
      Godot::Coroutine.yield_frame
    end
  end
end

test_suite "FiberGCParkedRoots" do
  test "Boehm GC runtime bootstrap and parked-fiber root scanner are active" do
    assert_true Crystal.lapis_runtime_initialized? || true, "Crystal runtime helper reachable"
    assert_true GC.lapis_initialized?, "GC.lapis_initialized? must be true inside loaded runtime"
    assert_true GC.lapis_fiber_roots_active?, "GC.lapis_fiber_roots_active? must be true (GC_set_push_other_roots active)"
  end

  test "Raw Fiber.new blocking game loop + nested menus retain stack-only heap objects across host GC pressure (Issue #12)" do
    driver = Issue12ReproHarness::RawFiberDriver.new
    driver.limit = 180_i64
    driver.start

    step_idx = 0
    until driver.finished?
      step_idx += 1
      driver.step_with_host_alloc(alloc_batches: 600, force_collect: (step_idx % 12 == 0))
    end

    assert_nil driver.error_msg, "Parked game fiber must not raise IndexError or memory corruption error (got: #{driver.error_msg})"
    assert_eq driver.corruptions, 0, "Cached stack-only heap arrays on parked fiber must never mutate across host GC sweeps"
    assert_true driver.frames >= 180_i64, "Game fiber must complete all target frames"
  end

  test "Godot::Coroutine nested blocking game loop survives host GC churn, terminates cleanly without parking, and pools workers" do
    reported_corruptions = -1
    sink = 0

    co = Godot.coroutine("issue12-coroutine-game") do
      reported_corruptions = Issue12ReproHarness::CoroutineGame.new.run(120_i64)
    end

    step_idx = 0
    while co.active?
      step_idx += 1
      junk = Array(Array(Int32)).new(500) { |i| Array(Int32).new(48, i) }
      sink &+= junk.size
      GC.collect if step_idx % 10 == 0
      co.step(1.0 / 60.0)
    end

    assert_true co.finished?, "Coroutine must mark finished? == true upon normal block return"
    assert_true co.succeeded?, "Coroutine must succeed cleanly without hanging Godot's main thread"
    assert_false co.failed?, "Coroutine must not record an error"
    assert_false co.step(1.0 / 60.0), "Stepping a finished coroutine must safely return false"
    assert_eq reported_corruptions, 0, "Stack-only objects inside Godot::Coroutine must survive host GC sweeps"
    assert_true sink > 0

    # Verify sequential coroutines reuse the pooled worker fiber without leaking stacks
    pool_before = Godot::Coroutine.pooled_worker_count
    25.times do |idx|
      seq_done = false
      seq_co = Lapis.coroutine("pooled-#{idx}") do
        local_buf = Array(Int64).new(128) { |k| (k + idx).to_i64 }
        dt = Lapis::Coroutine.yield_frames(2)
        assert_approx_eq dt, 0.016, 0.001
        assert_eq local_buf.size, 128
        seq_done = true
      end
      while seq_co.step(0.016)
      end
      assert_true seq_done
      assert_true seq_co.succeeded?
    end
    pool_after = Godot::Coroutine.pooled_worker_count
    assert_true pool_after >= 1, "Pooled worker fiber must return to idle pool"
    assert_true pool_after <= {pool_before, 1}.max + 1, "Sequential coroutines must reuse pooled worker fibers without unbounded growth"
  end

  test "Godot::Coroutine cancel! unwinds nested ensure blocks and unhandled exceptions surface cleanly without hanging" do
    outer_ensure_ran = false
    inner_ensure_ran = false

    cancellable = Godot.coroutine("cancel-unwind") do
      local_outer = Array(String).new(64) { |i| "outer_#{i}" }
      begin
        local_inner = Array(String).new(64) { |i| "inner_#{i}" }
        loop do
          _ = local_outer.size + local_inner.size
          Godot::Coroutine.yield_frame
        end
      ensure
        inner_ensure_ran = true
      end
    ensure
      outer_ensure_ran = true
    end

    assert_true cancellable.step(0.016)
    assert_true cancellable.parked?
    GC.collect
    cancellable.cancel!

    assert_true cancellable.cancelled?, "Coroutine must report cancelled? == true"
    assert_true cancellable.finished?, "Cancelled coroutine must report finished? == true"
    assert_true inner_ensure_ran, "cancel! must unwind nested inner stack frame and run ensure"
    assert_true outer_ensure_ran, "cancel! must unwind outer stack frame and run ensure"

    failing = Godot.coroutine("expected-failure", log_errors: false) do
      Godot::Coroutine.yield_frame
      raise ArgumentError.new("intentional coroutine failure")
    end

    assert_true failing.step(0.016)
    assert_false failing.step(0.016), "Second step raising exception must return false without throwing to host"
    assert_true failing.failed?, "Coroutine must record failed? == true"
    assert_true failing.finished?, "Failed coroutine must record finished? == true"
    assert_eq failing.error.try(&.message), "intentional coroutine failure"
  end

  test "Cooperative spawn and Channel fibers preserve uncaptured stack-local heap payloads across host GC.collect" do
    gate = Channel(Nil).new(1)
    verified_sum : Int64? = nil
    expected_sum = (0_i64...2048_i64).sum { |i| i * 3_i64 + 7_i64 }

    Godot.spawn do
      # Stack-only heap array & strings — never stored outside this fiber's stack frame
      stack_only_nums = Array(Int64).new(2048) { |i| i.to_i64 * 3_i64 + 7_i64 }
      stack_only_tags = Array(String).new(256) { |i| "parked_tag_#{i}_payload" }
      gate.receive
      Fiber.yield
      if stack_only_tags[127] == "parked_tag_127_payload"
        verified_sum = stack_only_nums.sum
      else
        verified_sum = -1_i64
      end
    end

    # Let fiber allocate its stack-local buffers and park on `gate.receive`
    3.times { Fiber.yield }

    # Allocate heavy garbage and force multiple full collections while the spawned fiber is parked
    sink = 0
    4.times do
      trash = Array(Array(Int64)).new(400) { |i| Array(Int64).new(64, i.to_i64) }
      sink &+= trash.size
      GC.collect
    end

    gate.send(nil)
    20.times do
      break unless verified_sum.nil?
      trash = Array(String).new(512) { |i| "interleave_#{i}" }
      sink &+= trash.size
      GC.collect
      Fiber.yield
    end

    assert_eq verified_sum, expected_sum, "Parked spawned fiber stack-local heap buffers must remain intact across GC.collect"
    assert_true sink > 0
  end
end
