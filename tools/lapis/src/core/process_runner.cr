require "./logger"

module Lapis
  module Core
    module ProcessRunner
      # In-memory rolling line recorder that streams live bytes to a passthrough IO
      class TeeIO < IO
        getter captured_lines = Deque(String).new
        @current_line = IO::Memory.new
        @passthrough : IO?
        @max_lines : Int32
        @on_line : (String -> Nil)?

        def initialize(@passthrough : IO? = nil, @max_lines : Int32 = 80, @on_line : (String -> Nil)? = nil)
        end

        def read(slice : Bytes) : Int32
          raise IO::Error.new("Cannot read from TeeIO")
        end

        def write(slice : Bytes) : Nil
          @passthrough.try &.write(slice)
          @passthrough.try &.flush

          slice.each do |byte|
            if byte == '\n'.ord
              line = @current_line.to_s
              @current_line.clear
              @captured_lines.shift if @captured_lines.size >= @max_lines
              @captured_lines << line
              @on_line.try &.call(line)
            else
              @current_line.write_byte(byte) unless byte == '\r'.ord
            end
          end
        end

        def close : Nil
          if @current_line.size > 0
            line = @current_line.to_s
            @current_line.clear
            @captured_lines.shift if @captured_lines.size >= @max_lines
            @captured_lines << line
            @on_line.try &.call(line)
          end
          @passthrough.try &.flush
        end

        def excerpt : String
          @captured_lines.to_a.join("\n")
        end
      end

      # Run a command with streaming live output to STDOUT/STDERR while capturing trailing lines for error triage
      def self.run_with_capture(
        command : String,
        args : Array(String) = [] of String,
        env : Process::Env = nil,
        chdir : String? = nil,
        max_lines : Int32 = 80,
        passthrough : Bool = true,
        on_line : (String -> Nil)? = nil,
      ) : {status: Process::Status, error_excerpt: String?}
        actual_args = args.dup
        is_godot = Path.new(command).basename.downcase.starts_with?("godot")
        if is_godot && Logger.verbose? && !actual_args.includes?("--verbose") && !actual_args.includes?("-v")
          actual_args << "--verbose"
        end

        proc_env = Hash(String, String?).new
        env.try &.each { |k, v| proc_env[k] = v }
        if Logger.verbose?
          proc_env["LIBGODOT_VERBOSE"] = "1"
          proc_env["GODOT_VERBOSE"] = "1"
        end

        start_time = ::Time.instant
        exec_cmd, exec_args = prepare_invocation(command, actual_args)
        Logger.debug("Executing (with live capture): #{exec_cmd} #{exec_args.join(" ")} (chdir: #{chdir || Dir.current})")
        tee_out = TeeIO.new(passthrough ? STDOUT : nil, max_lines, on_line)
        tee_err = TeeIO.new(passthrough ? STDERR : nil, max_lines, on_line)

        status = Process.run(
          command: exec_cmd,
          args: exec_args,
          env: proc_env,
          chdir: chdir,
          output: tee_out,
          error: tee_err
        )
        tee_out.close
        tee_err.close

        duration_ms = (::Time.instant - start_time).total_milliseconds
        exit_code = status.normal_exit? ? status.exit_code : -1
        Logger.trace("Process", "Completed #{Path.new(command).basename} -> exit #{exit_code} (#{duration_ms.round(1)}ms)")

        error_excerpt = nil
        unless status.success?
          err_text = tee_err.excerpt
          out_text = tee_out.excerpt
          error_excerpt = !err_text.strip.empty? ? err_text : out_text
        end

        {status: status, error_excerpt: error_excerpt}
      end

      # Run a command with streaming output to STDOUT/STDERR and optional tee file
      def self.run(
        command : String,
        args : Array(String) = [] of String,
        env : Process::Env = nil,
        chdir : String? = nil,
        tee_file : String | Path | Nil = nil,
      ) : Process::Status
        actual_args = args.dup
        is_godot = Path.new(command).basename.downcase.starts_with?("godot")
        if is_godot && Logger.verbose? && !actual_args.includes?("--verbose") && !actual_args.includes?("-v")
          actual_args << "--verbose"
        end

        proc_env = Hash(String, String?).new
        env.try &.each { |k, v| proc_env[k] = v }
        if Logger.verbose?
          proc_env["LIBGODOT_VERBOSE"] = "1"
          proc_env["GODOT_VERBOSE"] = "1"
        end

        start_time = ::Time.instant
        exec_cmd, exec_args = prepare_invocation(command, actual_args)
        Logger.debug("Executing: #{exec_cmd} #{exec_args.join(" ")} (chdir: #{chdir || Dir.current})")

        log_handle : File? = nil
        if tf = tee_file
          dir = Path.new(tf).parent
          Dir.mkdir_p(dir) unless Dir.exists?(dir)
          log_handle = File.open(tf, "a")
        end

        out_io = log_handle ? IO::MultiWriter.new(STDOUT, log_handle) : Process::Redirect::Inherit
        err_io = log_handle ? IO::MultiWriter.new(STDERR, log_handle) : Process::Redirect::Inherit

        status = Process.run(
          command: exec_cmd,
          args: exec_args,
          env: proc_env,
          chdir: chdir,
          input: Process::Redirect::Inherit,
          output: out_io,
          error: err_io
        )
        log_handle.try &.close

        duration_ms = (::Time.instant - start_time).total_milliseconds
        exit_code = status.normal_exit? ? status.exit_code : -1
        Logger.trace("Process", "Completed #{Path.new(command).basename} -> exit #{exit_code} (#{duration_ms.round(1)}ms)")
        status
      end

      # Run a command and capture STDOUT and STDERR as strings
      def self.capture(
        command : String,
        args : Array(String) = [] of String,
        env : Process::Env = nil,
        chdir : String? = nil,
      ) : {status: Process::Status, output: String, error: String}
        actual_args = args.dup
        is_godot = Path.new(command).basename.downcase.starts_with?("godot")
        if is_godot && Logger.verbose? && !actual_args.includes?("--verbose") && !actual_args.includes?("-v")
          actual_args << "--verbose"
        end

        proc_env = Hash(String, String?).new
        env.try &.each { |k, v| proc_env[k] = v }
        if Logger.verbose?
          proc_env["LIBGODOT_VERBOSE"] = "1"
          proc_env["GODOT_VERBOSE"] = "1"
        end

        start_time = ::Time.instant
        Logger.debug("Capturing: #{command} #{actual_args.join(" ")}")
        if Path.new(command).stem.downcase == "adb"
          first_arg = actual_args.first? || ""
          if first_arg != "start-server" && first_arg != "kill-server"
            begin
              Process.run(
                command: command,
                args: ["start-server"],
                env: proc_env,
                chdir: chdir,
                input: Process::Redirect::Close,
                output: Process::Redirect::Close,
                error: Process::Redirect::Close
              )
            rescue
            end
          end
          out_tmp = File.tempfile("lapis_adb_out", ".log")
          err_tmp = File.tempfile("lapis_adb_err", ".log")
          begin
            status = Process.run(
              command: command,
              args: actual_args,
              env: proc_env,
              chdir: chdir,
              input: Process::Redirect::Close,
              output: out_tmp,
              error: err_tmp
            )
            out_tmp.close
            err_tmp.close
            out_str = File.read(out_tmp.path) rescue ""
            err_str = File.read(err_tmp.path) rescue ""
            duration_ms = (::Time.instant - start_time).total_milliseconds
            exit_code = status.normal_exit? ? status.exit_code : -1
            Logger.trace("Process", "Captured #{Path.new(command).basename} -> exit #{exit_code} (#{duration_ms.round(1)}ms)")
            return {status: status, output: out_str, error: err_str}
          ensure
            out_tmp.close rescue nil
            err_tmp.close rescue nil
            File.delete(out_tmp.path) rescue nil
            File.delete(err_tmp.path) rescue nil
          end
        end

        stdout = IO::Memory.new
        stderr = IO::Memory.new
        exec_cmd, exec_args = prepare_invocation(command, actual_args)
        status = Process.run(
          command: exec_cmd,
          args: exec_args,
          env: proc_env,
          chdir: chdir,
          output: stdout,
          error: stderr
        )
        duration_ms = (::Time.instant - start_time).total_milliseconds
        exit_code = status.normal_exit? ? status.exit_code : -1
        Logger.trace("Process", "Captured #{Path.new(command).basename} -> exit #{exit_code} (#{duration_ms.round(1)}ms)")
        {status: status, output: stdout.to_s, error: stderr.to_s}
      end

      # Resolves a Windows executable or `.cmd` / `.bat` / `.ps1` shim (including Scoop shims).
      def self.resolve_windows_command(command : String) : String?
        return nil unless Env.windows?

        if found = find_executable(command)
          return found
        end

        if !command.includes?('/') && !command.includes?('\\') && ENV["LAPIS_STRICT_PATH"]? != "1"
          shim_dirs = [] of Path
          if (scoop_dir = ENV["SCOOP"]?) && !scoop_dir.empty?
            shim_dirs << Path.new(scoop_dir).join("shims")
          end
          if (user_prof = ENV["USERPROFILE"]?) && !user_prof.empty?
            shim_dirs << Path.new(user_prof).join("scoop", "shims")
          end

          exts = Path.new(command).extension.empty? ? [".exe", ".cmd", ".bat", ".ps1"] : [""]
          shim_dirs.each do |dir|
            next unless (Dir.exists?(dir) rescue false)
            exts.each do |ext|
              cand = dir.join("#{command}#{ext}")
              if (File.exists?(cand) && !Dir.exists?(cand) rescue false)
                return cand.expand.to_s
              end
            end
          end
        end

        nil
      end

      # Wraps Windows `.cmd`, `.bat`, and `.ps1` shims so Win32 `CreateProcessW` (`shell: false`) executes them reliably.
      def self.prepare_invocation(command : String, args : Array(String)) : Tuple(String, Array(String))
        return {command, args} unless Env.windows?

        resolved = resolve_windows_command(command) || command
        case Path.new(resolved).extension.downcase
        when ".ps1"
          ps_bin = find_executable("powershell.exe") || "powershell.exe"
          {ps_bin, ["-NoProfile", "-NonInteractive", "-ExecutionPolicy", "Bypass", "-File", resolved] + args}
        when ".cmd", ".bat"
          cmd_bin = (ENV["ComSpec"]?.try { |c| c unless c.empty? }) || find_executable("cmd.exe") || "cmd.exe"
          {cmd_bin, ["/d", "/c", "call", resolved] + args}
        else
          {resolved, args}
        end
      end

      # Find an executable in PATH or check if an absolute/relative path exists and is executable
      def self.find_executable(name : String) : String?
        # If it contains directory separators and exists (or matches a Windows PATHEXT extension)
        if name.includes?('/') || name.includes?('\\')
          if File.exists?(name) && !Dir.exists?(name)
            return File.expand_path(name)
          end
          if Env.windows? && Path.new(name).extension.empty?
            [".exe", ".cmd", ".bat", ".ps1"].each do |ext|
              cand = "#{name}#{ext}"
              if File.exists?(cand) && !Dir.exists?(cand)
                return File.expand_path(cand)
              end
            end
          end
          return nil
        end

        exts = Env.windows? ? (Path.new(name).extension.empty? ? [".exe", ".cmd", ".bat", ".ps1", ""] : [""]) : [""]
        paths = (ENV["PATH"]? || "").split(Env.path_sep)

        paths.each do |raw_p|
          p = raw_p.strip.gsub(/^"|"$/, "")
          next if p.empty?
          exts.each do |ext|
            candidate = Path.new(p).join("#{name}#{ext}")
            if (File.exists?(candidate) && !Dir.exists?(candidate) rescue false)
              return candidate.expand.to_s
            end
          end
        end

        nil
      end
    end
  end
end
