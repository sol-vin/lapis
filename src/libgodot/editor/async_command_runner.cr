# =============================================================================
# LibGodot - Asynchronous Non-Blocking Command Runner
# =============================================================================
# Executes child CLI processes on a dedicated background OS thread with live
# line / carriage-return (`\r`) progress streaming, process-tree cancellation,
# and thread-safe dispatch onto Godot's engine main thread.
#
# IMPORTANT (Crystal 1.20+ ExecutionContext Safety):
# Raw OS worker threads created via `::Thread.new` do NOT possess a fiber
# `ExecutionContext` (`Fiber.current.@execution_context == nil`). Standard
# `IO.pipe`, `File.open(File::NULL)` (used by `Process::Redirect::Close`),
# `IO::FileDescriptor#read` (non-blocking IOCP/epoll), and `Process#wait` all
# invoke `Crystal::EventLoop.current` / `Fiber.suspend` and raise
# `NilAssertionError` on unmanaged OS threads.
# This runner therefore uses pure OS-blocking pipe handles, direct `ReadFile` /
# `LibC.read` calls, and direct Win32 `WaitForSingleObject` / POSIX `waitpid`
# polling so zero `EventLoop` or `ExecutionContext` calls ever run on the thread.
# =============================================================================

{% if flag?(:win32) %}
  lib LibAsyncCmdWin32
    SYNCHRONIZE               = 0x00100000_u32
    PROCESS_QUERY_INFORMATION = 0x00000400_u32
    PROCESS_TERMINATE         = 0x00000001_u32
    CREATE_NO_WINDOW          = 0x08000000_u32
    INFINITE                  = 0xFFFFFFFF_u32
  end
{% elsif !flag?(:android) && !flag?(:wasm) %}
  lib LibAsyncCmdPosix
    fun setpgid(pid : LibC::PidT, pgid : LibC::PidT) : LibC::Int
  end

  struct ::Crystal::System::Process
    # ExecutionContext-free POSIX fork+exec with dedicated process group (setpgid)
    # so raw OS threads (::Thread.new) never touch IO::FileDescriptor / EventLoop.current,
    # and cancelling kills the entire process group (-pgid) on both Linux and macOS.
    def self.lapis_spawn_pgroup(
      command : String,
      args : Array(String),
      env : ::Process::Env,
      chdir : String?,
      in_fd : Int32,
      out_fd : Int32
    ) : LibC::PidT
      prepared_args = prepare_args(command, args, false)
      envp = Env.make_envp(env, false)
      chdir_ptr = chdir ? chdir.check_no_null_byte.to_unsafe : Pointer(LibC::Char).null
      r, w = FileDescriptor.system_pipe

      pid = self.fork_for_exec
      if !pid
        LibC.close(r)
        LibAsyncCmdPosix.setpgid(0, 0)

        if LibC.dup2(in_fd, 0) == -1 || LibC.dup2(out_fd, 1) == -1 || LibC.dup2(out_fd, 2) == -1
          err = Errno.value.to_i32
          FileDescriptor.write_fully(w, pointerof(err))
          LibC.close(w)
          LibC._exit(127)
        end

        FileDescriptor.set_blocking(0, true)
        FileDescriptor.set_blocking(1, true)
        FileDescriptor.set_blocking(2, true)
        LibC.fcntl(0, LibC::F_SETFD, 0)
        LibC.fcntl(1, LibC::F_SETFD, 0)
        LibC.fcntl(2, LibC::F_SETFD, 0)

        if !chdir_ptr.null? && LibC.chdir(chdir_ptr) != 0
          err = Errno.value.to_i32
          FileDescriptor.write_fully(w, pointerof(err))
          LibC.close(w)
          LibC._exit(127)
        end

        execvpe(*prepared_args, envp)
        err = Errno.value.to_i32
        FileDescriptor.write_fully(w, pointerof(err))
        LibC.close(w)
        LibC._exit(127)
      end

      LibAsyncCmdPosix.setpgid(pid, pid)
      LibC.close(w)

      err_buf = uninitialized StaticArray(UInt8, 4)
      total_read = 0
      while total_read < 4
        n = LibC.read(r, (err_buf.to_unsafe + total_read).as(Void*), (4 - total_read))
        if n < 0
          next if Errno.value == Errno::EINTR
          break
        elsif n == 0
          break
        else
          total_read += n.to_i32
        end
      end
      LibC.close(r)

      if total_read == 4
        spawn_errno = Errno.new(err_buf.unsafe_as(Int32))
        LibC.waitpid(pid, out _reap, 0)
        raise IO::Error.from_os_error("Error executing process: '#{command}'", spawn_errno)
      end

      pid
    end
  end
{% end %}

