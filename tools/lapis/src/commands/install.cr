require "../core/env"
require "../core/logger"
require "../core/process_runner"
require "../core/baked_file_system"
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

      def self.save_config(libgodot_path : Path, bin_path : Path, version_override : String? = nil) : Void
        dir = config_dir
        FileUtils.mkdir_p(dir) unless Dir.exists?(dir)
        ver = version_override || repo_version(libgodot_path) || Lapis::VERSION
        cfg = {
          "version"       => ver,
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

      def self.same_file_path?(a : Path, b : Path) : Bool
        na = a.expand.to_s.gsub('\\', '/').rstrip('/')
        nb = b.expand.to_s.gsub('\\', '/').rstrip('/')
        Core::Env.windows? ? (na.downcase == nb.downcase) : (na == nb)
      end

      def self.repo_version(root : Path) : String?
        shard_yml = root.join("shard.yml")
        return nil unless File.exists?(shard_yml)
        content = File.read(shard_yml) rescue ""
        return nil unless content =~ /^name:\s*["']?lapis["']?\s*$/m
        content[/^version:\s*["']?([^\s"']+)["']?/m, 1]?
      end

      def self.binary_version(bin_path : Path) : String?
        return nil unless File.exists?(bin_path)
        res = Core::ProcessRunner.capture(bin_path.to_s, ["--version"])
        return nil unless res[:status].success?
        res[:output][/Lapis\s+v?(\d+\.\d+\.\d+(?:[-+][^\s]+)?)/i, 1]?
      rescue
        nil
      end

      # Returns all `lapis` executables found across ENV["PATH"] in lookup order (deduplicated).
      def self.all_binaries_in_path(exe_name : String = "lapis#{Core::Env.exe_ext}") : Array(Path)
        found = [] of Path
        seen = Set(String).new
        env_path = ENV["PATH"]? || ""
        env_path.split(Core::Env.path_sep).each do |raw_dir|
          trimmed = raw_dir.strip.gsub(/^"|"$/, "")
          next if trimmed.empty?
          dir = begin
            Path.new(trimmed).expand
          rescue
            next
          end
          next unless Dir.exists?(dir)
          cand = dir.join(exe_name)
          next unless File.exists?(cand)
          key = cand.expand.to_s.gsub('\\', '/')
          key = key.downcase if Core::Env.windows?
          next if seen.includes?(key)
          seen << key
          found << cand.expand
        end
        found
      end

      # Atomically replaces `dest_bin` with `src_bin`, safely handling running executables on Windows via `.old` rename.
      def self.safe_replace_executable(src_bin : Path, dest_bin : Path) : Bool
        return false unless File.exists?(src_bin)
        return true if File.exists?(dest_bin) && same_file_path?(src_bin, dest_bin)

        FileUtils.mkdir_p(dest_bin.parent) unless Dir.exists?(dest_bin.parent)
        if Core::Env.windows?
          old_bin = Path.new(dest_bin.to_s + ".old")
          File.delete(old_bin) if File.exists?(old_bin) rescue nil
          if File.exists?(dest_bin)
            deleted = begin
              File.delete(dest_bin)
              true
            rescue
              false
            end
            unless deleted
              File.rename(dest_bin.to_s, old_bin.to_s)
            end
          end
          FileUtils.cp(src_bin.to_s, dest_bin.to_s)
          File.delete(old_bin) if File.exists?(old_bin) rescue nil
        else
          tmp_bin = Path.new("#{dest_bin}.tmp_#{Process.pid}")
          FileUtils.cp(src_bin.to_s, tmp_bin.to_s)
          File.chmod(tmp_bin.to_s, 0o755)
          File.rename(tmp_bin.to_s, dest_bin.to_s)
        end
        true
      rescue
        false
      end

      # Compiles the Lapis CLI from `root/tools/lapis/src/lapis.cr` into `target_out`.
      def self.compile_cli_binary(root : Path, target_out : Path) : Bool
        src_entry = root.join("tools/lapis/src/lapis.cr")
        return false unless File.exists?(src_entry) && Process.find_executable("crystal")
        FileUtils.mkdir_p(target_out.parent) unless Dir.exists?(target_out.parent)
        tmp_out = Path.new("#{target_out}.build_#{Process.pid}#{Core::Env.exe_ext}")
        begin
          ok = false
          if Core::Env.windows?
            static_res = Core::ProcessRunner.capture("crystal", ["build", "--release", "--static", "--link-flags", "/STACK:0x2000000", src_entry.to_s, "-o", tmp_out.to_s], chdir: root.to_s)
            ok = static_res[:status].success? && File.exists?(tmp_out)
            unless ok
              dyn_res = Core::ProcessRunner.capture("crystal", ["build", "--release", "--link-flags", "/STACK:0x2000000", src_entry.to_s, "-o", tmp_out.to_s], chdir: root.to_s)
              ok = dyn_res[:status].success? && File.exists?(tmp_out)
            end
          else
            res = Core::ProcessRunner.capture("crystal", ["build", "--release", src_entry.to_s, "-o", tmp_out.to_s], chdir: root.to_s)
            ok = res[:status].success? && File.exists?(tmp_out)
          end
          return false unless ok
          safe_replace_executable(tmp_out, target_out)
        ensure
          File.delete(tmp_out) if File.exists?(tmp_out) rescue nil
          tmp_pdb = Path.new(tmp_out.to_s.sub(/\.exe$/i, ".pdb"))
          File.delete(tmp_pdb) if tmp_pdb != tmp_out && File.exists?(tmp_pdb) rescue nil
        end
      end

      # Synchronizes `src_bin` across `primary_dest` and all existing `lapis` binaries in PATH so no stale binary can shadow it.
      def self.sync_global_installations(src_bin : Path, primary_dest : Path? = nil) : NamedTuple(updated: Array(Path), failed_shadowing: Array(Path))
        exe_name = "lapis#{Core::Env.exe_ext}"
        path_bins = all_binaries_in_path(exe_name)
        targets = [] of Path
        seen = Set(String).new

        add_target = ->(p : Path) do
          exp = p.expand
          key = exp.to_s.gsub('\\', '/')
          key = key.downcase if Core::Env.windows?
          unless seen.includes?(key)
            seen << key
            targets << exp
          end
        end

        add_target.call(primary_dest) if primary_dest
        path_bins.each { |pb| add_target.call(pb) }
        if (cfg = read_config) && (saved = cfg["bin_path"]?) && !saved.empty?
          sp = Path.new(saved)
          add_target.call(sp) if File.exists?(sp)
        end
        {% if flag?(:windows) %}
          if (local_app_data = ENV["LOCALAPPDATA"]?) && !local_app_data.empty?
            [
              Path.new(local_app_data).join("Microsoft", "WindowsApps", exe_name),
              Path.new(local_app_data).join("Programs", "Lapis", "bin", exe_name),
            ].each do |alt_bin|
              add_target.call(alt_bin) if File.exists?(alt_bin)
            end
          end
        {% end %}

        updated = [] of Path
        failed_shadowing = [] of Path
        primary_index = if primary_dest
                          path_bins.index { |pb| same_file_path?(pb, primary_dest) } || path_bins.size
                        else
                          path_bins.size
                        end

        targets.each do |tgt|
          if safe_replace_executable(src_bin, tgt)
            updated << tgt
          else
            if (idx = path_bins.index { |pb| same_file_path?(pb, tgt) }) && idx < primary_index
              failed_shadowing << tgt
            end
          end
        end

        {updated: updated, failed_shadowing: failed_shadowing}
      end

      def self.sync_global_runtime_cache(root : Path, src_bin : Path, install_dir : Path) : Void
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

      # Automatically rebuilds and syncs the global Lapis CLI if a local Lapis checkout is at a newer version than the running binary.
      def self.auto_sync_from_local_repo(args : Array(String)) : Int32?
        return nil if ENV["LAPIS_AUTO_SYNCED"]? == "1" || ENV["LAPIS_NO_AUTO_SYNC"]? == "1" || ENV["CI"]? == "true"
        return nil if args.any? { |a| a == "-h" || a == "--help" }

        subcmd = args.find { |a| !a.starts_with?("-") }
        return nil unless subcmd && subcmd.in?("editor", "run", "build", "sync", "deps", "doctor", "upgrade", "package", "scaffold", "new", "init")

        if self_exe = Process.executable_path
          sp = Path.new(self_exe)
          return nil if sp.stem != "lapis" || sp.to_s.gsub('\\', '/').includes?("/scratch/")
        end

        repo_dir = Core::Env.is_libgodot_repo?(Core::Env::ROOT_DIR) ? Core::Env::ROOT_DIR : Core::Env.global_libgodot_path
        return nil unless repo_dir && Dir.exists?(repo_dir) && Core::Env.is_libgodot_repo?(repo_dir)

        target_ver = repo_version(repo_dir)
        return nil unless target_ver && Core::BakedFileSystem.version_older?(Lapis::VERSION, target_ver)

        exe_name = "lapis#{Core::Env.exe_ext}"
        repo_bin = repo_dir.join("bin", exe_name)
        unless File.exists?(repo_bin) && binary_version(repo_bin) == target_ver
          return nil unless Process.find_executable("crystal")
          Core::Logger.step("AutoSync", "Local Lapis repository is newer (v#{Lapis::VERSION} -> v#{target_ver}); rebuilding & syncing global CLI...")
          unless compile_cli_binary(repo_dir, repo_bin) && binary_version(repo_bin) == target_ver
            Core::Logger.warn("Notice: Automatic Lapis CLI rebuild did not complete; continuing with v#{Lapis::VERSION}.")
            return nil
          end
        else
          Core::Logger.step("AutoSync", "Syncing global Lapis CLI to local repository build (v#{Lapis::VERSION} -> v#{target_ver})...")
        end

        default_dest = resolve_install_dir(nil, nil).join(exe_name)
        sync_global_installations(repo_bin, default_dest)
        sync_global_runtime_cache(repo_dir, repo_bin, default_dest.parent)
        save_config(repo_dir, default_dest, target_ver)

        child_env = {"LAPIS_AUTO_SYNCED" => "1"}
        status = Process.run(
          repo_bin.to_s,
          args,
          env: child_env,
          input: Process::Redirect::Inherit,
          output: Process::Redirect::Inherit,
          error: Process::Redirect::Inherit
        )
        status.exit_code? || (status.success? ? 0 : 1)
      rescue
        nil
      end

      def self.find_source_binary(root : Path) : Path?
        exe_name = "lapis#{Core::Env.exe_ext}"
        root_bin_exe = root.join("bin", exe_name)

        # Prefer root/bin/lapis[.exe] when inside the Lapis repository and it matches the repository version
        if Core::Env.is_libgodot_repo?(root) && File.exists?(root_bin_exe)
          if (rv = repo_version(root)) && binary_version(root_bin_exe) == rv
            return root_bin_exe
          end
        end

        # Check running executable path (including test binaries)
        if (self_exe = Process.executable_path)
          self_path = Path.new(self_exe)
          if (self_path.basename == exe_name || self_path.stem.starts_with?("lapis")) && File.exists?(self_path)
            return self_path
          end
        end

        return root_bin_exe if File.exists?(root_bin_exe)

        # Check current directory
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

        sync_existing : Bool = false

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
          opts.on("--sync-existing", "Refresh already-installed global Lapis binaries if present") { sync_existing = true }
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

        if sync_existing
          return 0 if ENV["CI"]? == "true"
          has_existing = !read_config.nil? || !all_binaries_in_path(exe_name).empty?
          return 0 unless has_existing
        end

        # Installation Mode
        target_ver_label = (Core::Env.is_libgodot_repo?(root) ? repo_version(root) : nil) || Lapis::VERSION
        Core::Logger.step("Install", "Installing Lapis CLI (v#{target_ver_label}) to #{dest_bin}...")

        is_global = explicit_dir.nil? && prefix.nil?
        src_bin : Path? = nil

        if is_global && Core::Env.is_libgodot_repo?(root)
          repo_bin = root.join("bin", exe_name)
          rv = repo_version(root)
          shard_mtime = File.info?(root.join("shard.yml").to_s).try(&.modification_time)
          bin_mtime = File.info?(repo_bin.to_s).try(&.modification_time)
          needs_repo_build = force || !File.exists?(repo_bin) ||
                             (shard_mtime && bin_mtime && bin_mtime < shard_mtime) ||
                             (rv && binary_version(repo_bin) != rv)
          if needs_repo_build && Process.find_executable("crystal")
            Core::Logger.step("Build", "Compiling latest Lapis CLI (v#{rv || target_ver_label}) from repository...")
            if compile_cli_binary(root, repo_bin)
              src_bin = repo_bin
            end
          elsif File.exists?(repo_bin)
            src_bin = repo_bin
          end
        end

        src_bin ||= find_source_binary(root)
        unless src_bin && File.exists?(src_bin)
          Core::Logger.step("Build", "Compiling Lapis toolchain prior to installation...")
          target_out = root.join("bin", exe_name)
          unless compile_cli_binary(root, target_out)
            Core::Logger.error("Failed to compile #{target_out} for installation.")
            return 1
          end
          src_bin = target_out
        end

        FileUtils.mkdir_p(install_dir) unless Dir.exists?(install_dir)

        # Copy executable to destination (and sync all global PATH installations when installing globally)
        unless safe_replace_executable(src_bin, dest_bin)
          Core::Logger.error("Failed to install #{src_bin} -> #{dest_bin}.")
          if Core::Env.windows?
            Core::Logger.info("Tip: Check directory permissions or specify --dir.")
          end
          return 1
        end

        # Save configuration and stage matching runtime bridge/plugin cache for global default installation
        if is_global
          sync_res = sync_global_installations(src_bin, dest_bin)
          sync_res[:failed_shadowing].each do |shadow_bin|
            Core::Logger.warn("Shadowed PATH binary could not be updated (check permissions): #{shadow_bin}")
          end
          save_config(root, dest_bin, target_ver_label)
          sync_global_runtime_cache(root, src_bin, install_dir)
        end

        Core::Logger.success("Lapis CLI (v#{target_ver_label}) installed successfully!")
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
