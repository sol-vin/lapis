require "file_utils"
require "path"
require "json"

module Lapis
  module Core
    module Env
      # Find project root by searching upwards for the nearest Godot project or main workspace root,
      # with fallbacks for standalone Crystal projects with shard.yml.
      def self.find_root : Path
        current = Path.new(Dir.current).expand
        # 1. Search upwards for true repository / workspace root (containing src/lapis.cr, src/libgodot.cr, or tools/lapis)
        # Stop at scratch/ boundary so isolated test projects inside scratch/ resolve as standalone projects.
        cursor = current
        loop do
          break if cursor.basename == "scratch"
          if File.exists?(cursor.join("src/lapis.cr")) || File.exists?(cursor.join("src/libgodot.cr")) || Dir.exists?(cursor.join("tools/lapis"))
            return cursor
          end
          parent = cursor.parent
          break if parent == cursor
          cursor = parent
        end

        # 2. If outside the main repo (e.g. standalone user project), search for project.godot / shard.yml
        cursor = current
        loop do
          if File.exists?(cursor.join("project.godot")) || File.exists?(cursor.join("shard.yml"))
            return cursor
          end
          parent = cursor.parent
          break if parent == cursor
          cursor = parent
        end

        # Fallback to current working directory
        current
      end

      # Search upwards from start for the nearest enclosing Godot or Crystal project directory
      def self.find_project_dir(start : Path = Path.new(Dir.current).expand) : Path?
        cursor = start
        loop do
          if File.exists?(cursor.join("project.godot")) || (File.exists?(cursor.join("shard.yml")) && File.exists?(cursor.join("src/main.cr")))
            return cursor
          end
          parent = cursor.parent
          break if parent == cursor
          cursor = parent
        end
        nil
      end

      EMBEDDED_REPO_GODOT_VERSION = {{
                                      read_file("#{__DIR__}/../../../../godot-version.yml").split("\n").find(&.includes?("version:")).split(":")[1].gsub(/["'\r\n]/, "").strip
                                    }}

      def self.repo_matches_embedded_godot?(dir : Path) : Bool
        ver_yml = dir.join("godot-version.yml")
        return true unless File.exists?(ver_yml)
        if (File.read(ver_yml) rescue "") =~ /version:\s*["']?([^"'\r\n]+)["']?/
          return $1.strip == EMBEDDED_REPO_GODOT_VERSION
        end
        true
      rescue
        false
      end

      def self.global_libgodot_path : Path?
        # 1. Check explicit environment variables
        if (env_p = ENV["LIBGODOT_PATH"]? || ENV["LAPIS_PATH"]?) && !env_p.empty?
          p = Path.new(env_p).expand
          return p if Dir.exists?(p)
        end

        # 2. Check global configuration file (only accept if targeting the same Godot version)
        cfg_path = if windows?
                     appdata = ENV["APPDATA"]? || ENV["LOCALAPPDATA"]? || (ENV["USERPROFILE"]? ? File.join(ENV["USERPROFILE"], "AppData", "Roaming") : nil)
                     appdata ? Path.new(appdata).join("lapis", "config.json") : Path.home.join(".config", "lapis", "config.json")
                   else
                     xdg = ENV["XDG_CONFIG_HOME"]?
                     (xdg && !xdg.empty?) ? Path.new(xdg).join("lapis", "config.json") : Path.home.join(".config", "lapis", "config.json")
                   end

        if File.exists?(cfg_path)
          begin
            cfg = Hash(String, String).from_json(File.read(cfg_path))
            if (lp = cfg["libgodot_path"]?) && !lp.empty?
              p = Path.new(lp).expand
              return p if Dir.exists?(p) && is_libgodot_repo?(p) && repo_matches_embedded_godot?(p)
            end
          rescue
          end
        end

        # 3. Check well-known developer workspace locations (only accept if targeting the same Godot version)
        candidates = [] of Path
        if (exe = Process.executable_path)
          exe_p = Path.new(exe)
          candidates << exe_p.parent.parent
          candidates << exe_p.parent.parent.parent
        end
        candidates << Path.new(Dir.current).join("libgodot")
        candidates << Path.new(Dir.current).join("lapis")
        candidates << Path.home.join("github", "lapis")
        candidates << Path.home.join("Documents", "lapis")
        candidates << Path.home.join("Documents", "libgodot")
        candidates << Path.home.join("lapis")
        candidates << Path.home.join("libgodot")
        candidates << Path.home.join("projects", "lapis")
        candidates << Path.home.join("projects", "libgodot")
        candidates << Path.home.join("src", "lapis")
        candidates << Path.home.join("src", "libgodot")

        candidates.each do |c|
          return c.expand if Dir.exists?(c) && is_libgodot_repo?(c) && repo_matches_embedded_godot?(c)
        end

        nil
      end

      ROOT_DIR = find_root

      def self.windows? : Bool
        {% if flag?(:windows) %}
          true
        {% else %}
          false
        {% end %}
      end

      def self.macos? : Bool
        {% if flag?(:darwin) %}
          true
        {% else %}
          false
        {% end %}
      end

      def self.linux? : Bool
        {% if flag?(:linux) %}
          true
        {% else %}
          false
        {% end %}
      end

      def self.dll_ext : String
        if windows?
          "dll"
        elsif macos?
          "dylib"
        else
          "so"
        end
      end

      def self.exe_ext : String
        windows? ? ".exe" : ""
      end

      def self.link_flags : String
        if windows?
          "/DLL /ENTRY:_DllMainCRTStartup /EXPORT:crystal_godot_init"
        elsif macos?
          "-dynamiclib"
        else
          "-shared"
        end
      end

      def self.path_sep : String
        windows? ? ";" : ":"
      end

      # Platform-relevant runtime dependencies
      def self.platform_bin_files(include_static_libs : Bool = false) : Array(String)
        if windows?
          libs = ["crystal_bridge.dll", "gc.dll", "iconv-2.dll", "pcre2-8.dll", "libgodot.dll"]
          libs << "libgodot.lib" if include_static_libs
          libs
        elsif macos?
          ["crystal_bridge.dylib", "libgodot.dylib"]
        else
          ["crystal_bridge.so", "libgodot.so"]
        end
      end

      def self.bridge_file : String
        "crystal_bridge.#{dll_ext}"
      end

      def self.plugin_file : String
        "plugin.#{dll_ext}"
      end

      def self.game_file : String
        "game.#{dll_ext}"
      end

      def self.current_platform : String
        if windows?
          "windows"
        elsif macos?
          "macos"
        else
          "linux"
        end
      end

      # Returns true if the file is a compiled binary/library belonging natively to the current platform.
      def self.is_native_binary?(filename : Path | String) : Bool
        fn = filename.is_a?(Path) ? filename.basename : Path.new(filename).basename
        ext = Path.new(fn).extension.downcase
        return true if ext == ".wasm"

        if windows?
          [".dll", ".exe", ".lib", ".pdb"].includes?(ext)
        elsif macos?
          [".dylib", ".dmg", ".pkg"].includes?(ext) || (ext.empty? && !fn.starts_with?(".") && !fn.includes?("."))
        else
          # Linux
          ext == ".so" || fn.includes?(".so.") || [".deb", ".tar.gz", ".tgz"].any? { |s| fn.ends_with?(s) } || (ext.empty? && !fn.starts_with?(".") && !fn.includes?("."))
        end
      end

      # Returns true if the file is a compiled binary/library belonging to a different (foreign) platform.
      def self.is_foreign_binary?(filename : Path | String) : Bool
        fn = filename.is_a?(Path) ? filename.basename : Path.new(filename).basename
        ext = Path.new(fn).extension.downcase
        return false if ext == ".wasm"

        if windows?
          ext == ".so" || fn.includes?(".so.") || ext == ".dylib" || ext == ".deb" || fn.ends_with?(".tar.gz") ||
            (ext.empty? && ["game", "tests", "perf", "lapis"].includes?(fn))
        elsif linux?
          [".dll", ".exe", ".dylib", ".lib", ".pdb", ".iss"].includes?(ext)
        else
          # macOS
          [".dll", ".exe", ".so", ".lib", ".pdb", ".deb", ".iss"].includes?(ext) || fn.includes?(".so.")
        end
      end

      # Scans a directory and deletes any files belonging to a foreign platform.
      # Returns the number of purged foreign files.
      def self.purge_foreign_binaries(dir : Path | String) : Int32
        target = Path.new(dir)
        return 0 unless Dir.exists?(target)

        purged_count = 0
        Dir.each_child(target) do |child|
          full_path = target.join(child)
          if File.file?(full_path)
            if is_foreign_binary?(full_path)
              begin
                File.delete(full_path)
                purged_count += 1
                Logger.debug("Purged foreign platform file: #{full_path}")
              rescue ex
                Logger.debug("Failed to purge #{full_path}: #{ex.message}")
              end
            end
          elsif Dir.exists?(full_path) && (child == "bin" || child == "addons")
            purged_count += purge_foreign_binaries(full_path)
          end
        end

        purged_count
      end

      def self.is_libgodot_repo?(dir : Path = ROOT_DIR) : Bool
        (File.exists?(dir.join("src/lapis.cr")) || File.exists?(dir.join("src/libgodot.cr"))) && (Dir.exists?(dir.join("tools/lapis")) || Dir.exists?(dir.join("src/libgodot")))
      end

      def self.is_standalone_project?(dir : Path = ROOT_DIR) : Bool
        File.exists?(dir.join("project.godot")) || (File.exists?(dir.join("shard.yml")) && File.exists?(dir.join("src/main.cr")))
      end

      def self.is_crystal_dir?(dir : Path = Path.new(Dir.current).expand) : Bool
        File.exists?(dir.join("shard.yml")) || Dir.exists?(dir.join("src")) || is_libgodot_repo?(dir)
      end

      def self.is_lapis_project?(dir : Path = Path.new(Dir.current).expand) : Bool
        (File.exists?(dir.join("project.godot")) && (File.exists?(dir.join("shard.yml")) || Dir.exists?(dir.join("src")) || Dir.exists?(dir.join("scenes")))) || is_libgodot_repo?(dir)
      end

      def self.has_benchmarks?(dir : Path = Path.new(Dir.current).expand) : Bool
        Dir.exists?(dir.join("benchmarks"))
      end

      # Per-user cache directory for downloaded or locally compiled runtime bridge/plugin binaries
      def self.user_runtime_cache_dir(godot_ver : String? = nil) : Path
        ver = (godot_ver && !godot_ver.empty?) ? godot_ver.gsub(/[^a-zA-Z0-9._\-]/, "_") : "default"
        if windows?
          base = ENV["LOCALAPPDATA"]? || ENV["APPDATA"]?
          if base && !base.empty?
            Path.new(base).join("lapis", "runtime", ver)
          else
            Path.home.join("AppData", "Local", "lapis", "runtime", ver)
          end
        elsif macos?
          Path.home.join("Library", "Caches", "lapis", "runtime", ver)
        else
          xdg = ENV["XDG_CACHE_HOME"]?
          if xdg && !xdg.empty?
            Path.new(xdg).join("lapis", "runtime", ver)
          else
            Path.home.join(".cache", "lapis", "runtime", ver)
          end
        end
      end

      # Candidate directories to discover source runtime libraries and bridge DLLs
      def self.candidate_runtime_dirs(root : Path = ROOT_DIR) : Array(Path)
        dirs = [] of Path
        in_monorepo = is_libgodot_repo?(root)

        # Resolve expected Godot version for the target project (falling back to embedded target)
        proj_ver : String? = nil
        ver_file = root.join("godot-version.yml")
        if File.exists?(ver_file)
          if (File.read(ver_file) rescue "") =~ /version:\s*["']?([^"'\r\n]+)["']?/
            proj_ver = $1.strip
          end
        end
        effective_ver = (proj_ver && !proj_ver.not_nil!.empty?) ? proj_ver.not_nil! : EMBEDDED_REPO_GODOT_VERSION

        if in_monorepo
          dirs << root.join("bin") if Dir.exists?(root.join("bin"))
          dirs << root.join("addons/crystal_integration/bin") if Dir.exists?(root.join("addons/crystal_integration/bin"))
          dirs << root.join("template/bin") if Dir.exists?(root.join("template/bin"))
        else
          # 1. Versioned per-user runtime cache for this exact Godot milestone
          cache_v = user_runtime_cache_dir(effective_ver)
          dirs << cache_v if Dir.exists?(cache_v)

          # 2. Companion directories of the currently running lapis executable
          if (exe = Process.executable_path)
            exe_p = Path.new(exe)
            dirs << exe_p.parent if Dir.exists?(exe_p.parent)
            dirs << exe_p.parent.join("addons/crystal_integration/bin") if Dir.exists?(exe_p.parent.join("addons/crystal_integration/bin"))
            dirs << exe_p.parent.parent.join("bin") if Dir.exists?(exe_p.parent.parent.join("bin"))
            dirs << exe_p.parent.parent.join("share/lapis/addons/crystal_integration/bin") if Dir.exists?(exe_p.parent.parent.join("share/lapis/addons/crystal_integration/bin"))
            dirs << exe_p.parent.parent.join("addons/crystal_integration/bin") if Dir.exists?(exe_p.parent.parent.join("addons/crystal_integration/bin"))
          end

          # 3. Global Lapis repository (only when matching target Godot version)
          if effective_ver == EMBEDDED_REPO_GODOT_VERSION && (global_root = global_libgodot_path)
            dirs << global_root.join("bin") if Dir.exists?(global_root.join("bin"))
            dirs << global_root.join("addons/crystal_integration/bin") if Dir.exists?(global_root.join("addons/crystal_integration/bin"))
          end

          # 4. Project-local bin directories
          dirs << root.join("bin") if Dir.exists?(root.join("bin"))
          dirs << root.join("addons/crystal_integration/bin") if Dir.exists?(root.join("addons/crystal_integration/bin"))
          dirs << root.join("lib/lapis/bin") if Dir.exists?(root.join("lib/lapis/bin"))
          dirs << root.join("lib/lapis/addons/crystal_integration/bin") if Dir.exists?(root.join("lib/lapis/addons/crystal_integration/bin"))
        end

        if in_monorepo
          cache_v = user_runtime_cache_dir(effective_ver)
          dirs << cache_v if Dir.exists?(cache_v)
          if (exe = Process.executable_path)
            exe_p = Path.new(exe)
            dirs << exe_p.parent if Dir.exists?(exe_p.parent)
            dirs << exe_p.parent.join("addons/crystal_integration/bin") if Dir.exists?(exe_p.parent.join("addons/crystal_integration/bin"))
            dirs << exe_p.parent.parent.join("bin") if Dir.exists?(exe_p.parent.parent.join("bin"))
            dirs << exe_p.parent.parent.join("share/lapis/addons/crystal_integration/bin") if Dir.exists?(exe_p.parent.parent.join("share/lapis/addons/crystal_integration/bin"))
            dirs << exe_p.parent.parent.join("addons/crystal_integration/bin") if Dir.exists?(exe_p.parent.parent.join("addons/crystal_integration/bin"))
          end
        end

        cache_def = user_runtime_cache_dir("default")
        dirs << cache_def if Dir.exists?(cache_def)

        {% if flag?(:windows) %}
          if (local_app_data = ENV["LOCALAPPDATA"]?) && !local_app_data.empty?
            p_bin = Path.new(local_app_data).join("Programs", "Lapis", "bin")
            dirs << p_bin if Dir.exists?(p_bin)
            p_cr = Path.new(local_app_data).join("Programs", "Crystal")
            dirs << p_cr if Dir.exists?(p_cr)
            dirs << p_cr.join("bin") if Dir.exists?(p_cr.join("bin"))
          end
          ["ProgramFiles", "ProgramFiles(x86)"].each do |pf_env|
            if (pf = ENV[pf_env]?) && !pf.empty?
              pf_bin = Path.new(pf).join("Lapis", "bin")
              dirs << pf_bin if Dir.exists?(pf_bin)
              pf_cr = Path.new(pf).join("Crystal")
              dirs << pf_cr if Dir.exists?(pf_cr)
              dirs << pf_cr.join("bin") if Dir.exists?(pf_cr.join("bin"))
            end
          end
          if Dir.exists?(Path.new("C:\\Crystal"))
            dirs << Path.new("C:\\Crystal")
            dirs << Path.new("C:\\Crystal\\bin") if Dir.exists?(Path.new("C:\\Crystal\\bin"))
          end
          if (user_prof = ENV["USERPROFILE"]?) && !user_prof.empty?
            scoop_cr = Path.new(user_prof).join("scoop", "apps", "crystal", "current")
            dirs << scoop_cr if Dir.exists?(scoop_cr)
            dirs << scoop_cr.join("bin") if Dir.exists?(scoop_cr.join("bin"))
          end
        {% end %}

        if crystal_exe = Process.find_executable("crystal")
          c_bin = Path.new(crystal_exe).parent
          dirs << c_bin if Dir.exists?(c_bin)
          if real_c = (File.realpath(crystal_exe) rescue nil)
            real_bin = Path.new(real_c).parent
            dirs << real_bin if Dir.exists?(real_bin)
          end
        end

        if (global_root = global_libgodot_path)
          dirs << global_root.join("bin") if Dir.exists?(global_root.join("bin"))
          dirs << global_root.join("addons/crystal_integration/bin") if Dir.exists?(global_root.join("addons/crystal_integration/bin"))
        end

        dirs.uniq
      end

      # Collect all destination bin directories across the repository or standalone project
      def self.collect_target_bin_dirs(root : Path = ROOT_DIR, target_bin : String? = nil) : Array(Path)
        if target_bin && !target_bin.empty?
          return [Path.new(target_bin).expand]
        end

        dirs = [] of Path

        if is_libgodot_repo?(root)
          dirs << root.join("bin")
          dirs << root.join("addons/crystal_integration/bin")
          dirs << root.join("template/bin")
          dirs << root.join("template/addons/crystal_integration/bin")
          dirs << root.join("template-addon/addons/crystal_addon/bin")
          dirs << root.join("template-addon/addons/crystal_integration/bin")
          dirs << root.join("performance/bin")
          dirs << root.join("performance/addons/crystal_integration/bin")

          # Discover all addons in addons/
          addons_dir = root.join("addons")
          if Dir.exists?(addons_dir)
            Dir.each_child(addons_dir) do |child|
              p = addons_dir.join(child)
              dirs << p.join("bin") if Dir.exists?(p)
            end
          end

          # Discover all nested addons in <proj>/bin/addons
          ["template", "performance"].each do |proj|
            proj_bin_addons = root.join("#{proj}/bin/addons")
            if Dir.exists?(proj_bin_addons)
              Dir.each_child(proj_bin_addons) do |child|
                p = proj_bin_addons.join(child)
                dirs << p.join("bin") if Dir.exists?(p)
              end
            end
          end

          # Discover all examples/*/bin and examples/*/addons/*/bin
          examples_dir = root.join("examples")
          if Dir.exists?(examples_dir)
            Dir.each_child(examples_dir) do |child|
              ex = examples_dir.join(child)
              if Dir.exists?(ex)
                dirs << ex.join("bin")
                dirs << ex.join("addons/crystal_integration/bin")

                # Other nested addons in example
                ex_addons = ex.join("addons")
                if Dir.exists?(ex_addons)
                  Dir.each_child(ex_addons) do |addon_child|
                    addon_p = ex_addons.join(addon_child)
                    dirs << addon_p.join("bin") if Dir.exists?(addon_p)
                  end
                end
              end
            end
          end
        elsif is_standalone_project?(root)
          dirs << root.join("bin")
          addons_dir = root.join("addons")
          if Dir.exists?(addons_dir)
            Dir.each_child(addons_dir) do |child|
              addon_p = addons_dir.join(child)
              next unless Dir.exists?(addon_p)
              has_active_gdext = (child == "crystal_integration") ||
                                 !Dir.glob(addon_p.join("**/*.gdextension").to_s.gsub('\\', '/')).empty?
              dirs << addon_p.join("bin") if has_active_gdext
            end
          end
        end

        dirs.uniq
      end
    end
  end
end