module Lapis
  class AsyncCommandRunner
    EXIT_CANCELLED = 130
    POSIX_SIGKILL  =   9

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
    @active_pid : Int64 = 0_i64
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
          @active_process = nil
          @active_pid = 0_i64
          @on_line_cb = on_line
          @on_progress_cb = on_progress
          @on_finish_cb = finish_cb
          @accumulated_output.clear
          @start_time = ::Time.instant
          @cancel_requested.set(0)
        end

        # Resolve executable on the caller thread (safe and honors custom env["PATH"])
        custom_path : String? = nil
        if e = env
          e.each do |k, v|
            if k == "PATH" && v
              custom_path = v
              break
            end
          end
        end
        resolved_cmd = begin
          if cp = custom_path
            Process.find_executable(command, path: cp, pwd: chdir || Dir.current)
          else
            Process.find_executable(command, pwd: chdir || Dir.current)
          end
        rescue
          nil
        end || command

        ::Thread.new(name: "lapis-async-cmd") do
          terminal_event_queued = false
          {% if flag?(:win32) %}
            out_r_handle : Crystal::System::FileDescriptor::Handle? = nil
            out_w_io : IO::FileDescriptor? = nil
            in_r_io : IO::FileDescriptor? = nil
            proc : Process? = nil
          {% else %}
            out_r_fd : Int32 = -1
            out_w_fd : Int32 = -1
            in_r_fd : Int32 = -1
            posix_sig_chan : ::Channel(Int32)? = nil
          {% end %}
          child_pid : Int64 = 0_i64

          begin
            # Create blocking OS stdout/stderr pipe AND an immediate-EOF blocking stdin pipe
            # (avoiding Process::Redirect::Close / Unix Process.new reader_pipe -> EventLoop.current!)
            {% if flag?(:win32) %}
              r_h, w_h = Crystal::System::FileDescriptor.system_pipe(true, true)
              out_r_handle = r_h
              out_w_io = IO::FileDescriptor.new(handle: w_h, close_on_finalize: false, blocking: true)

              in_r_h, in_w_h = Crystal::System::FileDescriptor.system_pipe(true, true)
              LibC.CloseHandle(LibC::HANDLE.new(in_w_h))
              in_r_io = IO::FileDescriptor.new(handle: in_r_h, close_on_finalize: false, blocking: true)

              spawned_proc = Process.new(
                resolved_cmd,
                args,
                env: env,
                chdir: chdir,
                input: in_r_io.not_nil!,
                output: out_w_io.not_nil!,
                error: out_w_io.not_nil!
              )
              proc = spawned_proc
              child_pid = spawned_proc.pid
              @mutex.synchronize do
                @active_process = spawned_proc
                @active_pid = child_pid
              end

              # Close parent copies of child stdin & stdout/stderr write handles immediately so EOF triggers cleanly
              if wio = out_w_io
                out_w_io = nil
                wio.file_descriptor_close { }
              end
              if iio = in_r_io
                in_r_io = nil
                iio.file_descriptor_close { }
              end

              if @cancel_requested.get != 0
                terminate_process_tree(child_pid, spawned_proc)
              end
            {% else %}
              out_fds = Crystal::System::FileDescriptor.system_pipe
              out_r_fd = out_fds[0]
              out_w_fd = out_fds[1]

              in_fds = Crystal::System::FileDescriptor.system_pipe
              LibC.close(in_fds[1])
              in_r_fd = in_fds[0]

              cpid = ::Crystal::System::Process.lapis_spawn_pgroup(
                resolved_cmd,
                args,
                env,
                chdir,
                in_r_fd,
                out_w_fd
              )
              posix_sig_chan = ::Crystal::System::SignalChildHandler.wait(cpid)
              child_pid = cpid.to_i64

              LibC.close(out_w_fd)
              out_w_fd = -1
              LibC.close(in_r_fd)
              in_r_fd = -1

              @mutex.synchronize do
                @active_pid = child_pid
              end

              if @cancel_requested.get != 0
                terminate_process_tree(child_pid, nil)
              end
            {% end %}

            line_buf = IO::Memory.new
            byte_buf = Bytes.new(1024)
            loop do
              n = read_raw_blocking(
                {% if flag?(:win32) %}out_r_handle.not_nil!{% else %}out_r_fd{% end %},
                byte_buf
              )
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

            trailing = line_buf.to_s.rstrip('\r')
            unless trailing.empty?
              @mutex.synchronize do
                @accumulated_output.puts trailing
                @queue << Event.new(EventType::Line, trailing)
              end
            end

            raw_exit_code = {% if flag?(:win32) %}
                              wait_process_blocking(proc.not_nil!, child_pid)
                            {% else %}
                              wait_posix_process_blocking(LibC::PidT.new(child_pid), posix_sig_chan.not_nil!)
                            {% end %}
            elapsed = (::Time.instant - @start_time).total_seconds
            was_cancelled = @cancel_requested.get != 0
            code = was_cancelled ? EXIT_CANCELLED : raw_exit_code

            @mutex.synchronize do
              @queue << Event.new(EventType::Finished, "", code, elapsed)
              @active_process = nil
              @active_pid = 0_i64
              terminal_event_queued = true
            end
          rescue ex
            elapsed = (::Time.instant - @start_time).total_seconds
            was_cancelled = @cancel_requested.get != 0
            @mutex.synchronize do
              if was_cancelled
                @queue << Event.new(EventType::Finished, "", EXIT_CANCELLED, elapsed)
              else
                @queue << Event.new(EventType::Error, "#{ex.class}: #{ex.message || "Subprocess failed"}", -1, elapsed)
              end
              @active_process = nil
              @active_pid = 0_i64
              terminal_event_queued = true
            end
          ensure
            {% if flag?(:win32) %}
              if wio = out_w_io
                wio.file_descriptor_close { } rescue nil
              end
              if iio = in_r_io
                iio.file_descriptor_close { } rescue nil
              end
              if rh = out_r_handle
                LibC.CloseHandle(LibC::HANDLE.new(rh))
                out_r_handle = nil
              end
            {% else %}
              if out_w_fd >= 0
                LibC.close(out_w_fd)
                out_w_fd = -1
              end
              if in_r_fd >= 0
                LibC.close(in_r_fd)
                in_r_fd = -1
              end
              if out_r_fd >= 0
                LibC.close(out_r_fd)
                out_r_fd = -1
              end
            {% end %}

            unless terminal_event_queued
              elapsed = (::Time.instant - @start_time).total_seconds rescue 0.0
              was_cancelled = @cancel_requested.get != 0
              @mutex.synchronize do
                if was_cancelled
                  @queue << Event.new(EventType::Finished, "", EXIT_CANCELLED, elapsed)
                else
                  @queue << Event.new(EventType::Error, "Subprocess worker terminated unexpectedly", -1, elapsed)
                end
                @active_process = nil
                @active_pid = 0_i64
              end
            end
          end
        end

        true
      {% end %}
    end

    {% unless flag?(:android) || flag?(:wasm) %}
      {% if flag?(:win32) %}
        private def read_raw_blocking(handle_addr : Crystal::System::FileDescriptor::Handle, slice : Bytes) : Int32
          ret = LibC.ReadFile(LibC::HANDLE.new(handle_addr), slice, slice.size.to_u32, out bytes_read, nil)
          return 0 if ret == 0
          bytes_read.to_i32
        end

        private def wait_process_blocking(proc : Process, pid : Int64) : Int32
          exit_code_val = -1
          access = LibAsyncCmdWin32::SYNCHRONIZE | LibAsyncCmdWin32::PROCESS_QUERY_INFORMATION
          h_proc = LibC.OpenProcess(access, 0, pid.to_u32)
          if !h_proc.null?
            begin
              LibC.WaitForSingleObject(h_proc, LibAsyncCmdWin32::INFINITE)
              if LibC.GetExitCodeProcess(h_proc, out raw_code) != 0
                exit_code_val = raw_code.to_i32!
              end
            ensure
              LibC.CloseHandle(h_proc)
            end
          else
            # Process already exited and was cleaned up before OpenProcess
            exit_code_val = 0
          end
          exit_code_val
        end

        private def terminate_process_tree(pid : Int64, proc : Process?) : Void
          return if pid <= 0
          # Spawn taskkill.exe /F /T /PID <pid> directly via CreateProcessW with a mutable UTF-16 buffer
          cmd_utf16 = "taskkill.exe /F /T /PID #{pid}\0".to_utf16
          wcmd_buf = Slice(UInt16).new(cmd_utf16.size) { |idx| cmd_utf16[idx] }
          si = LibC::STARTUPINFOW.new
          si.cb = sizeof(LibC::STARTUPINFOW).to_u32
          pi = LibC::PROCESS_INFORMATION.new
          if LibC.CreateProcessW(nil, wcmd_buf.to_unsafe, nil, nil, 0, LibAsyncCmdWin32::CREATE_NO_WINDOW, nil, nil, pointerof(si), pointerof(pi)) != 0
            LibC.WaitForSingleObject(pi.hProcess, 2500_u32)
            LibC.CloseHandle(pi.hThread)
            LibC.CloseHandle(pi.hProcess)
          end
          h_proc = LibC.OpenProcess(LibAsyncCmdWin32::PROCESS_TERMINATE, 0, pid.to_u32)
          if !h_proc.null?
            LibC.TerminateProcess(h_proc, 1_u32)
            LibC.CloseHandle(h_proc)
          end
          proc.try { |p| p.terminate rescue nil }
        end
      {% else %}
        private def read_raw_blocking(fd : Int32, slice : Bytes) : Int32
          loop do
            r = LibC.read(fd, slice.to_unsafe.as(Void*), slice.size)
            if r < 0
              next if Errno.value == Errno::EINTR
              return 0
            end
            return r.to_i32
          end
        end

        private def wait_posix_process_blocking(cpid : LibC::PidT, sig_chan : ::Channel(Int32)) : Int32
          loop do
            # `SignalChildHandler` always sends exit_code BEFORE closing `sig_chan`,
            # so `sig_chan.receive?` after `sig_chan.closed?` never suspends a fiber.
            if sig_chan.closed?
              if raw_st = sig_chan.receive?
                st = ::Process::Status.new(system_exit_status: raw_st)
                return st.normal_exit? ? st.exit_code : -1
              end
              return 0
            end

            wret = LibC.waitpid(cpid, out raw_status, LibC::WNOHANG)
            if wret == cpid
              sig_chan.close
              st = ::Process::Status.new(system_exit_status: raw_status)
              return st.normal_exit? ? st.exit_code : -1
            elsif wret == 0
              Crystal::System::Thread.sleep(2.milliseconds)
            else
              next if Errno.value == Errno::EINTR
              if Errno.value == Errno::ECHILD
                # Reaped concurrently by SignalChildHandler between closed? check and waitpid
                25.times do
                  break if sig_chan.closed?
                  Crystal::System::Thread.sleep(2.milliseconds)
                end
                if sig_chan.closed?
                  if raw_st = sig_chan.receive?
                    st = ::Process::Status.new(system_exit_status: raw_st)
                    return st.normal_exit? ? st.exit_code : -1
                  end
                end
                return 0
              end
              return -1
            end
          end
        end

        private def terminate_process_tree(pid : Int64, _proc : ::Process?) : Void
          return if pid <= 0
          cpid = LibC::PidT.new(pid)
          kill_posix_descendants(pid)
          # Kill entire dedicated process group (-pgid) as well as leader pid
          LibC.kill(-cpid, POSIX_SIGKILL)
          LibC.kill(cpid, POSIX_SIGKILL)
        end

        private def kill_posix_descendants(parent_pid : Int64) : Void
          # Walk /proc on Linux using raw LibC open/read/close (zero EventLoop dependency)
          if ::Dir.exists?("/proc")
            buf = uninitialized UInt8[512]
            ::Dir.each_child("/proc") do |entry|
              child_pid = entry.to_i64?
              next unless child_pid && child_pid > 1 && child_pid != parent_pid
              stat_path = "/proc/#{child_pid}/stat"
              fd = LibC.open(stat_path, LibC::O_RDONLY)
              next if fd < 0
              n = LibC.read(fd, buf.to_unsafe.as(Void*), 511)
              LibC.close(fd)
              next if n <= 0
              stat_txt = String.new(buf.to_unsafe, n.to_i32)
              if rparen = stat_txt.rindex(')')
                fields = stat_txt[(rparen + 1)..].strip.split(' ')
                if fields.size >= 2 && fields[1].to_i64? == parent_pid
                  kill_posix_descendants(child_pid)
                  LibC.kill(LibC::PidT.new(child_pid), POSIX_SIGKILL)
                end
              end
            end
          end
        rescue
        end
      {% end %}
    {% end %}

    # Sets or replaces the live line callback
    def set_on_line(&block : String -> Nil) : Void
      @mutex.synchronize do
        @on_line_cb = block
      end
    end

    # Cancels the actively running child process (and any spawned compiler/linker/spec-runner children)
    def cancel : Void
      @cancel_requested.set(1)
      proc_ref : Process? = nil
      pid_val : Int64 = 0_i64
      @mutex.synchronize do
        proc_ref = @active_process
        pid_val = @active_pid
      end
      {% unless flag?(:android) || flag?(:wasm) %}
        effective_pid = pid_val > 0 ? pid_val : (proc_ref.try { |p| p.pid rescue 0_i64 } || 0_i64)
        if effective_pid > 0 || proc_ref
          terminate_process_tree(effective_pid, proc_ref)
        end
      {% end %}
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
