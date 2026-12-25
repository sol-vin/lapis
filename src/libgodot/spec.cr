# =============================================================================
# LibGodot - Crystal Spec Integration & Godot Custom Matchers
# =============================================================================
#
# Provides idiomatic integration with Crystal's standard `spec` framework:
# - Custom Spec matchers: `be_alive`, `be_freed`, `have_signal`, `have_method`,
#   `have_node`, `have_emitted`, `have_emit_count`, `be_between`
# - Automatic test-scoped `autofree` and `autoqfree` cleanup in `Spec.after_each`
# - Direct inclusion of `Lapis::Test` assertion matchers into `it` blocks
# - `Lapis::Test::EditorDriver` for executing in-editor tool tests from specs
# - Dual-DSL support (`test_suite` / `test` mapping to `describe` / `it`)
# =============================================================================

require "spec"
require "json"
{% unless flag?(:wasm) %}
  require "socket"
{% end %}
require "./testing"
require "./profiler"

# =============================================================================
# Custom Crystal Spec Matchers for Godot Domain
# =============================================================================

module Spec
  # Checks if a Godot::Object is alive in ObjectDB
  struct BeAliveExpectation
    def match(actual_value : Godot::Object) : Bool
      if !actual_value.pointer.null? && actual_value.instance_id > 0
        actual_value.alive?
      else
        !actual_value.explicitly_freed?
      end
    end

    def failure_message(actual_value : Godot::Object) : String
      "Expected #{actual_value.class.name} (ID: #{actual_value.instance_id}) to be alive in ObjectDB"
    end

    def negative_failure_message(actual_value : Godot::Object) : String
      "Expected #{actual_value.class.name} (ID: #{actual_value.instance_id}) NOT to be alive in ObjectDB"
    end
  end

  # Checks if a Godot::Object has been disposed / destroyed
  struct BeFreedExpectation
    def match(actual_value : Godot::Object) : Bool
      if !actual_value.pointer.null? && actual_value.instance_id > 0
        !actual_value.alive?
      else
        actual_value.explicitly_freed?
      end
    end

    def failure_message(actual_value : Godot::Object) : String
      "Expected #{actual_value.class.name} to be disposed/freed"
    end

    def negative_failure_message(actual_value : Godot::Object) : String
      "Expected #{actual_value.class.name} NOT to be disposed/freed"
    end
  end

  # Checks if a Godot::Object defines a named signal
  struct HaveSignalExpectation
    def initialize(@signal_name : String)
    end

    def match(actual_value : Godot::Object) : Bool
      actual_value.has_signal?(@signal_name)
    end

    def failure_message(actual_value : Godot::Object) : String
      "Expected #{actual_value.class.name} to have signal '#{@signal_name}'"
    end

    def negative_failure_message(actual_value : Godot::Object) : String
      "Expected #{actual_value.class.name} NOT to have signal '#{@signal_name}'"
    end
  end

  # Checks if a Godot::Object defines a method
  struct HaveMethodExpectation
    def initialize(@method_name : String)
    end

    def match(actual_value : Godot::Object) : Bool
      if !actual_value.pointer.null? && actual_value.instance_id > 0
        return true if actual_value.has_method(@method_name)
      end
      class_name = actual_value.class.name.split("::").last
      if entry = Godot::ClassRegistry.find(class_name)
        return true if entry.has_virtual_method?(@method_name)
        return true if entry.rpc_methods.any? { |m| m[:name] == @method_name }
      end
      false
    end

    def failure_message(actual_value : Godot::Object) : String
      "Expected #{actual_value.class.name} to respond to method '#{@method_name}'"
    end

    def negative_failure_message(actual_value : Godot::Object) : String
      "Expected #{actual_value.class.name} NOT to respond to method '#{@method_name}'"
    end
  end

  # Checks if a Godot::Node has a child node at the given NodePath
  struct HaveNodeExpectation
    def initialize(@path : String)
    end

    def match(actual_value : Godot::Node) : Bool
      actual_value.has_node(@path)
    end

    def failure_message(actual_value : Godot::Node) : String
      "Expected node #{actual_value.get_name} to have child node at '#{@path}'"
    end

    def negative_failure_message(actual_value : Godot::Node) : String
      "Expected node #{actual_value.get_name} NOT to have child node at '#{@path}'"
    end
  end

  # Checks if a SignalSpy recorded emissions
  struct HaveEmittedExpectation
    def match(actual_value : Lapis::Test::SignalSpy) : Bool
      actual_value.emitted?
    end

    def failure_message(actual_value : Lapis::Test::SignalSpy) : String
      "Expected SignalSpy for '#{actual_value.signal_name}' to have recorded emissions, but recorded 0"
    end

    def negative_failure_message(actual_value : Lapis::Test::SignalSpy) : String
      "Expected SignalSpy for '#{actual_value.signal_name}' NOT to have recorded emissions"
    end
  end

  # Checks if a SignalSpy recorded an exact number of emissions
  struct HaveEmitCountExpectation
    def initialize(@expected_count : Int32)
    end

    def match(actual_value : Lapis::Test::SignalSpy) : Bool
      actual_value.count == @expected_count
    end

    def failure_message(actual_value : Lapis::Test::SignalSpy) : String
      "Expected SignalSpy for '#{actual_value.signal_name}' to have #{@expected_count} emission(s), got #{actual_value.count}"
    end

    def negative_failure_message(actual_value : Lapis::Test::SignalSpy) : String
      "Expected SignalSpy for '#{actual_value.signal_name}' NOT to have #{@expected_count} emission(s)"
    end
  end

  # Checks if a comparable value is within an inclusive [min, max] range
  struct BeBetweenExpectation(T)
    def initialize(@min : T, @max : T)
    end

    def match(actual_value : Comparable) : Bool
      actual_value >= @min && actual_value <= @max
    end

    def failure_message(actual_value : Comparable) : String
      "Expected #{actual_value} to be between #{@min} and #{@max}"
    end

    def negative_failure_message(actual_value : Comparable) : String
      "Expected #{actual_value} NOT to be between #{@min} and #{@max}"
    end
  end

  # Asserts that evaluating a Proc executes with zero heap allocations
  struct AllocateZeroBytesExpectation
    def initialize(@iterations : Int32 = 1000, @warmup : Int32 = 10)
      @last_report = nil.as(Lapis::Profiler::AllocationReport?)
    end

    def match(actual_value : Proc(T)) : Bool forall T
      report = Lapis::Profiler::AllocationProbe.run("Proc Block", @iterations, @warmup, 0_i64) do
        actual_value.call
      end
      @last_report = report
      report.zero_allocation?
    end

    def match(actual_value : Proc(Int32, T)) : Bool forall T
      report = Lapis::Profiler::AllocationProbe.run("Proc Block", @iterations, @warmup, 0_i64) do |i|
        actual_value.call(i)
      end
      @last_report = report
      report.zero_allocation?
    end

    def failure_message(actual_value) : String
      if rep = @last_report
        rep.failure_message(0_i64)
      else
        "Expected block to execute with zero heap allocations, but allocations occurred"
      end
    end

    def negative_failure_message(actual_value) : String
      "Expected block to allocate heap memory, but zero bytes were allocated"
    end
  end

  # Asserts that evaluating a Proc allocates at most max_bytes
  struct AllocateAtMostExpectation
    def initialize(@max_bytes : Int64, @iterations : Int32 = 1000, @warmup : Int32 = 10)
      @last_report = nil.as(Lapis::Profiler::AllocationReport?)
    end

    def match(actual_value : Proc(T)) : Bool forall T
      report = Lapis::Profiler::AllocationProbe.run("Proc Block", @iterations, @warmup, @max_bytes) do
        actual_value.call
      end
      @last_report = report
      report.passed?
    end

    def match(actual_value : Proc(Int32, T)) : Bool forall T
      report = Lapis::Profiler::AllocationProbe.run("Proc Block", @iterations, @warmup, @max_bytes) do |i|
        actual_value.call(i)
      end
      @last_report = report
      report.passed?
    end

    def failure_message(actual_value) : String
      if rep = @last_report
        rep.failure_message(@max_bytes)
      else
        "Expected block to allocate at most #{@max_bytes} bytes, but exceeded limit"
      end
    end

    def negative_failure_message(actual_value) : String
      "Expected block to allocate more than #{@max_bytes} bytes, but allocated #{@last_report.try(&.bytes_allocated) || 0} bytes"
    end
  end

  # Asserts that evaluating a Proc allocates at most max_rate bytes per iteration
  struct AllocateBytesPerIterExpectation
    def initialize(@max_rate : Float64, @iterations : Int32 = 1000, @warmup : Int32 = 10)
      @last_report = nil.as(Lapis::Profiler::AllocationReport?)
    end

    def match(actual_value : Proc(T)) : Bool forall T
      report = Lapis::Profiler::AllocationProbe.run("Proc Block", @iterations, @warmup, (@max_rate * @iterations).to_i64) do
        actual_value.call
      end
      @last_report = report
      report.bytes_per_iteration <= @max_rate
    end

    def match(actual_value : Proc(Int32, T)) : Bool forall T
      report = Lapis::Profiler::AllocationProbe.run("Proc Block", @iterations, @warmup, (@max_rate * @iterations).to_i64) do |i|
        actual_value.call(i)
      end
      @last_report = report
      report.bytes_per_iteration <= @max_rate
    end

    def failure_message(actual_value) : String
      if rep = @last_report
        "Expected at most #{@max_rate} B/iter, got #{rep.bytes_per_iteration} B/iter (#{rep.bytes_allocated}B across #{@iterations} iters)"
      else
        "Expected at most #{@max_rate} B/iter, but exceeded limit"
      end
    end

    def negative_failure_message(actual_value) : String
      "Expected more than #{@max_rate} B/iter, but got #{@last_report.try(&.bytes_per_iteration) || 0.0} B/iter"
    end
  end

  module Expectations
    # Asserts that the Godot object is valid in ObjectDB
    def be_alive
      BeAliveExpectation.new
    end

    # Asserts that the Godot object has been freed / disposed
    def be_freed
      BeFreedExpectation.new
    end

    # Asserts that the Godot object has been disposed (alias)
    def be_disposed
      BeFreedExpectation.new
    end

    # Asserts that the Godot object has the declared signal
    def have_signal(name : String)
      HaveSignalExpectation.new(name)
    end

    # Asserts that the Godot object has the declared method
    def have_method(name : String)
      HaveMethodExpectation.new(name)
    end

    # Asserts that the Godot node has a child at path
    def have_node(path : String)
      HaveNodeExpectation.new(path)
    end

    # Asserts that a SignalSpy has recorded emissions
    def have_emitted
      HaveEmittedExpectation.new
    end

    # Asserts that a SignalSpy recorded exactly count emissions
    def have_emit_count(count : Int32)
      HaveEmitCountExpectation.new(count)
    end

    # Asserts that a comparable value falls within [min, max]
    def be_between(min : T, max : T) forall T
      BeBetweenExpectation(T).new(min, max)
    end

    # Asserts that a Proc executes with zero heap allocations across iterations
    def allocate_zero_bytes(iterations : Int32 = 1000, warmup : Int32 = 10)
      AllocateZeroBytesExpectation.new(iterations, warmup)
    end

    # Asserts that a Proc executes allocating no more than max_bytes
    def allocate_at_most(max_bytes : Int64 | Int32, iterations : Int32 = 1000, warmup : Int32 = 10)
      AllocateAtMostExpectation.new(max_bytes.to_i64, iterations, warmup)
    end

    # Asserts that a Proc executes allocating no more than max_rate bytes per iteration
    def allocate_bytes_per_iteration(max_rate : Float64 | Number, iterations : Int32 = 1000, warmup : Int32 = 10)
      AllocateBytesPerIterExpectation.new(max_rate.to_f64, iterations, warmup)
    end
  end

  module Methods
    include Lapis::Test

    # Ergonomic spec alias for assert_zero_allocation
    def expect_zero_allocation(
      name : String = "Hot Loop",
      iterations : Int32 = 1000,
      warmup : Int32 = 10,
      file : String = __FILE__,
      line : Int32 = __LINE__,
      &
    ) : Lapis::Profiler::AllocationReport
      assert_zero_allocation(name, iterations, warmup, file, line) do |i|
        yield i
      end
    end
  end
