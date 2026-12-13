module Godot
  # Frame-stepped deterministic coroutine built on a bounded thread-local `Fiber` pool.
  #
  # Designed for blocking game loops, nested pause/dialog menus, cutscenes, and turn-based
  # state machines driven synchronously from `_process` or `_physics_process`:
  #
  # ```
  # node DungeonRunner < Godot::Node do
  #   @loop_co : Godot::Coroutine? = nil
  #
  #   def _ready : Void
  #     @loop_co = Godot.coroutine("dungeon-loop") do
  #       while player_alive?
  #         simulate_turn
  #         dt = Godot::Coroutine.yield_frame
  #         run_inventory_modal if inventory_requested? # nested blocking loop!
  #       end
  #     end
  #   end
  #
  #   def _process(delta : Float64) : Void
  #     @loop_co.try(&.step(delta))
  #   end
  # end
  # ```
  #
  # Unlike raw `Fiber.new` + `Fiber#resume`:
  # 1. **Safe normal completion**: When the coroutine block returns, stack frames unwind
  #    cleanly (releasing stack-local heap objects for Boehm GC), the worker `Fiber` returns
  #    to a thread-local pool, and execution resumes directly back to `#step` without invoking
  #    `Fiber.suspend` on an empty scheduler (which would permanently park Godot's main thread).
  # 2. **No work-stealing hazard**: Direct caller handoff never pushes Godot's OS `main_fiber`
  #    onto `Fiber::ExecutionContext::Parallel`'s work-stealing runnable queue.
  # 3. **Engine-integrated error handling**: Unhandled exceptions are caught, reported via
  #    `Godot.print_error` (visible in Godot's Output & Debugger panels), and stored on `#error`.
  class Coroutine
    private class CancelledError < Exception
    end

    private class Worker
      property active_coroutine : Coroutine? = nil
      property caller_fiber : Fiber? = nil
      getter fiber : Fiber

      def initialize(id : Int32)
        @fiber = Fiber.new("lapis-coroutine-#{id}") do
          run_worker_loop
        end
      end

      private def run_worker_loop : Nil
        loop do
          if co = @active_coroutine
            co.execute_body!
            @active_coroutine = nil
          end
          caller = @caller_fiber
          @caller_fiber = nil
          if c = caller
            c.resume
          else
            Fiber.suspend
          end
        end
      end
    end

    private class ThreadState
      property current_coroutine : Coroutine? = nil
      getter idle_workers = [] of Worker
      property worker_seq : Int32 = 0
    end

    # Rooted in `.bss` (rather than `@[ThreadLocal]`) because Boehm GC does not scan
    # dynamic `LoadLibrary` TLS blocks on Windows (`RtlAllocateHeap`), and Android Bionic
    # restricts ELF TLS alignment in `dlopen`ed shared libraries.
    @@main_thread_state : ThreadState? = nil
    @@main_state_tid : UInt64 = 0_u64
    @@thread_states = {} of UInt64 => ThreadState
    @@state_mutex = ::Thread::Mutex.new

    @[AlwaysInline]
    protected def self.thread_state : ThreadState
      tid = Godot::ThreadSafety.current_thread_id
      if (ms = @@main_thread_state) && @@main_state_tid == tid
        return ms
      end
      @@state_mutex.synchronize do
        if @@main_thread_state.nil? && Godot::ThreadSafety.main_thread?
          st = ThreadState.new
          @@main_state_tid = tid
          @@main_thread_state = st
          return st
        end
        @@thread_states[tid] ||= ThreadState.new
      end
    end

    protected def self.checkout_worker : Worker
      st = thread_state
      {% if !flag?(:without_mt) && !flag?(:preview_mt) || flag?(:execution_context) %}
        cur_ec = Fiber::ExecutionContext.current
        if idx = st.idle_workers.rindex { |cand| cand.fiber.execution_context == cur_ec }
          return st.idle_workers.delete_at(idx)
        end
        st.worker_seq &+= 1
        Worker.new(st.worker_seq)
      {% else %}
        if w = st.idle_workers.pop?
          w
        else
          st.worker_seq &+= 1
          Worker.new(st.worker_seq)
        end
      {% end %}
    end

    protected def self.checkin_worker(worker : Worker) : Nil
      thread_state.idle_workers << worker
    end

    # Number of idle pooled coroutine worker fibers on the current OS thread.
    def self.pooled_worker_count : Int32
      thread_state.idle_workers.size
    end

    # Returns the currently executing `Coroutine` on this thread, or `nil` if outside one.
    def self.current? : Coroutine?
      thread_state.current_coroutine
    end

    # Returns the currently executing `Coroutine` on this thread, or raises if outside one.
    def self.current : Coroutine
      thread_state.current_coroutine || raise RuntimeError.new("Godot::Coroutine.current called outside an active Coroutine")
    end

    # Parks the active coroutine for the current frame and resumes the caller of `#step`.
    # Returns the `delta` passed to the next `#step(delta)` invocation when resumed.
    def self.yield_frame : Float64
      co = thread_state.current_coroutine || raise RuntimeError.new(
        "Godot::Coroutine.yield_frame called outside an active Coroutine (drive via Coroutine#step, or use Fiber.yield inside Godot.spawn)"
      )
      co.yield_frame
    end

    # Alias for `.yield_frame`.
    def self.end_frame : Float64
      yield_frame
    end

    # Alias for `.yield_frame`.
    def self.next_frame : Float64
      yield_frame
    end

    # Parks the active coroutine for `count` frames, returning the final frame's `delta`.
    def self.yield_frames(count : Int32) : Float64
      last_dt = 0.0
      count.clamp(0..).times do
        last_dt = yield_frame
      end
      last_dt
    end

    # Parks the active coroutine across frames until `seconds` have elapsed.
    # Uses accumulated `#step(delta)` frame deltas when positive deltas are supplied,
    # falling back to monotonic wall-clock time when stepped with `delta == 0.0`.
    def self.wait_seconds(seconds : Number) : Float64
      target = seconds.to_f64
      return 0.0 if target <= 0.0
      accum = 0.0
      t0 = ::Time.instant
      while accum < target
        dt = yield_frame
        if dt > 0.0
          accum += dt
        else
          accum = (::Time.instant - t0).total_seconds
        end
      end
      accum
    end

    getter name : String?
    getter frames : Int64 = 0_i64
    getter elapsed : Float64 = 0.0
    getter last_delta : Float64 = 0.0
    getter error : Exception? = nil
    getter? started : Bool = false
    getter? finished : Bool = false
    getter? cancelled : Bool = false

    @block : (-> Nil)?
    @worker : Worker? = nil
    @stepping : Bool = false
    @log_errors : Bool = true

    def initialize(@name : String? = nil, *, log_errors : Bool = true, &block : -> Nil)
      @block = block
      @log_errors = log_errors
    end

    def active? : Bool
      !@finished
    end

    def running? : Bool
      @stepping
    end

    def parked? : Bool
      @started && !@finished && !@stepping
    end

    def failed? : Bool
      !@error.nil?
    end

    def succeeded? : Bool
      @finished && !@cancelled && @error.nil?
    end

    # Advances the coroutine by one frame slice until it calls `Coroutine.yield_frame`,
    # finishes, is cancelled, or raises an unhandled exception.
    # Returns `true` if the coroutine remains active (parked for future frames), or `false` once finished.
    def step(delta : Float64 = 0.0) : Bool
      return false if @finished
      if @stepping
        raise RuntimeError.new("Cannot recursively call Coroutine#step on already-running coroutine#{@name ? " '#{@name}'" : ""}")
      end

      {% if !flag?(:without_mt) && !flag?(:preview_mt) || flag?(:execution_context) %}
        if Fiber::ExecutionContext.current?.nil?
          raise RuntimeError.new(
            "Godot::Coroutine#step cannot run on a bare OS thread without a Crystal Fiber::ExecutionContext " \
            "(drive coroutines from Godot's main thread or inside Fiber::ExecutionContext::Parallel / Concurrent)"
          )
        end
      {% end %}

      worker = @worker || begin
        w = Coroutine.checkout_worker
        w.active_coroutine = self
        @worker = w
        @started = true
        w
      end

      if worker.fiber == Fiber.current
        raise RuntimeError.new("Coroutine#step cannot be called from inside its own worker fiber")
      end

      @last_delta = delta
      @elapsed += delta if delta > 0.0
      switch_into_worker!(worker)
      !@finished
    end

    # Alias for `#step`.
    def resume(delta : Float64 = 0.0) : Bool
      step(delta)
    end

    # Yields execution from inside this coroutine back to the `#step` caller.
    def yield_frame : Float64
      unless @stepping && Coroutine.current? == self
        raise RuntimeError.new("Coroutine#yield_frame must only be called from inside that active Coroutine")
      end
      raise CancelledError.new if @cancelled

      w = @worker || raise RuntimeError.new("BUG: active Coroutine missing pooled Worker")
      caller = w.caller_fiber || raise RuntimeError.new("BUG: active Coroutine missing caller Fiber")
      w.caller_fiber = nil
      @frames += 1

      caller.resume

      raise CancelledError.new if @cancelled
      @last_delta
    end

    # Cancels the coroutine, cleanly unwinding any parked stack frames (executing all `ensure`
    # blocks and releasing stack-local references) and returning its worker fiber to the pool.
    def cancel! : Void
      return if @finished
      @cancelled = true

      if !@started
        @block = nil
        @finished = true
        return
      end

      if @stepping && Coroutine.current? == self
        raise CancelledError.new
      end

      if (w = @worker) && !@stepping
        switch_into_worker!(w)
      end
    end

    protected def execute_body! : Nil
      raise CancelledError.new if @cancelled
      if blk = @block
        blk.call
      end
    rescue CancelledError
      @cancelled = true
    rescue ex : Exception
      @error = ex
      if @log_errors
        label = @name ? " '#{@name}'" : ""
        bt = ex.backtrace?.try(&.join("\n")) || ""
        msg = bt.empty? ? "[Lapis Coroutine#{label}] Unhandled #{ex.class.name}: #{ex.message}" : "[Lapis Coroutine#{label}] Unhandled #{ex.class.name}: #{ex.message}\n#{bt}"
        if Godot::Bridge.ready?
          Godot.print_error(msg)
        else
          STDERR.puts(msg)
        end
      end
    ensure
      w = @worker
      @block = nil
      @worker = nil
      @finished = true
      Coroutine.checkin_worker(w) if w
    end

    private def switch_into_worker!(worker : Worker) : Nil
      st = Coroutine.thread_state
      prev_co = st.current_coroutine
      st.current_coroutine = self
      @stepping = true
      worker.caller_fiber = Fiber.current
      begin
        worker.fiber.resume
      ensure
        worker.caller_fiber = nil
        @stepping = false
        st.current_coroutine = prev_co
      end
    end
  end

  # Creates a frame-stepped `Godot::Coroutine` ready to be driven via `#step(delta)`.
  def self.coroutine(name : String? = nil, *, log_errors : Bool = true, &block : -> Nil) : Coroutine
    Coroutine.new(name, log_errors: log_errors, &block)
  end
end
