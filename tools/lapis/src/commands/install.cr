require "../core/env"
require "../core/logger"
require "../core/process_runner"
require "./install_addon"
require "./shard_manager"
require "file_utils"
require "option_parser"
require "json"

module Lapis
  module Commands
    module Install
      {% unless flag?(:windows) %}
        lib LibC
          fun geteuid : UInt32
        end
      {% end %}

      def self.config_dir : Path
        if Core::Env.windows?
          appdata = ENV["APPDATA"]? || ENV["LOCALAPPDATA"]? || (ENV["USERPROFILE"]? ? File.join(ENV["USERPROFILE"], "AppData", "Roaming") : nil)
          if appdata
            Path.new(appdata).join("lapis")
          else
            Path.home.join(".config", "lapis")
          end
        else
          xdg = ENV["XDG_CONFIG_HOME"]?
          if xdg && !xdg.empty?
            Path.new(xdg).join("lapis")
          else
            Path.home.join(".config", "lapis")
          end
        end
      end

      def self.config_file : Path
        config_dir.join("config.json")
      end

      def self.save_config(libgodot_path : Path, bin_path : Path) : Void
        dir = config_dir
        FileUtils.mkdir_p(dir) unless Dir.exists?(dir)
        cfg = {
          "version"       => Lapis::VERSION,
          "libgodot_path" => libgodot_path.expand.to_s.gsub('\\', '/'),
          "bin_path"      => bin_path.expand.to_s.gsub('\\', '/'),
          "installed_at"  => Time.utc.to_s("%Y-%m-%dT%H:%M:%SZ"),
        }
        File.write(config_file, cfg.to_pretty_json)
        Core::Logger.debug("Saved Lapis global config to #{config_file}")
      rescue ex
        Core::Logger.debug("Notice: Failed to save Lapis global config: #{ex.message}")
      end

      def self.read_config : Hash(String, String)?
        cfg_file = config_file
        return nil unless File.exists?(cfg_file)
        Hash(String, String).from_json(File.read(cfg_file))
      rescue
        nil
      end

      def self.clean_config : Void
        cfg = config_file
        File.delete(cfg) if File.exists?(cfg)
        dir = config_dir
        Dir.delete(dir) if Dir.exists?(dir) && Dir.children(dir).empty?
      rescue
      end

      def self.resolve_install_dir(explicit_dir : String?, prefix : String?) : Path
        if explicit_dir && !explicit_dir.empty?
          return Path.new(explicit_dir).expand
        end

        if prefix && !prefix.empty?
          return Path.new(prefix).expand.join("bin")
        end

        {% if flag?(:windows) %}
          # Candidate 1: WindowsApps (standard per-user bin directory in default PATH on Win 10/11)
          if (local_app_data = ENV["LOCALAPPDATA"]?) && !local_app_data.empty?
            win_apps = Path.new(local_app_data).join("Microsoft", "WindowsApps")
            return win_apps.expand if Dir.exists?(win_apps)
          end

          # Candidate 2: Scoop shims (if in PATH)
          if (user_profile = ENV["USERPROFILE"]?) && !user_profile.empty?
            scoop_shims = Path.new(user_profile).join("scoop", "shims")
            return scoop_shims.expand if Dir.exists?(scoop_shims) && in_path?(scoop_shims)

            user_local_bin = Path.new(user_profile).join(".local", "bin")
            return user_local_bin.expand if Dir.exists?(user_local_bin) && in_path?(user_local_bin)

            user_bin = Path.new(user_profile).join("bin")
            return user_bin.expand if Dir.exists?(user_bin) && in_path?(user_bin)
          end

          # Fallback
          if (local_app_data = ENV["LOCALAPPDATA"]?) && !local_app_data.empty?
            Path.new(local_app_data).join("Microsoft", "WindowsApps").expand
          elsif (user_profile = ENV["USERPROFILE"]?) && !user_profile.empty?
            Path.new(user_profile).join("bin").expand
          else
            Path.new("C:/Windows").expand
          end
        {% else %}
          # Unix / Linux / macOS
          is_root = begin
            LibC.geteuid == 0
          rescue
            false
          end
          if is_root
            Path.new("/usr/local/bin")
          else
            user_local_bin = Path.home.join(".local", "bin")
            if in_path?(user_local_bin)
              user_local_bin
            elsif (File.info?("/usr/local/bin").try(&.permissions.other_write?) rescue false)
              Path.new("/usr/local/bin")
            else
              user_local_bin
            end
          end
        {% end %}
      end

      def self.in_path?(dir : Path) : Bool
        expanded_target = dir.expand.to_s.gsub('\\', '/').rstrip('/').downcase
        env_path = ENV["PATH"]? || ""
        paths = env_path.split(Core::Env.path_sep).map do |p|
          next "" if p.strip.empty?
          Path.new(p.strip).expand.to_s.gsub('\\', '/').rstrip('/').downcase
        end
        paths.includes?(expanded_target)
      end

      def self.find_source_binary(root : Path) : Path?
        exe_name = "lapis#{Core::Env.exe_ext}"

        # 1. Check running executable path first (including test binaries)
        if (self_exe = Process.executable_path)
          self_path = Path.new(self_exe)
          if (self_path.basename == exe_name || self_path.stem.starts_with?("lapis")) && File.exists?(self_path)
            return self_path
          end
        end

        # 2. Check root/bin/lapis[.exe]
        root_bin_exe = root.join("bin", exe_name)
        return root_bin_exe if File.exists?(root_bin_exe)

        # 3. Check current directory
        cwd_exe = Path.new(Dir.current).join(exe_name)
        return cwd_exe if File.exists?(cwd_exe)

        nil
      end

      def self.print_help
        puts <<-HELP
