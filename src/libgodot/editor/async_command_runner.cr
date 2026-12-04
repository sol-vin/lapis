# =============================================================================
# LibGodot - Asynchronous Non-Blocking Command Runner
# =============================================================================
# Executes child CLI processes on a dedicated background OS thread with live
# line / carriage-return (`\r`) progress streaming, process-tree cancellation,
# and thread-safe dispatch onto Godot's engine main thread.
# Prevents editor UI freezing during builds, exports, spec runs, and benchmarks.
# =============================================================================
module Lapis
  class AsyncCommandRunner
    EXIT_CANCELLED = 130

    enum EventType
      Line
      ProgressFrame
      Finished
      Error
    end

    struct Event
      getter type : EventType
      getter text : String
      getter exit_code : Int32
      getter elapsed_sec : Float64

      def initialize(@type : EventType, @text : String = "", @exit_code : Int32 = 0, @elapsed_sec : Float64 = 0.0)
      end
    end

    @@instance : AsyncCommandRunner? = nil

    def self.instance : AsyncCommandRunner
      @@instance ||= new
    end

    getter? running : Bool = false
    getter active_command_name : String = ""

    @mutex = ::Thread::Mutex.new
    @queue = [] of Event
    @active_process : Process? = nil
    @on_line_cb : Proc(String, Nil)? = nil
    @on_progress_cb : Proc(String, Nil)? = nil
    @on_finish_cb : Proc(Int32, Float64, String, Nil)? = nil
    @accumulated_output = IO::Memory.new
    @start_time : ::Time::Instant = ::Time.instant
    @cancel_requested = Atomic(Int32).new(0)

    def cancelled? : Bool
      @cancel_requested.get != 0
    end

    def elapsed_seconds : Float64
      return 0.0 unless @running
      (::Time.instant - @start_time).total_seconds
    end

    # Executes a command asynchronously on a dedicated background OS thread.
    # Returns true if started, false if another command is already active.
    def run(
      name : String,
      command : String,
      args : Array(String),
      env : Process::Env = nil,
      chdir : String? = nil,
      on_line : Proc(String, Nil)? = nil,
      on_progress : Proc(String, Nil)? = nil,
      &on_finish : Int32, Float64, String -> Nil
    ) : Bool
      finish_cb = on_finish
      {% if flag?(:android) || flag?(:wasm) %}
        return false
      {% else %}
        @mutex.synchronize do
          return false if @running
          @running = true
          @active_command_name = name
          @on_line_cb = on_line
          @on_progress_cb = on_progress
          @on_finish_cb = finish_cb
          @accumulated_output.clear
          @start_time = ::Time.instant
          @cancel_requested.set(0)
        end

        ::Thread.new(name: "lapis-async-cmd") do
          read_pipe, write_pipe = IO.pipe
          begin
            resolved_cmd = Process.find_executable(command) || command
            proc = Process.new(resolved_cmd, args, env: env, chdir: chdir, output: write_pipe, error: write_pipe)
            @mutex.synchronize { @active_process = proc }
            write_pipe.close

            line_buf = IO::Memory.new
            byte_buf = Bytes.new(512)
            loop do
              n = read_pipe.read(byte_buf) rescue 0
              break if n <= 0
              i = 0
              while i < n
                b = byte_buf[i]
                if b == '\n'.ord.to_u8
                  text = line_buf.to_s
                  line_buf.clear
                  @mutex.synchronize do
                    @accumulated_output.puts text
                    @queue << Event.new(EventType::Line, text)
                  end
                elsif b == '\r'.ord.to_u8
                  if i + 1 < n && byte_buf[i + 1] == '\n'.ord.to_u8
                    # CRLF line ending — handled by upcoming '\n'
                  else
                    frame = line_buf.to_s.strip
                    line_buf.clear
                    unless frame.empty?
                      @mutex.synchronize do
                        @queue << Event.new(EventType::ProgressFrame, frame)
                      end
                    end
                  end
                else
                  line_buf.write_byte(b)
                end
                i += 1
              end
            end

            trailing = line_buf.to_s
            unless trailing.empty?
              @mutex.synchronize do
                @accumulated_output.puts trailing
                @queue << Event.new(EventType::Line, trailing)
              end
            end

            status = proc.wait
            elapsed = (::Time.instant - @start_time).total_seconds
            was_cancelled = @cancel_requested.get != 0
            code = if was_cancelled
                     EXIT_CANCELLED
                   elsif status.normal_exit?
                     status.exit_code
                   else
                     -1
                   end

            @mutex.synchronize do
              @queue << Event.new(EventType::Finished, "", code, elapsed)
              @active_process = nil
            end
          rescue ex
            elapsed = (::Time.instant - @start_time).total_seconds
            was_cancelled = @cancel_requested.get != 0
            @mutex.synchronize do
              if was_cancelled
                @queue << Event.new(EventType::Finished, "", EXIT_CANCELLED, elapsed)
              else
                @queue << Event.new(EventType::Error, ex.message || "Subprocess failed", -1, elapsed)
              end
              @active_process = nil
            end
          ensure
            write_pipe.close rescue nil
            read_pipe.close rescue nil
          end
        end

        true
      {% end %}
    end

    # Sets or replaces the live line callback
    def set_on_line(&block : String -> Nil) : Void
      @mutex.synchronize do
        @on_line_cb = block
      end
    end

    # Cancels the actively running child process (and any spawned compiler/linker children)
    def cancel : Void
      @cancel_requested.set(1)
      proc_ref : Process? = nil
      @mutex.synchronize { proc_ref = @active_process }
      if proc = proc_ref
        {% if flag?(:win32) %}
          pid = proc.pid rescue 0
          if pid > 0
            Process.run("taskkill", ["/F", "/T", "/PID", pid.to_s], output: Process::Redirect::Close, error: Process::Redirect::Close) rescue nil
          end
          proc.terminate rescue nil
        {% elsif !flag?(:android) && !flag?(:wasm) %}
          proc.terminate(graceful: false) rescue (proc.terminate rescue nil)
        {% end %}
      end
    end

    # Drains all queued output events and dispatches callbacks on the calling thread (Godot main thread).
    def poll : Void
      {% unless flag?(:wasm) %}
        Fiber.yield
      {% end %}
      events_to_process = [] of Event
      @mutex.synchronize do
        return if @queue.empty?
        events_to_process = @queue.dup
        @queue.clear
      end

      events_to_process.each do |evt|
        case evt.type
        when EventType::Line
          cb = @mutex.synchronize { @on_line_cb }
          cb.try &.call(evt.text)
        when EventType::ProgressFrame
          pcb = @mutex.synchronize { @on_progress_cb || @on_line_cb }
          pcb.try &.call(evt.text)
        when EventType::Finished
          finish_cb = @mutex.synchronize { @on_finish_cb }
          output_text = @mutex.synchronize { @accumulated_output.to_s }
          @mutex.synchronize do
            @running = false
            @on_finish_cb = nil
            @on_progress_cb = nil
          end
          finish_cb.try &.call(evt.exit_code, evt.elapsed_sec, output_text)
        when EventType::Error
          finish_cb = @mutex.synchronize { @on_finish_cb }
          output_text = @mutex.synchronize { @accumulated_output.to_s }
          @mutex.synchronize do
            @running = false
            @on_finish_cb = nil
            @on_progress_cb = nil
          end
          finish_cb.try &.call(evt.exit_code, evt.elapsed_sec, "Error: #{evt.text}\n#{output_text}")
        end
      end
    end
  end
end