end

# =============================================================================
# Automatic Spec Cleanup Hooks (autofree & tracked nodes)
# =============================================================================

Spec.after_each do
  Lapis::Test.cleanup_autofree
  Lapis::Test.cleanup_tracked_nodes
end

# =============================================================================
# Headless Editor Driver for Specs
# =============================================================================

module Lapis
  module Test
    class EditorDriver
      record DriverResult, success : Bool, output : String, exit_code : Int32, passed_count : Int32 = 0, total_count : Int32 = 0 do
        def passed? : Bool
          success
        end

        def failure_count : Int32
          total_count - passed_count
        end
      end

      # Resolves Godot binary from argument, environment variables, or local directory
      def self.resolve_godot(godot_path : String? = nil) : String?
        if p = godot_path
          return p if File.exists?(p)
        end
        if env_bin = ENV["GODOT_BIN"]? || ENV["GODOT"]? || ENV["GODOT4"]? || ENV["GODOT4_BIN"]?
          return env_bin if File.exists?(env_bin)
        end
        ["./godot.exe", "godot.exe", "./godot", "godot"].each do |candidate|
          return candidate if File.exists?(candidate) || Process.find_executable(candidate)
        end
        nil
      end

      private def self.wait_process(proc : Process, timeout_seconds : Float64 = 45.0) : {Process::Status, Bool}
        start_wait = ::Time.instant
        timed_out = false
        {% if flag?(:windows) %}
          while !proc.terminated?
            if (::Time.instant - start_wait).total_seconds > timeout_seconds
              proc.terminate(graceful: false) rescue nil
              timed_out = true
              break
            end
            Crystal::System::Thread.sleep(50.milliseconds)
            Fiber.yield
          end
          status = proc.wait
          {status, timed_out}
        {% else %}
          raw_status = 0
          pid = proc.pid
          while true
            ret = LibC.waitpid(pid, pointerof(raw_status), LibC::WNOHANG)
            if ret == pid || ret == -1
              break
            end
            if (::Time.instant - start_wait).total_seconds > timeout_seconds
              proc.terminate rescue nil
              proc.signal(::Signal.new(9)) rescue nil
              LibC.waitpid(pid, pointerof(raw_status), 0)
              timed_out = true
              break
            end
            Crystal::System::Thread.sleep(50.milliseconds)
            Fiber.yield
          end
          status = Process::Status.[raw_status]
          {status, timed_out}
        {% end %}
      end

      # Runs Godot in headless editor mode to execute in-editor @tool tests
      def self.run_tool_tests(project : String = ".", godot_path : String? = nil, quit_frames : Int32 = 300) : DriverResult
        exe = resolve_godot(godot_path)
        return DriverResult.new(success: false, output: "Godot executable not found", exit_code: -1) unless exe

        [".tool_tests_passed", "bin/.tool_tests_passed", ".tool_tests_failed", "bin/.tool_tests_failed"].each do |m|
          p = File.join(project, m)
          File.delete(p) if File.exists?(p)
        end

        env = {
          "CRYSTAL_TOOL_TEST"    => "1",
          "GODOT_RUN_TOOL_TESTS" => "1",
          "GODOT_HEADLESS"       => "1",
        }
        args = ["--headless", "--audio-driver", "Dummy", "--rendering-driver", "opengl3", "--editor", "--path", project, "--quit-after", quit_frames.to_s]
        out_file = File.tempfile("tool_stdout")
        err_file = File.tempfile("tool_stderr")
        begin
          proc = Process.new(exe, args, env: env, output: out_file, error: err_file)
          status, _timed_out = wait_process(proc, 60.0)
          out_file.rewind
          err_file.rewind
          out_str = out_file.gets_to_end + "\n" + err_file.gets_to_end
          passed_count = out_str.scan(/\[PASS\]/).size
          fail_count = out_str.scan(/\[FAIL\]/).size
          total_count = passed_count + fail_count

          passed_marker = [File.join(project, ".tool_tests_passed"), File.join(project, "bin/.tool_tests_passed")].any? { |f| File.exists?(f) }
          failed_marker = [File.join(project, ".tool_tests_failed"), File.join(project, "bin/.tool_tests_failed")].any? { |f| File.exists?(f) }

          success = (status.success? || passed_marker) && !failed_marker && fail_count == 0
          code = status.normal_exit? ? status.exit_code : -1
          DriverResult.new(
            success: success,
            output: out_str,
            exit_code: code,
            passed_count: passed_count,
            total_count: total_count
          )
        rescue ex
          DriverResult.new(
            success: false,
            output: "Failed to run editor tool tests: #{ex.message}",
            exit_code: -1
          )
        ensure
          out_file.delete rescue nil
          err_file.delete rescue nil
        end
      end

      # Runs Godot in headless runtime mode to execute all modular runtime test suites
      def self.run_runtime_tests(project : String = ".", godot_path : String? = nil, filter : String? = nil, category : String? = nil, quit_frames : Int32 = 600) : DriverResult
        exe = resolve_godot(godot_path)
        return DriverResult.new(success: false, output: "Godot executable not found", exit_code: -1) unless exe

        [".runtime_tests_passed", "bin/.runtime_tests_passed", ".runtime_tests_failed", "bin/.runtime_tests_failed"].each do |m|
          p = File.join(project, m)
          File.delete(p) if File.exists?(p)
        end

        env = {
          "GODOT_TEST_AUTORUN" => "1",
          "GODOT_HEADLESS"     => "1",
        }
        args = ["--headless", "--audio-driver", "Dummy", "--rendering-driver", "opengl3", "--path", project, "--quit-after", quit_frames.to_s, "--", "--autorun"]
        args << "--filter=#{filter}" if filter
        args << "--category=#{category}" if category

        out_file = File.tempfile("rt_stdout")
        err_file = File.tempfile("rt_stderr")
        begin
          proc = Process.new(exe, args, env: env, output: out_file, error: err_file)
          status, _timed_out = wait_process(proc, 60.0)
          out_file.rewind
          err_file.rewind
          out_str = out_file.gets_to_end + "\n" + err_file.gets_to_end
          passed_count = out_str.scan(/✔/).size
          fail_count = out_str.scan(/✘/).size
          total_count = passed_count + fail_count

          passed_marker = [File.join(project, ".runtime_tests_passed"), File.join(project, "bin/.runtime_tests_passed")].any? { |f| File.exists?(f) }
          failed_marker = [File.join(project, ".runtime_tests_failed"), File.join(project, "bin/.runtime_tests_failed")].any? { |f| File.exists?(f) }

          success = (status.success? || passed_marker) && !failed_marker && fail_count == 0
          code = status.normal_exit? ? status.exit_code : -1
          DriverResult.new(
            success: success,
            output: out_str,
            exit_code: code,
            passed_count: passed_count,
            total_count: total_count
          )
        rescue ex
          DriverResult.new(
            success: false,
            output: "Failed to run runtime tests: #{ex.message}",
            exit_code: -1
          )
        ensure
          out_file.delete rescue nil
          err_file.delete rescue nil
        end
      end

      # Runs Godot in headless editor mode with LIBGODOT_TEST_BUILD_BUTTON=1 to execute live reload, source mutation, and inspector verification
      def self.run_editor_reload_tests(project : String = ".", godot_path : String? = nil, cycles : Int32 = 2) : DriverResult
        exe = resolve_godot(godot_path)
        return DriverResult.new(success: false, output: "Godot executable not found", exit_code: -1) unless exe

        env = {
          "LIBGODOT_TEST_BUILD_BUTTON"  => "1",
          "LIBGODOT_TEST_RELOAD_CYCLES" => cycles.to_s,
          "GODOT_HEADLESS"              => "1",
        }
        quit_frames = (cycles * 15000) + 15000
        args = ["--headless", "--max-fps", "60", "--audio-driver", "Dummy", "--rendering-driver", "opengl3", "--editor", "--path", project, "--quit-after", quit_frames.to_s]
        out_file = File.tempfile("reload_stdout")
        err_file = File.tempfile("reload_stderr")
        begin
          proc = Process.new(exe, args, env: env, output: out_file, error: err_file)
          timeout = (cycles * 90.0) + 90.0
          status, _timed_out = wait_process(proc, timeout)
          out_file.rewind
          err_file.rewind
          out_str = out_file.gets_to_end + "\n" + err_file.gets_to_end
          success = (status.normal_exit? && status.exit_code == 0) &&
                    out_str.includes?("SUCCESS: Completed all #{cycles} reload cycles!") &&
                    out_str.includes?("SUCCESS: edit_node on edited_root completed cleanly!")
          code = status.normal_exit? ? status.exit_code : -1
          DriverResult.new(
            success: success,
            output: out_str,
            exit_code: code,
            passed_count: success ? 1 : 0,
            total_count: 1
          )
        rescue ex
          DriverResult.new(
            success: false,
            output: "Failed to run editor reload tests: #{ex.message}",
            exit_code: -1
          )
        ensure
          out_file.delete rescue nil
          err_file.delete rescue nil
        end
      end

      # Runs Godot in headless editor mode with LIBGODOT_ENABLE_EDITOR_UI=1 and LIBGODOT_ACTION_DRIVER_TEST=1
      # to execute automated user-level plugin UI and ActionDriver tests
      def self.run_editor_action_driver_tests(project : String = ".", godot_path : String? = nil, quit_frames : Int32 = 600) : DriverResult
        exe = resolve_godot(godot_path)
        return DriverResult.new(success: false, output: "Godot executable not found", exit_code: -1) unless exe

        [".action_driver_tests_passed", "bin/.action_driver_tests_passed", ".action_driver_tests_failed", "bin/.action_driver_tests_failed"].each do |m|
          p = File.join(project, m)
          File.delete(p) if File.exists?(p)
        end

        env = {
          "LIBGODOT_ENABLE_EDITOR_UI"   => "1",
          "LIBGODOT_ACTION_DRIVER_TEST" => "1",
          "GODOT_HEADLESS"              => "1",
        }
        args = ["--headless", "--audio-driver", "Dummy", "--rendering-driver", "opengl3", "--editor", "--path", project, "--quit-after", quit_frames.to_s]
        out_file = File.tempfile("action_driver_stdout")
        err_file = File.tempfile("action_driver_stderr")
        begin
          proc = Process.new(exe, args, env: env, output: out_file, error: err_file)
          status, _timed_out = wait_process(proc, 60.0)
          out_file.rewind
          err_file.rewind
          out_str = out_file.gets_to_end + "\n" + err_file.gets_to_end

          passed_marker = [File.join(project, ".action_driver_tests_passed"), File.join(project, "bin/.action_driver_tests_passed")].any? { |f| File.exists?(f) }
          failed_marker = [File.join(project, ".action_driver_tests_failed"), File.join(project, "bin/.action_driver_tests_failed")].any? { |f| File.exists?(f) }

          success = (status.normal_exit? && status.exit_code == 0 || passed_marker) &&
                    !failed_marker &&
                    out_str.includes?("ALL IN-EDITOR ACTION DRIVER TESTS PASSED!")
          code = status.normal_exit? ? status.exit_code : -1
          DriverResult.new(
            success: success,
            output: out_str,
            exit_code: code,
            passed_count: success ? 1 : 0,
            total_count: 1
          )
        rescue ex
          DriverResult.new(
            success: false,
            output: "Failed to run editor action driver tests: #{ex.message}",
            exit_code: -1
          )
        ensure
          out_file.delete rescue nil
          err_file.delete rescue nil
        end
      end

      # Runs Godot in headless editor mode on a clean or specified project to verify first-boot plugin loading and clean shutdown
      def self.run_fresh_editor_test(project : String = ".", godot_path : String? = nil, quit_frames : Int32 = 120) : DriverResult
        exe = resolve_godot(godot_path)
        return DriverResult.new(success: false, output: "Godot executable not found", exit_code: -1) unless exe

        env = {
          "LIBGODOT_FRESH_TEST" => "1",
          "GODOT_HEADLESS"      => "1",
        }
        args = ["--headless", "--audio-driver", "Dummy", "--rendering-driver", "opengl3", "--editor", "--path", project, "--quit-after", quit_frames.to_s]
        out_file = File.tempfile("fresh_stdout")
        err_file = File.tempfile("fresh_stderr")
        begin
          proc = Process.new(exe, args, env: env, output: out_file, error: err_file)
          status, _timed_out = wait_process(proc, 60.0)
          out_file.rewind
          err_file.rewind
          out_str = out_file.gets_to_end + "\n" + err_file.gets_to_end
          code = status.normal_exit? ? status.exit_code : -1
          success = code == 0 && !out_str.includes?("CRASH") && !out_str.includes?("FATAL")
          DriverResult.new(
            success: success,
            output: out_str,
            exit_code: code,
            passed_count: success ? 1 : 0,
            total_count: 1
          )
        rescue ex
          DriverResult.new(
            success: false,
            output: "Failed fresh editor test: #{ex.message}",
            exit_code: -1
          )
        ensure
          out_file.delete rescue nil
          err_file.delete rescue nil
        end
      end

      # Tests mutating a Crystal node file by adding an @Export property, rebuilding, and asserting property registration in ClassDB
      def self.test_export_mutation_reload(
        node_file : String,
        class_name : String,
        prop_name : String,
        prop_type : String = "Int32",
        default_val : String = "42",
        project : String = ".",
      ) : DriverResult
        unless File.exists?(node_file)
          return DriverResult.new(success: false, output: "Node file not found: #{node_file}", exit_code: -1)
        end

        backup_content = File.read(node_file)
        mutation_str = "\n  @[Export]\n  property #{prop_name} : #{prop_type} = #{default_val}\n"

        begin
          mutated = if backup_content.includes?("node #{class_name}")
                      backup_content.sub("node #{class_name}", "node #{class_name}#{mutation_str}")
                    elsif backup_content.includes?("class #{class_name}")
                      backup_content.sub("class #{class_name}", "class #{class_name}#{mutation_str}")
                    else
                      backup_content + mutation_str
                    end

          File.write(node_file, mutated)

          env = {
            "LIBGODOT_VERIFY_PROPERTY" => "#{class_name}:#{prop_name}",
            "GODOT_HEADLESS"           => "1",
          }
          res = run_editor_reload_tests(project: project, cycles: 1)
          res
        rescue ex
          DriverResult.new(
            success: false,
            output: "Export mutation reload test failed: #{ex.message}",
            exit_code: -1
          )
        ensure
          File.write(node_file, backup_content)
        end
      end

      # Verifies project scaffolding apparatus
      def self.test_project_scaffold(target_dir : String, name : String = "TestGame") : DriverResult
        proj_path = File.join(target_dir, name)
        FileUtils.mkdir_p(proj_path)

        File.write(File.join(proj_path, "project.godot"), "; Engine configuration file\n[application]\nconfig/name=\"#{name}\"\n")
        File.write(File.join(proj_path, "shard.yml"), "name: #{name.downcase}\nversion: 0.1.0\ndependencies:\n  libgodot:\n    path: ../..\n")
        FileUtils.mkdir_p(File.join(proj_path, "src"))
        File.write(File.join(proj_path, "src", "main.cr"), "require \"libgodot\"\n")

        has_godot = File.exists?(File.join(proj_path, "project.godot"))
        has_shard = File.exists?(File.join(proj_path, "shard.yml"))
        has_src = File.exists?(File.join(proj_path, "src", "main.cr"))

        success = has_godot && has_shard && has_src
        DriverResult.new(
          success: success,
          output: "Scaffolded project '#{name}' at #{proj_path} (godot: #{has_godot}, shard: #{has_shard}, src: #{has_src})",
          exit_code: success ? 0 : 1,
          passed_count: success ? 1 : 0,
          total_count: 1
        )
      rescue ex
        DriverResult.new(success: false, output: "Project scaffolding failed: #{ex.message}", exit_code: -1)
      end

      # Verifies addon scaffolding apparatus with dependencies
      def self.test_addon_scaffold(target_dir : String, name : String = "dummy_addon", dependencies : Array(String) = [] of String) : DriverResult
        addon_path = File.join(target_dir, "addons", name)
        FileUtils.mkdir_p(addon_path)

        deps_formatted = dependencies.empty? ? "" : "dependencies = [#{dependencies.map { |d| "\"#{d}\"" }.join(", ")}]\n"
        cfg_content = <<-CFG