\e[35m=== Lapis: Toolchain Installation Manager ===\e[0m

Usage:
  lapis install [options]
  lapis install addon <specifier> [options]
  lapis install shard <specifier> [options]
  lapis uninstall [options]
  lapis uninstall addon <name> [options]
  lapis uninstall shard <name> [options]

Addon & Shard Installation:
  lapis install addon github:owner/repo[@tag]   Install Godot addon into addons/
  lapis install shard github:owner/repo[@branch] Install Crystal shard dependency into shard.yml
  lapis install addon <specifier> --shard       Install both Godot addon and shard dependency
  lapis install addon <specifier> --bind        Install compiled addon and auto-bind typed classes
  lapis uninstall addon <name>                  Remove addon and unregister from project.godot
  lapis uninstall shard <name>                  Remove dependency from shard.yml

Global Toolchain Options:
  -d, --dir=DIR          Explicit destination directory for executable
  -p, --prefix=PREFIX    Install prefix (executable copied to PREFIX/bin)
  -u, --uninstall        Uninstall Lapis executable and remove global configuration
  -f, --force            Overwrite existing destination binary
  -h, --help             Show this help screen

Defaults:
  Windows: %LOCALAPPDATA%\\Microsoft\\WindowsApps (user-writable, in PATH by default)
  Linux / macOS: /usr/local/bin (root) or ~/.local/bin (non-root)

Examples:
  lapis install                           # Install Lapis CLI globally
  lapis install addon github:sol-vin/crshader
  lapis install shard github:sol-vin/crshader
  lapis install addon github:sol-vin/crshader --shard
  lapis install --uninstall               # Remove installed executable
HELP
      end

      def self.run(args : Array(String)) : Int32
        # Route shard subcommand (both install shard and uninstall shard)
        if args.includes?("shard") || args.includes?("shards")
          is_uninstall = args.includes?("uninstall") || args.includes?("-u") || args.includes?("--uninstall")
          shard_args = args.reject { |a| a == "shard" || a == "shards" || a == "uninstall" || a == "-u" || a == "--uninstall" }
          if is_uninstall
            return ShardManager.uninstall(shard_args)
          else
            return ShardManager.install(shard_args)
          end
        end

        # Route addon subcommand (both install addon and uninstall addon)
        if args.includes?("addon")
          is_uninstall = args.includes?("uninstall") || args.includes?("-u") || args.includes?("--uninstall")
          addon_args = args.reject { |a| a == "addon" || a == "uninstall" || a == "-u" || a == "--uninstall" }
          if is_uninstall
            return InstallAddon.run(["--uninstall"] + addon_args)
          else
            return InstallAddon.run(addon_args)
          end
        end

        explicit_dir : String? = nil
        prefix : String? = nil
        uninstall : Bool = false
        force : Bool = false

        if args.includes?("-h") || args.includes?("--help")
          print_help
          return 0
        end

        parser = OptionParser.new do |opts|
          opts.banner = "Usage: lapis install [options]"
          opts.on("-d DIR", "--dir=DIR", "Explicit installation directory") { |d| explicit_dir = d }
          opts.on("-p PREFIX", "--prefix=PREFIX", "Installation prefix") { |p| prefix = p }
          opts.on("-u", "--uninstall", "Uninstall Lapis toolchain") { uninstall = true }
          opts.on("-f", "--force", "Force overwrite existing binary") { force = true }
          opts.on("-h", "--help", "Show help screen") do
            print_help
            exit 0
          end
        end

        # Pre-check if first argument is uninstall
        if args.includes?("uninstall")
          uninstall = true
          args = args.reject { |a| a == "uninstall" }
        end

        parser.parse(args)

        root = Core::Env::ROOT_DIR
        install_dir = resolve_install_dir(explicit_dir, prefix)
        exe_name = "lapis#{Core::Env.exe_ext}"
        dest_bin = install_dir.join(exe_name)

        if uninstall
          # If not present in resolved dir, check saved config
          if !File.exists?(dest_bin)
            if (cfg = read_config) && (saved_bin = cfg["bin_path"]?)
              if File.exists?(saved_bin)
                dest_bin = Path.new(saved_bin)
              end
            end
          end

          if File.exists?(dest_bin)
            begin
              File.delete(dest_bin)
              is_global = explicit_dir.nil? && prefix.nil?
              if is_global
                clean_config
              elsif (cfg = read_config) && (saved_bin = cfg["bin_path"]?)
                clean_config if Path.new(saved_bin).expand == dest_bin.expand
              end
              Core::Logger.success("Lapis CLI uninstalled successfully from #{dest_bin}.")
              return 0
            rescue ex
              Core::Logger.error("Failed to delete #{dest_bin}: #{ex.message}")
              return 1
            end
          else
            Core::Logger.info("Lapis executable not found at #{dest_bin}. Nothing to uninstall.")
            clean_config if explicit_dir.nil? && prefix.nil?
            return 0
          end
        end

        # Installation Mode
        Core::Logger.step("Install", "Installing Lapis CLI (v#{Lapis::VERSION}) to #{dest_bin}...")

        src_bin = find_source_binary(root)
        unless src_bin && File.exists?(src_bin)
          Core::Logger.step("Build", "Compiling Lapis toolchain prior to installation...")
          target_out = root.join("bin", exe_name)
          FileUtils.mkdir_p(target_out.parent) unless Dir.exists?(target_out.parent)
          build_args = ["build", root.join("tools/lapis/src/lapis.cr").to_s, "-o", target_out.to_s, "--release"]
          res = Core::ProcessRunner.run("crystal", build_args)
          if !res.success? || !File.exists?(target_out)
            Core::Logger.error("Failed to compile #{target_out} for installation.")
            return 1
          end
          src_bin = target_out
        end

        FileUtils.mkdir_p(install_dir) unless Dir.exists?(install_dir)

        # Copy executable to destination
        begin
          if File.exists?(dest_bin)
            File.delete(dest_bin) rescue nil
          end
          FileUtils.cp(src_bin.to_s, dest_bin.to_s)
          File.chmod(dest_bin.to_s, 0o755) unless Core::Env.windows?

          {% if flag?(:windows) %}
            if (local_app_data = ENV["LOCALAPPDATA"]?) && !local_app_data.empty?
              [
                Path.new(local_app_data).join("Microsoft", "WindowsApps", exe_name),
                Path.new(local_app_data).join("Programs", "Lapis", "bin", exe_name),
              ].each do |alt_bin|
                if alt_bin != dest_bin && File.exists?(alt_bin)
                  FileUtils.cp(src_bin.to_s, alt_bin.to_s) rescue nil
                end
              end
            end
          {% end %}
        rescue ex
          Core::Logger.error("Failed to copy #{src_bin} -> #{dest_bin}: #{ex.message}")
          if Core::Env.windows? && ex.message.to_s.includes?("Access is denied")
            Core::Logger.info("Tip: If 'lapis.exe' is currently running, close other terminal instances or specify --dir.")
          end
          return 1
        end

        # Save configuration and stage matching runtime bridge/plugin cache for global default installation
        if explicit_dir.nil? && prefix.nil?
          save_config(root, dest_bin)
          cache_dir = Core::Env.user_runtime_cache_dir(Core::Env::EMBEDDED_REPO_GODOT_VERSION)
          FileUtils.mkdir_p(cache_dir) unless Dir.exists?(cache_dir)
          runtime_sources = [root.join("bin"), root.join("addons/crystal_integration/bin"), src_bin.parent]
          emb_name = Core::ToolChecker.embedded_compiler_filename
          extra_platform_libs = if Core::Env.windows?
                                  ["gc.dll", "iconv-2.dll", "pcre2-8.dll", "libz.dll", "yaml.dll", "libffi-8.dll", "libcrypto-4-x64.dll", "libssl-4-x64.dll"]
                                elsif Core::Env.linux?
                                  ["libgc.so", "libgc.so.1", "libpcre2-8.so", "libpcre2-8.so.0"]
                                else
                                  ["libgc.1.dylib", "libgc.dylib", "libpcre2-8.a"]
                                end
          ([Core::Env.bridge_file, Core::Env.plugin_file, emb_name] + extra_platform_libs).each do |fn|
            if src_lib = runtime_sources.compact_map { |d| d.join(fn) if File.exists?(d.join(fn)) }.first?
              FileUtils.cp(src_lib.to_s, cache_dir.join(fn).to_s) rescue nil
              {% if flag?(:darwin) %}
                if fn != emb_name && fn.ends_with?(".dylib")
                  FileUtils.cp(src_lib.to_s, install_dir.join(fn).to_s) rescue nil
                end
              {% end %}
              {% if flag?(:linux) %}
                rel_lib_dir = install_dir.parent.join("lib", "lapis")
                FileUtils.mkdir_p(rel_lib_dir) rescue nil
                FileUtils.cp(src_lib.to_s, rel_lib_dir.join(fn).to_s) if Dir.exists?(rel_lib_dir) rescue nil
              {% end %}
              {% if flag?(:windows) %}
                if (local_app_data = ENV["LOCALAPPDATA"]?) && !local_app_data.empty?
                  prog_bin = Path.new(local_app_data).join("Programs", "Lapis", "bin")
                  FileUtils.cp(src_lib.to_s, prog_bin.join(fn).to_s) if Dir.exists?(prog_bin) rescue nil
                end
              {% end %}
            end
          end
          {% if flag?(:darwin) %}
            runtime_sources.each do |rdir|
              next unless Dir.exists?(rdir)
              Dir.each_child(rdir) do |fn|
                next unless fn.starts_with?("lib") && (fn.ends_with?(".dylib") || fn.ends_with?(".a"))
                next if fn.in?("libgodot.dylib", "libgame.dylib", "game.dylib")
                FileUtils.cp(rdir.join(fn).to_s, cache_dir.join(fn).to_s) rescue nil
              end
            end
          {% end %}
          {% if flag?(:windows) %}
            win_libs_src = root.join("rsrc/windows/libs")
            if Dir.exists?(win_libs_src) && (local_app_data = ENV["LOCALAPPDATA"]?) && !local_app_data.empty?
              prog_lib = Path.new(local_app_data).join("Programs", "Lapis", "lib")
              FileUtils.mkdir_p(prog_lib) rescue nil
              Dir.each_child(win_libs_src) do |lf|
                next unless lf.ends_with?(".lib")
                FileUtils.cp(win_libs_src.join(lf).to_s, prog_lib.join(lf).to_s) rescue nil
              end
            end
          {% end %}
        end

        Core::Logger.success("Lapis CLI (v#{Lapis::VERSION}) installed successfully!")
        puts "  Destination: \e[32m#{dest_bin}\e[0m"

        if in_path?(install_dir)
          puts "  PATH Status: \e[32mVerified in PATH\e[0m"
          puts "\nYou can now run \e[1;36mlapis\e[0m from any directory or terminal."
        else
          puts "  PATH Status: \e[33mNot in PATH\e[0m"
          puts "\n\e[33mNotice: '#{install_dir}' is not currently in your system PATH.\e[0m"
          if Core::Env.windows?
            puts "To add it to your PATH in PowerShell, run:"
            puts "  [Environment]::SetEnvironmentVariable(\"Path\", $env:Path + \";#{install_dir}\", [EnvironmentVariableTarget]::User)"
          else
            puts "To add it to your PATH, add this line to your ~/.bashrc or ~/.zshrc:"
            puts "  export PATH=\"#{install_dir}:$PATH\""
          end
        end

        0
      end
    end
  end
end
