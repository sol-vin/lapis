require "./env"
require "./process_runner"
require "./logger"

module Lapis
  module Core
    module ToolChecker
      {% begin %}
        {%
          shard_content = read_file("#{__DIR__}/../../../../shard.yml")
          crystal_line = ""
          lines = shard_content.split("\n")
        %}
        {% for line in lines %}
          {% if line.strip.starts_with?("crystal:") %}
            {% crystal_line = line.strip %}
          {% end %}
        {% end %}
        {%
          min_ver = "1.22.3"
          target_ver = "1.22.3"
          if crystal_line.size > 0
            val = crystal_line.split(":")[1].gsub(/["'\r\n]/, "").strip
            if val.includes?(">=")
              parts = val.split(",")
            else
              parts = [val]
            end
          else
            parts = [] of String
          end
        %}
        {% for p in parts %}
          {%
            trimmed = p.strip
            if trimmed.starts_with?(">=")
              min_ver = trimmed.gsub(/>=/, "").strip
            elsif trimmed.starts_with?("<=")
              target_ver = trimmed.gsub(/<=/, "").strip
            elsif trimmed.size > 0 && !trimmed.includes?(">") && !trimmed.includes?("<")
              min_ver = trimmed
              target_ver = trimmed
            end
          %}
        {% end %}
        MIN_CRYSTAL_VERSION = {{ min_ver }}
        TARGET_CRYSTAL_VERSION = {{ target_ver }}
      {% end %}

      record ToolStatus,
        name : String,
        installed : Bool,
        version : String?,
        supported : Bool,
        path : String?,
        message : String,
        required : Bool = true

      # Parses semver into numeric components [major, minor, patch]
      def self.parse_semver(ver_str : String) : Tuple(Int32, Int32, Int32)
        # Extract digits like 1.21.0 from "Crystal 1.21.0 [57cf7da]..."
        if m = ver_str.match(/(\d+)\.(\d+)(?:\.(\d+))?/)
          major = m[1].to_i
          minor = m[2].to_i
          patch = m[3]?.try(&.to_i) || 0
          {major, minor, patch}
        else
          {0, 0, 0}
        end
      end

      # Compares two semver tuples. Returns > 0 if a > b, 0 if a == b, < 0 if a < b
      def self.compare_semver(a : String, b : String) : Int32
        ma, na, pa = parse_semver(a)
        mb, nb, pb = parse_semver(b)
        if ma != mb
          ma <=> mb
        elsif na != nb
          na <=> nb
        else
          pa <=> pb
        end
      end

      def self.crystal_version_supported?(detected : String, min_ver : String = MIN_CRYSTAL_VERSION) : Bool
        compare_semver(detected, min_ver) >= 0
      end

      def self.find_crystal : String?
        ProcessRunner.find_executable("crystal")
      end

      def self.embedded_compiler_filename : String
        if Env.windows?
          "lapis_compiler.dll"
        elsif Env.macos?
          "liblapis_compiler.dylib"
        else
          "liblapis_compiler.so"
        end
      end

      def self.find_embedded_compiler : String?
        if (env_lib = ENV["LAPIS_COMPILER_LIB"]?) && !env_lib.empty? && File.exists?(env_lib)
          return File.expand_path(env_lib)
        end

        fname = embedded_compiler_filename
        candidates = [] of Path
        if exe = Process.executable_path
          exe_dir = Path.new(exe).parent
          candidates << exe_dir.join(fname)
          candidates << exe_dir.join("../addons/crystal_integration/bin", fname)
          candidates << exe_dir.join("../share/lapis/addons/crystal_integration/bin", fname)
          candidates << exe_dir.join("../bin", fname)
        end
        candidates << Env::ROOT_DIR.join("addons/crystal_integration/bin", fname)
        candidates << Env::ROOT_DIR.join("bin", fname)
        candidates << Path.new("addons/crystal_integration/bin", fname)
        candidates << Path.new("bin", fname)
        {% if flag?(:windows) %}
          if local_app = ENV["LOCALAPPDATA"]?
            candidates << Path.new(local_app, "Programs", "Lapis", "bin", fname)
            candidates << Path.new(local_app, "Programs", "Lapis", "addons", "crystal_integration", "bin", fname)
          end
          if pf = ENV["ProgramFiles"]?
            candidates << Path.new(pf, "Lapis", "bin", fname)
            candidates << Path.new(pf, "Lapis", "addons", "crystal_integration", "bin", fname)
          end
        {% else %}
          candidates << Path.new("/usr/share/lapis/addons/crystal_integration/bin", fname)
          candidates << Path.new("/usr/local/share/lapis/addons/crystal_integration/bin", fname)
          candidates << Path.home.join(".local/share/lapis/addons/crystal_integration/bin", fname)
        {% end %}

        candidates.each do |cand|
          return cand.expand.to_s if File.exists?(cand)
        end
        nil
      end

      def self.get_crystal_version(crystal_bin : String) : String?
        res = ProcessRunner.capture(crystal_bin, ["--version"])
        if res[:status].success?
          output = res[:output].strip
          if m = output.match(/Crystal\s+([0-9]+\.[0-9]+\.[0-9]+)/i)
            m[1]
          else
            output.lines.first?
          end
        else
          nil
        end
      rescue
        nil
      end

      def self.find_make : String?
        candidates = ["make", "mingw32-make"]
        candidates.each do |cand|
          if path = ProcessRunner.find_executable(cand)
            return path
          end
        end
        nil
      end

      def self.get_make_version(make_bin : String) : String?
        res = ProcessRunner.capture(make_bin, ["--version"])
        if res[:status].success?
          res[:output].lines.first?.try(&.strip)
        else
          nil
        end
      rescue
        nil
      end

      def self.check_crystal : ToolStatus
        emb_path = find_embedded_compiler
        crystal_path = find_crystal

        if emb_path && crystal_path.nil?
          return ToolStatus.new(
            name: "crystal",
            installed: true,
            version: TARGET_CRYSTAL_VERSION,
            supported: true,
            path: emb_path,
            message: "Embedded Crystal compiler verified at #{emb_path} (LLVM 24 + In-Process LLD; external 'crystal' CLI not required).",
            required: false
          )
        end

        unless crystal_path
          return ToolStatus.new(
            name: "crystal",
            installed: false,
            version: nil,
            supported: false,
            path: nil,
            message: "Neither embedded #{embedded_compiler_filename} nor external 'crystal' CLI was found. Reinstall Lapis or run 'scripts/build_lapis_compiler'.",
            required: true
          )
        end

        detected_ver = get_crystal_version(crystal_path)
        unless detected_ver
          if emb_path
            return ToolStatus.new(
              name: "crystal",
              installed: true,
              version: TARGET_CRYSTAL_VERSION,
              supported: true,
              path: emb_path,
              message: "Embedded Crystal compiler verified at #{emb_path}."
            )
          end
          return ToolStatus.new(
            name: "crystal",
            installed: true,
            version: "unknown",
            supported: false,
            path: crystal_path,
            message: "Crystal binary found at #{crystal_path}, but failed to query 'crystal --version'."
          )
        end

        if crystal_version_supported?(detected_ver, MIN_CRYSTAL_VERSION)
          emb_note = emb_path ? " + embedded #{File.basename(emb_path)}" : ""
          ToolStatus.new(
            name: "crystal",
            installed: true,
            version: detected_ver,
            supported: true,
            path: crystal_path,
            message: "Crystal #{detected_ver} verified at #{crystal_path}#{emb_note} (minimum: #{MIN_CRYSTAL_VERSION}, target: #{TARGET_CRYSTAL_VERSION})."
          )
        elsif emb_path
          ToolStatus.new(
            name: "crystal",
            installed: true,
            version: TARGET_CRYSTAL_VERSION,
            supported: true,
            path: emb_path,
            message: "Embedded Crystal compiler verified at #{emb_path} (system crystal #{detected_ver} ignored)."
          )
        else
          ToolStatus.new(
            name: "crystal",
            installed: true,
            version: detected_ver,
            supported: false,
            path: crystal_path,
            message: "Crystal version #{detected_ver} at #{crystal_path} is below the minimum required version #{MIN_CRYSTAL_VERSION}."
          )
        end
      end

      def self.check_make : ToolStatus
        make_path = find_make
        unless make_path
          return ToolStatus.new(
            name: "make",
            installed: false,
            version: nil,
            supported: false,
            path: nil,
            message: "GNU Make ('make') was not found in PATH (optional — 'lapis' CLI handles builds natively without Make).",
            required: false
          )
        end

        ver = get_make_version(make_path) || "present"
        ToolStatus.new(
          name: "make",
          installed: true,
          version: ver,
          supported: true,
          path: make_path,
          message: "GNU Make verified at #{make_path} (#{ver}).",
          required: false
        )
      end

      def self.find_radare2 : String?
        ["radare2", "r2"].each do |cand|
          if path = ProcessRunner.find_executable(cand)
            return path if get_radare2_version(path)
          end
        end

        ["radare2", "r2"].each do |cand|
          local_bin = Env::ROOT_DIR.join("bin", "#{cand}#{Env.exe_ext}")
          return local_bin.to_s if File.exists?(local_bin) && get_radare2_version(local_bin.to_s)
        end

        {% if flag?(:windows) %}
          user_profile = ENV["USERPROFILE"]? || ""
          candidates = [
            File.join(user_profile, "scoop", "shims", "radare2.exe"),
            File.join(user_profile, "scoop", "shims", "r2.exe"),
            File.join(user_profile, "scoop", "apps", "radare2", "current", "bin", "radare2.exe"),
            File.join(user_profile, "scoop", "apps", "radare2", "current", "bin", "r2.exe"),
            "C:\\ProgramData\\chocolatey\\bin\\radare2.exe",
            "C:\\ProgramData\\chocolatey\\bin\\r2.exe",
            "C:\\radare2\\bin\\radare2.exe",
            "C:\\radare2\\bin\\r2.exe",
          ]
          candidates.each do |cand|
            return cand if File.exists?(cand) && get_radare2_version(cand)
          end
        {% end %}
        nil
      end

      def self.get_radare2_version(r2_bin : String) : String?
        res = ProcessRunner.capture(r2_bin, ["-version"])
        if res[:status].success?
          res[:output].lines.first?.try(&.strip)
        else
          res2 = ProcessRunner.capture(r2_bin, ["-v"])
          if res2[:status].success?
            res2[:output].lines.first?.try(&.strip)
          else
            nil
          end
        end
      rescue
        nil
      end

      def self.check_radare2 : ToolStatus
        r2_path = find_radare2
        unless r2_path
          return ToolStatus.new(
            name: "radare2",
            installed: false,
            version: nil,
            supported: false,
            path: nil,
            message: "radare2 debugger ('radare2' / 'r2') was not found. Install radare2 (e.g. 'scoop install radare2' on Windows, 'brew install radare2' on macOS, 'sudo apt install radare2' on Linux) for native Crystal debugging and pdc decompilation.",
            required: false
          )
        end

        ver = get_radare2_version(r2_path)
        unless ver
          return ToolStatus.new(
            name: "radare2",
            installed: false,
            version: nil,
            supported: false,
            path: r2_path,
            message: "radare2 debugger executable exists at #{r2_path}, but failed version query. Verify toolchain dependencies.",
            required: false
          )
        end

        ToolStatus.new(
          name: "radare2",
          installed: true,
          version: ver,
          supported: true,
          path: r2_path,
          message: "radare2 debugger & decompiler verified at #{r2_path} (#{ver}).",
          required: false
        )
      end

      def self.find_git : String?
        ProcessRunner.find_executable("git")
      end

      def self.get_git_version(git_bin : String) : String?
        res = ProcessRunner.capture(git_bin, ["--version"])
        if res[:status].success?
          res[:output].lines.first?.try(&.strip)
        else
          nil
        end
      rescue
        nil
      end

      def self.check_git : ToolStatus
        git_path = find_git
        unless git_path
          return ToolStatus.new(
            name: "git",
            installed: false,
            version: nil,
            supported: false,
            path: nil,
            message: "Git ('git') was not found in PATH. Please install Git (e.g. 'winget install Git.Git' on Windows, or your system package manager) for dependency management."
          )
        end

        ver = get_git_version(git_path) || "present"
        ToolStatus.new(
          name: "git",
          installed: true,
          version: ver,
          supported: true,
          path: git_path,
          message: "Git verified at #{git_path} (#{ver})."
        )
      end

      def self.find_crystalline : String?
        if path = ProcessRunner.find_executable("crystalline")
          return path
        end

        local_bin = Env::ROOT_DIR.join("bin", "crystalline#{Env.exe_ext}")
        return local_bin.to_s if File.exists?(local_bin)

        {% if flag?(:windows) %}
          user_profile = ENV["USERPROFILE"]? || ""
          local_app_data = ENV["LOCALAPPDATA"]? || ""
          prog_files = ENV["ProgramFiles"]? || ""
          candidates = [
            File.join(local_app_data, "Programs", "Lapis", "bin", "crystalline.exe"),
            File.join(prog_files, "Lapis", "bin", "crystalline.exe"),
            File.join(user_profile, "scoop", "shims", "crystalline.exe"),
            File.join(user_profile, "scoop", "apps", "crystalline", "current", "crystalline.exe"),
            "C:\\Program Files\\crystalline\\bin\\crystalline.exe",
            "C:\\crystalline\\bin\\crystalline.exe",
          ]
          candidates.each do |cand|
            return cand if File.exists?(cand)
          end
        {% else %}
          user_bin = File.join(Path.home, ".local", "bin", "crystalline")
          return user_bin if File.exists?(user_bin)
          if File.exists?("/usr/local/bin/crystalline")
            return "/usr/local/bin/crystalline"
          end
        {% end %}
        nil
      end

      def self.get_crystalline_version(crystalline_bin : String) : String?
        res = ProcessRunner.capture(crystalline_bin, ["--version"])
        if res[:status].success?
          res[:output].lines.first?.try(&.strip)
        else
          nil
        end
      rescue
        nil
      end

      def self.check_crystalline : ToolStatus
        if c_path = find_crystalline
          ver = get_crystalline_version(c_path) || "installed"
          return ToolStatus.new(
            name: "crystalline",
            installed: true,
            version: ver,
            supported: true,
            path: c_path,
            message: "Crystalline LSP verified at #{c_path} (#{ver}).",
            required: false
          )
        end

        lib_crystalline = Env::ROOT_DIR.join("lib/crystalline")
        shard_path = Env::ROOT_DIR.join("shard.yml")
        if Dir.exists?(lib_crystalline)
          ToolStatus.new(
            name: "crystalline",
            installed: true,
            version: "shard (lib/crystalline)",
            supported: true,
            path: lib_crystalline.to_s,
            message: "Crystalline LSP library installed via shards.",
            required: false
          )
        elsif File.exists?(shard_path) && File.read(shard_path).includes?("crystalline")
          ToolStatus.new(
            name: "crystalline",
            installed: true,
            version: "shard dependency",
            supported: true,
            path: shard_path.to_s,
            message: "Crystalline LSP library configured in shard.yml.",
            required: false
          )
        else
          ToolStatus.new(
            name: "crystalline",
            installed: false,
            version: nil,
            supported: false,
            path: nil,
            message: "Crystalline LSP ('crystalline') was not found. Install Crystalline from GitHub releases (or via 'lapis setup --lsp') for Godot in-editor Crystal autocompletion & diagnostics.",
            required: false
          )
        end
      end

      def self.find_inno_setup : String?
        if path = ProcessRunner.find_executable("iscc")
          return path
        end

        {% if flag?(:windows) %}
          user_profile = ENV["USERPROFILE"]? || ""
          local_app_data = ENV["LOCALAPPDATA"]? || ""
          candidates = [
            "C:\\Program Files (x86)\\Inno Setup 6\\ISCC.exe",
            "C:\\Program Files\\Inno Setup 6\\ISCC.exe",
            "C:\\Program Files (x86)\\Inno Setup 7\\ISCC.exe",
            "C:\\Program Files\\Inno Setup 7\\ISCC.exe",
            "C:\\ProgramData\\chocolatey\\bin\\iscc.exe",
            File.join(local_app_data, "Programs", "Inno Setup 6", "ISCC.exe"),
            File.join(local_app_data, "Programs", "Inno Setup 7", "ISCC.exe"),
            File.join(user_profile, "scoop", "apps", "innosetup", "current", "ISCC.exe"),
          ]
          candidates.each do |cand|
            return cand if File.exists?(cand)
          end
        {% end %}
        nil
      end

      def self.check_inno_setup : ToolStatus
        if iscc = find_inno_setup
          ToolStatus.new(
            name: "innosetup",
            installed: true,
            version: "installed",
            supported: true,
            path: iscc,
            message: "Inno Setup Compiler verified at #{iscc}.",
            required: false
          )
        else
          ToolStatus.new(
            name: "innosetup",
            installed: false,
            version: nil,
            supported: false,
            path: nil,
            message: "Inno Setup Compiler ('iscc') was not found. Install Inno Setup via Windows installer or 'winget install JRSoftware.InnoSetup' for game installer packaging.",
            required: false
          )
        end
      end

      def self.check_all : Array(ToolStatus)
        tools = [check_crystal, check_radare2, check_make, check_git, check_crystalline]
        tools << check_inno_setup if Env.windows?
        tools
      end

      # Validates tools and logs any errors or warnings. Returns true if all required tools pass (or all tools if strict: true).
      def self.verify_all(strict : Bool = false) : Bool
        statuses = check_all
        all_passed = true

        statuses.each do |status|
          is_required = strict || status.required
          if status.installed && status.supported
            Logger.debug("Tool check passed: #{status.name} -> #{status.message}")
          else
            if is_required
              all_passed = false
              Logger.error("Required tool check failed: #{status.message}")
            else
              Logger.warn("Tool check notice: #{status.message}")
            end
          end
        end

        all_passed
      end
    end
  end
end