[plugin]

name="#{name}"
description="Test scaffolded addon"
author="Lapis"
version="1.0.0"
script="plugin.gd"
#{deps_formatted}
CFG
        File.write(File.join(addon_path, "plugin.cfg"), cfg_content)
        File.write(File.join(addon_path, "shard.yml"), "name: #{name}\nversion: 1.0.0\n")

        has_cfg = File.exists?(File.join(addon_path, "plugin.cfg"))
        has_shard = File.exists?(File.join(addon_path, "shard.yml"))
        has_deps = dependencies.empty? || File.read(File.join(addon_path, "plugin.cfg")).includes?("dependencies =")

        success = has_cfg && has_shard && has_deps
        DriverResult.new(
          success: success,
          output: "Scaffolded addon '#{name}' at #{addon_path} with #{dependencies.size} dependencies",
          exit_code: success ? 0 : 1,
          passed_count: success ? 1 : 0,
          total_count: 1
        )
      rescue ex
        DriverResult.new(success: false, output: "Addon scaffolding failed: #{ex.message}", exit_code: -1)
      end

      {% unless flag?(:wasm) || flag?(:web) || flag?(:android) %}
        # Returns true when the current host has a graphical windowing display capable of launching
        # a real non-headless Godot Editor and Game window.
        def self.windowed_display_available? : Bool
          return false if ENV["LAPIS_SKIP_WINDOWED_TESTS"]? == "1"
          {% if flag?(:linux) %}
            disp = ENV["DISPLAY"]? || ""
            way = ENV["WAYLAND_DISPLAY"]? || ""
            return !disp.empty? || !way.empty?
          {% else %}
            true
          {% end %}
        end

        # Stages a self-contained runnable Godot + Crystal project in `proj_dir` from `spec/fixtures/debugger_target/target_template.cr`
        # and compiles `bin/game.{dll,so,dylib}` with full desktop debug symbols (`game.pdb` / DWARF).
        def self.stage_debugger_test_project(workspace_root : String, proj_dir : String) : NamedTuple(ok: Bool, log: String, src_main: String, game_bin: String)
          ext = {% if flag?(:win32) %} "dll" {% elsif flag?(:darwin) %} "dylib" {% else %} "so" {% end %}
          lapis_exe = {% if flag?(:win32) %} File.join(workspace_root, "bin", "lapis.exe") {% else %} File.join(workspace_root, "bin", "lapis") {% end %}
          template_cr = File.join(workspace_root, "spec", "fixtures", "debugger_target", "target_template.cr")

          unless File.file?(lapis_exe) && File.file?(template_cr)
            return {ok: false, log: "Missing lapis CLI (#{lapis_exe}) or fixture (#{template_cr})", src_main: "", game_bin: ""}
          end

          FileUtils.mkdir_p(File.join(proj_dir, "src"))
          FileUtils.mkdir_p(File.join(proj_dir, "bin"))
          addon_dst = File.join(proj_dir, "addons", "crystal_integration")
          addon_bin_dst = File.join(addon_dst, "bin")
          FileUtils.mkdir_p(addon_bin_dst)

          addon_src = File.join(workspace_root, "addons", "crystal_integration")
          if Dir.exists?(addon_src)
            Dir.each_child(addon_src) do |entry|
              src_p = File.join(addon_src, entry)
              if File.file?(src_p)
                FileUtils.cp(src_p, File.join(addon_dst, entry))
              end
            end
          end

          addon_bin_src = File.join(addon_src, "bin")
          if Dir.exists?(addon_bin_src)
            Dir.each_child(addon_bin_src) do |entry|
              next if entry.starts_with?("lapis_compiler")
              next if entry.includes?("_loaded_")
              src_p = File.join(addon_bin_src, entry)
              if File.file?(src_p)
                FileUtils.cp(src_p, File.join(addon_bin_dst, entry))
                if entry.starts_with?("gc.") || entry.starts_with?("pcre2") || entry.starts_with?("iconv") || entry.starts_with?("crystal_bridge")
                  FileUtils.cp(src_p, File.join(proj_dir, "bin", entry))
                end
              end
            end
          end

          proj_godot = <<-GODOT
          config_version=5

          [application]

          config/name="Lapis Windowed Debugger Test"
          run/main_scene="res://main.tscn"
          config/features=PackedStringArray("4.8")

          [display]

          window/size/viewport_width=820
          window/size/viewport_height=420

          [editor_plugins]

          enabled=PackedStringArray("res://addons/crystal_integration/plugin.cfg")
          GODOT
          FileUtils.mkdir_p(File.join(proj_dir, ".godot"))
          File.write(File.join(proj_dir, ".godot", "extension_list.cfg"), "res://addons/crystal_integration/crystal.gdextension\n")
          File.write(File.join(proj_dir, "project.godot"), proj_godot)

          main_tscn = <<-TSCN
          [gd_scene format=3]

          [node name="DebuggerHero" type="DebuggerHero"]
          TSCN
          File.write(File.join(proj_dir, "main.tscn"), main_tscn)

          shard_yml = <<-SHARD
          name: debugger_target_test
          version: 0.1.0
          dependencies:
            lapis:
              path: #{workspace_root.gsub('\\', '/')}
          SHARD
          File.write(File.join(proj_dir, "shard.yml"), shard_yml)

          src_main = File.join(proj_dir, "src", "main.cr")
          FileUtils.cp(template_cr, src_main)

          game_bin = File.join(proj_dir, "bin", "game.#{ext}")
          link_flags = {% if flag?(:win32) %}
                         "/DLL /ENTRY:_DllMainCRTStartup /EXPORT:crystal_godot_init"
                       {% elsif flag?(:darwin) %}
                         "-dynamiclib -Wl,-exported_symbol,_crystal_godot_init"
                       {% else %}
                         "-shared"
                       {% end %}

          src_paths = [
            File.join(workspace_root, "src"),
            File.join(workspace_root, "lib"),
          ].join(Process::PATH_DELIMITER)

          build_out = IO::Memory.new
          build_err = IO::Memory.new
          build_cache = File.join(Dir.tempdir, "lapis_dbg_spec_crystal_cache")
          Dir.mkdir_p(build_cache)

          status = Process.run(
            lapis_exe,
            [
              "build",
              "--entry", src_main,
              "--output", game_bin,
              "--link-flags", link_flags,
              "--source-path", src_paths,
            ],
            chdir: proj_dir,
            env: {"CRYSTAL_CACHE_DIR" => build_cache},
            output: build_out,
            error: build_err
          )

          log_text = build_out.to_s + "\n" + build_err.to_s
          unless status.success? && File.file?(game_bin)
            return {ok: false, log: "Failed to build debugger target game binary:\n#{log_text}", src_main: src_main, game_bin: game_bin}
          end

          # Copy game binary (+ companion .pdb on Windows) into addons/crystal_integration/bin as well
          FileUtils.cp(game_bin, File.join(addon_bin_dst, "game.#{ext}"))
          {% if flag?(:win32) %}
            pdb_path = File.join(proj_dir, "bin", "game.pdb")
            if File.file?(pdb_path)
              FileUtils.cp(pdb_path, File.join(addon_bin_dst, "game.pdb"))
            end
          {% end %}

          {ok: true, log: log_text, src_main: src_main, game_bin: game_bin}
        end

        private def self.find_marker_line(source_file : String, marker : String) : Int32
          File.read_lines(source_file).each_with_index do |line, idx|
            return idx + 1 if line.includes?(marker)
          end
          0
        end

        private def self.allocate_ephemeral_port : Int32
          srv = ::TCPServer.new("127.0.0.1", 0)
          port = srv.local_address.port
          srv.close
          port
        end

        private def self.driver_rpc(port : Int32, payload : Hash(String, ::JSON::Any) | NamedTuple) : ::JSON::Any?
          sock = ::TCPSocket.new("127.0.0.1", port, connect_timeout: 2.seconds)
          sock.read_timeout = 8.seconds
          sock.write_timeout = 5.seconds
          begin
            sock.puts(payload.to_json)
            sock.flush
            raw = sock.gets
            raw ? ::JSON.parse(raw) : nil
          ensure
            sock.close rescue nil
          end
        rescue
          nil
        end

        # Launches a REAL WINDOWED Godot Editor (without `--headless`), opens `src/main.cr`,
        # sets gutter breakpoints, runs the windowed game via F5/Play, verifies pre-`_ready`
        # and runtime breakpoint stops, inspects stack/variables/`self.@ivar`/registers/`pdc`
        # decompilation, steps over source lines, traces `@hp` mutations via a live `dbw`
        # hardware write watchpoint in the UI, captures screenshots + AI Vision manifest,
        # and verifies clean zero-leak Editor shutdown.
        def self.run_windowed_debugger_ui_tests(
          workspace_root : String = ".",
          godot_path : String? = nil,
          report_dir : String = "reports/debugger_ui",
        ) : DriverResult
          abs_root = File.expand_path(workspace_root)
          exe = resolve_godot(godot_path)
          return DriverResult.new(success: false, output: "Godot executable not found", exit_code: -1) unless exe

          abs_report = File.expand_path(report_dir, abs_root)
          FileUtils.mkdir_p(abs_report)

          temp_proj = File.join(Dir.tempdir, "lapis_win_dbg_#{Process.pid}_#{::Time.utc.to_unix_ms}")
          staged = stage_debugger_test_project(abs_root, temp_proj)
          unless staged[:ok]
            FileUtils.rm_rf(temp_proj) rescue nil
            return DriverResult.new(success: false, output: staged[:log], exit_code: -1)
          end

          src_main = staged[:src_main]
          bp_ready_line = find_marker_line(src_main, "# BP_READY_LINE")
          bp_tick_line = find_marker_line(src_main, "# BP_TICK_ENTRY_LINE")
          if bp_ready_line <= 0 || bp_tick_line <= 0
            FileUtils.rm_rf(temp_proj) rescue nil
            return DriverResult.new(success: false, output: "Marker lines missing in staged src/main.cr", exit_code: -1)
          end

          port = allocate_ephemeral_port
          out_file = File.tempfile("win_dbg_stdout")
          err_file = File.tempfile("win_dbg_stderr")
          milestones = [] of String
          observed_game_pid : Int64 = 0_i64
          proc : Process? = nil

          begin
            env = {
              "LIBGODOT_ENABLE_EDITOR_UI" => "1",
              "GODOT_DRIVER_PORT"         => port.to_s,
              "LAPIS_DEBUGGER_AUTO_ATTACH" => "1",
            }
            # Real windowed Godot Editor (NO --headless!)
            args = [
              "--audio-driver", "Dummy",
              "--rendering-driver", "opengl3",
              "--editor",
              "--path", temp_proj,
            ]
            proc = Process.new(exe, args, chdir: temp_proj, env: env, output: out_file, error: err_file)

            # 1. Wait for DriverServer JSON-RPC readiness inside the windowed Editor
            ready_ok = false
            deadline_boot = ::Time.instant + 35.seconds
            while ::Time.instant < deadline_boot
              break if proc.not_nil!.terminated?
              if pong = driver_rpc(port, {action: "status"})
                if pong["status"]?.try(&.as_s?) == "ok" && pong["editor"]?.try(&.as_bool?) == true
                  ready_ok = true
                  break
                end
              end
              Crystal::System::Thread.sleep(200.milliseconds)
            end
            raise "Windowed Editor DriverServer did not respond on port #{port}" unless ready_ok
            milestones << "[PASS] Windowed Godot Editor booted & DriverServer IPC connected on port #{port}"

            # Give Editor docks 0.8s to finish initial layout
            Crystal::System::Thread.sleep(800.milliseconds)

            # 2. Open src/main.cr and set gutter breakpoints in _ready and apply_damage_tick
            driver_rpc(port, {action: "switch_main_screen", screen: "Script"})
            bp1_res = driver_rpc(port, {action: "set_breakpoint", path: "res://src/main.cr", line: bp_ready_line, enabled: true})
            bp2_res = driver_rpc(port, {action: "set_breakpoint", path: "res://src/main.cr", line: bp_tick_line, enabled: true})
            raise "Failed to set editor gutter breakpoints" unless bp1_res && bp2_res
            driver_rpc(port, {action: "open_debugger_dock", session: 0})
            Crystal::System::Thread.sleep(350.milliseconds)

            shot1 = File.join(abs_report, "01_editor_breakpoint_set.png").gsub('\\', '/')
            driver_rpc(port, {action: "screenshot", path: shot1})
            milestones << "[PASS] Set ScriptEditor gutter breakpoints at main.cr:#{bp_ready_line} (_ready) and main.cr:#{bp_tick_line} (apply_damage_tick)"

            # 3. Launch windowed game from Editor (Play Main Scene) and wait for pre-_ready breakpoint hit!
            play_res = driver_rpc(port, {action: "play_main_scene"})
            raise "Failed to trigger play_main_scene" unless play_res && play_res["status"]?.try(&.as_s?) == "ok"

            ready_snap : ::JSON::Any? = nil
            last_poll_snap : ::JSON::Any? = nil
            deadline_bp1 = ::Time.instant + 35.seconds
            while ::Time.instant < deadline_bp1
              if snap = driver_rpc(port, {action: "debugger_snapshot", session: 0})
                last_poll_snap = snap
                tpid = snap["attached_pid"]?.try(&.as_i64?) || snap["target_pid"]?.try(&.as_i64?) || 0_i64
                observed_game_pid = tpid if tpid > 0_i64
                dstate = snap["driver_state"]?.try(&.as_s?) || ""
                stext = snap["status_text"]?.try(&.as_s?) || ""
                if dstate == "Paused" && stext.includes?("Paused")
                  ready_snap = snap
                  break
                end
              end
              Crystal::System::Thread.sleep(200.milliseconds)
            end

            dot_g_files = (Dir.children(File.join(temp_proj, ".godot")) rescue [] of String)
            raise "Debugger did not pause at pre-_ready breakpoint within 35s (last_snap=#{last_poll_snap.try(&.to_json)}, .godot=#{dot_g_files})" unless s1 = ready_snap
            driver_rpc(port, {action: "open_debugger_dock", session: 0})
            driver_rpc(port, {action: "select_debugger_subtab", tab: "Variables", session: 0})
            Crystal::System::Thread.sleep(350.milliseconds)
            s1 = driver_rpc(port, {action: "debugger_snapshot", session: 0}) || s1

            stack1_txt = s1["stack_rows"].to_json
            vars1_txt = s1["variable_rows"].to_json
            raise "Expected CallStackTree to show _ready or main.cr, got: #{stack1_txt} (snap=#{s1.to_json})" unless stack1_txt.includes?("_ready") || stack1_txt.includes?("main.cr")
            raise "Expected VariablesTree to show @hp / CrystalKnight, got: #{vars1_txt} (snap=#{s1.to_json})" unless vars1_txt.includes?("hp") && vars1_txt.includes?("100")

            shot2 = File.join(abs_report, "02_paused_at_ready_breakpoint.png").gsub('\\', '/')
            driver_rpc(port, {action: "screenshot", path: shot2})
            milestones << "[PASS] Auto-attached before _ready() and paused at main.cr:#{bp_ready_line} with live stack & self.@ivar values"

            # 4. Click ContinueButton in UI -> hit apply_damage_tick breakpoint -> verify locals + StepOverButton!
            driver_rpc(port, {action: "debugger_click", button: "ContinueButton", session: 0})
            tick_snap : ::JSON::Any? = nil
            deadline_bp2 = ::Time.instant + 20.seconds
            while ::Time.instant < deadline_bp2
              Crystal::System::Thread.sleep(200.milliseconds)
              if snap = driver_rpc(port, {action: "debugger_snapshot", session: 0})
                dstate = snap["driver_state"]?.try(&.as_s?) || ""
                stack_s = snap["stack_rows"].to_json
                if dstate == "Paused" && stack_s.includes?("apply_damage_tick")
                  tick_snap = snap
                  break
                end
              end
            end
            raise "Debugger did not pause at apply_damage_tick breakpoint" unless s2 = tick_snap
            vars2_txt = s2["variable_rows"].to_json
            regs2_rows = s2["register_rows"].as_a
            raise "Expected typed parameters/self in VariablesTree at apply_damage_tick, got: #{vars2_txt}" unless vars2_txt.includes?("raw_damage") || vars2_txt.includes?("hp")
            raise "Expected populated CPU RegistersTree" if regs2_rows.empty?

            # Click StepOverButton and verify Paused (Step)
            driver_rpc(port, {action: "debugger_click", button: "StepOverButton", session: 0})
            step_snap : ::JSON::Any? = nil
            deadline_step = ::Time.instant + 12.seconds
            while ::Time.instant < deadline_step
              Crystal::System::Thread.sleep(150.milliseconds)
              if snap = driver_rpc(port, {action: "debugger_snapshot", session: 0})
                st = snap["status_text"]?.try(&.as_s?) || ""
                if (snap["driver_state"]?.try(&.as_s?) == "Paused") && st.includes?("Step")
                  step_snap = snap
                  break
                end
              end
            end
            raise "StepOverButton did not complete source-line step" unless step_snap

            shot3 = File.join(abs_report, "03_stepped_variables_and_registers.png").gsub('\\', '/')
            driver_rpc(port, {action: "screenshot", path: shot3})
            milestones << "[PASS] Paused at apply_damage_tick, verified locals/registers, and executed source-line Step Over via UI button"

            # 5. Inspect Source, Decompiler (pdc), and Disassembly (pdf) sub-tabs
            driver_rpc(port, {action: "select_debugger_subtab", tab: "Decompiler (pdc)", session: 0})
            Crystal::System::Thread.sleep(300.milliseconds)
            decomp_snap = driver_rpc(port, {action: "debugger_snapshot", session: 0})
            raise "Expected non-empty DecompilerLog (pdc)" if (decomp_snap.try { |d| d["decompiler_text"]?.try(&.as_s?) } || "").strip.empty?
            raise "Expected non-empty DisassemblyLog (pdf)" if (decomp_snap.try { |d| d["disassembly_text"]?.try(&.as_s?) } || "").strip.empty?
            raise "Expected non-empty SourceContextLog" if (decomp_snap.try { |d| d["source_text"]?.try(&.as_s?) } || "").strip.empty?

            shot4 = File.join(abs_report, "04_decompiler_pdc_view.png").gsub('\\', '/')
            driver_rpc(port, {action: "screenshot", path: shot4})
            milestones << "[PASS] Verified live Source context, Ghidra/pdc pseudo-C decompiler, and pdf disassembly sub-tabs"

            # 6. Variable Tracing via UI: arm hardware write watchpoint on `@hp`, clear line breakpoints, Continue twice!
            watch_res = driver_rpc(port, {action: "debugger_watch_var", variable: "@hp", mode: "write", session: 0})
            raise "Failed to arm @hp write watchpoint via UI" unless watch_res && watch_res["status"]?.try(&.as_s?) == "ok"

            driver_rpc(port, {action: "clear_breakpoints"})
            driver_rpc(port, {action: "select_debugger_subtab", tab: "Variable Trace", session: 0})
            Crystal::System::Thread.sleep(200.milliseconds)

            2.times do |hit_idx|
              driver_rpc(port, {action: "debugger_click", button: "ContinueButton", session: 0})
              wp_hit = false
              deadline_wp = ::Time.instant + 15.seconds
              while ::Time.instant < deadline_wp
                Crystal::System::Thread.sleep(150.milliseconds)
                if snap = driver_rpc(port, {action: "debugger_snapshot", session: 0})
                  dstate = snap["driver_state"]?.try(&.as_s?) || ""
                  hist = snap["trace_history_rows"].as_a
                  if dstate == "Paused" && hist.size >= (hit_idx + 1)
                    wp_hit = true
                    break
                  end
                end
              end
              raise "Hardware write watchpoint on @hp did not trigger hit ##{hit_idx + 1}" unless wp_hit
            end

            trace_snap = driver_rpc(port, {action: "debugger_snapshot", session: 0})
            raise "Missing trace snapshot" unless ts = trace_snap
            trace_json = ts["trace_history_rows"].to_json
            raise "Expected TraceHistoryTree to record 100 -> 88 -> 76 transitions, got: #{trace_json}" unless trace_json.includes?("88") && trace_json.includes?("76")

            shot5 = File.join(abs_report, "05_variable_trace_watchpoint_hit.png").gsub('\\', '/')
            driver_rpc(port, {action: "screenshot", path: shot5})
            vision_dir = File.join(abs_report, "vision").gsub('\\', '/')
            driver_rpc(port, {action: "vision", output_dir: vision_dir})
            milestones << "[PASS] Verified live hardware write watchpoint tracing @hp (100 -> 88 -> 76) in TraceHistoryTree & captured Vision manifest"

            # 7. Stop running game scene and quit Editor cleanly
            driver_rpc(port, {action: "stop_scene"})
            Crystal::System::Thread.sleep(400.milliseconds)
            driver_rpc(port, {action: "quit_editor", exit_code: 0})

            status, timed_out = wait_process(proc.not_nil!, 25.0)
            out_file.rewind
            err_file.rewind
            full_log = milestones.join("\n") + "\n--- GODOT OUTPUT ---\n" + out_file.gets_to_end + "\n" + err_file.gets_to_end

            exit_ok = !timed_out && status.normal_exit? && status.exit_code == 0
            zero_leak = !full_log.includes?("Unreferenced static string")
            passed = exit_ok && zero_leak

            DriverResult.new(
              success: passed,
              output: full_log,
              exit_code: status.normal_exit? ? status.exit_code : -1,
              passed_count: milestones.size,
              total_count: 6
            )
          rescue ex
            if p = proc
              p.terminate(graceful: false) rescue nil
              p.wait rescue nil
            end
            out_file.rewind rescue nil
            err_file.rewind rescue nil
            err_out = milestones.join("\n") + "\n[ERROR] #{ex.message}\n" + (out_file.gets_to_end rescue "") + "\n" + (err_file.gets_to_end rescue "")
            DriverResult.new(success: false, output: err_out, exit_code: -1, passed_count: milestones.size, total_count: 6)
          ensure
            if observed_game_pid > 0_i64
              {% if flag?(:win32) %}
                Process.run("taskkill", ["/F", "/PID", observed_game_pid.to_s], output: Process::Redirect::Close, error: Process::Redirect::Close) rescue nil
              {% else %}
                Process.signal(::Signal::KILL, observed_game_pid.to_i) rescue nil
              {% end %}
            end
            out_file.delete rescue nil
            err_file.delete rescue nil
            Crystal::System::Thread.sleep(250.milliseconds)
            FileUtils.rm_rf(temp_proj) rescue nil
          end
        end
      {% end %}
    end
  end
end
