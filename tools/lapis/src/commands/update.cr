require "../core/env"
require "../core/logger"
require "../core/process_runner"
require "../core/tool_checker"
require "../core/godot_finder"
require "../core/baked_file_system"
require "./install"
require "./get"
require "./upgrade"
require "file_utils"
require "option_parser"
require "compress/zip"
require "compress/gzip"
require "http/client"

module Lapis
  module Commands
    module Update
      REPO = "sol-vin/lapis"

      def self.print_help
        puts <<-HELP
\e[35m=== Lapis: Toolchain & Dependency Update Manager ===\e[0m

Usage:
  lapis update [subcommand] [options]

Subcommands:
  (no subcmd)           Check and update Lapis executable and Crystal compiler
  self, cli             Update the Lapis CLI executable itself (includes built-in Ameba & Security LSP)
  lsp                   Verify built-in Lapis Ameba & Security LSP status
  crystal               Check and update Crystal programming language compiler
  project, upgrade      Upgrade the current Godot + Crystal project (alias for 'lapis upgrade')
  all                   Update toolchain (self, LSP, Crystal) and run full project upgrade ('lapis upgrade --full')

Options:
  --all                 Include full project upgrade after toolchain update (same as 'lapis update all')
  -p, --path=DIR        Target Godot project directory for 'project' or 'all'
  --check               Check for available updates without applying them
  -f, --force           Force reinstallation even if already up to date
  -y, --yes             Automatically accept package manager prompts
  -v, --version=TAG     Target specific release version
  --build               Rebuild Lapis executable from local source if inside repository
  -h, --help            Show this help screen

Examples:
  lapis update
  lapis update all
  lapis update self
  lapis update crystal
  lapis update project
  lapis update --check
HELP
      end

      # Resolves the active Lapis CLI binary to update (preferring explicit test target or running Lapis binary).
      def self.resolve_active_lapis_binary(root : Path) : Path?
        if (override = ENV["LAPIS_UPDATE_TARGET_EXE"]?) && !override.strip.empty?
          cand = Path.new(override.strip).expand
          return cand if File.exists?(cand)
        end

        exe_name = "lapis#{Core::Env.exe_ext}"
        if self_exe = Process.executable_path
          sp = Path.new(self_exe).expand
          if (sp.basename.downcase == exe_name.downcase || sp.stem.downcase.starts_with?("lapis")) && File.exists?(sp)
            return sp
          end
        end

        Commands::Install.find_source_binary(root)
      end

      # Builds the release download URL, honoring `LAPIS_UPDATE_BASE_URL` for isolated test servers.
      def self.release_asset_url(target_version : String?, archive_name : String) : String
        if (base = ENV["LAPIS_UPDATE_BASE_URL"]?) && !base.strip.empty?
          clean_base = base.strip.rstrip('/')
          if target_version && !target_version.strip.empty? && target_version.strip.downcase != "latest"
            clean_tag = target_version.strip.sub(/\Av(?=\d+\.\d+)/i, "")
            "#{clean_base}/#{clean_tag}/#{archive_name}"
          else
            "#{clean_base}/#{archive_name}"
          end
        else
          Get.asset_url(REPO, target_version, archive_name)
        end
      end

      # Extracts the semantic Lapis CLI version from an unpacked release archive (`shard.yml` or binary `--version`).
      def self.detect_extracted_lapis_version(extracted_dir : Path, new_bin : Path) : String?
        shard_candidates = [extracted_dir.join("shard.yml")]
        Dir.glob(extracted_dir.to_s.gsub('\\', '/') + "/**/shard.yml").each do |sp|
          p = Path.new(sp)
          shard_candidates << p unless shard_candidates.includes?(p)
        end

        shard_candidates.each do |sp|
          next unless File.exists?(sp)
          content = File.read(sp) rescue ""
          next unless content =~ /^name:\s*["']?lapis["']?\s*$/m
          if ver = content[/^version:\s*["']?([^\s"']+)["']?/m, 1]?
            return ver
          end
        end

        Commands::Install.binary_version(new_bin)
      end

      # Synchronizes companion GDExtension bridge, editor plugin, embedded compiler, and CRT libraries
      # from an extracted Lapis archive into `dest_dir` and the versioned per-user runtime cache.
      def self.sync_extracted_companion_assets(
        temp_extracted_dir : Path,
        dest_dir : Path,
        isolated : Bool = false,
      ) : String?
        detected_godot_ver : String? = nil

        ver_candidates = [temp_extracted_dir.join("godot-version.yml")]
        Dir.glob(temp_extracted_dir.to_s.gsub('\\', '/') + "/**/godot-version.yml").each do |vp|
          p = Path.new(vp)
          ver_candidates << p unless ver_candidates.includes?(p)
        end
        ver_candidates.each do |vp|
          next unless File.exists?(vp)
          if ((File.read(vp) rescue "") =~ /version:\s*["']?([^"'\r\n]+)["']?/)
            detected_godot_ver = $1.strip
            break
          end
        end

        FileUtils.mkdir_p(dest_dir) unless Dir.exists?(dest_dir)
        Dir.glob(temp_extracted_dir.to_s.gsub('\\', '/') + "/**/*.{dll,so,dylib}").each do |lib_path|
          fn = File.basename(lib_path)
          next if fn.starts_with?("game.")
          if fn.starts_with?("crystal_bridge.") && detected_godot_ver.nil?
            detected_godot_ver = Core::GodotFinder.detect_embedded_godot_version(lib_path)
          end
          target_lib = dest_dir.join(fn)
          begin
            FileUtils.cp(lib_path, target_lib.to_s)
            File.chmod(target_lib, 0o755) unless Core::Env.windows?
          rescue ex
            Core::Logger.warn("Could not overwrite #{target_lib} (close Godot Editor and re-run 'lapis update self'): #{ex.message}")
          end
        end

        cache_dir = Core::Env.user_runtime_cache_dir(detected_godot_ver || Core::Env::EMBEDDED_REPO_GODOT_VERSION)
        FileUtils.mkdir_p(cache_dir) unless Dir.exists?(cache_dir)
        Dir.glob(temp_extracted_dir.to_s.gsub('\\', '/') + "/**/*.{dll,so,dylib,a}").each do |lib_path|
          fn = File.basename(lib_path)
          next if fn.starts_with?("game.")
          cache_target = cache_dir.join(fn)
          begin
            FileUtils.cp(lib_path, cache_target.to_s)
            File.chmod(cache_target, 0o755) if !Core::Env.windows? && !fn.ends_with?(".a")
          rescue ex
            Core::Logger.warn("Could not overwrite #{cache_target} (close Godot Editor and re-run 'lapis update self'): #{ex.message}")
          end
          {% if flag?(:windows) %}
            if !isolated && (local_app_data = ENV["LOCALAPPDATA"]?) && !local_app_data.empty?
              prog_bin = Path.new(local_app_data).join("Programs", "Lapis", "bin")
              if Dir.exists?(prog_bin) && prog_bin.expand != dest_dir.expand
                begin
                  FileUtils.cp(lib_path, prog_bin.join(fn).to_s)
                rescue ex
                  Core::Logger.warn("Could not overwrite #{prog_bin.join(fn)} (close Godot Editor and re-run 'lapis update self'): #{ex.message}")
                end
              end
            end
          {% end %}
        end

        if Core::Env.windows?
          if stub_src = Dir.glob(temp_extracted_dir.to_s.gsub('\\', '/') + "/**/lapis_installer_stub.exe").first?
            FileUtils.cp(stub_src, dest_dir.join("lapis_installer_stub.exe").to_s) rescue nil
          end

          win_libs_glob = Dir.glob(temp_extracted_dir.to_s.gsub('\\', '/') + "/**/*.lib")
          unless win_libs_glob.empty?
            cache_wlib = cache_dir.join("lib/windows")
            cache_lib = cache_dir.join("lib")
            FileUtils.mkdir_p(cache_wlib) rescue nil
            FileUtils.mkdir_p(cache_lib) rescue nil
            app_wlib = dest_dir.basename.downcase == "bin" ? dest_dir.parent.join("lib") : nil
            if aw = app_wlib
              FileUtils.mkdir_p(aw) if Dir.exists?(aw) || Dir.exists?(dest_dir.parent.join("addons")) rescue nil
            end
            win_libs_glob.each do |lp|
              bname = File.basename(lp)
              FileUtils.cp(lp, cache_wlib.join(bname).to_s) rescue nil
              FileUtils.cp(lp, cache_lib.join(bname).to_s) rescue nil
              if (aw = app_wlib) && Dir.exists?(aw)
                FileUtils.cp(lp, aw.join(bname).to_s) rescue nil
              end
            end
          end
        end

        # Refresh bundled crystal_integration addon inside {app}/addons or {prefix}/share/lapis/addons if present
        extracted_addon = temp_extracted_dir.join("addons", "crystal_integration")
        if Dir.exists?(extracted_addon) && dest_dir.basename.downcase == "bin"
          [
            dest_dir.parent.join("addons", "crystal_integration"),
            dest_dir.parent.join("share", "lapis", "addons", "crystal_integration"),
          ].each do |installed_addon_dir|
            next unless Dir.exists?(installed_addon_dir)
            Dir.glob(extracted_addon.to_s.gsub('\\', '/') + "/**/*").each do |item|
              next if Dir.exists?(item)
              rel = Path.new(item).relative_to(extracted_addon)
              dst_item = installed_addon_dir.join(rel)
              FileUtils.mkdir_p(dst_item.parent) rescue nil
              FileUtils.cp(item, dst_item.to_s) rescue nil
            end
          end
        end

        detected_godot_ver
      end

      # Self-updates the Lapis executable
      def self.update_self(
        check_only : Bool = false,
        force : Bool = false,
        target_version : String? = nil,
        build_local : Bool = false,
      ) : Int32
        root = Core::Env::ROOT_DIR
        exe_name = "lapis#{Core::Env.exe_ext}"
        isolated = ENV["LAPIS_UPDATE_ISOLATED"]? == "1"
        current_exe = resolve_active_lapis_binary(root)

        unless current_exe && File.exists?(current_exe)
          Core::Logger.error("Could not locate currently running Lapis executable.")
          return 1
        end

        Core::Logger.step("Update:Self", "Checking for Lapis updates (current: v#{Lapis::VERSION} at #{current_exe})...")

        # Cleanup any lingering .old executables from previous updates on Windows
        if Core::Env.windows?
          old_file = Path.new(current_exe.to_s + ".old")
          File.delete(old_file) if File.exists?(old_file) rescue nil
        end

        # Local repository rebuild option
        if build_local && Core::Env.is_libgodot_repo?(root)
          Core::Logger.step("Update:Self", "Rebuilding Lapis CLI from local repository source...")
          repo_bin = root.join("bin", exe_name)
          if Commands::Install.compile_cli_binary(root, repo_bin)
            if isolated
              Commands::Install.safe_replace_executable(repo_bin, current_exe)
            else
              Commands::Install.sync_global_installations(repo_bin, current_exe)
              Commands::Install.sync_global_runtime_cache(root, repo_bin, current_exe.parent)
              Commands::Install.save_config(root, current_exe)
            end
            Core::Logger.success("Lapis CLI successfully rebuilt and updated at #{current_exe}!")
            return 0
          else
            Core::Logger.error("Failed to rebuild Lapis CLI from #{root}.")
            return 1
          end
        end

        archive_name = if Core::Env.windows?
                         "lapis-windows-x86_64.zip"
                       elsif Core::Env.macos?
                         "lapis-macos.zip"
                       else
                         "lapis-linux-x86_64.tar.gz"
                       end

        url = release_asset_url(target_version, archive_name)

        if check_only
          Core::Logger.info("Latest release URL: #{url}")
          Core::Logger.info("Current version: v#{Lapis::VERSION}")
          return 0
        end

        temp_work_dir = Path.new(Dir.tempdir).join("lapis_self_update_#{Process.pid}_#{Time.utc.to_unix_ms}")
        temp_archive = temp_work_dir.join(archive_name)
        temp_extracted_dir = temp_work_dir.join("extracted")

        begin
          FileUtils.mkdir_p(temp_work_dir)
          Core::Logger.step("Update:Self", "Downloading latest Lapis release from #{url}...")
          unless Get.download_file(url, temp_archive) && File.exists?(temp_archive)
            Core::Logger.error("Failed to download Lapis release archive from #{url}.")
            return 1
          end

          FileUtils.mkdir_p(temp_extracted_dir)
          unless Get.extract_archive(temp_archive, temp_extracted_dir)
            Core::Logger.error("Failed to extract Lapis release archive #{temp_archive.basename}.")
            return 1
          end

          # Find extracted lapis binary
          direct_bin = temp_extracted_dir.join(exe_name)
          new_bin_str = File.exists?(direct_bin) ? direct_bin.to_s : Dir.glob(temp_extracted_dir.to_s.gsub('\\', '/') + "/**/#{exe_name}").first?
          unless new_bin_str && File.exists?(new_bin_str)
            Core::Logger.error("Could not find #{exe_name} in extracted archive.")
            return 1
          end
          new_bin = Path.new(new_bin_str)

          # Prevent accidental version downgrades and short-circuit redundant replacements unless --force or explicit version
          extracted_ver = detect_extracted_lapis_version(temp_extracted_dir, new_bin)
          has_explicit_tag = !(target_version.nil? || target_version.strip.empty? || target_version.strip.downcase == "latest")
          if extracted_ver && !force && !has_explicit_tag
            cmp = Core::BakedFileSystem.compare_versions(extracted_ver, Lapis::VERSION)
            if cmp < 0
              Core::Logger.info("Current Lapis CLI (v#{Lapis::VERSION}) is newer than published release (v#{extracted_ver}). Skipping downgrade (use --force to overwrite).")
              return 0
            elsif cmp == 0
              sync_extracted_companion_assets(temp_extracted_dir, current_exe.parent, isolated: isolated)
              Core::Logger.success("Lapis CLI is already up to date (v#{Lapis::VERSION})!")
              return 0
            end
          end

          # Replace binary safely and sync all PATH installations
          unless Commands::Install.safe_replace_executable(new_bin, current_exe)
            Core::Logger.error("Failed to replace #{current_exe}.")
            return 1
          end
          Commands::Install.sync_global_installations(new_bin, current_exe) unless isolated

          # Refresh companion GDExtension bridge, editor plugin, embedded compiler, and CRT libraries
          detected_godot_ver = sync_extracted_companion_assets(temp_extracted_dir, current_exe.parent, isolated: isolated)

          # Clean stale global config.json if its libgodot_path points to an older Godot checkout
          if !isolated && (cfg = Commands::Install.read_config) && (lp = cfg["libgodot_path"]?) && !lp.empty?
            target_gv = detected_godot_ver || Core::Env::EMBEDDED_REPO_GODOT_VERSION
            ver_yml = Path.new(lp).join("godot-version.yml")
            if File.exists?(ver_yml) && ((File.read(ver_yml) rescue "") =~ /version:\s*["']?([^"'\r\n]+)["']?/)
              Commands::Install.clean_config if $1.strip != target_gv
            end
          end

          ver_suffix = extracted_ver ? " (v#{extracted_ver})" : ""
          Core::Logger.success("Lapis CLI#{ver_suffix} successfully updated at #{current_exe}!")
          0
        rescue ex
          Core::Logger.error("Self-update failed: #{ex.message}")
          1
        ensure
          FileUtils.rm_rf(temp_work_dir) if Dir.exists?(temp_work_dir) rescue nil
        end
      end

      def self.scoop_root_dir : Path?
        if (scoop_env = ENV["SCOOP"]?) && !scoop_env.strip.empty?
          p = Path.new(scoop_env.strip)
          return p if (Dir.exists?(p) rescue false)
        end
        if (user_profile = ENV["USERPROFILE"]?) && !user_profile.strip.empty?
          p = Path.new(user_profile.strip).join("scoop")
          return p if (Dir.exists?(p) rescue false)
        end
        nil
      end

      def self.scoop_package_installed?(pkg : String) : Bool
        return false unless sr = scoop_root_dir
        return true if (Dir.exists?(sr.join("apps", pkg)) rescue false)
        [".exe", ".cmd", ".bat", ".ps1"].any? do |ext|
          File.exists?(sr.join("shims", "#{pkg}#{ext}")) rescue false
        end
      end

      def self.has_tool?(name : String) : Bool
        if Core::ProcessRunner.find_executable(name)
          return true
        end

        if Core::Env.windows?
          return !Core::ProcessRunner.resolve_windows_command(name).nil?
        end

        false
      rescue
        false
      end

      # Verifies built-in Ameba & Security Language Server (LSP) status
      def self.update_lsp(check_only : Bool = false) : Int32
        lsp_status = Core::ToolChecker.check_lsp
        Core::Logger.step("Update:LSP", "Checking built-in Lapis Ameba & Security LSP status...")
        Core::Logger.success("Built-in Lapis LSP verified (#{lsp_status.version}).")
        if !check_only
          Core::Logger.info("Lapis LSP is embedded directly in the Lapis CLI and updates automatically with 'lapis update self'.")
        end
        0
      end

      # Checks and updates Crystal compiler
      def self.update_crystal(
        check_only : Bool = false,
        auto_yes : Bool = false,
        force : Bool = false,
      ) : Int32
        crystal_exe = Core::ToolChecker.find_crystal
        override_portable = ENV["LAPIS_CRYSTAL_PORTABLE_URL"]?.try(&.strip)
        has_portable_override = !(override_portable.nil? || override_portable.empty?)

        unless crystal_exe || (Core::Env.windows? && has_portable_override)
          emb_compiler = ENV["LAPIS_DISABLE_EMBEDDED_COMPILER_FALLBACK"]? == "1" ? nil : Core::ToolChecker.find_embedded_compiler
          if emb_compiler
            Core::Logger.step("Update:Crystal", "Embedded Crystal compiler (v#{Core::ToolChecker::TARGET_CRYSTAL_VERSION}) verified at #{emb_compiler} (standalone 'crystal' CLI optional).")
            return 0
          end
          Core::Logger.error("Crystal compiler not found in PATH.")
          Core::Logger.info("Install Crystal from https://crystal-lang.org/install/ or reinstall Lapis with embedded compiler.")
          return 1
        end

        detected_semver : String? = nil
        if ce = crystal_exe
          c_ver_out = (Core::ProcessRunner.capture(ce, ["--version"])[:output] rescue "")
          current_ver = c_ver_out.lines.first?.try(&.strip) || "Unknown version"
          if m = current_ver.match(/Crystal\s+([0-9]+\.[0-9]+\.[0-9]+)/i)
            detected_semver = m[1]
          end
          Core::Logger.step("Update:Crystal", "Current compiler: #{current_ver} (#{ce})")
        end

        target_ver = Core::ToolChecker::TARGET_CRYSTAL_VERSION
        if !has_portable_override && ENV["LAPIS_OFFLINE"]? == "1" && !check_only
          ver_label = detected_semver ? "v#{detected_semver}" : "verified"
          Core::Logger.success("Crystal compiler verified offline (#{ver_label}).")
          return 0
        end

        if !force && !check_only && !has_portable_override && (ds = detected_semver) &&
           Core::ToolChecker.compare_semver(ds, target_ver) >= 0
          Core::Logger.success("Crystal compiler is already up to date (v#{ds})!")
          return 0
        end

        # Detect package manager
        cmd : String? = nil
        args = [] of String

        if Core::Env.windows?
          is_scoop_crystal = !has_portable_override && (
            (crystal_exe.try(&.downcase.includes?("scoop")) || false) ||
            scoop_package_installed?("crystal")
          )
          is_choco_crystal = !has_portable_override && (
            (crystal_exe.try(&.downcase.includes?("chocolatey")) || false) ||
            (Dir.exists?("C:/ProgramData/chocolatey/lib/crystal") rescue false)
          )

          if is_scoop_crystal && has_tool?("scoop")
            cmd = "scoop"
            args = ["update", "crystal"]
          elsif is_choco_crystal && has_tool?("choco")
            cmd = "choco"
            args = ["upgrade", "crystal"]
            args << "-y" if auto_yes
          else
            portable_url = has_portable_override ? override_portable.not_nil! : "https://github.com/crystal-lang/crystal/releases/download/#{target_ver}/crystal-#{target_ver}-windows-x86_64-msvc-unsupported.zip"

            if check_only
              Core::Logger.info("Detected portable Crystal update archive: #{portable_url}")
              return 0
            end

            dest_root = Path.new(ENV["LOCALAPPDATA"]? || Dir.tempdir).join("Programs", "Crystal")
            tmp_work = Path.new(Dir.tempdir).join("crystal_#{target_ver}_#{Process.pid}_#{Time.utc.to_unix_ms}")
            tmp_zip = tmp_work.join("crystal-#{target_ver}.zip")
            tmp_stage = tmp_work.join("stage")
            begin
              FileUtils.mkdir_p(tmp_stage)
              Core::Logger.step("Update:Crystal", "Downloading Crystal #{target_ver} portable archive from #{portable_url}...")
              unless Get.download_file(portable_url, tmp_zip) && File.exists?(tmp_zip)
                Core::Logger.error("Failed to download Crystal #{target_ver} archive.")
                return 1
              end
              unless Get.extract_archive(tmp_zip, tmp_stage)
                Core::Logger.error("Failed to extract Crystal #{target_ver} archive.")
                return 1
              end

              # Unwrap nested top-level folder if present so crystal.exe lands cleanly in dest_root
              found_crystal = File.exists?(tmp_stage.join("crystal.exe")) ? tmp_stage.join("crystal.exe").to_s : Dir.glob(tmp_stage.to_s.gsub('\\', '/') + "/**/crystal.exe").first?
              src_root = if fc = found_crystal
                           parent = Path.new(fc).parent
                           parent.basename.downcase == "bin" && File.exists?(parent.parent.join("src/prelude.cr")) ? parent.parent : parent
                         else
                           tmp_stage
                         end

              FileUtils.mkdir_p(dest_root)
              Dir.each_child(src_root) do |entry|
                src_item = src_root.join(entry)
                dst_item = dest_root.join(entry)
                if Dir.exists?(src_item)
                  FileUtils.cp_r(src_item.to_s, dst_item.to_s)
                elsif File.basename(entry).downcase == "crystal.exe"
                  Commands::Install.safe_replace_executable(src_item, dst_item)
                else
                  FileUtils.cp(src_item.to_s, dst_item.to_s)
                end
              end

              Core::Logger.success("Crystal #{target_ver} extracted to #{dest_root}!")
              return 0
            rescue ex
              Core::Logger.error("Failed to update portable Crystal: #{ex.message}")
              return 1
            ensure
              FileUtils.rm_rf(tmp_work) if Dir.exists?(tmp_work) rescue nil
            end
          end
        elsif Core::Env.macos?
          raw_ce = crystal_exe || ""
          real_ce = !raw_ce.empty? ? (File.realpath(raw_ce) rescue raw_ce) : ""
          is_brew_crystal = raw_ce.downcase.includes?("homebrew") ||
                            raw_ce.includes?("/Cellar/crystal/") ||
                            real_ce.downcase.includes?("homebrew") ||
                            real_ce.includes?("/Cellar/crystal/") ||
                            (Dir.exists?("/opt/homebrew/Cellar/crystal") rescue false) ||
                            (Dir.exists?("/usr/local/Cellar/crystal") rescue false)
          if is_brew_crystal && has_tool?("brew")
            cmd = "brew"
            args = ["upgrade", "crystal"]
          end
        else # Linux
          if has_tool?("apt")
            cmd = "sudo"
            args = ["apt", "install", "--only-upgrade", "crystal"]
            args << "-y" if auto_yes
          elsif has_tool?("dnf")
            cmd = "sudo"
            args = ["dnf", "upgrade", "crystal"]
            args << "-y" if auto_yes
          elsif has_tool?("pacman")
            cmd = "sudo"
            args = ["pacman", "-Syu", "crystal"]
            args << "--noconfirm" if auto_yes
          end
        end

        if cmd.nil?
          Core::Logger.info("No supported package manager detected (Scoop, Chocolatey, Homebrew, APT, DNF, Pacman).")
          Core::Logger.info("To update Crystal manually, visit: https://crystal-lang.org/install/")
          return 0
        end

        full_cmd = "#{cmd} #{args.join(" ")}"

        if check_only
          Core::Logger.info("Detected update command: #{full_cmd}")
          return 0
        end

        Core::Logger.step("Update:Crystal", "Running update: #{full_cmd}...")
        begin
          status = Core::ProcessRunner.run(cmd, args)
          if status.success?
            new_ver = (Core::ProcessRunner.capture(crystal_exe || "crystal", ["--version"])[:output] rescue "").lines.first?.try(&.strip) || "Unknown"
            Core::Logger.success("Crystal compiler update completed! (#{new_ver})")
            0
          else
            exit_c = status.normal_exit? ? status.exit_code : 1
            Core::Logger.warn("Crystal compiler update command returned exit code #{exit_c}.")
            exit_c
          end
        rescue ex
          Core::Logger.error("Failed to run Crystal update command '#{full_cmd}': #{ex.message}")
          1
        end
      end

      # Runs full update or dispatches subcommand
      def self.run(args : Array(String)) : Int32
        first_positional = args.find { |a| !a.starts_with?("-") }
        if first_positional.try(&.downcase).in?("project", "upgrade")
          consumed = false
          upgrade_args = [] of String
          args.each do |a|
            if !consumed && !a.starts_with?("-") && a.downcase.in?("project", "upgrade")
              consumed = true
              next
            end
            upgrade_args << (a == "--check" ? "--dry-run" : a)
          end
          return Commands::Upgrade.run(upgrade_args)
        end

        if args.includes?("-h") || args.includes?("--help")
          print_help
          return 0
        end

        check_only = false
        force = false
        auto_yes = false
        target_version : String? = nil
        proj_path : String? = nil
        build_local = false
        run_all = false
        filtered_args = [] of String
        unknown_flag : String? = nil

        idx = 0
        while idx < args.size
          arg = args[idx]
          case arg
          when "--check"
            check_only = true
          when "-f", "--force"
            force = true
          when "-y", "--yes"
            auto_yes = true
          when "--build"
            build_local = true
          when "--all"
            run_all = true
          when "-p", "--path"
            if idx + 1 < args.size && !args[idx + 1].starts_with?("-")
              idx += 1
              proj_path = args[idx]
            else
              Core::Logger.error("Option '#{arg}' requires a project directory argument.")
              return 1
            end
          when "-v", "--version"
            if idx + 1 < args.size && !args[idx + 1].starts_with?("-")
              idx += 1
              target_version = args[idx]
            else
              Core::Logger.error("Option '#{arg}' requires a version tag argument (e.g. '#{arg} 4.8-stable').")
              return 1
            end
          else
            if arg.starts_with?("-v=") || arg.starts_with?("--version=")
              target_version = arg.split("=", 2)[1]
            elsif arg.starts_with?("-p=") || arg.starts_with?("--path=")
              proj_path = arg.split("=", 2)[1]
            elsif arg.starts_with?("-")
              unknown_flag ||= arg
            else
              filtered_args << arg
            end
          end
          idx += 1
        end

        if uf = unknown_flag
          Core::Logger.error("Unknown option for 'lapis update': '#{uf}'.")
          puts
          print_help
          return 1
        end

        subcmd = filtered_args.first?
        subcmd = "all" if subcmd.nil? && run_all

        case subcmd.try(&.downcase)
        when "self", "cli", "lapis"
          update_self(check_only, force, target_version, build_local)
        when "lsp"
          update_lsp(check_only)
        when "crystal"
          update_crystal(check_only, auto_yes, force)
        when "project", "upgrade"
          upg_args = [] of String
          upg_args << "--dry-run" if check_only
          upg_args << "--force" if force
          if pp = proj_path
            upg_args << "-p" << pp
          end
          Commands::Upgrade.run(upg_args)
        when "all"
          Core::Logger.step("Update", "Performing full Lapis toolchain & project update...\n")
          code_self = update_self(check_only, force, target_version, build_local)
          puts
          code_lsp = update_lsp(check_only)
          puts
          code_crystal = update_crystal(check_only, auto_yes, force)
          puts

          code_proj = 0
          target_proj = if (pp = proj_path) && !pp.strip.empty?
                          Path.new(pp).expand
                        else
                          Path.new(Dir.current).expand
                        end
          has_explicit_proj = !(proj_path.nil? || proj_path.not_nil!.strip.empty?)
          should_upgrade_proj = has_explicit_proj || (!Core::Env.is_libgodot_repo?(target_proj) && Core::Env.is_standalone_project?(target_proj))

          if should_upgrade_proj
            if code_self != 0 && !check_only
              Core::Logger.warn("Skipping project upgrade because toolchain self-update returned exit code #{code_self}.")
              code_proj = 1
            else
              updated_exe = resolve_active_lapis_binary(Core::Env::ROOT_DIR)
              if updated_exe && File.exists?(updated_exe)
                child_args = ["upgrade", "--full"]
                child_args << "--dry-run" if check_only
                child_args << "--force" if force
                child_args << "-p" << target_proj.to_s
                Core::Logger.step("Update:Project", "Spawning updated Lapis CLI (#{updated_exe}) for full project upgrade...")
                run_cwd = Dir.exists?(target_proj) ? target_proj.to_s : Dir.current
                status = Core::ProcessRunner.run(updated_exe.to_s, child_args, chdir: run_cwd)
                code_proj = status.success? ? 0 : (status.normal_exit? ? status.exit_code : 1)
                puts
              else
                Core::Logger.error("Could not locate updated Lapis CLI binary to execute project upgrade.")
                code_proj = 1
              end
            end
          else
            Core::Logger.info("No standalone Lapis project detected in '#{target_proj}' (skipping project upgrade step).")
            puts
          end

          if code_self == 0 && code_lsp == 0 && code_crystal == 0 && code_proj == 0
            Core::Logger.success("All toolchain and project components updated successfully!")
            0
          else
            Core::Logger.warn("One or more update steps reported errors or non-zero status.")
            1
          end
        when nil
          # Full toolchain update
          Core::Logger.step("Update", "Performing full Lapis toolchain check & update...\n")
          code_self = update_self(check_only, force, target_version, build_local)
          puts
          code_lsp = update_lsp(check_only)
          puts
          code_crystal = update_crystal(check_only, auto_yes, force)
          puts

          curr = Path.new(Dir.current).expand
          if !Core::Env.is_libgodot_repo?(curr) && Core::Env.is_standalone_project?(curr)
            Core::Logger.info("Tip: Detected Lapis project '#{curr.basename}' in current directory. Run 'lapis upgrade' (or 'lapis update all') to upgrade project engine bindings and runtime binaries.")
            puts
          end

          if code_self == 0 && code_lsp == 0 && code_crystal == 0
            Core::Logger.success("All components checked successfully!")
            0
          else
            Core::Logger.warn("One or more update steps reported errors or non-zero status.")
            1
          end
        else
          Core::Logger.error("Unknown update target: '#{subcmd}'. Expected 'self', 'lsp', 'crystal', 'project', or 'all'.")
          puts
          print_help
          1
        end
      end
    end
  end
end
