# =============================================================================
# LibGodot - Lapis CLI Toolchain Resolver & Command Interface
# =============================================================================
# Discovers and resolves the lapis CLI executable, queries toolchain versions,
# and prepares command arguments for builds, tests, benchmarks, and doctor diagnostics.
# =============================================================================

require "./embedded_compiler_client"

module Lapis
  module Toolchain
    # Resolves the path to the 'lapis' CLI executable
    def self.resolve_lapis_bin : String?
      # 1. Environment variable override
      if env_path = ::ENV["LAPIS_BIN"]?
        return File.expand_path(env_path) if File.exists?(env_path)
      end

      # 2. Local workspace and addon directories
      candidates = [
        "bin/lapis.exe", "bin/lapis",
        "../bin/lapis.exe", "../bin/lapis",
        "../../bin/lapis.exe", "../../bin/lapis",
        "addons/crystal_integration/bin/lapis.exe", "addons/crystal_integration/bin/lapis",
        "../addons/crystal_integration/bin/lapis.exe", "../addons/crystal_integration/bin/lapis",
      ]
      if found = candidates.find { |p| File.exists?(p) }
        return File.expand_path(found)
      end

      # 3. System PATH
      {% unless flag?(:wasm) %}
        if sys_lapis = Process.find_executable("lapis")
          return sys_lapis
        end
      {% end %}

      nil
    end

    # Checks if the embedded liblapis_compiler shared library is available
    def self.resolve_embedded_compiler_lib(project_dir : String? = nil) : String?
      Lapis::EmbeddedCompiler.find_library_path(project_dir)
    end

    def self.has_embedded_compiler?(project_dir : String? = nil) : Bool
      !resolve_embedded_compiler_lib(project_dir).nil?
    end

    # Checks if the lapis CLI toolchain is available on disk or PATH
    def self.has_lapis? : Bool
      !resolve_lapis_bin.nil?
    end

    # Formats command arguments for cross-compiling Android or Web exports
    def self.export_build_args(platform : String, project_dir : String, is_release : Bool, abis : Array(String) = ["arm64-v8a"]) : Array(String)
      case platform
      when "android"
        args = ["build", "android", "-p", project_dir, "--abi=#{abis.join(",")}"]
        args << "-r" if is_release
        args
      when "web", "wasm"
        args = ["build", "web", "-p", project_dir]
        args << "-r" if is_release
        args
      else
        args = ["build", "-p", project_dir]
        args << "-r" if is_release
        args
      end
    end

    # Runs an export build synchronously (invoked by CrystalExportPlugin._export_begin)
    def self.run_export_build(platform : String, project_dir : String, is_release : Bool, abis : Array(String) = ["arm64-v8a"]) : Bool
      {% if flag?(:android) %}
        return false unless Lapis::EmbeddedCompiler.available?(project_dir)
        entry = File.join(project_dir, "src/main.cr")
        return false unless File.exists?(entry)
        cpaths = ["#{project_dir}/addons", "#{project_dir}/lib", "#{project_dir}/src"].select { |d| Dir.exists?(d) }
        case platform
        when "android"
          abis.all? do |abi|
            triple = abi == "x86_64" ? "x86_64-linux-android29" : "aarch64-linux-android29"
            out_so = File.join(project_dir, "addons/crystal_integration/bin/android", abi, "libgame.so")
            Dir.mkdir_p(File.dirname(out_so)) rescue nil
            spec = Lapis::EmbeddedCompiler::BuildSpec.new(
              entry: entry,
              output: out_so,
              working_dir: project_dir,
              crystal_paths: cpaths,
              target_triple: triple,
              flags: ["android", "android_gdextension", "android_export", "no_editor", "no_debugger", "no_crash_handler", "without_mt", "without_openssl"],
              release: is_release,
              single_module: is_release,
              debug: !is_release
            )
            res = Lapis::EmbeddedCompiler.build(spec, search_hint: project_dir)
            unless res.success
              res.diagnostics.each { |d| Godot.printerr("[Toolchain] Android #{abi} export error: #{d.message}") }
            end
            res.success && File.exists?(out_so)
          end
        else
          false
        end
      {% elsif flag?(:wasm) %}
        false
      {% else %}
        bin = resolve_lapis_bin
        return false unless bin
        args = export_build_args(platform, project_dir, is_release, abis)
        out_io = IO::Memory.new
        err_io = IO::Memory.new
        status = Process.run(bin, args, chdir: project_dir, output: out_io, error: err_io)
        unless status.success?
          msg = err_io.to_s.strip
          msg = out_io.to_s.strip if msg.empty?
          Godot.printerr("[Toolchain] Export build failed (#{platform}): #{msg}")
        end
        status.success?
      {% end %}
    rescue ex
      Godot.printerr("[Toolchain] Export build exception (#{platform}): #{ex.message}")
      false
    end

    # Formats command arguments for packaging Android APK/AAB
    def self.package_android_args(project_dir : String = ".", release : Bool = true, abis : String = "arm64-v8a,x86_64") : Array(String)
      args = ["package", "android", "-p", project_dir, "--abi=#{abis}"]
      args << "-r" if release
      args
    end

    # Formats command arguments for packaging Web HTML5
    def self.package_web_args(project_dir : String = ".", release : Bool = true) : Array(String)
      args = ["package", "web", "-p", project_dir]
      args << "-r" if release
      args
    end

    # Returns the detected lapis toolchain version string
    def self.version : String
      {% unless flag?(:wasm) %}
        if bin = resolve_lapis_bin
          out_io = IO::Memory.new
          res = Process.run(bin, ["--version"], output: out_io, error: out_io) rescue nil
          if res && res.success?
            v = out_io.to_s.strip
            return v unless v.empty?
          end
        end
      {% end %}
      "v#{::Godot::VERSION}"
    end

    # Formats command arguments for compiling the game library
    def self.build_game_args(entry_file : String, out_dll : String, link_flags : String, is_release : Bool) : Array(String)
      args = ["build", "--entry", entry_file, "--output", out_dll, "--link-flags", link_flags]
      args << "--release" if is_release
      args
    end

    # Formats command arguments for rebuilding all addons
    def self.build_addons_args(is_release : Bool = false) : Array(String)
      args = ["build", "addons"]
      args << "--release" if is_release
      args
    end

    # Formats command arguments for running benchmarks
    def self.benchmarks_args(
      iterations : Int32 = 3,
      group_name : String? = nil,
      benchmark_name : String? = nil,
      category : String? = nil,
      all_languages : Bool = false,
    ) : Array(String)
      args = ["benchmarks", "run", "html", "-i", iterations.to_s, "--no-tui"]
      args += ["-g", group_name] if group_name
      args += ["-f", benchmark_name] if benchmark_name
      args += ["-c", category] if category
      args << "--all-languages" if all_languages
      args
    end

    # Formats command arguments for running Crystal specifications with live compiler stage telemetry
    def self.spec_args(spec_target : String? = nil) : Array(String)
      args = ["spec", "--progress", "--stats", "--no-color"]
      if (t = spec_target) && !t.empty?
        args << t
      end
      args
    end

    # Formats command arguments for running doctor diagnostics
    def self.doctor_args(autofix : Bool = false) : Array(String)
      autofix ? ["doctor", "autofix"] : ["doctor", "--verbose"]
    end

    # Formats command arguments for packaging a standalone game
    def self.package_args(project_dir : String = ".", release : Bool = true) : Array(String)
      args = ["package", "game", "-p", project_dir, "-f"]
      args << "-r" if release
      args
    end
  end
end
