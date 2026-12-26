# =============================================================================
# LibGodot - Thread-Safe Native OS-Pipe radare2 Transport
# =============================================================================
# Self-contained Cradare2::Transport::Base implementation using raw OS blocking
# pipes and ::Thread::Mutex. Allows RadareDriver worker threads (`::Thread.new`)
# to execute blocking `dc` commands without ever touching Crystal's fiber
# ExecutionContext or IOCP EventLoop, and without relying on shard.lock bumps.

{% unless flag?(:wasm) || flag?(:web) || flag?(:android) || flag?(:no_debugger) %}
  require "cradare2"

  module Lapis
    module Debugger
      {% if flag?(:win32) %}
        lib LibR2NativeWin32
          HANDLE_FLAG_INHERIT  = 0x00000001_u32
          STARTF_USESTDHANDLES = 0x00000100_u32
          CREATE_NO_WINDOW     = 0x08000000_u32

          fun GetModuleHandleA(lpModuleName : LibC::Char*) : Void*
          fun GetProcAddress(hModule : Void*, lpProcName : LibC::Char*) : Void*
        end
      {% elsif flag?(:unix) %}
        lib LibR2NativeUnix
          struct PollFd
            fd : Int32
            events : Int16
            revents : Int16
          end

          POLLIN = 0x0001_i16

          fun r2_native_poll = poll(fds : Void*, nfds : UInt64, timeout : Int32) : Int32
        end
      {% end %}

      class NativePipeTransport < Cradare2::Transport::Base
        getter target : String
        getter pid : Int64 = 0_i64
        getter? closed : Bool = false

        DEFAULT_WIN32_ATTACH_FLAGS = [
          "-N",
          "-n",
          "-e", "bin.dbginfo=false",
          "-e", "bin.relocs.apply=false",
          "-e", "bin.demangle=false",
          "-e", "bin.strings=false",
          "-e", "dbg.exitkills=false",
        ]

        DEFAULT_POSIX_ATTACH_FLAGS = [
          "-N",
          "-e", "dbg.exitkills=false",
        ]

        STDERR_BUFFER_CAP = 16_384

        @mutex : ::Thread::Mutex = ::Thread::Mutex.new
        @stderr_mutex : ::Thread::Mutex = ::Thread::Mutex.new
        @stderr_buf : IO::Memory = IO::Memory.new
        @stderr_thread : ::Thread? = nil
        @read_buf : Bytes = Bytes.new(4096)
        @buf_pos : Int32 = 0
        @buf_len : Int32 = 0

        {% if flag?(:win32) %}
          alias CreatePipeFn = (LibC::HANDLE*, LibC::HANDLE*, LibC::SECURITY_ATTRIBUTES*, UInt32) -> Int32
          alias SetHandleInfoFn = (LibC::HANDLE, UInt32, UInt32) -> Int32
          alias PeekNamedPipeFn = (LibC::HANDLE, Void*, UInt32, UInt32*, UInt32*, UInt32*) -> Int32
          alias WaitSingleObjFn = (LibC::HANDLE, UInt32) -> UInt32

          @@k32_loaded : Bool = false
          @@fn_create_pipe : CreatePipeFn? = nil
          @@fn_set_handle_info : SetHandleInfoFn? = nil
          @@fn_peek_pipe : PeekNamedPipeFn? = nil
          @@fn_wait_obj : WaitSingleObjFn? = nil

          @h_stdin_write : LibC::HANDLE = LibC::INVALID_HANDLE_VALUE
          @h_stdout_read : LibC::HANDLE = LibC::INVALID_HANDLE_VALUE
          @h_stderr_read : LibC::HANDLE = LibC::INVALID_HANDLE_VALUE
          @h_process : LibC::HANDLE = LibC::INVALID_HANDLE_VALUE

          protected def self.ensure_win32_procs! : Nil
            return if @@k32_loaded
            h_k32 = LibR2NativeWin32.GetModuleHandleA("kernel32.dll")
            raise Cradare2::TransportError.new("kernel32.dll handle unavailable") if h_k32.null?

            p_cp = LibR2NativeWin32.GetProcAddress(h_k32, "CreatePipe")
            p_sh = LibR2NativeWin32.GetProcAddress(h_k32, "SetHandleInformation")
            p_pk = LibR2NativeWin32.GetProcAddress(h_k32, "PeekNamedPipe")
            p_wo = LibR2NativeWin32.GetProcAddress(h_k32, "WaitForSingleObject")

            if p_cp.null? || p_sh.null? || p_pk.null? || p_wo.null?
              raise Cradare2::TransportError.new("Failed to resolve Win32 pipe functions from kernel32.dll")
            end

            @@fn_create_pipe = CreatePipeFn.new(p_cp, Pointer(Void).null)
            @@fn_set_handle_info = SetHandleInfoFn.new(p_sh, Pointer(Void).null)
            @@fn_peek_pipe = PeekNamedPipeFn.new(p_pk, Pointer(Void).null)
            @@fn_wait_obj = WaitSingleObjFn.new(p_wo, Pointer(Void).null)
            @@k32_loaded = true
          end
        {% else %}
          @process : Process? = nil
          @in_fd : Int32 = -1
          @out_fd : Int32 = -1
          @err_fd : Int32 = -1
        {% end %}

        def self.attach(
          target_pid : Int64 | Int32,
          r2_path : String? = nil,
          flags : Array(String) = [] of String,
          timeout : Time::Span? = nil,
          fast_attach : Bool = true,
        ) : self
          eff_flags = [] of String
          if fast_attach
            {% if flag?(:win32) %}
              eff_flags.concat(DEFAULT_WIN32_ATTACH_FLAGS) unless flags.includes?("-n")
            {% else %}
              eff_flags.concat(DEFAULT_POSIX_ATTACH_FLAGS)
            {% end %}
          end
          eff_flags.concat(flags)
          new(
            target: target_pid.to_s,
            flags: eff_flags,
            debug: true,
            write: true,
            r2_path: r2_path,
            timeout: timeout
          )
        end

        def initialize(
          @target : String,
          flags : Array(String) = [] of String,
          debug : Bool = false,
          write : Bool = false,
          r2_path : String? = nil,
          @timeout : Time::Span? = nil,
        )
          eff_r2 = (r2_path.nil? || r2_path.empty? || r2_path == "r2" || r2_path == "radare2") ? nil : r2_path
          bin = (Cradare2::Util::Locator.find_r2(eff_r2) rescue nil) || Cradare2::Util::Locator.find_r2(nil)
          args = [] of String
          args << "-N" unless flags.includes?("-N")
          args.concat(flags)
          args << "-d" if debug
          args << "-w" if write
          args << "-q0"
          args << @target

          spawn_raw_process(bin, args)
          read_handshake
        end

        def cmd(command : String) : String
          cmd_with_timeout(command, @timeout)
        end

        def cmd_with_timeout(command : String, span : Time::Span?) : String
          raise Cradare2::SessionClosedError.new("Cannot execute command on a closed radare2 session") if @closed

          @mutex.synchronize do
            raise Cradare2::SessionClosedError.new("Cannot execute command on a closed radare2 session") if @closed
            write_command(command)
            read_until_nul(span)
          end
        end

        def close : Nil
          return if @closed
          @closed = true

          {% if flag?(:win32) %}
            if @h_stdin_write != LibC::INVALID_HANDLE_VALUE
              quit_cmd = "q!\n"
              written = 0_u32
              LibC.WriteFile(@h_stdin_write, quit_cmd.to_unsafe, quit_cmd.bytesize.to_u32, pointerof(written), Pointer(LibC::OVERLAPPED).null)
            end
            cleanup_handles_win32
          {% else %}
            if @in_fd >= 0
              quit_cmd = "q!\n"
              LibC.write(@in_fd, quit_cmd.to_unsafe.as(Void*), quit_cmd.bytesize)
            end
            cleanup_process_unix
          {% end %}
        end

        private def read_handshake : Nil
          read_until_nul(@timeout)
        rescue ex : Cradare2::TimeoutError
          close
          raise Cradare2::TimeoutError.new("Startup handshake timed out: #{ex.message}")
        rescue ex : Cradare2::ProcessTerminatedError
          msg = ex.message || ""
          close
          if msg.includes?("Radare2 stderr:")
            raise Cradare2::ProcessTerminatedError.new("Failed to receive initial startup handshake from radare2 process#{msg.sub(/^[^\n]*/, "")}")
          else
            raise Cradare2::ProcessTerminatedError.new("Failed to receive initial startup handshake from radare2 process#{read_stderr_diagnostic}")
          end
        end

        private def write_command(command : String) : Nil
          payload = "#{command}\n"
          {% if flag?(:win32) %}
            total = payload.bytesize.to_u32
            offset = 0_u32
            while offset < total
              written = 0_u32
              ok = LibC.WriteFile(
                @h_stdin_write,
                payload.to_unsafe + offset,
                total - offset,
                pointerof(written),
                Pointer(LibC::OVERLAPPED).null
              )
              if ok == 0
                raise Cradare2::TransportError.new("Failed to send command to radare2 (WriteFile failed)")
              end
              offset += written
            end
          {% else %}
            total = payload.bytesize
            offset = 0
            while offset < total
              n = LibC.write(@in_fd, (payload.to_unsafe + offset).as(Void*), total - offset)
              if n < 0
                next if Errno.value == Errno::EINTR
                raise Cradare2::TransportError.new("Failed to send command to radare2 (errno=#{Errno.value})")
              end
              offset += n.to_i32
            end
          {% end %}
        rescue ex : Cradare2::TransportError
          raise ex
        rescue ex
          raise Cradare2::TransportError.new("Failed to send command to radare2: #{ex.message}", cause: ex)
        end

        private def read_until_nul(span : Time::Span?) : String
          io = IO::Memory.new
          deadline = span ? (Time.instant + span) : nil

          loop do
            if @buf_pos < @buf_len
              rel = find_nul_in_buffer
              if rel >= 0
                io.write(@read_buf[@buf_pos, rel]) if rel > 0
                @buf_pos += rel + 1
                return io.to_s
              else
                rem = @buf_len - @buf_pos
                io.write(@read_buf[@buf_pos, rem]) if rem > 0
                @buf_pos = 0
                @buf_len = 0
              end
            end

            wait_for_readable!(deadline, span)
            bytes_read = raw_read_into_buffer
            if bytes_read <= 0
              err_diag = read_stderr_diagnostic
              raise Cradare2::ProcessTerminatedError.new("Unexpected EOF while reading radare2 response#{err_diag}")
            end
            @buf_pos = 0
            @buf_len = bytes_read
          end
        end

        private def find_nul_in_buffer : Int32
          idx = @buf_pos
          while idx < @buf_len
            return idx - @buf_pos if @read_buf[idx] == 0_u8
            idx += 1
          end
          -1
        end

        private def wait_for_readable!(deadline : Time::Instant?, span : Time::Span?) : Nil
          return unless dl = deadline
          {% if flag?(:win32) %}
            peek_fn = @@fn_peek_pipe.not_nil!
            loop do
              avail = 0_u32
              ok = peek_fn.call(@h_stdout_read, Pointer(Void).null, 0_u32, Pointer(UInt32).null, pointerof(avail), Pointer(UInt32).null)
              return if ok == 0 || avail > 0_u32
              if Time.instant >= dl
                secs = span ? span.total_seconds : 0.0
                raise Cradare2::TimeoutError.new("Radare2 command timed out after #{secs} seconds")
              end
              Crystal::System::Thread.sleep(2.milliseconds)
            end
          {% elsif flag?(:unix) %}
            loop do
              rem_ms = ((dl - Time.instant).total_milliseconds).to_i32
              if rem_ms <= 0
                secs = span ? span.total_seconds : 0.0
                raise Cradare2::TimeoutError.new("Radare2 command timed out after #{secs} seconds")
              end
              pfd = LibR2NativeUnix::PollFd.new
              pfd.fd = @out_fd
              pfd.events = LibR2NativeUnix::POLLIN
              pfd.revents = 0_i16
              rc = LibR2NativeUnix.r2_native_poll(pointerof(pfd).as(Void*), 1_u64, rem_ms)
              if rc > 0
                return
              elsif rc == 0
                secs = span ? span.total_seconds : 0.0
                raise Cradare2::TimeoutError.new("Radare2 command timed out after #{secs} seconds")
              else
                next if Errno.value == Errno::EINTR
                return
              end
            end
          {% end %}
        end

        private def raw_read_into_buffer : Int32
          {% if flag?(:win32) %}
            read_n = 0_u32
            ok = LibC.ReadFile(
              @h_stdout_read,
              @read_buf.to_unsafe,
              @read_buf.size.to_u32,
              pointerof(read_n),
              Pointer(LibC::OVERLAPPED).null
            )
            return 0 if ok == 0 || read_n == 0_u32
            read_n.to_i32
          {% else %}
            loop do
              n = LibC.read(@out_fd, @read_buf.to_unsafe.as(Void*), @read_buf.size)
              if n < 0
                next if Errno.value == Errno::EINTR
                return 0
              end
              return n.to_i32
            end
          {% end %}
        end

        private def read_stderr_diagnostic : String
          Crystal::System::Thread.sleep(10.milliseconds)
          err_text = @stderr_mutex.synchronize { @stderr_buf.to_s.strip }
          err_text.empty? ? "" : "\nRadare2 stderr:\n#{err_text}"
        rescue
          ""
        end

        private def append_stderr_chunk(slice : Bytes) : Nil
          return if slice.empty?
          @stderr_mutex.synchronize do
            if @stderr_buf.size + slice.size > STDERR_BUFFER_CAP
              existing = @stderr_buf.to_slice
              keep = STDERR_BUFFER_CAP // 2
              tail = existing.size > keep ? existing[existing.size - keep, keep].dup : existing.dup
              @stderr_buf.clear
              @stderr_buf.write(tail) unless tail.empty?
            end
            @stderr_buf.write(slice)
          end
        end

        # Continuously drains radare2's stderr pipe on an ExecutionContext-free OS thread so the
        # 4 KB Win32 anonymous pipe (or POSIX pipe) can never fill and deadlock radare2 during attach/dc.
        private def start_stderr_drain_thread : Nil
          {% if flag?(:win32) %}
            h_err = @h_stderr_read
            return if h_err == LibC::INVALID_HANDLE_VALUE
            @stderr_thread = ::Thread.new do
              tmp = Bytes.new(1024)
              loop do
                break if @closed
                got = 0_u32
                ok = LibC.ReadFile(
                  h_err,
                  tmp.to_unsafe,
                  tmp.size.to_u32,
                  pointerof(got),
                  Pointer(LibC::OVERLAPPED).null
                )
                break if ok == 0 || got == 0_u32
                append_stderr_chunk(tmp[0, got.to_i32])
              end
            end
          {% elsif flag?(:unix) %}
            fd = @err_fd
            return if fd < 0
            @stderr_thread = ::Thread.new do
              tmp = Bytes.new(1024)
              loop do
                break if @closed
                n = LibC.read(fd, tmp.to_unsafe.as(Void*), tmp.size)
                if n < 0
                  next if Errno.value == Errno::EINTR
                  break
                end
                break if n == 0
                append_stderr_chunk(tmp[0, n.to_i32])
              end
            end
          {% end %}
        end

        private def spawn_raw_process(bin : String, args : Array(String)) : Nil
          {% if flag?(:win32) %}
            self.class.ensure_win32_procs!
            cp_fn = @@fn_create_pipe.not_nil!
            sh_fn = @@fn_set_handle_info.not_nil!

            sa = LibC::SECURITY_ATTRIBUTES.new
            sa.nLength = sizeof(LibC::SECURITY_ATTRIBUTES).to_u32
            sa.bInheritHandle = 1

            in_r = LibC::INVALID_HANDLE_VALUE
            in_w = LibC::INVALID_HANDLE_VALUE
            out_r = LibC::INVALID_HANDLE_VALUE
            out_w = LibC::INVALID_HANDLE_VALUE
            err_r = LibC::INVALID_HANDLE_VALUE
            err_w = LibC::INVALID_HANDLE_VALUE

            if cp_fn.call(pointerof(in_r), pointerof(in_w), pointerof(sa), 0_u32) == 0
              raise Cradare2::TransportError.new("Failed to create stdin pipe for radare2")
            end
            sh_fn.call(in_w, LibR2NativeWin32::HANDLE_FLAG_INHERIT, 0_u32)

            if cp_fn.call(pointerof(out_r), pointerof(out_w), pointerof(sa), 0_u32) == 0
              LibC.CloseHandle(in_r)
              LibC.CloseHandle(in_w)
              raise Cradare2::TransportError.new("Failed to create stdout pipe for radare2")
            end
            sh_fn.call(out_r, LibR2NativeWin32::HANDLE_FLAG_INHERIT, 0_u32)

            if cp_fn.call(pointerof(err_r), pointerof(err_w), pointerof(sa), 0_u32) == 0
              LibC.CloseHandle(in_r)
              LibC.CloseHandle(in_w)
              LibC.CloseHandle(out_r)
              LibC.CloseHandle(out_w)
              raise Cradare2::TransportError.new("Failed to create stderr pipe for radare2")
            end
            sh_fn.call(err_r, LibR2NativeWin32::HANDLE_FLAG_INHERIT, 0_u32)

            si = LibC::STARTUPINFOW.new
            si.cb = sizeof(LibC::STARTUPINFOW).to_u32
            si.dwFlags = LibR2NativeWin32::STARTF_USESTDHANDLES
            si.hStdInput = in_r
            si.hStdOutput = out_w
            si.hStdError = err_w

            pi = LibC::PROCESS_INFORMATION.new
            cmd_str = ([Process.quote_windows(bin)] + args.map { |arg| Process.quote_windows(arg) }).join(" ")
            wcmd = cmd_str.to_utf16
            wcmd_buf = Slice(UInt16).new(wcmd.size + 1, 0_u16)
            wcmd.copy_to(wcmd_buf)

            ok = LibC.CreateProcessW(
              Pointer(UInt16).null,
              wcmd_buf.to_unsafe,
              Pointer(LibC::SECURITY_ATTRIBUTES).null,
              Pointer(LibC::SECURITY_ATTRIBUTES).null,
              1,
              LibR2NativeWin32::CREATE_NO_WINDOW,
              Pointer(Void).null,
              Pointer(UInt16).null,
              pointerof(si),
              pointerof(pi)
            )

            LibC.CloseHandle(in_r)
            LibC.CloseHandle(out_w)
            LibC.CloseHandle(err_w)

            if ok == 0
              LibC.CloseHandle(in_w)
              LibC.CloseHandle(out_r)
              LibC.CloseHandle(err_r)
              raise Cradare2::TransportError.new("Failed to spawn radare2 process (#{bin})")
            end

            LibC.CloseHandle(pi.hThread)
            @h_stdin_write = in_w
            @h_stdout_read = out_r
            @h_stderr_read = err_r
            @h_process = pi.hProcess
            @pid = pi.dwProcessId.to_i64
            start_stderr_drain_thread
          {% else %}
            proc = Process.new(
              command: bin,
              args: args,
              input: Process::Redirect::Pipe,
              output: Process::Redirect::Pipe,
              error: Process::Redirect::Pipe
            )
            @process = proc
            @pid = proc.pid.to_i64
            in_io = proc.input.as(IO::FileDescriptor)
            out_io = proc.output.as(IO::FileDescriptor)
            err_io = proc.error.as(IO::FileDescriptor)
            @in_fd = in_io.fd
            @out_fd = out_io.fd
            @err_fd = err_io.fd

            [@in_fd, @out_fd, @err_fd].each do |fd|
              {% if flag?(:unix) %}
                fl = LibC.fcntl(fd, LibC::F_GETFL)
                if fl >= 0 && (fl & LibC::O_NONBLOCK) != 0
                  LibC.fcntl(fd, LibC::F_SETFL, fl & ~LibC::O_NONBLOCK)
                end
              {% end %}
            end
            start_stderr_drain_thread
          {% end %}
        rescue ex : Cradare2::TransportError
          raise ex
        rescue ex
          raise Cradare2::TransportError.new("Failed to spawn radare2 process (#{bin}): #{ex.message}", cause: ex)
        end

        {% if flag?(:win32) %}
          private def cleanup_handles_win32 : Nil
            if @h_stdin_write != LibC::INVALID_HANDLE_VALUE
              LibC.CloseHandle(@h_stdin_write)
              @h_stdin_write = LibC::INVALID_HANDLE_VALUE
            end
            if @h_stdout_read != LibC::INVALID_HANDLE_VALUE
              LibC.CloseHandle(@h_stdout_read)
              @h_stdout_read = LibC::INVALID_HANDLE_VALUE
            end
            if @h_stderr_read != LibC::INVALID_HANDLE_VALUE
              LibC.CloseHandle(@h_stderr_read)
              @h_stderr_read = LibC::INVALID_HANDLE_VALUE
            end
            if @h_process != LibC::INVALID_HANDLE_VALUE
              if wait_fn = @@fn_wait_obj
                wait_rc = wait_fn.call(@h_process, 150_u32)
                if wait_rc != 0_u32
                  LibC.TerminateProcess(@h_process, 0_u32)
                end
              else
                LibC.TerminateProcess(@h_process, 0_u32)
              end
              LibC.CloseHandle(@h_process)
              @h_process = LibC::INVALID_HANDLE_VALUE
            end
          end
        {% else %}
          private def cleanup_process_unix : Nil
            if proc = @process
              begin
                proc.input?.try(&.close) rescue nil
                proc.output?.try(&.close) rescue nil
                proc.error?.try(&.close) rescue nil
              rescue
              end
              begin
                if proc.exists?
                  proc.terminate(graceful: false) rescue nil
                  proc.wait rescue nil
                end
              rescue
              end
            end
            @in_fd = -1
            @out_fd = -1
            @err_fd = -1
            @process = nil
          end
        {% end %}
      end
    end
  end
{% end %}
