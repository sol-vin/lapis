require "../core/env"
require "../core/logger"
require "../core/process_runner"
require "../core/archive_security"
require "../core/ameba_ext"
require "./bind/engine"
require "./web_audit"
require "./android_audit"
require "file_utils"
require "option_parser"
require "compress/zip"
require "compress/gzip"
require "http/client"
require "uri"

module Lapis
  module Commands
    module Setup
      def self.print_help
        puts <<-HELP
\e[35m=== Lapis: Godot Engine Development Setup ===\e[0m

Usage: lapis setup [templates|web|android] [version] [options]

Options:
  -v, --version=TAG     Target Godot version (e.g. 4.8-stable, default from godot-version.yml)
  -t, --templates       Download and install Godot export templates
  --web                 Verify Emscripten SDK, Web dlink templates, and build rsrc/web/*.a archives
  --android             Provision Android SDK/NDK, debug keystore, Godot EditorSettings, and rsrc/android/* archives
  -o, --output=PATH     Package export templates into specified zip
  -f, --force           Force download even if godot executable exists
  --skip-dump           Skip dumping extension_api.json after setup
  --skip-build          Skip compiling Crystal source addons and project game binary
  --lsp                 Verify built-in Ameba & Security LSP and scaffold .ameba.yml
  -h, --help            Show this help screen

Examples:
  lapis setup
  lapis setup 4.8-stable
  lapis setup templates
  lapis setup templates -o bin/export-templates.zip
  lapis setup --force
HELP
      end

      def self.resolve_version(root : Path, cli_version : String?) : String
        return cli_version if cli_version && !cli_version.empty?

        version_file = root.join("godot-version.yml")
        if File.exists?(version_file)
          content = File.read(version_file)
          if content =~ /version:\s*["']?([^"'\r\n]+)["']?/
            return $1.strip
          end
        end

        Core::GodotFinder::EMBEDDED_GODOT_VERSION
      end

      # When upgrading the Lapis repository to a new Godot version (e.g. 4.8-beta1 -> 4.8-rc1),
      # synchronizes godot-version.yml, template manifests, C++ bridge header, badges.yml, README.md,
      # and automatically bumps the Lapis minor version (0.X.0) in shard.yml and tools/lapis/shard.yml.
      def self.sync_repo_version_on_godot_upgrade(root : Path, target_version : String) : Void
        return unless Core::Env.is_libgodot_repo?(root)
        version_file = root.join("godot-version.yml")
        return unless File.exists?(version_file)

        old_godot_ver = ""
        if File.read(version_file) =~ /version:\s*["']?([^"'\r\n]+)["']?/
          old_godot_ver = $1.strip
        end

        master_godot_ver = old_godot_ver
        master_res = Core::ProcessRunner.capture("git", ["-C", root.to_s, "show", "master:godot-version.yml"])
        if master_res[:status].success? && (master_res[:output] =~ /version:\s*["']?([^"'\r\n]+)["']?/)
          master_godot_ver = $1.strip
        end

        if target_version != old_godot_ver
          version_files = [
            root.join("godot-version.yml"),
            root.join("test/godot-version.yml"),
            root.join("template/godot-version.yml"),
            root.join("template-addon/godot-version.yml"),
          ]
          Dir.glob(root.join("examples/*/godot-version.yml").to_s.gsub('\\', '/')).each do |ef|
            version_files << Path.new(ef)
          end
          version_files.each do |vf|
            File.write(vf, "version: \"#{target_version}\"\n") if File.exists?(vf)
          end

          bridge_hdr = root.join("src/bridge/godot_version.h")
          if File.exists?(bridge_hdr)
            File.write(bridge_hdr, <<-CPP
// Auto-generated target Godot version for C++ GDExtension loader bridge
#pragma once

#ifndef LIBGODOT_TARGET_VERSION
#define LIBGODOT_TARGET_VERSION "#{target_version}"
#endif
CPP
            )
          end

          badges_yml = root.join("badges.yml")
          if File.exists?(badges_yml)
            bc = File.read(badges_yml).gsub(/(label:\s*"Godot"\r?\n\s*message:\s*")[^"]+(")/, "\\1#{target_version}\\2")
            File.write(badges_yml, bc)
          end

          readme_md = root.join("README.md")
          if File.exists?(readme_md)
            escaped_badge = target_version.gsub("-", "--")
            rc = File.read(readme_md).gsub(%r{(badge/Godot-)[A-Za-z0-9.\-_]+(-blue\.svg)}, "\\1#{escaped_badge}\\2")
            File.write(readme_md, rc)
          end
        end

        # Ensure Lapis minor version is bumped (0.X.0) when target_version differs from master or old_godot_ver
        if target_version != master_godot_ver || target_version != old_godot_ver
          shard_yml = root.join("shard.yml")
          return unless File.exists?(shard_yml)
          shard_text = File.read(shard_yml)
          return unless shard_text =~ /^version:\s*["']?(\d+)\.(\d+)\.(\d+)["']?/m
          curr_maj = $1.to_i
          curr_min = $2.to_i

          base_maj = curr_maj
          base_min = curr_min
          m_shard = Core::ProcessRunner.capture("git", ["-C", root.to_s, "show", "master:shard.yml"])
          if m_shard[:status].success? && (m_shard[:output] =~ /^version:\s*["']?(\d+)\.(\d+)\.(\d+)["']?/m)
            base_maj = $1.to_i
            base_min = $2.to_i
          end

          if curr_maj == base_maj && curr_min == base_min
            new_min = base_min + 1
            new_lapis_ver = "#{base_maj}.#{new_min}.0"
            [root.join("shard.yml"), root.join("tools/lapis/shard.yml")].each do |sf|
              next unless File.exists?(sf)
              updated = File.read(sf).sub(/^(version:\s*["']?)\d+\.\d+\.\d+(["']?)/m, "\\1#{new_lapis_ver}\\2")
              File.write(sf, updated)
            end
            readme_md = root.join("README.md")
            if File.exists?(readme_md)
              rc = File.read(readme_md).gsub(%r{(badge/Lapis-)\d+\.\d+\.\d+(-blueviolet\.svg)}, "\\1#{new_lapis_ver}\\2")
              File.write(readme_md, rc)
            end
            Core::Logger.step("Setup", "Bumped Lapis milestone version to #{new_lapis_ver} for Godot #{target_version}")
          end
        end
      end

      private def self.http_get_with_timeouts(
        url : String,
        connect_timeout : Time::Span = 15.seconds,
        read_timeout : Time::Span = 180.seconds,
        &block : HTTP::Client::Response -> T
      ) : T forall T
        uri = URI.parse(url)
        client = HTTP::Client.new(uri)
        client.connect_timeout = connect_timeout
        client.read_timeout = read_timeout
        begin
          target = uri.request_target
          client.get(target.empty? ? "/" : target) do |response|
            yield response
          end
        ensure
          client.close rescue nil
        end
      end

      def self.download_and_extract(url : String, dest_exe : Path) : Bool
        Core::Logger.step("Setup", "Downloading Godot from #{url}...")
        zip_temp = dest_exe.parent.join("godot_temp.zip")

        begin
          http_get_with_timeouts(url) do |response|
            if response.status_code == 301 || response.status_code == 302
              redirect_url = response.headers["Location"]?
              if redirect_url
                Core::Logger.debug("Following redirect -> #{redirect_url}")
                return download_and_extract(redirect_url, dest_exe)
              end
            end

            unless response.status_code == 200
              Core::Logger.error("HTTP error downloading Godot: #{response.status_code} #{response.status_message}")
              return false
            end

            File.open(zip_temp, "w") do |f|
              IO.copy(response.body_io, f)
            end
          end

          Core::Logger.step("Setup", "Extracting Godot engine executable...")
          File.open(zip_temp) do |f|
            Compress::Zip::Reader.open(f) do |zip|
              zip.each_entry do |entry|
                name = entry.filename
                next if name.ends_with?("/") || name.ends_with?("\\")
                if name.ends_with?(".exe") || name.ends_with?("/Contents/MacOS/Godot") || (!Core::Env.windows? && !name.includes?("."))
                  next if name.includes?("console")
                  File.open(dest_exe, "w") do |out_io|
                    IO.copy(entry.io, out_io)
                  end
                  File.chmod(dest_exe, 0o755) unless Core::Env.windows?
                  break
                end
              end
            end
          end
          true
        ensure
          File.delete(zip_temp) if File.exists?(zip_temp)
        end
      end

      def self.platform_suffixes : Array(String)
        if Core::Env.windows?
          ["win64.exe.zip"]
        elsif Core::Env.macos?
          {% if flag?(:aarch64) %}
            ["macos.arm64.zip", "macos.universal.zip", "macos.x86_64.zip"]
          {% else %}
            ["macos.x86_64.zip", "macos.universal.zip", "macos.arm64.zip"]
          {% end %}
        else
          ["linux.x86_64.zip"]
        end
      end

      def self.download_godot_for_version(target_version : String, dest_exe : Path) : Bool
        platform_suffixes.each do |suffix|
          url = "https://github.com/godotengine/godot-builds/releases/download/#{target_version}/Godot_v#{target_version}_#{suffix}"
          return true if download_and_extract(url, dest_exe)
        end
        false
      end

      # Resolves an existing Godot binary matching the project's expected version, or automatically
      # downloads and extracts it into `<project_dir>/godot(.exe)` on fresh host machines (e.g. after unzipping a source archive).
      def self.ensure_godot_binary(
        project_dir : Path,
        custom_path : String? = nil,
        filter_version : Bool = true,
      ) : String?
        found = Core::GodotFinder.resolve(custom_path, project_dir.to_s, filter_version: filter_version)
        return found if found

        # Never auto-download when caller passed an explicit custom binary path or disabled auto-provisioning
        return nil if (custom_path && !custom_path.empty?) || ENV["LAPIS_NO_AUTO_GODOT"]? == "1"

        expected_ver = Core::GodotFinder.expected_version(project_dir.to_s)
        dest_exe = project_dir.expand.join("godot#{Core::Env.exe_ext}")
        Core::Logger.step("Setup", "Godot #{expected_ver} not found on host; downloading into #{dest_exe}...")
        if download_godot_for_version(expected_ver, dest_exe) && File.exists?(dest_exe)
          return dest_exe.to_s
        end
        nil
      end

      def self.download_to_file(url : String, dest_file : Path, max_retries : Int32 = 3) : Bool
        attempts = 0
        while attempts < max_retries
          attempts += 1
          begin
            success = http_get_with_timeouts(url) do |response|
              if {301, 302, 303, 307, 308}.includes?(response.status_code)
                redirect_url = response.headers["Location"]?
                if redirect_url
                  return download_to_file(redirect_url, dest_file, max_retries - attempts + 1)
                end
              end

              unless response.status_code == 200
                Core::Logger.warn("HTTP error downloading #{url}: #{response.status_code} #{response.status_message} (attempt #{attempts}/#{max_retries})")
                next false
              end

              FileUtils.mkdir_p(dest_file.parent)
              File.open(dest_file, "wb") do |f|
                IO.copy(response.body_io, f)
              end
              true
            end

            return true if success
          rescue ex
            if curl_bin = (Core::Env.windows? ? Process.find_executable("curl.exe") : Process.find_executable("curl"))
              FileUtils.mkdir_p(dest_file.parent)
              if Core::ProcessRunner.run(curl_bin, ["-fsSL", "-L", "-o", dest_file.to_s, url]).success? && File.exists?(dest_file) && File.size(dest_file) > 0
                return true
              end
            end
            Core::Logger.warn("Network error downloading #{url}: #{ex.message} (attempt #{attempts}/#{max_retries})")
          end

          if attempts < max_retries
            backoff_sec = (1 << attempts)
            sleep backoff_sec.seconds
          end
        end

        Core::Logger.error("Failed to download #{url} after #{max_retries} attempts")
        false
      end

      def self.install_templates(root : Path, target_version : String, zip_output : Path? = nil, force : Bool = false) : Int32
        template_base = if Core::Env.windows?
                          if appdata = ENV["APPDATA"]?
                            Path.new(appdata).join("Godot/export_templates")
                          else
                            Path.home.join("AppData/Roaming/Godot/export_templates")
                          end
                        elsif Core::Env.macos?
                          Path.home.join("Library/Application Support/Godot/export_templates")
                        else
                          Path.home.join(".local/share/godot/export_templates")
                        end

        ver_folder = target_version.gsub('-', '.')
        target_dir = template_base.join(ver_folder)
        FileUtils.mkdir_p(target_dir)

        has_templates = Dir.exists?(target_dir) && (Dir.children(target_dir).size >= 3)
        if has_templates && !force
          Core::Logger.info("Export templates already installed at #{target_dir}. Use --force to re-download.")
          if zo = zip_output
            FileUtils.mkdir_p(zo.parent)
            Core::Logger.step("Setup", "Packaging export templates zip -> #{zo}...")
            File.open(zo, "w") do |file|
              Compress::Zip::Writer.open(file) do |zip|
                Dir.glob(target_dir.to_s.gsub('\\', '/') + "/**/*").each do |t_file|
                  next if Dir.exists?(t_file)
                  rel = Path.new(t_file).relative_to(target_dir).to_s.gsub('\\', '/')
                  zip.add(rel, File.open(t_file))
                end
              end
            end
          end
          return 0
        end

        urls = [
          "https://github.com/sol-vin/lapis/releases/download/#{target_version}/godot-crystal-export-templates-#{target_version}.zip",
          "https://github.com/godotengine/godot-builds/releases/download/#{target_version}/Godot_v#{target_version}_export_templates.tpz",
          "https://github.com/sol-vin/lapis/releases/latest/download/godot-crystal-export-templates-#{target_version}.zip",
          "https://github.com/godotengine/godot/releases/download/#{target_version}/Godot_v#{target_version}_export_templates.tpz",
        ]

        temp_tpz = target_dir.parent.join("templates_temp_#{Time.utc.to_unix_ms}.zip")
        downloaded = false

        begin
          urls.each do |candidate_url|
            Core::Logger.step("Setup", "Attempting download from #{candidate_url}...")
            if download_to_file(candidate_url, temp_tpz) && File.exists?(temp_tpz) && File.size(temp_tpz) > 100_000
              downloaded = true
              break
            end
            File.delete(temp_tpz) if File.exists?(temp_tpz)
          end

          unless downloaded && File.exists?(temp_tpz)
            Core::Logger.warn("Failed to download export templates from mirrors. Attempting fallback synthesis...")
            if synthesize_fallback_templates(target_dir, target_version)
              return 0
            end

            Core::Logger.error("Failed to download export templates from any available mirrors.")
            return 1
          end

          Core::Logger.step("Setup", "Extracting export templates to #{target_dir}...")
          File.open(temp_tpz, "rb") do |f|
            Compress::Zip::Reader.open(f) do |zip|
              zip.each_entry do |entry|
                val = Core::ArchiveSecurity.validate_entry_path(entry.filename, entry.dir?)
                unless val.valid?
                  Core::Logger.error("Security Error: Refusing to extract export templates — unsafe entry '#{entry.filename.scrub}': #{val.reason}")
                  return 1
                end
              end
            end
          end

          target_dir_abs = target_dir.expand(home: false).normalize
          if Core::ArchiveSecurity.unsafe_existing_node?(target_dir_abs)
            Core::Logger.error("Security Error: Export templates directory '#{target_dir_abs}' is a symlink or unsafe reparse point.")
            return 1
          end
          FileUtils.mkdir_p(target_dir_abs) unless Dir.exists?(target_dir_abs)

          File.open(temp_tpz, "rb") do |f|
            Compress::Zip::Reader.open(f) do |zip|
              zip.each_entry do |entry|
                val = Core::ArchiveSecurity.validate_entry_path(entry.filename, entry.dir?)
                return 1 unless val.valid?
                next if val.skip? || val.is_dir?

                clean_name = val.clean_path == "templates" ? "" : val.clean_path.sub(/^templates\//, "")
                next if clean_name.empty?

                dest = Core::ArchiveSecurity.resolve_safe_destination(target_dir_abs, clean_name)
                unless dest
                  Core::Logger.error("Security Error: Export template entry '#{entry.filename.scrub}' escapes '#{target_dir_abs}'.")
                  return 1
                end

                FileUtils.mkdir_p(dest.parent)
                File.open(dest, "wb") do |out_io|
                  IO.copy(entry.io, out_io)
                end
              end
            end
          end

          # Ensure version.txt reflects target version
          File.write(target_dir.join("version.txt"), target_version.gsub('-', '.'))
        ensure
          File.delete(temp_tpz) if File.exists?(temp_tpz)
        end

        if zo = zip_output
          FileUtils.mkdir_p(zo.parent)
          Core::Logger.step("Setup", "Packaging export templates zip -> #{zo}...")
          File.open(zo, "w") do |file|
            Compress::Zip::Writer.open(file) do |zip|
              Dir.glob(target_dir.to_s.gsub('\\', '/') + "/**/*").each do |t_file|
                next if Dir.exists?(t_file)
                rel = Path.new(t_file).relative_to(target_dir).to_s.gsub('\\', '/')
                zip.add(rel, File.open(t_file))
              end
            end
          end
        end

        Core::Logger.success("Installed Godot export templates for #{ver_folder} into #{target_dir}!")
        0
      end

      def self.synthesize_fallback_templates(target_dir : Path, target_version : String) : Bool
        FileUtils.mkdir_p(target_dir)
        File.write(target_dir.join("version.txt"), target_version.gsub('-', '.'))

        # Check if any other export templates exist in parent directory
        parent = target_dir.parent
        if Dir.exists?(parent)
          other_ver = Dir.children(parent).find do |c|
            c != target_dir.basename.to_s && Dir.exists?(parent.join(c)) && Dir.children(parent.join(c)).size > 2
          end
          if other_ver
            src_dir = parent.join(other_ver)
            Dir.glob(src_dir.to_s.gsub('\\', '/') + "/*").each do |file|
              next if File.basename(file) == "version.txt"
              FileUtils.cp(file, target_dir.join(File.basename(file)).to_s)
            end
            Core::Logger.success("Synthesized fallback export templates in #{target_dir} from #{src_dir}")
            return true
          end
        end

        # Check for godot executable in root or PATH
        godot_exe = [
          Core::Env::ROOT_DIR.join("godot.exe"),
          Core::Env::ROOT_DIR.join("godot"),
          Path.new("godot.exe"),
          Path.new("godot"),
        ].find { |p| File.exists?(p) }

        if godot_exe
          dest_files = Core::Env.windows? ? ["windows_release_x86_64.exe", "windows_debug_x86_64.exe"] : ["linux_release.x86_64", "linux_debug.x86_64"]
          dest_files.each do |f|
            FileUtils.cp(godot_exe.to_s, target_dir.join(f).to_s)
          end
          Core::Logger.success("Synthesized fallback export templates in #{target_dir} from #{godot_exe}")
          return true
        end

        false
      end

      def self.setup_lsp(root : Path, force : Bool = false) : Int32
        Core::Logger.step("Setup", "Verifying built-in Lapis Ameba & Security Language Server...")
        target_dir = Path.new(Dir.current).expand
        ameba_yml = target_dir.join(".ameba.yml")
        if !File.exists?(ameba_yml) || force
          is_addon = !File.exists?(target_dir.join("project.godot")) && File.exists?(target_dir.join("shard.yml"))
          File.write(ameba_yml, Core::AmebaExt.default_project_ameba_yml(addon: is_addon))
          Core::Logger.success("Configured #{ameba_yml}")
        else
          Core::Logger.info("#{ameba_yml} already exists (use --force to overwrite).")
        end
        Core::Logger.success("Built-in Lapis LSP ready (ameba-ls v#{Core::AmebaExt::AMEBA_LS_VERSION}, ameba v#{Core::AmebaExt::AMEBA_VERSION}, #{Core::AmebaExt.security_rule_count} security rules). Run 'lapis ide setup' to configure your editor.")
        0
      end

      def self.ensure_wasm_deps_cached(target_version : String = Core::GodotFinder::EMBEDDED_GODOT_VERSION, force : Bool = false) : Bool
        cache_base = Core::Env.windows? ? Path.new(ENV["LOCALAPPDATA"]? || Path.home.join("AppData/Local").to_s) : Path.home.join(".cache")
        dest_root = cache_base.join("lapis", "wasm-deps")
        required = [
          "nothreads/crystal_bridge.o",
          "nothreads/libgc.a",
          "nothreads/libpcre2-8.a",
          "nothreads/libz.a",
          "threads/crystal_bridge.o",
          "threads/libpcre2-8.a",
          "threads/libz.a",
        ]
        optional = [
          "threads/crtbegin-mt.o",
        ]
        if !force && required.all? { |rel| File.exists?(dest_root.join(rel)) && File.size(dest_root.join(rel)) > 64 }
          return true
        end

        refs = [
          ENV["LAPIS_REF"]?,
          "refs/heads/#{target_version}",
          "refs/heads/4.8-stable",
          target_version,
          "4.8-stable",
          "refs/heads/master",
          "master",
        ].compact.map(&.strip).reject(&.empty?).uniq

        Core::Logger.step("SetupWeb", "Fetching prebuilt WebAssembly runtime archives into #{dest_root}...")
        required.each do |rel|
          dest_file = dest_root.join(rel)
          FileUtils.mkdir_p(dest_file.parent) unless Dir.exists?(dest_file.parent)
          fetched = refs.any? do |ref|
            url = "https://raw.githubusercontent.com/sol-vin/lapis/#{ref}/rsrc/web/#{rel}"
            download_to_file(url, dest_file) && File.exists?(dest_file) && File.size(dest_file) > 64
          end
          return false unless fetched
        end
        optional.each do |rel|
          dest_file = dest_root.join(rel)
          FileUtils.mkdir_p(dest_file.parent) unless Dir.exists?(dest_file.parent)
          refs.any? do |ref|
            url = "https://raw.githubusercontent.com/sol-vin/lapis/#{ref}/rsrc/web/#{rel}"
            download_to_file(url, dest_file) && File.exists?(dest_file) && File.size(dest_file) > 64
          end
        end
        true
      end

      def self.ensure_portable_binaryen(force : Bool = false) : Bool
        if !force && Process.find_executable("wasm-opt")
          return true
        end

        wopt_dest = Commands::WebToolchain.portable_wasm_opt_path
        if !force && File.exists?(wopt_dest) && File.size(wopt_dest) > 10_000
          return true
        end

        bin_dir = Commands::WebToolchain.portable_binaryen_dir
        os_slug = Core::Env.windows? ? "windows" : (Core::Env.macos? ? "macos" : "linux")
        arch_slug = {% if flag?(:aarch64) %}
                      (Core::Env.windows? || Core::Env.macos?) ? "arm64" : "aarch64"
                    {% else %}
                      "x86_64"
                    {% end %}

        tar_bin = Process.find_executable("tar")
        if tar_bin.nil? && Core::Env.windows? && File.exists?("C:/Windows/System32/tar.exe")
          tar_bin = "C:/Windows/System32/tar.exe"
        end
        unless tar_bin
          Core::Logger.warn("System 'tar' utility not found; cannot extract portable Binaryen archive.")
          return false
        end

        versions = ["version_134.a", "version_126"]
        tmp_archive = bin_dir.parent.join("binaryen_#{Time.utc.to_unix_ms}.tar.gz")
        FileUtils.mkdir_p(tmp_archive.parent) unless Dir.exists?(tmp_archive.parent)

        Core::Logger.step("SetupWeb", "Downloading standalone Binaryen wasm-opt (#{arch_slug}-#{os_slug})...")
        begin
          downloaded = versions.any? do |ver|
            url = "https://github.com/WebAssembly/binaryen/releases/download/#{ver}/binaryen-#{ver}-#{arch_slug}-#{os_slug}.tar.gz"
            download_to_file(url, tmp_archive) && File.exists?(tmp_archive) && File.size(tmp_archive) > 500_000
          end
          unless downloaded
            Core::Logger.warn("Could not download standalone Binaryen release from GitHub.")
            return false
          end

          FileUtils.rm_rf(bin_dir) if Dir.exists?(bin_dir)
          FileUtils.mkdir_p(bin_dir)
          ext_res = Core::ProcessRunner.run(tar_bin, ["-xzf", tmp_archive.to_s, "--strip-components=1", "-C", bin_dir.to_s])
          unless ext_res.success?
            Core::Logger.warn("Failed to extract standalone Binaryen archive into #{bin_dir}.")
            return false
          end
          {% unless flag?(:win32) %}
            File.chmod(wopt_dest, 0o755) if File.exists?(wopt_dest)
          {% end %}
        ensure
          File.delete(tmp_archive) if File.exists?(tmp_archive)
        end

        ok = File.exists?(wopt_dest) && File.size(wopt_dest) > 10_000
        Core::Logger.success("Standalone Binaryen wasm-opt ready at #{wopt_dest}") if ok
        ok
      end

      def self.ensure_android_deps_cached(target_version : String = Core::GodotFinder::EMBEDDED_GODOT_VERSION, force : Bool = false) : Bool
        cache_base = Core::Env.windows? ? Path.new(ENV["LOCALAPPDATA"]? || Path.home.join("AppData/Local").to_s) : Path.home.join(".cache")
        dest_root = cache_base.join("lapis", "android-deps")
        required = [
          "arm64-v8a/libgc.a",
          "arm64-v8a/libpcre2-8.a",
          "arm64-v8a/crystal_bridge.o",
          "x86_64/libgc.a",
          "x86_64/libpcre2-8.a",
          "x86_64/crystal_bridge.o",
        ]
        if !force && required.all? { |rel| File.exists?(dest_root.join(rel)) && File.size(dest_root.join(rel)) > 64 }
          return true
        end

        refs = [
          ENV["LAPIS_REF"]?,
          "refs/heads/#{target_version}",
          "refs/heads/4.8-stable",
          target_version,
          "4.8-stable",
          "refs/heads/master",
          "master",
        ].compact.map(&.strip).reject(&.empty?).uniq

        Core::Logger.step("SetupAndroid", "Fetching prebuilt Android runtime archives into #{dest_root}...")
        required.each do |rel|
          dest_file = dest_root.join(rel)
          FileUtils.mkdir_p(dest_file.parent) unless Dir.exists?(dest_file.parent)
          fetched = refs.any? do |ref|
            url = "https://raw.githubusercontent.com/sol-vin/lapis/#{ref}/rsrc/android/#{rel}"
            download_to_file(url, dest_file) && File.exists?(dest_file) && File.size(dest_file) > 64
          end
          return false unless fetched
        end
        true
      end

      def self.ensure_portable_jdk(force : Bool = false) : Bool
        if !force && Process.find_executable("java") && Process.find_executable("keytool")
          return true
        end

        cache_base = Core::Env.windows? ? Path.new(ENV["LOCALAPPDATA"]? || Path.home.join("AppData/Local").to_s) : Path.home.join(".cache")
        jdk_dir = cache_base.join("lapis/jdk")
        exe_ext = Core::Env.exe_ext
        if !force && File.exists?(jdk_dir.join("bin", "java#{exe_ext}")) && File.exists?(jdk_dir.join("bin", "keytool#{exe_ext}"))
          return true
        end

        os_slug = Core::Env.windows? ? "windows" : (Core::Env.macos? ? "mac" : "linux")
        arch_slug = {% if flag?(:aarch64) %}"aarch64"{% else %}"x64"{% end %}
        ext = Core::Env.windows? ? "zip" : "tar.gz"
        url = "https://api.adoptium.net/v3/binary/latest/17/ga/#{os_slug}/#{arch_slug}/jdk/hotspot/normal/eclipse"
        tmp_archive = cache_base.join("lapis", "temurin17_#{Time.utc.to_unix_ms}.#{ext}")
        FileUtils.mkdir_p(tmp_archive.parent) unless Dir.exists?(tmp_archive.parent)

        Core::Logger.step("SetupAndroid", "Downloading portable Eclipse Temurin OpenJDK 17 (#{os_slug}-#{arch_slug})...")
        begin
          unless download_to_file(url, tmp_archive) && File.exists?(tmp_archive) && File.size(tmp_archive) > 10_000_000
            Core::Logger.warn("Could not download portable OpenJDK 17 from Adoptium.")
            return false
          end

          FileUtils.rm_rf(jdk_dir) if Dir.exists?(jdk_dir)
          FileUtils.mkdir_p(jdk_dir)

          if Core::Env.windows?
            File.open(tmp_archive, "rb") do |f|
              Compress::Zip::Reader.open(f) do |zip|
                zip.each_entry do |entry|
                  val = Core::ArchiveSecurity.validate_entry_path(entry.filename, entry.dir?)
                  next unless val.valid?
                  next if val.skip? || val.is_dir?
                  parts = val.clean_path.split('/', 2)
                  rel = parts.size == 2 ? parts[1] : parts[0]
                  next if rel.empty?
                  dest = Core::ArchiveSecurity.resolve_safe_destination(jdk_dir.expand.normalize, rel)
                  next unless dest
                  FileUtils.mkdir_p(dest.parent)
                  File.open(dest, "wb") { |out_io| IO.copy(entry.io, out_io) }
                end
              end
            end
          else
            Core::ProcessRunner.run("tar", ["-xzf", tmp_archive.to_s, "--strip-components=1", "-C", jdk_dir.to_s])
          end
        ensure
          File.delete(tmp_archive) if File.exists?(tmp_archive)
        end

        ok = File.exists?(jdk_dir.join("bin", "java#{exe_ext}")) && File.exists?(jdk_dir.join("bin", "keytool#{exe_ext}"))
        Core::Logger.success("Portable OpenJDK 17 ready at #{jdk_dir}") if ok
        ok
      end

      def self.ensure_debug_keystore(tc : Commands::AndroidToolchain::ToolchainInfo) : Bool
        ks = tc.debug_keystore
        return true if File.exists?(ks) && File.size(ks) > 100
        kt = tc.keytool_bin
        unless kt
          Core::Logger.warn("Java 'keytool' not found; cannot auto-generate #{ks}. Install OpenJDK 17+ or run 'lapis setup android'.")
          return false
        end
        FileUtils.mkdir_p(ks.parent) unless Dir.exists?(ks.parent)
        Core::Logger.step("SetupAndroid", "Generating Android debug keystore at #{ks}...")
        status = Core::ProcessRunner.run(kt, [
          "-keyalg", "RSA",
          "-genkeypair",
          "-alias", "androiddebugkey",
          "-keypass", "android",
          "-keystore", ks.to_s,
          "-storepass", "android",
          "-dname", "CN=Android Debug,O=Android,C=US",
          "-validity", "9999",
          "-noprompt",
        ])
        status.success? && File.exists?(ks)
      end

      def self.configure_godot_android_settings(tc : Commands::AndroidToolchain::ToolchainInfo) : Void
        godot_cfg_dir = if Core::Env.windows?
                          Path.new(ENV["APPDATA"]? || Path.home.join("AppData/Roaming").to_s).join("Godot")
                        elsif Core::Env.macos?
                          Path.home.join("Library/Application Support/Godot")
                        else
                          Path.new(ENV["XDG_CONFIG_HOME"]? || Path.home.join(".config").to_s).join("godot")
                        end
        FileUtils.mkdir_p(godot_cfg_dir) unless Dir.exists?(godot_cfg_dir)

        sdk_str = tc.sdk_dir.try { |p| p.to_s.gsub('\\', '/') } || ""
        ks_str = File.exists?(tc.debug_keystore) ? tc.debug_keystore.to_s.gsub('\\', '/') : ""
        java_home_str = tc.java_bin.try { |jb| Path.new(jb).parent.parent.to_s.gsub('\\', '/') } || ""

        settings_files = ["editor_settings-4.8.tres", "editor_settings-4.tres"]
        settings_files.each do |fname|
          fpath = godot_cfg_dir.join(fname)
          content = File.exists?(fpath) ? File.read(fpath) : "[gd_resource type=\"EditorSettings\" format=3]\n\n[resource]\n"
          unless content.includes?("[resource]")
            content = content.rstrip + "\n\n[resource]\n"
          end
          pairs = [] of Tuple(String, String)
          pairs << {"export/android/android_sdk_path", sdk_str} unless sdk_str.empty?
          pairs << {"export/android/java_sdk_path", java_home_str} unless java_home_str.empty?
          if !ks_str.empty?
            pairs << {"export/android/debug_keystore", ks_str}
            pairs << {"export/android/debug_keystore_user", "androiddebugkey"}
            pairs << {"export/android/debug_keystore_pass", "android"}
          end

          updated = content
          pairs.each do |key, val|
            escaped_key = Regex.escape(key)
            line_str = "#{key} = \"#{val}\""
            if updated =~ /^#{escaped_key}\s*=/m
              updated = updated.gsub(/^#{escaped_key}\s*=\s*.*$/m, line_str)
            else
              updated = updated.rstrip + "\n" + line_str + "\n"
            end
          end
          File.write(fpath, updated) if updated != content
        end
      rescue
      end

      private def self.download_raw_url(url : String, dest : Path, depth : Int32 = 0) : Bool
        return false if depth > 6
        http_get_with_timeouts(url) do |resp|
          if resp.status_code.in?(301, 302, 303, 307, 308)
            if loc = resp.headers["Location"]?
              return download_raw_url(loc, dest, depth + 1)
            end
          end
          return false unless resp.status_code == 200
          File.open(dest, "wb") { |f| IO.copy(resp.body_io, f) }
          true
        end
      rescue
        false
      end

      def self.ensure_android_editor_apk(tc : AndroidToolchain::ToolchainInfo, target_version : String, force : Bool = false, device_serial : String? = nil) : Int32
        cache_candidates = [] of Path
        if Core::Env.windows? && Dir.exists?("C:/SolVinCache/tools/godot")
          cache_candidates << Path.new("C:/SolVinCache/tools/godot")
        end
        base_cache = if Core::Env.windows?
                       Path.new(ENV["LOCALAPPDATA"]? || Path.home.join("AppData/Local").to_s).join("lapis/godot_android_editor")
                     else
                       Path.new(ENV["XDG_CACHE_HOME"]? || Path.home.join(".cache").to_s).join("lapis/godot_android_editor")
                     end
        cache_candidates << base_cache
        apk_name = "Godot_v#{target_version}_android_editor.apk"
        apk_path = cache_candidates.map(&.join(apk_name)).find { |p| File.exists?(p) && File.size(p) > 50_000_000 } || base_cache.join(apk_name)

        if force || !File.exists?(apk_path) || File.size(apk_path) < 50_000_000
          FileUtils.mkdir_p(apk_path.parent)
          url = "https://github.com/godotengine/godot-builds/releases/download/#{target_version}/#{apk_name}"
          Core::Logger.step("SetupAndroidEditor", "Downloading official #{apk_name} -> #{apk_path}...")
          dl_ok = if curl_bin = Process.find_executable("curl")
                    Core::ProcessRunner.run(curl_bin, ["-L", "--fail", "--retry", "3", "-o", apk_path.to_s, url]).success?
                  else
                    download_raw_url(url, apk_path)
                  end
          unless dl_ok && File.exists?(apk_path)
            Core::Logger.error("Failed to download #{apk_name} from #{url}")
            return 1
          end
        end

        if adb = tc.adb_bin
          entries = Commands::Editor.parse_adb_devices(Core::ProcessRunner.capture(adb, ["devices", "-l"])[:output])
          serial = device_serial || Commands::Editor.select_android_device_serial(entries, prefer_usb: true)[0]
          if serial
            Core::Logger.step("SetupAndroidEditor", "Installing #{apk_name} onto #{serial}...")
            inst = Core::ProcessRunner.run(adb, ["-s", serial, "install", "-r", apk_path.to_s])
            return inst.exit_code? || 1 unless inst.success?
            Core::ProcessRunner.capture(adb, ["-s", serial, "shell", "appops", "set", "org.godotengine.editor.v4", "MANAGE_EXTERNAL_STORAGE", "allow"])
            Core::Logger.success("Installed Godot #{target_version} Android Editor (org.godotengine.editor.v4) on #{serial}!")
          else
            Core::Logger.info("Cached #{apk_name} at #{apk_path} (connect an Android device via USB-C to install).")
          end
        end
        0
      end

      def self.ensure_web_editor_bundle(target_version : String, force : Bool = false) : Path?
        root = Core::Env::ROOT_DIR
        if !Core::Env.is_libgodot_repo?(root)
          if (glob_root = Core::Env.global_libgodot_path) && Core::Env.is_libgodot_repo?(glob_root)
            root = glob_root
          elsif exe_p = Process.executable_path
            cand_root = Path.new(exe_p).expand.parent.parent
            root = cand_root if Core::Env.is_libgodot_repo?(cand_root) || File.exists?(cand_root.join("godot-version.yml"))
          end
        end
        base_cache = if Core::Env.windows?
                       Path.new(ENV["LOCALAPPDATA"]? || Path.home.join("AppData/Local").to_s).join("lapis/godot_web_editor")
                     else
                       Path.new(ENV["XDG_CACHE_HOME"]? || Path.home.join(".cache").to_s).join("lapis/godot_web_editor")
                     end
        FileUtils.mkdir_p(base_cache) unless Dir.exists?(base_cache)

        zip_name = "godot-crystal-web-editor-#{target_version}.zip"
        local_dist_zip = root.join("dist", zip_name)
        cached_zip = base_cache.join(zip_name)
        extract_dir = base_cache.join("bundle-#{target_version}")
        stamp_file = extract_dir.join(".lapis_bundle_stamp")

        source_zip = if !force && File.exists?(local_dist_zip) && File.size(local_dist_zip) > 1_000_000
                       local_dist_zip
                     else
                       if force || !File.exists?(cached_zip) || File.size(cached_zip) < 1_000_000
                         if File.exists?(local_dist_zip) && File.size(local_dist_zip) > 1_000_000 && !force
                           cached_zip = local_dist_zip
                         else
                           url = "https://github.com/sol-vin/lapis/releases/download/#{target_version}/#{zip_name}"
                           fallback_url = "https://github.com/sol-vin/lapis/releases/latest/download/#{zip_name}"
                           candidate_urls = [url, fallback_url].uniq
                           dl_ok = candidate_urls.any? do |cand_url|
                             Core::Logger.step("SetupWebEditor", "Downloading #{zip_name} from Lapis releases (#{cand_url})...")
                             File.delete(cached_zip) if File.exists?(cached_zip)
                             ok = if curl_bin = Process.find_executable("curl")
                                    Core::ProcessRunner.run(curl_bin, ["-L", "--fail", "--retry", "3", "-o", cached_zip.to_s, cand_url]).success?
                                  else
                                    download_raw_url(cand_url, cached_zip)
                                  end
                             if ok && File.exists?(cached_zip) && File.size(cached_zip) > 1_000_000
                               true
                             else
                               File.delete(cached_zip) if File.exists?(cached_zip)
                               false
                             end
                           end
                           unless dl_ok && File.exists?(cached_zip) && File.size(cached_zip) > 1_000_000
                             if File.exists?(local_dist_zip) && File.size(local_dist_zip) > 1_000_000
                               Core::Logger.info("Using local monorepo build #{local_dist_zip}")
                               cached_zip = local_dist_zip
                             else
                               Core::Logger.error("Failed to download #{zip_name} from #{url}")
                               return nil
                             end
                           end
                         end
                       end
                       cached_zip
                     end

        expected_stamp = "#{source_zip}:#{File.size(source_zip)}:#{File.info(source_zip).modification_time.to_unix}"
        current_stamp = File.exists?(stamp_file) ? (File.read(stamp_file).strip rescue "") : ""

        if force || !File.exists?(extract_dir.join("godot.editor.html")) || current_stamp != expected_stamp
          Core::Logger.step("SetupWebEditor", "Extracting #{source_zip.basename} -> #{extract_dir}...")
          FileUtils.rm_rf(extract_dir) if Dir.exists?(extract_dir)
          FileUtils.mkdir_p(extract_dir)
          File.open(source_zip, "rb") do |f|
            Compress::Zip::Reader.open(f) do |zip|
              zip.each_entry do |entry|
                val = Core::ArchiveSecurity.validate_entry_path(entry.filename, entry.dir?)
                next unless val.valid?
                next if val.skip? || val.is_dir?
                dest = Core::ArchiveSecurity.resolve_safe_destination(extract_dir.expand.normalize, val.clean_path)
                next unless dest
                FileUtils.mkdir_p(dest.parent)
                File.open(dest, "wb") { |out_io| IO.copy(entry.io, out_io) }
              end
            end
          end
          File.write(stamp_file, expected_stamp)
        end

        # When running inside (or linked via global config to) the Lapis monorepo, always overlay tracked Web Editor JS shims,
        # and only overlay compiled WASM/SDK binaries when strictly newer than source_zip AND matching target_version.
        if Core::Env.is_libgodot_repo?(root)
          js_overlays = {
            root.join("rsrc/web/lapis_web_editor_bridge.js") => "lapis_web_editor_bridge.js",
            root.join("rsrc/web/lapis_compiler.worker.js")   => "lapis_compiler.worker.js",
          }
          js_overlays.each do |src_p, dst_name|
            next unless File.exists?(src_p)
            dst_p = extract_dir.join(dst_name)
            src_txt = File.read(src_p) rescue ""
            dst_txt = File.exists?(dst_p) ? (File.read(dst_p) rescue "") : ""
            File.write(dst_p, src_txt) if !src_txt.empty? && src_txt != dst_txt
          end

          zip_mtime = File.info(source_zip).modification_time
          bin_overlays = {
            root.join("addons/crystal_integration/bin/web/libplugin.wasm")      => "libplugin.wasm",
            root.join("addons/crystal_integration/bin/web/lapis_compiler.js")   => "lapis_compiler.js",
            root.join("addons/crystal_integration/bin/web/lapis_compiler.wasm") => "lapis_compiler.wasm",
            root.join("addons/crystal_integration/rsrc/web/web_link_kit.zip")   => "web_link_kit.zip",
            root.join("addons/crystal_integration/rsrc/sdk/lapis_sdk.zip")      => "lapis_sdk.zip",
          }
          bin_overlays.each do |src_p, dst_name|
            next unless File.exists?(src_p)
            src_mtime = File.info(src_p).modification_time
            next unless src_mtime > zip_mtime
            if dst_name == "libplugin.wasm"
              next unless Core::GodotFinder.binary_matches_godot_version?(src_p, target_version)
            end
            dst_p = extract_dir.join(dst_name)
            if !File.exists?(dst_p) || src_mtime > File.info(dst_p).modification_time
              FileUtils.cp(src_p.to_s, dst_p.to_s)
            end
          end
        else
          {
            "rsrc/web/lapis_web_editor_bridge.js" => "lapis_web_editor_bridge.js",
            "rsrc/web/lapis_compiler.worker.js"   => "lapis_compiler.worker.js",
          }.each do |virt_path, dst_name|
            if item = Core::BakedFileSystem.get?(virt_path)
              dst_p = extract_dir.join(dst_name)
              baked_str = item.content
              existing_str = File.exists?(dst_p) ? (File.read(dst_p) rescue "") : ""
              if existing_str != baked_str
                File.write(dst_p, baked_str)
              end
            end
          end
        end

        extract_dir
      end

      def self.run(args : Array(String)) : Int32
        if args.includes?("-h") || args.includes?("--help")
          print_help
          return 0
        end

        cli_ver : String? = nil
        force = false
        skip_dump = false
        skip_build = false
        templates_mode = false
        web_mode = false
        web_editor_mode = false
        android_mode = false
        android_editor_mode = false
        editor_flag = false
        lsp_mode = false
        zip_output : Path? = nil

        parser = OptionParser.new do |opts|
          opts.banner = "Usage: lapis setup [templates|web|web-editor|android|android-editor] [version] [options]"
          opts.on("-v VER", "--version=VER", "Target Godot version") { |v| cli_ver = v }
          opts.on("-t", "--templates", "Download and install export templates") { templates_mode = true }
          opts.on("--web", "Verify Emscripten toolchain and build WebAssembly static runtime archives") { web_mode = true }
          opts.on("--web-editor", "Download & cache the Lapis dlink-enabled Godot Web Editor bundle") { web_editor_mode = true }
          opts.on("--android", "Provision Android SDK/NDK, debug keystore, and runtime archives") { android_mode = true }
          opts.on("--editor", "Also provision Godot Editor bundle (with --android or --web)") { editor_flag = true }
          opts.on("-o PATH", "--output=PATH", "Package export templates zip") { |p| zip_output = Path.new(p) }
          opts.on("-f", "--force", "Force re-download") { force = true }
          opts.on("-y", "--yes", "Automatically accept setup prompts") { }
          opts.on("--skip-dump", "Skip dumping extension_api.json") { skip_dump = true }
          opts.on("--skip-build", "Skip compiling Crystal source addons and project game binary") { skip_build = true }
          opts.on("--lsp", "Verify built-in Ameba & Security LSP and scaffold .ameba.yml") { lsp_mode = true }
          opts.on("-h", "--help", "Show help") { print_help; exit 0 }
        end

        remaining = [] of String
        parser.unknown_args { |r| remaining = r }
        parser.parse(args)

        if remaining.includes?("templates")
          templates_mode = true
          remaining.delete("templates")
        end
        if remaining.includes?("web")
          web_mode = true
          remaining.delete("web")
        end
        if remaining.includes?("web-editor")
          web_editor_mode = true
          remaining.delete("web-editor")
        end
        if remaining.includes?("android")
          android_mode = true
          remaining.delete("android")
        end
        if remaining.includes?("android-editor")
          android_mode = true
          android_editor_mode = true
          remaining.delete("android-editor")
        end
        if editor_flag
          android_editor_mode = true if android_mode
          web_editor_mode = true if web_mode
        end

        root = Core::Env::ROOT_DIR
        target_version = resolve_version(root, cli_ver || (remaining.empty? ? nil : remaining[0]))

        if web_editor_mode && !web_mode
          bundle = ensure_web_editor_bundle(target_version, force)
          return bundle ? 0 : 1
        end

        if android_mode
          tc = Commands::AndroidToolchain.resolve(root)
          if (acli = tc.android_cli_bin) && (tc.ndk_dir.nil? || tc.apksigner_bin.nil? || force)
            Core::Logger.step("SetupAndroid", "Installing Android build-tools 36.1.0, cmdline-tools, NDK r27c, and platform-tools via Android CLI...")
            Core::ProcessRunner.run(acli, ["sdk", "install", "cmdline-tools/latest", "platform-tools", "build-tools/36.1.0", "ndk/27.2.12479018", "platforms/android-36"])
            tc = Commands::AndroidToolchain.resolve(root)
          end

          tpl_res = install_templates(root, target_version, nil, force)
          return tpl_res if tpl_res != 0

          if force || tc.arm64_deps_dir.nil? || tc.x86_64_deps_dir.nil?
            if tc.ndk_dir && Core::Env.windows? && File.exists?(root.join("scripts/build_android_deps.ps1"))
              ps_script = root.join("scripts/build_android_deps.ps1")
              Core::Logger.step("SetupAndroid", "Building Android static runtime archives (arm64-v8a & x86_64)...")
              status = Core::ProcessRunner.run("powershell.exe", ["-NoProfile", "-ExecutionPolicy", "Bypass", "-File", ps_script.to_s])
              return status.exit_code? || 1 unless status.success?
            elsif tc.ndk_dir && !Core::Env.windows? && File.exists?(root.join("scripts/build_android_deps.sh"))
              sh_script = root.join("scripts/build_android_deps.sh")
              Core::Logger.step("SetupAndroid", "Building Android static runtime archives (arm64-v8a & x86_64)...")
              status = Core::ProcessRunner.run("bash", [sh_script.to_s])
              return status.exit_code? || 1 unless status.success?
            elsif !ensure_android_deps_cached(target_version, force)
              Core::Logger.error("Failed to provision Android static runtime archives (libgc.a & libpcre2-8.a).")
              return 1
            end
            tc = Commands::AndroidToolchain.resolve(root)
          end

          if tc.java_bin.nil? || tc.keytool_bin.nil?
            ensure_portable_jdk(force)
            tc = Commands::AndroidToolchain.resolve(root)
          end

          ensure_debug_keystore(tc)
          configure_godot_android_settings(tc)
          if android_editor_mode
            ed_res = ensure_android_editor_apk(tc, target_version, force)
            return ed_res if ed_res != 0
          end
          Core::Logger.success("Android toolchain, Bionic link archives, debug keystore, and Godot #{target_version} Android templates are ready!")
          return 0
        end

        if web_mode
          tc = Commands::WebToolchain.resolve(root)
          if tc.wasm_opt_bin.nil? || force
            if ensure_portable_binaryen(force && tc.empp_bin.nil?)
              tc = Commands::WebToolchain.resolve(root)
            end
          end
          unless tc.wasm_opt_bin
            Core::Logger.error("Binaryen 'wasm-opt' could not be found or provisioned. Install Binaryen or Emscripten SDK (EMSDK).")
            return 1
          end
          if tc.embedded_compiler_lib.nil? && tc.crystal_bin.nil?
            Core::Logger.warn("Neither embedded liblapis_compiler nor CRYSTAL_WASM_BIN was detected yet; syncing runtime binaries...")
            Commands::Deps.ensure_bridge_and_plugin(root, need_plugin: false)
            if Dir.exists?(root.join("addons/crystal_integration"))
              Commands::Deps.run(["-t", root.join("addons/crystal_integration/bin").to_s, "--addon"])
            end
            tc = Commands::WebToolchain.resolve(root)
          end

          tpl_res = install_templates(root, target_version, nil, force)
          return tpl_res if tpl_res != 0

          if force || tc.nothreads_deps_dir.nil? || tc.threads_deps_dir.nil?
            if tc.empp_bin && Core::Env.windows? && File.exists?(root.join("scripts/build_wasm_deps.ps1"))
              ps_script = root.join("scripts/build_wasm_deps.ps1")
              Core::Logger.step("SetupWeb", "Building WebAssembly static runtime archives (libgc.a & libpcre2-8.a)...")
              status = Core::ProcessRunner.run("powershell.exe", ["-NoProfile", "-ExecutionPolicy", "Bypass", "-File", ps_script.to_s])
              return status.exit_code? || 1 unless status.success?
            elsif tc.empp_bin && !Core::Env.windows? && File.exists?(root.join("scripts/build_wasm_deps.sh"))
              sh_script = root.join("scripts/build_wasm_deps.sh")
              Core::Logger.step("SetupWeb", "Building WebAssembly static runtime archives (libgc.a & libpcre2-8.a)...")
              status = Core::ProcessRunner.run("bash", [sh_script.to_s])
              return status.exit_code? || 1 unless status.success?
            elsif !ensure_wasm_deps_cached(target_version, force)
              Core::Logger.error("Failed to provision WebAssembly static runtime archives (crystal_bridge.o, libgc.a & libpcre2-8.a).")
              return 1
            end
          else
            Core::Logger.info("WebAssembly static runtime archives already present in #{tc.nothreads_deps_dir.not_nil!.parent}. Use --force to rebuild.")
          end

          if web_editor_mode
            return 1 unless ensure_web_editor_bundle(target_version, force)
          end

          Core::Logger.success("WebAssembly toolchain and Godot #{target_version} web_dlink templates are ready!")
          return 0
        end

        if lsp_mode
          return setup_lsp(root, force)
        end

        if templates_mode
          return install_templates(root, target_version, zip_output, force)
        end

        dest_exe = root.join("godot#{Core::Env.exe_ext}")
        is_monorepo = Core::Env.is_libgodot_repo?(root)

        if !is_monorepo
          Commands::Sync.purge_stray_monorepo_dirs(root)
          stray_api = root.join("extension_api.json")
          File.delete(stray_api) if File.exists?(stray_api) && !File.exists?(root.join("src/libgodot.cr"))
        end

        if cli_ver || !remaining.empty?
          sync_repo_version_on_godot_upgrade(root, target_version)
        end

        Core::Logger.step("Setup", "Godot Engine Setup: version #{target_version} at #{dest_exe}...")

        if File.exists?(dest_exe) && !force
          Core::Logger.info("Godot binary already exists at #{dest_exe}. Use --force to re-download.")
        else
          success = download_godot_for_version(target_version, dest_exe)
          unless success
            Core::Logger.error("Failed to download Godot binary for version #{target_version}")
            return 1
          end
        end

        if is_monorepo
          unless skip_dump
            Core::Logger.step("Setup", "Dumping extension API & generating engine bindings...")
            res = Bind::Engine.generate(dump_api: true)
            return res if res != 0
          end
        elsif Core::Env.is_standalone_project?(root)
          # Provision embedded Lapis library, shard dependencies, GDExtension bridge/plugin, and game binary
          if File.exists?(root.join("shard.yml"))
            Commands::ShardManager.ensure_dependencies(root)
          elsif Core::BakedFileSystem.files_with_prefix("src").size > 0
            Core::BakedFileSystem.extract_engine_lib(root.join("lib/lapis"), overwrite: true)
          end

          if !skip_dump && target_version != Core::GodotFinder::EMBEDDED_GODOT_VERSION && Dir.exists?(root.join("lib/lapis/src"))
            Core::Logger.step("Setup", "Target Godot (#{target_version}) differs from embedded (#{Core::GodotFinder::EMBEDDED_GODOT_VERSION}); regenerating engine bindings in lib/lapis...")
            temp_api = root.join("lib/lapis/extension_api.json")
            res = Bind::Engine.generate(
              api_path: temp_api,
              output_dir: root.join("lib/lapis/src/libgodot/generated"),
              dump_api: true
            )
            File.delete(temp_api) if File.exists?(temp_api)
            File.delete(root.join("extension_api.json")) if File.exists?(root.join("extension_api.json"))
            return res if res != 0
          end

          Commands::Sync.ensure_extension_list(root)
          Commands::Deps.ensure_bridge_and_plugin(root, need_plugin: !skip_dump)
          Commands::Deps.run(["-t", root.join("bin").to_s])
          if Dir.exists?(root.join("addons/crystal_integration"))
            Commands::Deps.run(["-t", root.join("addons/crystal_integration/bin").to_s, "--addon"])
          end

          if !skip_build && Dir.exists?(root.join("addons"))
            Core::Logger.step("Setup", "Building Crystal source addons...")
            addon_res = Commands::Build.build_addons(["-p", root.to_s])
            return addon_res if addon_res != 0
          end

          Commands::Sync.ensure_extension_list(root)

          if !skip_dump && !skip_build && File.exists?(root.join("src/main.cr"))
            Core::Logger.step("Setup", "Building project game library...")
            build_res = Commands::Build.run(["game", "-p", root.to_s])
            return build_res if build_res != 0
          end
        end

        Core::Logger.success("Godot engine setup and API bindings completed successfully!")
        0
      end
    end
  end
end

require "./deps"
require "./sync"
require "./shard_manager"
require "./build"
