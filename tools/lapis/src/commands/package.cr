require "../core/env"
require "../core/logger"
require "../core/process_runner"
require "../core/godot_finder"
require "./build"
require "./sync"
require "./deps"
require "./android_audit"
require "../../../../src/libgodot/editor/apk_signer"
require "../../../installer/manifest"
require "compress/zip"
require "digest/sha256"
require "file_utils"
require "option_parser"

module Lapis
  module Commands
    module Package
      # Recursively zip a directory into a .zip file
      def self.zip_directory(
        source_dir : Path,
        zip_path : Path,
        strip_prefix : Path? = nil,
        exclude_patterns : Array(String) = [] of String,
      )
        FileUtils.mkdir_p(zip_path.parent) unless Dir.exists?(zip_path.parent)
        File.delete(zip_path) if File.exists?(zip_path)

        prefix = strip_prefix || source_dir
        pattern = source_dir.to_s.gsub('\\', '/') + "/**/*"
        start_time = ::Time.instant
        file_count = 0
        total_uncompressed_bytes = 0_i64

        File.open(zip_path.to_s, "w") do |file|
          Compress::Zip::Writer.open(file) do |zip|
            Dir.glob(pattern).each do |item|
              next if Dir.exists?(item)

              item_path = Path.new(item).expand
              next if item_path == zip_path.expand
              next if item_path.extension == ".zip"

              rel_path = Path.new(item).relative_to(prefix).to_s.gsub('\\', '/')
              if exclude_patterns.any? { |p| rel_path.includes?(p) || rel_path.starts_with?(p) || rel_path.ends_with?(p) }
                next
              end

              sz = File.size(item)
              file_count += 1
              total_uncompressed_bytes += sz
              Core::Logger.trace("Package:Zip", "[#{zip_path.basename}] Adding #{rel_path} (#{sz} bytes)")

              File.open(item) do |io|
                zip.add(rel_path, io)
              end
            end
          end
        end

        duration_ms = (::Time.instant - start_time).total_milliseconds
        Core::Logger.success("Packaged archive: #{zip_path.basename} (#{File.size(zip_path)} bytes, #{file_count} files in #{duration_ms.round(1)}ms)")
      end

      # Calculate SHA256 checksum of a file
      def self.sha256_file(path : Path) : String
        Digest::SHA256.hexdigest(File.read(path.to_s))
      end

      def self.safe_copy(src : Path, dst : Path)
        return unless File.exists?(src)
        return if src.expand == dst.expand
        FileUtils.mkdir_p(dst.parent) unless Dir.exists?(dst.parent)
        begin
          FileUtils.cp(src, dst)
        rescue
          # File might be locked
        end
      end

      # Embeds a Godot PCK directly into an executable binary using Godot's GDPC footer format.
      # Note: On macOS (Mach-O / fat universal binaries or shell wrappers), appending trailing bytes
      # past LC_CODE_SIGNATURE invalidates Apple Silicon arm64 code signatures and triggers SIGKILL,
      # so macOS executables preserve their signature and load the sidecar `<name>.pck` instead.
      def self.embed_pck_in_executable(exe_path : Path, pck_path : Path, output_path : Path) : Bool
        return false unless File.exists?(exe_path) && File.exists?(pck_path)

        header = Bytes.new(4)
        bytes_read = File.open(exe_path.to_s, "rb") { |f| f.read(header) }
        if bytes_read >= 4
          magic_be = IO::ByteFormat::BigEndian.decode(UInt32, header)
          is_macho = {
            0xFEEDFACE_u32, 0xFEEDFACF_u32, 0xCEFAEDFE_u32, 0xCFFAEDFE_u32,
            0xCAFEBABE_u32, 0xBEBAFECA_u32, 0xCAFEBABF_u32, 0xBFBAFECA_u32,
          }.includes?(magic_be)
          is_shebang = header[0] == 0x23_u8 && header[1] == 0x21_u8
          if is_macho || (Core::Env.macos? && is_shebang)
            Core::Logger.info("Skipping raw binary PCK footer append on macOS executable '#{exe_path.basename}' (using sidecar #{pck_path.basename} to preserve Mach-O code signature).")
            return false
          end
        end

        pck_size = File.size(pck_path)

        File.open(output_path.to_s, "wb") do |out_f|
          File.open(exe_path.to_s, "rb") do |in_exe|
            IO.copy(in_exe, out_f)
          end
          File.open(pck_path.to_s, "rb") do |in_pck|
            IO.copy(in_pck, out_f)
          end

          # Godot 4.x PCK footer:
          # 8 bytes: pck_size (UInt64 little-endian, size of PCK data excluding 12-byte footer)
          # 4 bytes: magic 'GDPC' (0x43504447 little-endian)
          magic = 0x43504447_u32

          io_bytes = Bytes.new(12)
          IO::ByteFormat::LittleEndian.encode(pck_size.to_u64, io_bytes[0, 8])
          IO::ByteFormat::LittleEndian.encode(magic, io_bytes[8, 4])
          out_f.write(io_bytes)
        end
        File.chmod(output_path, 0o755) unless Core::Env.windows?
        true
      rescue ex
        Core::Logger.warn("Could not embed PCK into executable: #{ex.message}")
        false
      end

      def self.package_template(root : Path, out_path : Path?, bundle_binaries : Bool = false) : Int32
        template_dir = root.join("template")
        zip_file = out_path || root.join("bin/template-project.zip")

        Core::Logger.step("Package", "Packaging starter template project...")
        Core::Env.purge_foreign_binaries(template_dir)
        excludes = [
          ".godot", ".git", ".uid", "~", "crash_dump", "test_ext.log", "template_ext.log",
          ".tmp", ".log", "shard.lock", "shard.override.yml",
          "template/", "test/", "performance/", "template-addon/",
        ]
        unless bundle_binaries
          excludes << "bin/"
          excludes << "/bin/"
          excludes << "\\bin\\"
          excludes << "lib/"
          excludes << "dist/"
          excludes << ".pdb"
        end

        zip_directory(
          template_dir,
          zip_file,
          exclude_patterns: excludes
        )
        0
      end

      def self.package_template_addon(root : Path, out_path : Path?, bundle_binaries : Bool = false) : Int32
        addon_dir = root.join("template-addon")
        zip_file = out_path || root.join("bin/template-addon-project.zip")

        Core::Logger.step("Package", "Packaging addon starter template...")
        Core::Env.purge_foreign_binaries(addon_dir)
        excludes = [
          ".godot", ".git", ".uid", "~", "crash_dump", ".log", ".tmp", "shard.lock", "shard.override.yml",
          "template/", "test/", "performance/", "template-addon/",
        ]
        unless bundle_binaries
          excludes << "bin/"
          excludes << "/bin/"
          excludes << "\\bin\\"
          excludes << "lib/"
          excludes << "dist/"
          excludes << ".pdb"
        end

        zip_directory(
          addon_dir,
          zip_file,
          exclude_patterns: excludes
        )
        0
      end

      def self.package_addon(
        root : Path,
        out_path : Path?,
        name : String? = nil,
        project_path : Path? = nil,
        platform : String? = nil,
      ) : Int32
        base = project_path || root
        addon_name = name || "crystal_integration"
        addon_dir = base.join("addons/#{addon_name}")

        plat = platform.try(&.downcase) || Core::Env.current_platform
        default_zip = if plat && !plat.empty?
                        base.join(name ? "dist/#{addon_name}-#{plat}.zip" : "bin/godot-crystal-addon-#{plat}.zip")
                      else
                        base.join(name ? "dist/#{addon_name}.zip" : "bin/godot-crystal-addon.zip")
                      end
        zip_file = out_path || default_zip

        Core::Logger.step("Package", "Packaging #{addon_name} addon for #{plat}...")

        if plat && !plat.empty?
          stage_dir = root.join("scratch/addon_stage_#{plat}")
          FileUtils.rm_rf(stage_dir) if Dir.exists?(stage_dir)
          dest_addon = stage_dir.join("addons/#{addon_name}")
          FileUtils.mkdir_p(dest_addon)

          # Copy base addon files (excluding source code, specs, and temporary files)
          if Dir.exists?(addon_dir)
            Dir.each_child(addon_dir) do |child|
              next if child == "bin" || child == "src" || child == "spec" || child.starts_with?(".") || child.ends_with?(".log") || child.ends_with?(".cr")
              src_child = addon_dir.join(child)
              if File.file?(src_child)
                safe_copy(src_child, dest_addon.join(child))
              elsif Dir.exists?(src_child)
                FileUtils.cp_r(src_child.to_s, dest_addon.join(child).to_s)
              end
            end
          end

          dest_bin = dest_addon.join("bin")
          FileUtils.mkdir_p(dest_bin)

          # Bundle platform-specific lapis executable only for crystal_integration (editor toolchain)
          if addon_name == "crystal_integration"
            lapis_candidates = [
              root.join("bin/lapis#{plat == "windows" ? ".exe" : ""}"),
              base.join("bin/lapis#{plat == "windows" ? ".exe" : ""}"),
            ]
            if (exe = Process.executable_path)
              lapis_candidates << Path.new(exe)
            end
            if lapis_found = lapis_candidates.find { |p| File.exists?(p) }
              safe_copy(lapis_found, dest_bin.join("lapis#{plat == "windows" ? ".exe" : ""}"))
              File.chmod(dest_bin.join("lapis"), 0o755) if plat != "windows" && File.exists?(dest_bin.join("lapis"))
            end
          end

          # Bundle platform-specific plugin, game, and bridge libraries
          # Invariant: GDExtension addons must NEVER bundle libgodot (engine host library)
          src_bins = [addon_dir.join("bin"), root.join("bin"), base.join("bin")]
          case plat
          when "windows"
            win_libs = if addon_name == "crystal_integration"
                         ["crystal_bridge.dll", "plugin.dll", "lapis_compiler.dll", "gc.dll", "iconv-2.dll", "pcre2-8.dll", "libz.dll", "yaml.dll", "libffi-8.dll", "libcrypto-4-x64.dll", "libssl-4-x64.dll"]
                       else
                         addon_lib = "#{addon_name}.dll"
                         has_addon_lib = src_bins.any? { |b| File.exists?(b.join(addon_lib)) }
                         main_lib = has_addon_lib ? addon_lib : "game.dll"
                         ["crystal_bridge.dll", main_lib, "gc.dll", "iconv-2.dll", "pcre2-8.dll", "libz.dll", "yaml.dll", "libffi-8.dll", "libcrypto-4-x64.dll", "libssl-4-x64.dll"]
                       end
            win_libs.each do |lib_file|
              src = src_bins.compact_map { |b| b.join(lib_file) if File.exists?(b.join(lib_file)) }.first?
              safe_copy(src, dest_bin.join(lib_file)) if src
            end
            if addon_name == "crystal_integration"
              win_link_libs = root.join("rsrc/windows/libs")
              if Dir.exists?(win_link_libs)
                dest_win_libs = dest_addon.join("lib/windows")
                FileUtils.mkdir_p(dest_win_libs)
                Dir.each_child(win_link_libs) do |lf|
                  safe_copy(win_link_libs.join(lf), dest_win_libs.join(lf)) if lf.ends_with?(".lib")
                end
              end
            end
          when "linux"
            nix_libs = if addon_name == "crystal_integration"
                         ["crystal_bridge.so", "plugin.so", "liblapis_compiler.so", "libgc.so", "libgc.so.1", "libpcre2-8.so", "libpcre2-8.so.0"]
                       else
                         addon_lib = "#{addon_name}.so"
                         has_addon_lib = src_bins.any? { |b| File.exists?(b.join(addon_lib)) }
                         main_lib = has_addon_lib ? addon_lib : "game.so"
                         ["crystal_bridge.so", main_lib]
                       end
            nix_libs.each do |lib_file|
              src = src_bins.compact_map { |b| b.join(lib_file) if File.exists?(b.join(lib_file)) }.first?
              safe_copy(src, dest_bin.join(lib_file)) if src
            end
          when "macos"
            mac_libs = if addon_name == "crystal_integration"
                         ["crystal_bridge.dylib", "plugin.dylib", "liblapis_compiler.dylib"]
                       else
                         addon_lib = "#{addon_name}.dylib"
                         has_addon_lib = src_bins.any? { |b| File.exists?(b.join(addon_lib)) }
                         main_lib = has_addon_lib ? addon_lib : "game.dylib"
                         ["crystal_bridge.dylib", main_lib]
                       end
            mac_libs.each do |lib_file|
              src = src_bins.compact_map { |b| b.join(lib_file) if File.exists?(b.join(lib_file)) }.first?
              safe_copy(src, dest_bin.join(lib_file)) if src
            end
            if addon_name == "crystal_integration"
              src_bins.each do |bdir|
                next unless Dir.exists?(bdir)
                Dir.each_child(bdir) do |fn|
                  next unless fn.starts_with?("lib") && (fn.ends_with?(".dylib") || fn.ends_with?(".a"))
                  next if fn == "libgodot.dylib"
                  safe_copy(bdir.join(fn), dest_bin.join(fn)) unless File.exists?(dest_bin.join(fn))
                end
              end
            end
          when "android"
            android_arm = addon_dir.join("bin/android/arm64-v8a")
            if Dir.exists?(android_arm)
              FileUtils.mkdir_p(dest_bin.join("android/arm64-v8a"))
              FileUtils.cp_r(android_arm.to_s, dest_bin.join("android").to_s)
            end
          when "web", "wasm"
            web_candidates = [addon_dir.join("bin/web"), base.join("bin/web"), root.join("bin/web")]
            if web_src = web_candidates.find { |d| Dir.exists?(d) && !Dir.glob(d.join("*.wasm").to_s.gsub('\\', '/')).empty? }
              FileUtils.mkdir_p(dest_bin.join("web"))
              Dir.each_child(web_src) do |wf|
                safe_copy(web_src.join(wf), dest_bin.join("web", wf)) if wf.ends_with?(".wasm")
              end
            end
          end

          # Defensively ensure no libgodot engine binaries ever slip into addon archives
          [
            dest_bin.join("libgodot.dll"),
            dest_bin.join("libgodot.lib"),
            dest_bin.join("libgodot.so"),
            dest_bin.join("libgodot.dylib"),
          ].each { |p| File.delete(p) if File.exists?(p) }

          Core::Env.purge_foreign_binaries(dest_bin)
          zip_directory(
            dest_addon,
            zip_file,
            strip_prefix: stage_dir,
            exclude_patterns: [".godot", "~", "_loaded_", ".log", "/src/", "/spec/", ".cr"]
          )
          FileUtils.rm_rf(stage_dir) if Dir.exists?(stage_dir)
        else
          zip_directory(
            addon_dir,
            zip_file,
            strip_prefix: base,
            exclude_patterns: [".godot", "~", "_loaded_", ".log", "/src/", "/spec/", ".cr"]
          )
        end
        0
      end

      def self.package_lapis(root : Path, out_path : Path?, platform_name : String? = nil, release : Bool = false) : Int32
        plat = platform_name || (Core::Env.windows? ? "windows" : (Core::Env.macos? ? "macos" : "linux"))
        default_name = Core::Env.windows? ? "lapis-windows-x86_64.zip" : (Core::Env.macos? ? "lapis-macos.zip" : "lapis-linux-x86_64.tar.gz")
        dest_archive = out_path || root.join("bin/#{default_name}")

        Core::Logger.step("Package", "Packaging Lapis CLI toolchain for #{plat}...")
        stage_dir = root.join("scratch/lapis-#{plat}-stage")
        FileUtils.rm_rf(stage_dir) if Dir.exists?(stage_dir)
        FileUtils.mkdir_p(stage_dir)

        # Locate lapis executable
        lapis_exe = root.join("bin/lapis#{Core::Env.exe_ext}")
        lapis_exe = Path.new(Process.executable_path.not_nil!) if !File.exists?(lapis_exe) && Process.executable_path

        if File.exists?(lapis_exe)
          safe_copy(lapis_exe, stage_dir.join("lapis#{Core::Env.exe_ext}"))
          File.chmod(stage_dir.join("lapis#{Core::Env.exe_ext}"), 0o755) unless Core::Env.windows?
        else
          Core::Logger.warn("Lapis executable not found at #{lapis_exe}")
        end

        if plat == "windows"
          if stub_exe = find_prebuilt_installer_stub(root)
            safe_copy(stub_exe, stage_dir.join("lapis_installer_stub.exe"))
          end
        end

        # Include bundled addon if available, including prebuilt bridge & editor plugin binaries
        addon_src = root.join("addons/crystal_integration")
        if Dir.exists?(addon_src)
          stage_addon = stage_dir.join("addons/crystal_integration")
          FileUtils.mkdir_p(stage_addon)
          FileUtils.cp_r(addon_src.to_s, stage_addon.parent.to_s)
          stage_addon_bin = stage_addon.join("bin")
          FileUtils.mkdir_p(stage_addon_bin) unless Dir.exists?(stage_addon_bin)
          addon_libs = case plat
                       when "windows"
                         ["crystal_bridge.dll", "plugin.dll", "lapis_compiler.dll", "gc.dll", "iconv-2.dll", "pcre2-8.dll", "libz.dll", "yaml.dll", "libffi-8.dll", "libcrypto-4-x64.dll", "libssl-4-x64.dll"]
                       when "macos"
                         ["crystal_bridge.dylib", "plugin.dylib", "liblapis_compiler.dylib"]
                       else
                         ["crystal_bridge.so", "plugin.so", "liblapis_compiler.so", "libgc.so", "libgc.so.1", "libpcre2-8.so", "libpcre2-8.so.0"]
                       end
          addon_libs.each do |lib_name|
            src_lib = [root.join("bin", lib_name), addon_src.join("bin", lib_name)].find { |p| File.exists?(p) }
            safe_copy(src_lib, stage_addon_bin.join(lib_name)) if src_lib
          end
          if plat == "macos"
            [root.join("bin"), addon_src.join("bin")].each do |bdir|
              next unless Dir.exists?(bdir)
              Dir.each_child(bdir) do |fn|
                next unless fn.starts_with?("lib") && (fn.ends_with?(".dylib") || fn.ends_with?(".a"))
                next if fn == "libgodot.dylib"
                safe_copy(bdir.join(fn), stage_addon_bin.join(fn)) unless File.exists?(stage_addon_bin.join(fn))
                if fn.ends_with?(".dylib") && fn != "liblapis_compiler.dylib"
                  safe_copy(bdir.join(fn), stage_dir.join(fn)) unless File.exists?(stage_dir.join(fn))
                end
              end
            end
          end
          if plat == "windows" && Dir.exists?(root.join("rsrc/windows/libs"))
            stage_win_lib = stage_dir.join("lib")
            stage_addon_win_lib = stage_addon.join("lib/windows")
            FileUtils.mkdir_p(stage_win_lib)
            FileUtils.mkdir_p(stage_addon_win_lib)
            Dir.each_child(root.join("rsrc/windows/libs")) do |lf|
              next unless lf.ends_with?(".lib")
              safe_copy(root.join("rsrc/windows/libs", lf), stage_win_lib.join(lf))
              safe_copy(root.join("rsrc/windows/libs", lf), stage_addon_win_lib.join(lf))
            end
          end
          Core::Env.purge_foreign_binaries(stage_addon)
        end

        # Include docs, license, and Godot engine version manifest
        ["README.md", "LICENSE", "shard.yml", "godot-version.yml"].each do |f|
          safe_copy(root.join(f), stage_dir.join(f))
        end

        if dest_archive.to_s.ends_with?(".tar.gz") || dest_archive.to_s.ends_with?(".tgz")
          FileUtils.mkdir_p(dest_archive.parent) unless Dir.exists?(dest_archive.parent)
          File.delete(dest_archive) if File.exists?(dest_archive)
          status = Core::ProcessRunner.run("tar", ["-czf", dest_archive.to_s, "-C", stage_dir.to_s, "."])
          unless status.success?
            dest_zip = Path.new(dest_archive.to_s.sub(/\.tar\.gz$/, ".zip"))
            zip_directory(stage_dir, dest_zip)
          end
        else
          zip_directory(stage_dir, dest_archive)
        end

        FileUtils.rm_rf(stage_dir) if Dir.exists?(stage_dir)
        Core::Logger.success("Packaged Lapis toolchain: #{dest_archive.basename}")
        0
      end

      def self.package_deb(root : Path, out_path : Path?, version : String? = nil, arch : String = "amd64") : Int32
        unless Core::Env.linux?
          Core::Logger.error("Target 'deb' is only available on Linux (Debian/Ubuntu). Cannot package Debian (.deb) on #{Core::Env.current_platform}.")
          return 1
        end

        pkg_ver = version || Lapis::VERSION
        pkg_ver = pkg_ver.lstrip('v')
        deb_control_ver = if pkg_ver.empty? || !pkg_ver[0].ascii_number?
                            "#{Lapis::VERSION}+#{pkg_ver}"
                          else
                            pkg_ver
                          end
        deb_file = out_path || root.join("bin/lapis_#{pkg_ver}_#{arch}.deb")

        Core::Logger.step("Package", "Packaging Debian package for Lapis v#{deb_control_ver} (#{arch})...")
        stage_dir = root.join("scratch/deb_stage_lapis_#{pkg_ver}")
        FileUtils.rm_rf(stage_dir) if Dir.exists?(stage_dir)
        FileUtils.mkdir_p(stage_dir.join("DEBIAN"))
        FileUtils.mkdir_p(stage_dir.join("usr/bin"))
        FileUtils.mkdir_p(stage_dir.join("usr/share/lapis"))
        FileUtils.mkdir_p(stage_dir.join("usr/share/doc/lapis"))

        control_content = <<-CONTROL
Package: lapis
Version: #{deb_control_ver}
Section: devel
Priority: optional
Architecture: #{arch}
Depends: libc6, libstdc++6, zlib1g
Recommends: radare2, git, g++ | clang
Suggests: crystal
Maintainer: LibGodot Crystal Contributors <https://github.com/sol-vin/lapis>
Homepage: https://github.com/sol-vin/lapis
Description: Lapis: Self-Contained Crystal Engine Toolchain for Godot
 Lapis provides unified project management, embedded LLVM 24 Crystal compilation,
 in-process LLD linking, GDExtension bindings, testing, and packaging for Godot
 games developed with Crystal — without requiring an external Crystal install.
CONTROL
        File.write(stage_dir.join("DEBIAN/control"), control_content.strip + "\n")

        lapis_src = root.join("bin/lapis")
        lapis_src = Path.new(Process.executable_path.not_nil!) if !File.exists?(lapis_src) && Process.executable_path
        if File.exists?(lapis_src)
          dest_bin = stage_dir.join("usr/bin/lapis")
          safe_copy(lapis_src, dest_bin)
          File.chmod(dest_bin, 0o755) unless Core::Env.windows?
        else
          Core::Logger.warn("Lapis Linux binary not found at #{lapis_src}")
        end

        addon_src = root.join("addons/crystal_integration")
        if Dir.exists?(addon_src)
          FileUtils.mkdir_p(stage_dir.join("usr/share/lapis/addons"))
          FileUtils.cp_r(addon_src.to_s, stage_dir.join("usr/share/lapis/addons").to_s)
          deb_addon_bin = stage_dir.join("usr/share/lapis/addons/crystal_integration/bin")
          FileUtils.mkdir_p(deb_addon_bin) unless Dir.exists?(deb_addon_bin)
          ["crystal_bridge.so", "plugin.so", "liblapis_compiler.so", "libgc.so", "libgc.so.1", "libpcre2-8.so", "libpcre2-8.so.0"].each do |lib_name|
            src_lib = [root.join("bin", lib_name), addon_src.join("bin", lib_name)].find { |p| File.exists?(p) }
            if src_lib
              safe_copy(src_lib, deb_addon_bin.join(lib_name))
              File.chmod(deb_addon_bin.join(lib_name), 0o755) unless Core::Env.windows?
            end
          end
          Core::Env.purge_foreign_binaries(stage_dir)
        end

        ["README.md", "LICENSE"].each do |doc|
          safe_copy(root.join(doc), stage_dir.join("usr/share/doc/lapis/#{doc}"))
        end
        safe_copy(root.join("godot-version.yml"), stage_dir.join("usr/share/lapis/godot-version.yml"))

        FileUtils.mkdir_p(deb_file.parent) unless Dir.exists?(deb_file.parent)
        File.delete(deb_file) if File.exists?(deb_file)

        dpkg_deb = Process.find_executable("dpkg-deb")
        if dpkg_deb
          status = Core::ProcessRunner.run("dpkg-deb", ["--build", "--root-owner-group", stage_dir.to_s, deb_file.to_s])
          if status.success?
            Core::Logger.success("Successfully generated Debian package: #{deb_file.basename} (#{File.size(deb_file)} bytes)")
            FileUtils.rm_rf(stage_dir) if Dir.exists?(stage_dir)
            return 0
          else
            Core::Logger.error("dpkg-deb failed to build #{deb_file.basename}")
            return 1
          end
        else
          if ENV["CI"]? == "true"
            Core::Logger.error("dpkg-deb not found on CI runner. Cannot build #{deb_file.basename}.")
            return 1
          end
          Core::Logger.warn("dpkg-deb not found on system. Stage directory preserved at #{stage_dir}")
          return 0
        end

        FileUtils.rm_rf(stage_dir) if Dir.exists?(stage_dir)
        0
      end

      def self.find_prebuilt_installer_stub(root : Path? = nil) : Path?
        candidates = [] of Path
        if r = root
          candidates << r.join("bin/lapis_installer_stub.exe")
          candidates << r.join("addons/crystal_integration/bin/lapis_installer_stub.exe")
        end
        if exe_p = Process.executable_path
          exe_dir = Path.new(exe_p).parent
          candidates << exe_dir.join("lapis_installer_stub.exe")
          candidates << exe_dir.parent.join("bin/lapis_installer_stub.exe")
        end
        candidates.find { |c| File.exists?(c) }
      end

      private def self.installer_stub_stale?(stub_exe : Path, root : Path) : Bool
        return true unless File.exists?(stub_exe)
        src_dir = root.join("tools/installer")
        return false unless Dir.exists?(src_dir)
        stub_mtime = File.info(stub_exe).modification_time
        ["manifest.cr", "win32_bindings.cr", "engine.cr", "lapis_installer_stub.cr"].each do |f|
          p = src_dir.join(f)
          return true if File.exists?(p) && File.info(p).modification_time > stub_mtime
        end
        res_p = root.join("rsrc/windows/installer_manifest.res")
        return true if File.exists?(res_p) && File.info(res_p).modification_time > stub_mtime
        false
      rescue
        false
      end

      def self.ensure_windows_installer_stub(root : Path, release : Bool = true) : Path?
        {% if flag?(:windows) %}
          prebuilt = find_prebuilt_installer_stub(root)
          if prebuilt && !installer_stub_stale?(prebuilt, root)
            return prebuilt
          end

          # Prepare source directory (either in repo or extracted from BakedFileSystem)
          repo_stub_src = root.join("tools/installer/lapis_installer_stub.cr")
          temp_src_root : Path? = nil
          work_root = if File.exists?(repo_stub_src)
                        root
                      else
                        tmp = Path.new(Dir.tempdir, "lapis_stub_build_#{Process.pid}")
                        FileUtils.rm_rf(tmp) if Dir.exists?(tmp)
                        FileUtils.mkdir_p(tmp.join("tools/installer"))
                        FileUtils.mkdir_p(tmp.join("rsrc/windows"))
                        [
                          "tools/installer/manifest.cr",
                          "tools/installer/win32_bindings.cr",
                          "tools/installer/engine.cr",
                          "tools/installer/lapis_installer_stub.cr",
                          "rsrc/windows/installer_manifest.res",
                        ].each do |rel|
                          Core::BakedFileSystem.extract_file(rel, tmp.join(rel))
                        end
                        temp_src_root = tmp
                        tmp
                      end

          begin
            entry_cr = work_root.join("tools/installer/lapis_installer_stub.cr")
            return prebuilt unless File.exists?(entry_cr)

            out_stub = if Dir.exists?(root.join("bin")) || File.exists?(repo_stub_src)
                         FileUtils.mkdir_p(root.join("bin"))
                         root.join("bin/lapis_installer_stub.exe")
                       else
                         Path.new(Dir.tempdir, "lapis_installer_stub_#{Process.pid}.exe")
                       end

            link_flags = "/SUBSYSTEM:WINDOWS /ENTRY:wmainCRTStartup"

            lib_dirs = [] of String
            [
              root.join("rsrc/windows/libs"),
              root.join("lib"),
              (Process.executable_path ? Path.new(Process.executable_path.not_nil!).parent.parent.join("lib") : nil),
            ].compact.each do |ld|
              lib_dirs << ld.to_s if Dir.exists?(ld)
            end

            Core::Logger.step("Package", "Compiling native Windows GUI installer stub...")
            if Lapis::EmbeddedCompiler.available?(root.to_s)
              spec = Lapis::EmbeddedCompiler::BuildSpec.new(
                entry: entry_cr.to_s,
                output: out_stub.to_s,
                working_dir: work_root.to_s,
                library_paths: lib_dirs,
                flags: ["static"],
                link_flags: link_flags,
                release: release,
                debug: false
              )
              res = Lapis::EmbeddedCompiler.build(spec, search_hint: root.to_s)
              return out_stub if res.success && File.exists?(out_stub)
            end

            if crystal_exe = Process.find_executable("crystal")
              c_args = ["build"]
              c_args << "--release" if release
              c_args << "--static"
              c_args << "--link-flags" << link_flags
              c_args << entry_cr.to_s << "-o" << out_stub.to_s
              status = Core::ProcessRunner.run(crystal_exe, c_args)
              return out_stub if status.success? && File.exists?(out_stub)
            end

            prebuilt
          ensure
            if t = temp_src_root
              FileUtils.rm_rf(t) if Dir.exists?(t)
            end
          end
        {% else %}
          nil
        {% end %}
      end

      def self.lapis_toolchain_companion_tasks : Array(Lapis::Installer::CompanionTask)
        [
          Lapis::Installer::CompanionTask.new(
            id: "vctools",
            title_missing: "Install MSVC C++ Build Tools & Windows SDK (Needed for Windows system .lib linking)",
            title_present: "MSVC C++ Build Tools & Windows SDK (Found on system)",
            probe_kind: "msvc",
            default_when_missing: true
          ),
          Lapis::Installer::CompanionTask.new(
            id: "radare2",
            title_missing: "Install radare2 Native Debugger (Recommended for in-editor debugging & decompilation)",
            title_present: "radare2 Native Debugger & Decompiler (Verified in PATH)",
            probe_kind: "exe_in_path",
            probe_arg: "radare2.exe|-v",
            default_when_missing: true
          ),
          Lapis::Installer::CompanionTask.new(
            id: "git",
            title_missing: "Install & Register Git (Recommended for shard repository fetching)",
            title_present: "Git for Windows (Verified in PATH)",
            probe_kind: "exe_in_path",
            probe_arg: "git.exe|--version",
            default_when_missing: true
          ),
          Lapis::Installer::CompanionTask.new(
            id: "crystal",
            title_missing: "Standalone Crystal CLI & Shards (Optional — Crystal compiler is already embedded in Lapis)",
            title_present: "Standalone Crystal CLI (Verified in PATH — optional; compiler is already embedded)",
            probe_kind: "crystal",
            default_when_missing: false
          ),
        ]
      end

      def self.package_windows_installer(
        root : Path,
        out_path : Path?,
        version : String? = nil,
        release : Bool = false,
      ) : Int32
        unless Core::Env.windows?
          Core::Logger.error("Target 'windows-installer' is only available on Windows. Current platform: #{Core::Env.current_platform}.")
          return 1
        end

        pkg_ver = (version || Lapis::VERSION).lstrip('v')
        dest_exe = out_path || root.join("bin/windows/lapis-setup-windows-x86_64.exe")

        stub_exe = ensure_windows_installer_stub(root, release: true)
        unless stub_exe && File.exists?(stub_exe)
          Core::Logger.error("Unable to locate or compile lapis_installer_stub.exe for Windows installer packaging.")
          return 1
        end

        Core::Logger.step("Package", "Packaging Windows Installer for Lapis v#{pkg_ver}...")
        stage_dir = root.join("scratch/installer_stage")
        FileUtils.rm_rf(stage_dir) if Dir.exists?(stage_dir)
        stage_bin = stage_dir.join("bin")
        FileUtils.mkdir_p(stage_bin)

        # 1. Stage standalone lapis.exe + lapis_installer_stub.exe into {app}\bin
        lapis_exe = root.join("bin/lapis#{Core::Env.exe_ext}")
        lapis_exe = Path.new(Process.executable_path.not_nil!) if !File.exists?(lapis_exe) && Process.executable_path
        if File.exists?(lapis_exe)
          safe_copy(lapis_exe, stage_bin.join("lapis.exe"))
        else
          Core::Logger.warn("Lapis executable not found at #{lapis_exe}")
        end
        safe_copy(stub_exe, stage_bin.join("lapis_installer_stub.exe"))

        # 2. Stage temporary install_deps.ps1 into _installer_temp/ (extracted only to %TEMP% during post-install)
        deps_script = root.join("scripts/windows/install_deps.ps1")
        if File.exists?(deps_script)
          stage_tmp = stage_dir.join("_installer_temp")
          FileUtils.mkdir_p(stage_tmp)
          safe_copy(deps_script, stage_tmp.join("install_deps.ps1"))
        elsif Core::BakedFileSystem.has_file?("scripts/windows/install_deps.ps1")
          stage_tmp = stage_dir.join("_installer_temp")
          FileUtils.mkdir_p(stage_tmp)
          Core::BakedFileSystem.extract_file("scripts/windows/install_deps.ps1", stage_tmp.join("install_deps.ps1"))
        end

        # 3. Stage vswhere.exe if available (into {app}\bin)
        vswhere_candidates = [
          root.join("bin/vswhere#{Core::Env.exe_ext}"),
          root.join("scratch/installer_tools/vswhere#{Core::Env.exe_ext}"),
        ]
        {% if flag?(:windows) %}
          user_profile = ENV["USERPROFILE"]? || ""
          local_app = ENV["LOCALAPPDATA"]? || ""
          pf86 = ENV["ProgramFiles(x86)"]? || ""
          pf = ENV["ProgramFiles"]? || ""
          vswhere_candidates << Path.new(user_profile, "scoop", "apps", "vswhere", "current", "vswhere.exe") unless user_profile.empty?
          vswhere_candidates << Path.new(local_app, "Programs", "Lapis", "bin", "vswhere.exe") unless local_app.empty?
          vswhere_candidates << Path.new(pf86, "Microsoft Visual Studio", "Installer", "vswhere.exe") unless pf86.empty?
          vswhere_candidates << Path.new(pf, "Microsoft Visual Studio", "Installer", "vswhere.exe") unless pf.empty?
        {% end %}

        if vswhere_exe = vswhere_candidates.find { |p| File.exists?(p) }
          safe_copy(vswhere_exe, stage_bin.join("vswhere.exe"))
          Core::Logger.info("Staged vswhere.exe binary (#{vswhere_exe}) for installer payload")
        end

        # 3c. Stage radare2.exe only from self-contained local bundles
        radare2_candidates = [
          root.join("bin/radare2#{Core::Env.exe_ext}"),
          root.join("scratch/radare2/bin/radare2#{Core::Env.exe_ext}"),
        ]
        if radare2_exe = radare2_candidates.find { |p| File.exists?(p) }
          safe_copy(radare2_exe, stage_bin.join("radare2.exe"))
          Core::Logger.info("Staged radare2 debugger binary (#{radare2_exe}) for installer payload")
          r2_companion = radare2_exe.parent.join("r2#{Core::Env.exe_ext}")
          safe_copy(r2_companion, stage_bin.join("r2.exe")) if File.exists?(r2_companion)
        end

        # 4. Stage runtime, embedded compiler & editor plugin DLLs into {app}\bin
        ["crystal_bridge.dll", "plugin.dll", "lapis_compiler.dll", "libgodot.dll", "gc.dll", "pcre2-8.dll", "iconv-2.dll", "libz.dll", "yaml.dll", "libffi-8.dll", "libcrypto-4-x64.dll", "libssl-4-x64.dll"].each do |dll|
          dll_path = [root.join("bin", dll), root.join("addons/crystal_integration/bin", dll)].find { |p| File.exists?(p) }
          if dll_path
            safe_copy(dll_path, stage_bin.join(dll))
            Core::Logger.info("Staged runtime dependency #{dll} for installer payload")
          end
        end

        # 4a. Stage Windows runtime import/static .lib files into {app}\lib
        win_libs_src = root.join("rsrc/windows/libs")
        if Dir.exists?(win_libs_src)
          stage_lib_dir = stage_dir.join("lib")
          FileUtils.mkdir_p(stage_lib_dir)
          Dir.each_child(win_libs_src) do |lf|
            safe_copy(win_libs_src.join(lf), stage_lib_dir.join(lf)) if lf.ends_with?(".lib")
          end
          Core::Logger.info("Staged Windows runtime .lib archives into installer payload")
        end

        # 4b. Stage lightweight addons/crystal_integration metadata/scripts
        addon_src = root.join("addons/crystal_integration")
        if Dir.exists?(addon_src)
          stage_addon = stage_dir.join("addons/crystal_integration")
          FileUtils.mkdir_p(stage_addon)
          Dir.each_child(addon_src) do |entry|
            next if entry == "bin" || entry == ".godot"
            src_e = addon_src.join(entry)
            if File.directory?(src_e)
              FileUtils.cp_r(src_e.to_s, stage_addon.join(entry).to_s)
            else
              safe_copy(src_e, stage_addon.join(entry))
            end
          end
        end

        # Stage docs, license, and godot-version.yml into {app}
        ["README.md", "LICENSE", "godot-version.yml"].each do |doc|
          doc_path = root.join(doc)
          safe_copy(doc_path, stage_dir.join(doc)) if File.exists?(doc_path)
        end

        # 5. Assemble self-contained Lapis Windows Setup GUI executable (stub + DEFLATE ZIP + Manifest + LPSI trailer)
        manifest = Lapis::Installer::Manifest.new(
          app_id: "{D1A2E3B4-5C6D-7E8F-9A0B-1C2D3E4F5A6B}",
          app_name: "Lapis",
          app_version: pkg_ver,
          default_dir_name: "Lapis",
          publisher: "LibGodot Crystal Contributors",
          publisher_url: "https://github.com/sol-vin/lapis",
          support_url: "https://github.com/sol-vin/lapis/issues",
          updates_url: "https://github.com/sol-vin/lapis/releases",
          start_menu_group: "Lapis Toolchain",
          main_exe_rel: nil,
          display_icon_rel: "bin\\lapis.exe",
          add_to_path_rel: "bin",
          add_to_path_default: true,
          start_menu_default: true,
          desktop_shortcut_default: false,
          launch_after_install_default: false,
          shortcuts: [
            Lapis::Installer::ShortcutSpec.new(
              name: "Lapis Command Prompt",
              target_rel: "{cmd}",
              arguments: "/k \"\"{install_dir}\\bin\\lapis.exe\" --help\"",
              working_dir_rel: "{userprofile}",
              icon_rel: "bin\\lapis.exe",
              description: "Open Lapis Toolchain Command Prompt",
              location: "start_menu"
            ),
          ],
          companion_tasks: lapis_toolchain_companion_tasks,
          post_install_ps1_rel: "_installer_temp/install_deps.ps1"
        )

        begin
          total_size = Lapis::Installer::Trailer.pack_installer(stub_exe, stage_dir, manifest, dest_exe)
          Core::Logger.success("Successfully generated native Lapis Windows installer: #{dest_exe.basename} (#{total_size} bytes)")
          rel_dist = root.join("bin/release_dist")
          if Dir.exists?(rel_dist) && dest_exe.parent != rel_dist
            safe_copy(dest_exe, rel_dist.join(dest_exe.basename))
          end
          FileUtils.rm_rf(stage_dir) if Dir.exists?(stage_dir)
          0
        rescue ex
          Core::Logger.error("Failed to pack Windows installer #{dest_exe.basename}: #{ex.message}")
          1
        end
      end

      def self.package_examples(root : Path, out_path : Path?, platform_name : String? = nil) : Int32
        examples_dir = root.join("examples")
        plat = platform_name || (Core::Env.windows? ? "windows" : (Core::Env.macos? ? "macos" : "linux"))
        zip_file = out_path || root.join("bin/examples-#{plat}.zip")

        Core::Logger.step("Package", "Packaging standalone examples for #{plat}...")
        Core::Env.purge_foreign_binaries(examples_dir)
        zip_directory(
          examples_dir,
          zip_file,
          exclude_patterns: [
            ".godot", ".git", "~", "crash_dump", ".log", ".tmp", ".uid",
            "_loaded_", ".pdb", "template/", "test/", "performance/", "template-addon/",
          ]
        )
        0
      end

      def self.package_tests(root : Path, out_path : Path?, platform_name : String? = nil, release : Bool = false) : Int32
        test_dir = File.exists?(root.join("test/project.godot")) ? root.join("test") : root
        plat = platform_name || (Core::Env.windows? ? "windows" : (Core::Env.macos? ? "macos" : "linux"))
        zip_file = out_path || root.join("bin/test-suite-#{plat}.zip")

        Core::Logger.step("Package", "Packaging standalone test runner...")
        # First ensure standalone runner is built (generates tests.exe, tests.pck, and tests_portable.exe)
        package_game(test_dir, name: "tests", release: release, force_compile: false, embed_pck: true, portable: false)

        stage_dir = root.join("scratch/tests-#{plat}-stage")
        FileUtils.rm_rf(stage_dir) if Dir.exists?(stage_dir)
        FileUtils.mkdir_p(stage_dir)

        test_bin = test_dir.join("bin")
        if Dir.exists?(test_bin)
          Dir.each_child(test_bin) do |f|
            next if f.starts_with?("~") || f.ends_with?(".log") || f.ends_with?(".pdb") || f.ends_with?(".tmp") || f.ends_with?(".TMP") || f.ends_with?(".zip") || f == "tests_portable.exe"
            src_f = test_bin.join(f)
            if File.file?(src_f)
              safe_copy(src_f, stage_dir.join(f))
            elsif Dir.exists?(src_f) && (f == "addons" || f == ".godot")
              FileUtils.cp_r(src_f.to_s, stage_dir.join(f).to_s)
            end
          end
        end

        Core::Env.purge_foreign_binaries(stage_dir)
        zip_directory(
          stage_dir,
          zip_file,
          strip_prefix: stage_dir,
          exclude_patterns: [".pdb", ".tmp", ".log", "~", "_loaded_"]
        )
        FileUtils.rm_rf(stage_dir) if Dir.exists?(stage_dir)
        0
      end

      def self.package_perf(root : Path, out_path : Path?, platform_name : String? = nil, release : Bool = false) : Int32
        perf_dir = root.join("performance")
        return 0 unless Dir.exists?(perf_dir)

        plat = platform_name || (Core::Env.windows? ? "windows" : (Core::Env.macos? ? "macos" : "linux"))
        zip_file = out_path || root.join("bin/perf-#{plat}.zip")

        Core::Logger.step("Package", "Packaging performance stress benchmark...")
        package_game(perf_dir, name: "perf", release: release, force_compile: false, embed_pck: true)

        stage_dir = root.join("scratch/perf-#{plat}-stage")
        FileUtils.rm_rf(stage_dir) if Dir.exists?(stage_dir)
        FileUtils.mkdir_p(stage_dir)

        perf_bin = perf_dir.join("bin")
        if Dir.exists?(perf_bin)
          Dir.each_child(perf_bin) do |f|
            next if f.starts_with?("~") || f.ends_with?(".log") || f.ends_with?(".pdb") || f.ends_with?(".tmp") || f.ends_with?(".TMP") || f.ends_with?(".zip") || f == "perf_portable.exe"
            src_f = perf_bin.join(f)
            if File.file?(src_f)
              safe_copy(src_f, stage_dir.join(f))
            end
          end
        end

        Core::Env.purge_foreign_binaries(stage_dir)
        zip_directory(
          stage_dir,
          zip_file,
          strip_prefix: stage_dir,
          exclude_patterns: [".pdb", ".tmp", ".log", "~", "_loaded_"]
        )
        FileUtils.rm_rf(stage_dir) if Dir.exists?(stage_dir)
        0
      end

      def self.package_benchmarks(root : Path, out_path : Path?, platform_name : String? = nil, release : Bool = true) : Int32
        bench_dir = root.join("benchmarks")
        return 0 unless Dir.exists?(bench_dir)

        plat = platform_name || (Core::Env.windows? ? "windows" : (Core::Env.macos? ? "macos" : "linux"))
        zip_file = out_path || root.join("bin/benchmarks-#{plat}.zip")

        Core::Logger.step("Package", "Packaging Crystal vs GDScript benchmarks suite...")

        # Make sure benchmark binaries exist in bin/
        bin_dir = bench_dir.join("bin")
        FileUtils.mkdir_p(bin_dir) unless Dir.exists?(bin_dir)
        runner_exe = bin_dir.join("runner#{Core::Env.exe_ext}")
        if !File.exists?(runner_exe)
          Core::Logger.step("Package", "Building benchmark runner...")
          Build.compile_binary(
            entry_path: bench_dir.join("runner.cr"),
            output_path: runner_exe,
            release: release
          )
        end

        stage_dir = root.join("scratch/benchmarks-#{plat}-stage")
        FileUtils.rm_rf(stage_dir) if Dir.exists?(stage_dir)
        FileUtils.mkdir_p(stage_dir)

        # Copy benchmarks content
        excludes = [".pdb", ".tmp", ".TMP", "~", ".log", "_stage"]
        zip_directory(
          bench_dir,
          zip_file,
          strip_prefix: bench_dir,
          exclude_patterns: excludes
        )
        Core::Logger.success("Packaged benchmarks suite: #{zip_file.basename}!")
        0
      end

      def self.package_game(
        project_path : Path,
        name : String? = nil,
        release : Bool = false,
        target_dir : Path? = nil,
        force_compile : Bool = false,
        embed_pck : Bool = false,
        portable : Bool = false,
        without_benchmarks : Bool = false,
        debug_diagnostics : Bool = false,
      ) : Int32
        root = Core::Env::ROOT_DIR
        proj_dir = project_path.expand

        unless Dir.exists?(proj_dir)
          Core::Logger.error("Packaging Error: Target project directory does not exist: '#{proj_dir}'")
          return 1
        end

        children = Dir.children(proj_dir).reject { |c| c == ".git" || c == "bin" || c == ".tmp" }
        if children.empty?
          Core::Logger.error("Packaging Error: Cannot package empty directory '#{proj_dir}'! Target directory contains no project files.")
          return 1
        end

        unless Core::Env.is_lapis_project?(proj_dir)
          Core::Logger.error("Packaging Error: Target directory '#{proj_dir}' is NOT a valid Lapis/Godot project! Missing project.godot or Crystal sources.")
          return 1
        end

        game_name = name || proj_dir.basename
        bin_dir = proj_dir.join("bin")
        FileUtils.mkdir_p(bin_dir) unless Dir.exists?(bin_dir)

        if debug_diagnostics
          release = false
          Core::Logger.step("PackageGame", "Packaging game '#{game_name}' in DEBUG mode with automated crash forensics...")
        else
          Core::Logger.step("PackageGame", "Packaging playable Godot game '#{game_name}' in #{proj_dir}...")
        end

        # 1. Ensure .gdignore
        gdignore = bin_dir.join(".gdignore")
        File.write(gdignore, "") unless File.exists?(gdignore)

        if debug_diagnostics
          crash_rep_dir = bin_dir.join("crash_reports")
          FileUtils.mkdir_p(crash_rep_dir) unless Dir.exists?(crash_rep_dir)
          File.write(crash_rep_dir.join(".gdignore"), "") unless File.exists?(crash_rep_dir.join(".gdignore"))

          # Stage radare2 into bin/r2 if available
          r2_stage = bin_dir.join("r2")
          radare2_candidates = [] of Path
          {% if flag?(:windows) %}
            user_profile = ENV["USERPROFILE"]? || ""
            if !user_profile.empty?
              radare2_candidates << Path.new(user_profile, "scoop", "shims", "radare2.exe")
              radare2_candidates << Path.new(user_profile, "scoop", "apps", "radare2", "current", "bin", "radare2.exe")
            end
            radare2_candidates << Path.new("C:", "ProgramData", "chocolatey", "bin", "radare2.exe")
            radare2_candidates << Path.new("C:", "radare2", "bin", "radare2.exe")
          {% end %}
          if found_r2 = Process.find_executable("radare2")
            radare2_candidates << Path.new(found_r2)
          end
          if r2_exe = radare2_candidates.find { |p| File.exists?(p) }
            FileUtils.mkdir_p(r2_stage) unless Dir.exists?(r2_stage)
            safe_copy(r2_exe, r2_stage.join("radare2.exe"))
            companion_r2 = r2_exe.parent.join("r2#{Core::Env.exe_ext}")
            safe_copy(companion_r2, r2_stage.join("r2.exe")) if File.exists?(companion_r2)
            Core::Logger.info("Staged portable radare2 debugger into #{r2_stage.basename}")
          end

          # Generate Windows run_debug.bat
          run_debug_bat = bin_dir.join("run_debug.bat")
          bat_content = <<-BAT
          @echo off
          setlocal enabledelayedexpansion
          echo ===================================================================
          echo   Lapis Diagnostic Playtest Launcher
          echo ===================================================================
          echo Launching with automated crash diagnostics...
          set GAME_DIR=%~dp0
          set GAME_EXE=%GAME_DIR%#{game_name}.exe
          if not exist "!GAME_EXE!" set GAME_EXE=%GAME_DIR%#{game_name}.console.exe
          if not exist "!GAME_EXE!" set GAME_EXE=%GAME_DIR%game.exe

          if exist "%GAME_DIR%r2\\radare2.exe" (
            set R2_BIN=%GAME_DIR%r2\\radare2.exe
          ) else (
            where radare2 >nul 2>&1
            if %errorlevel% equ 0 set R2_BIN=radare2
          )

          if not exist "%GAME_DIR%crash_reports" mkdir "%GAME_DIR%crash_reports"

          "!GAME_EXE!" %*
          set EXIT_CODE=%errorlevel%

          if %EXIT_CODE% neq 0 (
            echo.
            echo ===================================================================
            echo   CRITICAL: Application terminated unexpectedly (Exit Code: %EXIT_CODE%)!
            echo   Collecting automated crash forensics dump...
            echo ===================================================================
            for /f "tokens=2 delims==" %%I in ('wmic os get localdatetime /value 2^>nul') do set LDT=%%I
            set TS=!LDT:~0,4!-!LDT:~4,2!-!LDT:~6,2!_!LDT:~8,2!-!LDT:~10,2!-!LDT:~12,2!
            if "!TS!"=="" set TS=%date:~10,4%-%date:~4,2%-%date:~7,2%_%time:~0,2%-%time:~3,2%
            set REPORT_DIR=%GAME_DIR%crash_reports\\report_!TS!
            mkdir "!REPORT_DIR!" 2>nul
            echo Exit Code: %EXIT_CODE% > "!REPORT_DIR!\\crash_summary.txt"
            echo Timestamp: !TS! >> "!REPORT_DIR!\\crash_summary.txt"
            echo Executable: !GAME_EXE! >> "!REPORT_DIR!\\crash_summary.txt"
            echo Arguments: %* >> "!REPORT_DIR!\\crash_summary.txt"
            
            if exist "%GAME_DIR%godot.log" copy /y "%GAME_DIR%godot.log" "!REPORT_DIR!\\" >nul 2>&1
            if exist "%APPDATA%\\Godot\\app_userdata" (
              xcopy /s /y /q "%APPDATA%\\Godot\\app_userdata\\*.log" "!REPORT_DIR!\\" >nul 2>&1
            )
            
            if defined R2_BIN (
              if exist "%GAME_DIR%game.dll" (
                echo Analyzing game.dll symbols and crash vectors via radare2...
                "!R2_BIN!" -q -c "aaa; afl; ie; il" "%GAME_DIR%game.dll" > "!REPORT_DIR!\\r2_binary_analysis.txt" 2>&1
              )
            )
            
            set ZIP_PATH=%GAME_DIR%crash_reports\\crash_report_!TS!.zip
            powershell -NoProfile -Command "Compress-Archive -Path '!REPORT_DIR!\\*' -DestinationPath '!ZIP_PATH!' -Force" >nul 2>&1
            
            echo.
            echo ===================================================================
            echo   [Lapis Crash Diagnostics]
            echo   Automated crash report generated:
            echo     !ZIP_PATH!
            echo.
            echo   Please send this zip file to the developer so they can fix it!
            echo ===================================================================
            echo.
            pause
          )
          BAT
          File.write(run_debug_bat, bat_content)

          # Generate POSIX run_debug.sh
          run_debug_sh = bin_dir.join("run_debug.sh")
          sh_content = <<-SH
          #!/usr/bin/env bash
          SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
          GAME_EXE="${SCRIPT_DIR}/#{game_name}"
          [ ! -f "$GAME_EXE" ] && GAME_EXE="${SCRIPT_DIR}/game"

          echo "==================================================================="
          echo "  Lapis Diagnostic Playtest Launcher"
          echo "==================================================================="

          mkdir -p "${SCRIPT_DIR}/crash_reports"
          "$GAME_EXE" "$@"
          EXIT_CODE=$?

          if [ $EXIT_CODE -ne 0 ]; then
            echo ""
            echo "==================================================================="
            echo "  CRITICAL: Application terminated unexpectedly (Exit Code: ${EXIT_CODE})!"
            echo "  Collecting automated crash forensics dump..."
            echo "==================================================================="
            TS=$(date +"%Y-%m-%d_%H-%M-%S")
            REPORT_DIR="${SCRIPT_DIR}/crash_reports/report_${TS}"
            mkdir -p "$REPORT_DIR"
            echo "Exit Code: ${EXIT_CODE}" > "${REPORT_DIR}/crash_summary.txt"
            echo "Timestamp: ${TS}" >> "${REPORT_DIR}/crash_summary.txt"
            echo "Executable: ${GAME_EXE}" >> "${REPORT_DIR}/crash_summary.txt"
            
            [ -f "${SCRIPT_DIR}/godot.log" ] && cp "${SCRIPT_DIR}/godot.log" "${REPORT_DIR}/"
            
            ZIP_PATH="${SCRIPT_DIR}/crash_reports/crash_report_${TS}.tar.gz"
            tar -czf "$ZIP_PATH" -C "$REPORT_DIR" . 2>/dev/null
            
            echo ""
            echo "==================================================================="
            echo "  [Lapis Crash Diagnostics]"
            echo "  Automated crash report generated:"
            echo "    ${ZIP_PATH}"
            echo ""
            echo "  Please send this archive to the developer!"
            echo "==================================================================="
          fi
          SH
          File.write(run_debug_sh, sh_content)
        end
        gdignore = bin_dir.join(".gdignore")
        File.write(gdignore, "") unless File.exists?(gdignore)

        # 2. Synchronize crystal_integration addon & runtime dependencies
        Deps.ensure_bridge_and_plugin(proj_dir, need_plugin: false)
        root_addon = root.join("addons/crystal_integration")
        proj_addon = proj_dir.join("addons/crystal_integration")
        if Dir.exists?(root_addon) && root_addon != proj_addon
          Sync.sync_addon_directory(root_addon, proj_addon)
        end

        # 3. Copy runtime dependencies into bin/ and addons/crystal_integration/bin/
        Deps.run(["-t", bin_dir.to_s])
        bridge_src = root.join("bin/#{Core::Env.bridge_file}")
        safe_copy(bridge_src, bin_dir.join(Core::Env.bridge_file)) if File.exists?(bridge_src)
        if Dir.exists?(proj_addon)
          proj_ci_bin = proj_addon.join("bin")
          FileUtils.mkdir_p(proj_ci_bin) unless Dir.exists?(proj_ci_bin)
          Deps.run(["-t", proj_ci_bin.to_s, "--addon"])
          if File.exists?(bin_dir.join(Core::Env.bridge_file)) && !File.exists?(proj_ci_bin.join(Core::Env.bridge_file))
            safe_copy(bin_dir.join(Core::Env.bridge_file), proj_ci_bin.join(Core::Env.bridge_file))
          end
        end

        # 4. Build any in-project Crystal addons and sync shard addons before compiling game library
        proj_addons_dir = proj_dir.join("addons")
        is_addon_proj = if File.exists?(proj_dir.join("shard.yml"))
                          ((File.read(proj_dir.join("shard.yml")) rescue "") =~ /targets:\s*\n\s*addon:/) != nil
                        else
                          false
                        end
        if !is_addon_proj && !Core::Env.is_libgodot_repo?(proj_dir) && Dir.exists?(proj_addons_dir)
          Build.build_addons(["-p", proj_dir.to_s])
          Sync.run(["-p", proj_dir.to_s, "--addons-only"])
        end

        # 5. Compile game library if needed
        main_cr = proj_dir.join("src/main.cr")
        game_lib = bin_dir.join(Core::Env.game_file)
        needs_compile = force_compile || !File.exists?(game_lib)
        if !needs_compile && File.exists?(main_cr)
          needs_compile = File.info(main_cr).modification_time > File.info(game_lib).modification_time
        end

        if needs_compile && File.exists?(main_cr)
          # Extract embedded engine library if lib/lapis is missing
          if !Dir.exists?(proj_dir.join("lib/lapis/src")) && Core::BakedFileSystem.files_with_prefix("src").size > 0
            Core::Logger.step("Deps", "Extracting embedded Lapis engine library into lib/lapis...")
            Core::BakedFileSystem.extract_engine_lib(proj_dir.join("lib/lapis"))
          end

          source_dir = if Dir.exists?(proj_dir.join("lib/lapis/src"))
                         proj_dir.join("lib/lapis/src").to_s
                       elsif Dir.exists?(root.join("src"))
                         root.join("src").to_s
                       else
                         proj_dir.join("src").to_s
                       end

          code = Build.compile_binary(
            entry_path: main_cr,
            output_path: game_lib,
            link_flags: Core::Env.link_flags,
            release: release,
            source_path: source_dir,
            single_module: true,
            without_benchmarks: without_benchmarks
          )
          return code if code != 0
        end

        # Ensure freshly compiled game library is synchronized into crystal_integration/bin
        if File.exists?(game_lib)
          proj_ci_bin = proj_dir.join("addons/crystal_integration/bin")
          FileUtils.mkdir_p(proj_ci_bin) unless Dir.exists?(proj_ci_bin)
          safe_copy(game_lib, proj_ci_bin.join(Core::Env.game_file))
          if release && Dir.exists?(proj_ci_bin)
            Dir.each_child(proj_ci_bin) do |f|
              if f.starts_with?("plugin.") || f.includes?("_loaded_") || f.ends_with?(".pdb") || f.ends_with?(".exp") || f.ends_with?(".lib")
                File.delete(proj_ci_bin.join(f)) rescue nil
              end
            end
          end
        end

        # 6. Ensure .godot/extension_list.cfg and stage complete addons (including bridge, game lib & built addons) to bin_dir
        godot_cfg_dir = proj_dir.join(".godot")
        FileUtils.mkdir_p(godot_cfg_dir) unless Dir.exists?(godot_cfg_dir)
        ext_list_file = godot_cfg_dir.join("extension_list.cfg")

        all_exts = [] of String
        if Dir.exists?(proj_addons_dir)
          Dir.glob(proj_addons_dir.to_s.gsub('\\', '/') + "/**/*.gdextension").each do |gdext|
            rel = Path.new(gdext).relative_to(proj_dir).to_s.gsub('\\', '/')
            all_exts << "res://#{rel}"
          end
        end
        if all_exts.empty?
          all_exts << "res://addons/crystal_integration/crystal.gdextension"
        end
        File.write(ext_list_file, all_exts.uniq.join("\n") + "\n")

        bin_godot = bin_dir.join(".godot")
        FileUtils.mkdir_p(bin_godot) unless Dir.exists?(bin_godot)
        safe_copy(ext_list_file, bin_godot.join("extension_list.cfg"))

        if Dir.exists?(proj_addons_dir)
          dst_addons = bin_dir.join("addons")
          FileUtils.mkdir_p(dst_addons) unless Dir.exists?(dst_addons)
          Dir.each_child(proj_addons_dir) do |addon_name|
            src_addon_dir = proj_addons_dir.join(addon_name)
            next unless Dir.exists?(src_addon_dir)
            dst_addon_dir = dst_addons.join(addon_name)
            FileUtils.mkdir_p(dst_addon_dir) unless Dir.exists?(dst_addon_dir)
            Sync.sync_addon_directory(src_addon_dir, dst_addon_dir)
            src_addon_bin = src_addon_dir.join("bin")
            if Dir.exists?(src_addon_bin)
              dst_addon_bin = dst_addon_dir.join("bin")
              FileUtils.mkdir_p(dst_addon_bin) unless Dir.exists?(dst_addon_bin)
              Dir.each_child(src_addon_bin) do |b_file|
                next if b_file.starts_with?("~") || b_file.ends_with?(".log")
                if release
                  next if b_file.starts_with?("plugin.") || b_file.includes?("_loaded_") || b_file.ends_with?(".pdb") || b_file.ends_with?(".exp") || b_file.ends_with?(".lib")
                end
                src_bf = src_addon_bin.join(b_file)
                safe_copy(src_bf, dst_addon_bin.join(b_file)) if File.file?(src_bf)
              end
            end
            Dir.glob(src_addon_dir.to_s.gsub('\\', '/') + "/*.gdextension").each do |gdext|
              safe_copy(Path.new(gdext), dst_addon_dir.join(Path.new(gdext).basename))
            end
          end
        end

        # 7. Locate Godot and create playable executable + pack
        godot_exe = Core::GodotFinder.resolve(nil, proj_dir.to_s)
        if godot_exe
          # On Windows, ensure we never use a console wrapper as the main game binary
          if Core::Env.windows? && (godot_exe.ends_with?("_console.exe") || godot_exe.ends_with?(".console.exe"))
            gui_cand = godot_exe.sub(/(_console|\.console)\.exe$/i, ".exe")
            godot_exe = gui_cand if File.exists?(gui_cand)
          end

          if Core::Env.windows? && (File.size(godot_exe) rescue 0_i64) < 5_000_000
            Core::Logger.error("Packaging Error: Resolved Godot binary '#{godot_exe}' is only #{File.size(godot_exe)} bytes, which indicates a console wrapper rather than the Godot engine binary!")
            return 1
          end

          named_exe = bin_dir.join("#{game_name}#{Core::Env.exe_ext}")
          safe_copy(Path.new(godot_exe), named_exe)
          File.chmod(named_exe, 0o755) unless Core::Env.windows?

          # Determine export preset
          preset = if Core::Env.windows?
                     "Windows Desktop"
                   elsif Core::Env.macos?
                     "macOS"
                   else
                     "Linux"
                   end

          # Warm Godot's resource import cache with host GDExtensions active before --export-pack
          if !Dir.exists?(proj_dir.join(".godot/imported"))
            Core::Logger.step("PackageGame", "Importing project assets via headless Godot...")
            Core::ProcessRunner.run(
              godot_exe,
              ["--headless", "--path", proj_dir.expand.to_s, "--import"],
              env: {"LAPIS_SKIP_EXPORT_AUTO_BUILD" => "1"}
            )
          end

          exported_cache = proj_dir.join(".godot/exported")
          FileUtils.rm_rf(exported_cache) if Dir.exists?(exported_cache)

          pck_file = bin_dir.join("#{game_name}.pck")
          pck_path_str = pck_file.expand.to_s.gsub('\\', '/')
          Core::Logger.step("PackageGame", "Generating standalone project pack: #{pck_file.basename}...")
          pack_status = Core::ProcessRunner.run(
            godot_exe,
            ["--headless", "--path", proj_dir.expand.to_s, "--export-pack", preset, pck_path_str],
            env: {"LAPIS_SKIP_EXPORT_AUTO_BUILD" => "1"}
          )

          if pack_status.success? && File.exists?(pck_file)
            if Core::Env.windows?
              safe_copy(pck_file, bin_dir.join("#{game_name}.console.pck"))
            end
            Core::Logger.success("Standalone pack generated successfully!")

            # Embed PCK directly into the binary if requested or portable
            if embed_pck || portable
              portable_exe = bin_dir.join("#{game_name}_portable#{Core::Env.exe_ext}")
              if embed_pck_in_executable(named_exe, pck_file, portable_exe)
                Core::Logger.success("Embedded PCK data into portable binary: #{portable_exe.basename}!")
                safe_copy(portable_exe, named_exe)
              end
            end

            # Verify the packaged binary is actually runnable
            portable_cand = bin_dir.join("#{game_name}_portable#{Core::Env.exe_ext}")
            target_test_exe = (portable && File.exists?(portable_cand)) ? portable_cand : named_exe
            if File.exists?(target_test_exe)
              Core::Logger.step("PackageGame", "Verifying packaged executable boot capability: #{target_test_exe.basename}...")
              test_status = Core::ProcessRunner.run(target_test_exe.to_s, ["--headless", "--quit-after", "20"], chdir: bin_dir.to_s)
              if test_status.success?
                Core::Logger.success("Packaged executable verified successfully runnable!")
              else
                exit_info = test_status.normal_exit? ? "exit code: #{test_status.exit_code}" : "signal: #{test_status.exit_signal?}"
                Core::Logger.error("VERIFICATION FAILED: Packaged executable '#{target_test_exe.basename}' failed to boot headlessly (#{exit_info})!")
                return 1
              end
            end
          else
            Core::Logger.warn("Failed to generate standalone pack via --export-pack, falling back.")
          end
        end

        if portable
          portable_archive = (td = target_dir) ? td.join("#{game_name}-portable.zip") : bin_dir.join("#{game_name}-portable.zip")
          Core::Logger.step("PackageGame", "Creating portable single-directory game distribution: #{portable_archive.basename}...")
          portable_stage = proj_dir.join("scratch/portable_stage")
          FileUtils.rm_rf(portable_stage) if Dir.exists?(portable_stage)
          FileUtils.mkdir_p(portable_stage)
          begin
            # 1. Stage single main executable (with embedded PCK; fallback to standalone PCK only if embedding was skipped)
            main_exe_name = "#{game_name}#{Core::Env.exe_ext}"
            portable_exe_cand = bin_dir.join("#{game_name}_portable#{Core::Env.exe_ext}")
            named_exe_cand = bin_dir.join(main_exe_name)
            fallback_exe_cand = bin_dir.join("game#{Core::Env.exe_ext}")
            if File.exists?(portable_exe_cand)
              safe_copy(portable_exe_cand, portable_stage.join(main_exe_name))
            elsif File.exists?(named_exe_cand)
              safe_copy(named_exe_cand, portable_stage.join(main_exe_name))
              pck_cand = bin_dir.join("#{game_name}.pck")
              safe_copy(pck_cand, portable_stage.join("#{game_name}.pck")) if File.exists?(pck_cand)
            elsif File.exists?(fallback_exe_cand)
              safe_copy(fallback_exe_cand, portable_stage.join("game#{Core::Env.exe_ext}"))
              pck_cand = bin_dir.join("game.pck")
              safe_copy(pck_cand, portable_stage.join("game.pck")) if File.exists?(pck_cand)
            end

            # 2. Stage runtime shared libraries (.dll / .so / .dylib) and optional VLC plugins/ directory
            Dir.each_child(bin_dir) do |item|
              next if item.starts_with?(".") || item.starts_with?("~") || item.starts_with?("plugin.") || item.includes?("_loaded_")
              src_item = bin_dir.join(item)
              if File.file?(src_item)
                lc = item.downcase
                is_shared_lib = lc.ends_with?(".dll") || lc.ends_with?(".dylib") || lc.ends_with?(".so") || lc.includes?(".so.")
                safe_copy(src_item, portable_stage.join(item)) if is_shared_lib
              elsif item == "plugins" && Dir.exists?(src_item)
                FileUtils.cp_r(src_item.to_s, portable_stage.join("plugins").to_s)
              end
            end

            # 3. Stage .godot/extension_list.cfg
            ext_cfg = bin_dir.join(".godot/extension_list.cfg")
            if File.exists?(ext_cfg)
              FileUtils.mkdir_p(portable_stage.join(".godot"))
              safe_copy(ext_cfg, portable_stage.join(".godot/extension_list.cfg"))
            end

            # 4. Stage only runtime GDExtension manifests & native binaries under addons/
            bin_addons = bin_dir.join("addons")
            if Dir.exists?(bin_addons)
              Dir.each_child(bin_addons) do |addon_name|
                src_ad = bin_addons.join(addon_name)
                next unless Dir.exists?(src_ad)
                gdext_files = Dir.children(src_ad).select { |f| f.ends_with?(".gdextension") || f.ends_with?(".sym") }
                src_ad_bin = src_ad.join("bin")
                next if gdext_files.empty? && !Dir.exists?(src_ad_bin)

                dst_ad = portable_stage.join("addons", addon_name)
                FileUtils.mkdir_p(dst_ad)
                gdext_files.each do |gf|
                  safe_copy(src_ad.join(gf), dst_ad.join(gf))
                end
                if Dir.exists?(src_ad_bin)
                  dst_ad_bin = dst_ad.join("bin")
                  FileUtils.mkdir_p(dst_ad_bin)
                  Dir.each_child(src_ad_bin) do |bf|
                    next if bf.starts_with?(".") || bf.starts_with?("~") || bf.starts_with?("plugin.") || bf.includes?("_loaded_")
                    next if bf.ends_with?(".pdb") || bf.ends_with?(".exp") || bf.ends_with?(".lib") || bf.ends_with?(".log")
                    src_bf = src_ad_bin.join(bf)
                    safe_copy(src_bf, dst_ad_bin.join(bf)) if File.file?(src_bf)
                  end
                end
              end
            end

            zip_directory(portable_stage, portable_archive, strip_prefix: portable_stage, exclude_patterns: [".gdignore", ".log", "~", ".tmp", ".zip"])
          ensure
            FileUtils.rm_rf(portable_stage) if Dir.exists?(portable_stage)
          end
          Core::Logger.success("Portable package created: #{portable_archive}!")
        end

        if debug_diagnostics
          plat = Core::Env.windows? ? "windows" : (Core::Env.macos? ? "macos" : "linux")
          debug_archive = (td = target_dir) ? td.join("#{game_name}-debug-#{plat}.zip") : bin_dir.join("#{game_name}-debug-#{plat}.zip")
          Core::Logger.step("PackageGame", "Creating standalone debug distribution with diagnostic crash monitor: #{debug_archive.basename}...")
          zip_directory(bin_dir, debug_archive, strip_prefix: bin_dir, exclude_patterns: [".gdignore", ".log", "~", ".tmp", ".zip"])
          Core::Logger.success("Debug diagnostic package created: #{debug_archive}!")
        end

        # 7. Copy to target_dir if requested
        if (td = target_dir)
          dest_game = td.basename == game_name ? td : td.join(game_name)
          FileUtils.mkdir_p(dest_game) unless Dir.exists?(dest_game)
          Core::Logger.step("PackageGame", "Staging game into #{dest_game}...")
          Dir.each_child(bin_dir) do |item|
            src_item = bin_dir.join(item)
            if File.file?(src_item)
              safe_copy(src_item, dest_game.join(item))
            end
          end
        end

        # 8. Check validity of export: whine and cry if no executable exists!
        exe_found = if Core::Env.windows?
                      Dir.children(bin_dir).any? { |f| f.ends_with?(".exe") }
                    else
                      Dir.children(bin_dir).any? { |f| (f == game_name || f == "game" || f.ends_with?(".bin") || f.ends_with?(".x86_64") || f.ends_with?(".arm64")) && File.file?(bin_dir.join(f)) }
                    end

        unless exe_found
          Core::Logger.error("PACKAGE VALIDITY CHECK FAILED: No executable binary found in export staging directory '#{bin_dir}'! The exported game package is incomplete and cannot be executed.")
          return 1
        end

        if portable && (pa = portable_archive) && File.exists?(pa)
          zip_has_exe = false
          File.open(pa.to_s, "r") do |f|
            Compress::Zip::Reader.open(f) do |zip|
              zip.each_entry do |entry|
                if Core::Env.windows? ? entry.filename.ends_with?(".exe") : (entry.filename == game_name || entry.filename == "game" || entry.filename.ends_with?(".x86_64") || entry.filename.ends_with?(".arm64"))
                  zip_has_exe = true
                  break
                end
              end
            end
          end rescue false

          unless zip_has_exe
            Core::Logger.error("PACKAGE VALIDITY CHECK FAILED: Portable zip archive '#{pa.basename}' does not contain an executable binary! Aborting package export.")
            return 1
          end
        end

        Core::Logger.success("Playable game '#{game_name}' packaged successfully!")
        0
      end

      def self.package_pck(
        project_path : Path,
        name : String? = nil,
        output_path : Path? = nil,
      ) : Int32
        proj_dir = project_path.expand
        unless Dir.exists?(proj_dir)
          Core::Logger.error("PCK Packaging Error: Target directory does not exist: '#{proj_dir}'")
          return 1
        end

        children = Dir.children(proj_dir).reject { |c| c == ".git" || c == "bin" || c == ".tmp" }
        if children.empty?
          Core::Logger.error("PCK Packaging Error: Cannot package empty directory '#{proj_dir}'!")
          return 1
        end

        unless Core::Env.is_lapis_project?(proj_dir)
          Core::Logger.error("PCK Packaging Error: Directory '#{proj_dir}' is not a valid Godot/Lapis project (missing project.godot).")
          return 1
        end

        godot_exe = Core::GodotFinder.resolve(nil, proj_dir.to_s)
        unless godot_exe
          Core::Logger.error("PCK Packaging Error: Godot engine executable not found on host!")
          return 1
        end

        game_name = name || detect_project_name(proj_dir)
        bin_dir = proj_dir.join("bin")
        FileUtils.mkdir_p(bin_dir) unless Dir.exists?(bin_dir)

        dest_pck = output_path || bin_dir.join("#{game_name}.pck")
        FileUtils.mkdir_p(dest_pck.parent) unless Dir.exists?(dest_pck.parent)

        preset = if Core::Env.windows?
                   "Windows Desktop"
                 elsif Core::Env.macos?
                   "macOS"
                 else
                   "Linux"
                 end

        exported_cache = proj_dir.join(".godot/exported")
        FileUtils.rm_rf(exported_cache) if Dir.exists?(exported_cache)

        Core::Logger.step("PackagePCK", "Generating standalone Godot PCK pack for '#{game_name}' -> #{dest_pck.basename}...")
        status = Core::ProcessRunner.run(
          godot_exe,
          ["--headless", "--path", proj_dir.expand.to_s, "--export-pack", preset, dest_pck.expand.to_s.gsub('\\', '/')]
        )

        if status.success? && File.exists?(dest_pck) && File.size(dest_pck) > 0
          Core::Logger.success("Successfully generated Godot PCK: #{dest_pck} (#{File.size(dest_pck)} bytes)!")
          0
        else
          Core::Logger.error("PCK Generation Failed! Godot could not produce export pack '#{dest_pck}'. Ensure export presets exist or run 'lapis export-templates'.")
          1
        end
      end

      def self.detect_project_name(proj_dir : Path) : String
        godot_proj = proj_dir.join("project.godot")
        if File.exists?(godot_proj)
          content = File.read(godot_proj)
          if match = content.match(/config\/name\s*=\s*"([^"]+)"/)
            return match[1].strip
          end
        end
        shard_yml = proj_dir.join("shard.yml")
        if File.exists?(shard_yml)
          content = File.read(shard_yml)
          if match = content.match(/^name:\s*(.+)$/m)
            return match[1].strip.tr("_-", " ").split.map(&.capitalize).join
          end
        end
        proj_dir.basename
      end

      def self.detect_project_version(proj_dir : Path) : String
        shard_yml = proj_dir.join("shard.yml")
        if File.exists?(shard_yml)
          content = File.read(shard_yml)
          if match = content.match(/^version:\s*(.+)$/m)
            return match[1].strip
          end
        end
        "1.0.0"
      end

      EXCLUDED_SOURCE_DIRS = Set{
        "bin", "log", ".godot", ".git", "lib",
        "scratch", ".crystal", ".shards", "godot_temp", "dist",
      }

      def self.excluded_source_dir?(dir_name : String) : Bool
        EXCLUDED_SOURCE_DIRS.includes?(dir_name)
      end

      def self.excluded_source_file?(basename : String, is_root_level : Bool = false) : Bool
        lc = basename.downcase
        if is_root_level
          return true if {"godot.exe", "godot", "godot.zip", "godot_console.exe", "godot.console.exe"}.includes?(lc)
          return true if {
                           ".tool_tests_passed", ".tool_tests_failed",
                           ".editor_game_passed", ".editor_game_failed",
                           ".runtime_tests_passed", ".runtime_tests_failed",
                           ".runtime_test_results.txt",
                         }.includes?(basename)
          return true if lc.starts_with?("test_report.")
          return true if lc.ends_with?(".zip")
        end

        return true if basename == "shard.override.yml"
        return true if basename.starts_with?(".lapis_build_") && lc.ends_with?(".json")
        return true if basename.includes?("_loaded_") && (lc.ends_with?(".dll") || lc.ends_with?(".pdb") || lc.ends_with?(".so") || lc.ends_with?(".dylib"))
        return true if lc.starts_with?("crash_dump")
        return true if lc.ends_with?(".pdb") || lc.ends_with?(".exp") || lc.ends_with?(".ilk") || lc.ends_with?(".log") || lc.ends_with?(".tmp")
        return true if basename.starts_with?("~") || basename.ends_with?("~")
        false
      end

      private def self.collect_source_files(
        base_dir : Path,
        current_dir : Path,
        out_zip_abs : Path,
        results : Array(Tuple(Path, String)),
      ) : Nil
        return unless Dir.exists?(current_dir)
        entries = Dir.children(current_dir.to_s).sort!
        is_root = (current_dir == base_dir)

        entries.each do |child_name|
          child_path = current_dir.join(child_name)
          info = File.info?(child_path.to_s, follow_symlinks: false)
          next unless info
          next if info.symlink? || Commands::Sync.reparse_point_or_symlink?(child_path)

          if info.directory?
            next if excluded_source_dir?(child_name)
            collect_source_files(base_dir, child_path, out_zip_abs, results)
          elsif info.file?
            next if child_path.expand == out_zip_abs
            next if excluded_source_file?(child_name, is_root_level: is_root)
            rel_path = child_path.relative_to(base_dir).to_s.gsub('\\', '/')
            results << {child_path, rel_path}
          end
        end
      end

      def self.package_source(
        project_path : Path,
        name : String? = nil,
        output_path : Path? = nil,
        target_dir : Path? = nil,
      ) : Int32
        proj_dir = project_path.expand

        unless Dir.exists?(proj_dir)
          Core::Logger.error("Source Packaging Error: Target project directory does not exist: '#{proj_dir}'")
          return 1
        end

        unless File.exists?(proj_dir.join("project.godot")) || File.exists?(proj_dir.join("shard.yml"))
          Core::Logger.error("Source Packaging Error: Directory '#{proj_dir}' is not a valid Lapis/Godot project (missing project.godot or shard.yml).")
          return 1
        end

        archive_base = name || proj_dir.basename
        default_bin = proj_dir.join("bin")
        dest_zip = output_path || (target_dir ? target_dir.join("#{archive_base}-source.zip") : default_bin.join("#{archive_base}-source.zip"))
        dest_zip_abs = dest_zip.expand

        Core::Logger.step("PackageSource", "Packaging portable source archive for '#{archive_base}' -> #{dest_zip.basename}...")

        files_to_pack = [] of Tuple(Path, String)
        collect_source_files(proj_dir, proj_dir, dest_zip_abs, files_to_pack)

        if files_to_pack.empty?
          Core::Logger.error("Source Packaging Error: No source files found in '#{proj_dir}'!")
          return 1
        end

        FileUtils.mkdir_p(dest_zip_abs.parent) unless Dir.exists?(dest_zip_abs.parent)
        if dest_zip_abs.parent == default_bin.expand
          gdignore = default_bin.join(".gdignore")
          File.write(gdignore, "") unless File.exists?(gdignore)
        end
        File.delete(dest_zip_abs) if File.exists?(dest_zip_abs)

        start_time = ::Time.instant
        total_uncompressed_bytes = 0_i64

        File.open(dest_zip_abs.to_s, "wb") do |file|
          Compress::Zip::Writer.open(file) do |zip|
            files_to_pack.each do |abs_item, rel_path|
              sz = File.size(abs_item) rescue 0_i64
              total_uncompressed_bytes += sz
              Core::Logger.trace("PackageSource:Zip", "[#{dest_zip_abs.basename}] Adding #{rel_path} (#{sz} bytes)")
              File.open(abs_item.to_s, "rb") do |io|
                zip.add(rel_path, io)
              end
            end
          end
        end

        # Verify archive integrity and flat-root manifest presence
        has_manifest = false
        File.open(dest_zip_abs.to_s, "rb") do |f|
          Compress::Zip::Reader.open(f) do |zip|
            zip.each_entry do |entry|
              fn = entry.filename.gsub('\\', '/')
              has_manifest = true if fn == "project.godot" || fn == "shard.yml"
              segs = fn.split('/')
              dir_segs = segs.size > 1 ? segs[0...-1] : [] of String
              if dir_segs.any? { |s| excluded_source_dir?(s) }
                Core::Logger.error("SOURCE PACKAGE VALIDITY FAILED: Excluded directory leaked into archive entry '#{fn}'!")
                return 1
              end
            end
          end
        end

        unless has_manifest
          Core::Logger.error("SOURCE PACKAGE VALIDITY FAILED: Archive '#{dest_zip_abs.basename}' is missing root project.godot or shard.yml!")
          return 1
        end

        duration_ms = (::Time.instant - start_time).total_milliseconds
        zip_bytes = File.size(dest_zip_abs)
        Core::Logger.success("Packaged portable source archive: #{dest_zip_abs} (#{zip_bytes} bytes compressed from #{total_uncompressed_bytes} bytes across #{files_to_pack.size} files in #{duration_ms.round(1)}ms)")
        0
      end

      def self.package_project_installer(
        proj_dir : Path,
        name : String? = nil,
        version : String? = nil,
        release : Bool = true,
        out_path : Path? = nil,
        without_benchmarks : Bool = false,
      ) : Int32
        game_name = name || detect_project_name(proj_dir)
        game_version = version || detect_project_version(proj_dir)
        clean_name = game_name.gsub(/[^a-zA-Z0-9_\-]/, "_")

        Core::Logger.step("PackageInstaller", "Packaging standalone installer for '#{game_name}' (v#{game_version})...")

        # 1. Package the game into bin/
        game_res = package_game(proj_dir, name: game_name, release: release, embed_pck: true, without_benchmarks: without_benchmarks)
        return game_res if game_res != 0

        bin_dir = proj_dir.join("bin")
        dist_dir = proj_dir.join("dist")
        FileUtils.mkdir_p(dist_dir) unless Dir.exists?(dist_dir)

        if Core::Env.windows?
          repo_or_proj_root = Core::Env.is_libgodot_repo?(Core::Env::ROOT_DIR) ? Core::Env::ROOT_DIR : proj_dir
          stub_exe = ensure_windows_installer_stub(repo_or_proj_root, release: true)
          unless stub_exe && File.exists?(stub_exe)
            Core::Logger.error("Unable to locate or compile lapis_installer_stub.exe for Windows game installer packaging.")
            return 1
          end

          stage_dir = proj_dir.join("scratch/game_installer_stage")
          FileUtils.rm_rf(stage_dir) if Dir.exists?(stage_dir)
          FileUtils.mkdir_p(stage_dir)

          Dir.each_child(bin_dir) do |item|
            next if item.starts_with?("~") || item.ends_with?(".log") || item.ends_with?(".pdb") || item.ends_with?(".tmp")
            src_p = bin_dir.join(item)
            dst_p = stage_dir.join(item)
            if File.file?(src_p)
              safe_copy(src_p, dst_p)
            elsif Dir.exists?(src_p)
              FileUtils.cp_r(src_p.to_s, dst_p.to_s)
            end
          end

          dest_exe = out_path || dist_dir.join("#{clean_name}-setup-windows-x86_64.exe")
          main_exe_name = if File.exists?(stage_dir.join("#{game_name}.exe"))
                            "#{game_name}.exe"
                          elsif File.exists?(stage_dir.join("#{clean_name}.exe"))
                            "#{clean_name}.exe"
                          else
                            Dir.children(stage_dir).find { |f| f.ends_with?(".exe") && f != "uninstall.exe" } || "game.exe"
                          end

          manifest = Lapis::Installer::Manifest.new(
            app_id: "LapisGame.#{clean_name}",
            app_name: game_name,
            app_version: game_version.lstrip('v'),
            default_dir_name: game_name,
            publisher: game_name,
            start_menu_group: game_name,
            main_exe_rel: main_exe_name,
            display_icon_rel: main_exe_name,
            add_to_path_rel: nil,
            add_to_path_default: false,
            start_menu_default: true,
            desktop_shortcut_default: false,
            launch_after_install_default: true,
            shortcuts: [
              Lapis::Installer::ShortcutSpec.new(
                name: game_name,
                target_rel: main_exe_name,
                working_dir_rel: "",
                icon_rel: main_exe_name,
                description: "Play #{game_name}",
                location: "start_menu"
              ),
            ]
          )

          Core::Logger.step("PackageInstaller", "Assembling native Windows GUI installer for '#{game_name}'...")
          begin
            total_size = Lapis::Installer::Trailer.pack_installer(stub_exe, stage_dir, manifest, dest_exe)
            Core::Logger.success("Successfully generated game installer: #{dest_exe} (#{total_size} bytes)!")
            FileUtils.rm_rf(stage_dir) if Dir.exists?(stage_dir)
            return 0
          rescue ex
            Core::Logger.error("Failed to assemble Windows game installer: #{ex.message}")
            return 1
          end
        elsif Core::Env.linux?
          dpkg_deb = Process.find_executable("dpkg-deb")
          unless dpkg_deb
            Core::Logger.warn("dpkg-deb not found on system. Debian package generation skipped.")
            return 0
          end

          stage_dir = proj_dir.join("scratch/game_deb_stage")
          FileUtils.rm_rf(stage_dir) if Dir.exists?(stage_dir)
          FileUtils.mkdir_p(stage_dir.join("DEBIAN"))
          game_install_dir = stage_dir.join("usr/games/#{clean_name.downcase}")
          bin_install_dir = stage_dir.join("usr/bin")
          desktop_dir = stage_dir.join("usr/share/applications")
          FileUtils.mkdir_p(game_install_dir)
          FileUtils.mkdir_p(bin_install_dir)
          FileUtils.mkdir_p(desktop_dir)

          Dir.each_child(bin_dir) do |item|
            next if item.starts_with?("~") || item.ends_with?(".log")
            src_p = bin_dir.join(item)
            dst_p = game_install_dir.join(item)
            if File.file?(src_p)
              safe_copy(src_p, dst_p)
            elsif Dir.exists?(src_p)
              FileUtils.cp_r(src_p.to_s, dst_p.to_s)
            end
          end

          main_bin_name = if File.exists?(game_install_dir.join(game_name))
                            game_name
                          else
                            Dir.children(game_install_dir).find { |f| File.file?(game_install_dir.join(f)) && !f.ends_with?(".pck") && !f.ends_with?(".so") } || "game"
                          end
          File.chmod(game_install_dir.join(main_bin_name), 0o755)

          launcher = bin_install_dir.join(clean_name.downcase)
          File.write(launcher, "#!/bin/sh\nexec /usr/games/#{clean_name.downcase}/#{main_bin_name} \"$@\"\n")
          File.chmod(launcher, 0o755)

          desktop_file = desktop_dir.join("#{clean_name.downcase}.desktop")
          desktop_entry = <<-DESKTOP
[Desktop Entry]
Name=#{game_name}
Exec=#{clean_name.downcase}
Type=Application
Categories=Game;
Terminal=false
DESKTOP
          File.write(desktop_file, desktop_entry)

          control_file = stage_dir.join("DEBIAN/control")
          control_content = <<-CONTROL
Package: #{clean_name.downcase}
Version: #{game_version}
Section: games
Priority: optional
Architecture: amd64
Maintainer: #{game_name} Developers
Description: #{game_name} video game built with Godot Engine and Crystal.
CONTROL
          File.write(control_file, control_content)

          dest_deb = out_path || dist_dir.join("#{clean_name.downcase}_#{game_version}_amd64.deb")
          status = Core::ProcessRunner.run(dpkg_deb, ["--build", "--root-owner-group", stage_dir.to_s, dest_deb.to_s])
          if status.success? && File.exists?(dest_deb)
            Core::Logger.success("Successfully generated game Debian package: #{dest_deb} (#{File.size(dest_deb)} bytes)!")
            FileUtils.rm_rf(stage_dir) if Dir.exists?(stage_dir)
            return 0
          else
            Core::Logger.error("Failed to build deb package with dpkg-deb.")
            return 1
          end
        else
          Core::Logger.error("Target 'installer' is only supported on Windows (.exe) and Linux (.deb).")
          return 1
        end
      end

      def self.package_release(
        output_dir : Path,
        release : Bool = true,
        skip_tests : Bool = false,
        skip_perf : Bool = false,
        skip_benchmarks : Bool = false,
      ) : Int32
        root = Core::Env::ROOT_DIR
        out_dir = output_dir.expand
        FileUtils.mkdir_p(out_dir) unless Dir.exists?(out_dir)

        # Wipe staging directory before building to guarantee clean release archives
        Dir.each_child(out_dir) do |item|
          p = out_dir.join(item)
          FileUtils.rm_rf(p) rescue nil
        end

        Core::Logger.step("PackageRelease", "Packaging all release archives into #{out_dir}...")

        plat = Core::Env.windows? ? "windows" : (Core::Env.macos? ? "macos" : "linux")
        package_template(root, out_dir.join("template-project.zip"))
        package_template_addon(root, out_dir.join("template-addon-project.zip"))
        package_examples(root, out_dir.join("examples-#{plat}.zip"))
        package_addon(root, out_dir.join("godot-crystal-addon.zip"))
        package_addon(root, out_dir.join("godot-crystal-addon-#{plat}.zip"), platform: plat)
        package_lapis(root, out_dir.join(Core::Env.windows? ? "lapis-windows-x86_64.zip" : (Core::Env.macos? ? "lapis-macos.zip" : "lapis-linux-x86_64.tar.gz")), platform_name: plat, release: release)

        if Core::Env.linux? && Process.find_executable("dpkg-deb")
          package_deb(root, out_dir.join("lapis_#{Lapis::VERSION}_amd64.deb"))
        end

        if Core::Env.windows?
          package_windows_installer(root, out_dir.join("lapis-setup-windows-x86_64.exe"), version: Lapis::VERSION, release: release)
        end

        unless skip_tests
          package_tests(root, out_dir.join("test-suite-#{plat}.zip"), platform_name: plat, release: release)
        end

        unless skip_perf
          package_perf(root, out_dir.join("perf-#{plat}.zip"), platform_name: plat, release: release)
        end

        unless skip_benchmarks
          package_benchmarks(root, out_dir.join("benchmarks-#{plat}.zip"), platform_name: plat, release: release)
        end

        # Compute SHA256 sums across all generated release archives
        checksum_file = out_dir.join("checksums.txt")
        lines = [] of String
        Dir.glob([out_dir.to_s.gsub('\\', '/') + "/*.zip", out_dir.to_s.gsub('\\', '/') + "/*.tar.gz", out_dir.to_s.gsub('\\', '/') + "/*.deb", out_dir.to_s.gsub('\\', '/') + "/*.exe", out_dir.to_s.gsub('\\', '/') + "/*.apk"]).flatten.uniq.sort.each do |archive|
          hash = sha256_file(Path.new(archive))
          lines << "#{hash}  #{Path.new(archive).basename}"
        end
        File.write(checksum_file, lines.join("\n") + "\n")
        File.write(out_dir.join("SHA256SUMS.txt"), lines.join("\n") + "\n")

        Core::Logger.success("Release packaging complete! Generated #{lines.size} packages.")
        0
      end

      def self.ensure_web_export_preset(
        proj_dir : Path,
        threads : Bool = false,
        monolithic : Bool = false,
        custom_template : String? = nil,
      ) : Nil
        presets_file = proj_dir.join("export_presets.cfg")
        ext_val = monolithic ? "false" : "true"
        thr_val = threads ? "true" : "false"
        tpl_val = custom_template || ""

        if !File.exists?(presets_file)
          content = <<-CFG
[preset.0]

name="Web"
platform="Web"
runnable=true
dedicated_server=false
custom_features=""
export_filter="all_resources"
include_filter="*.gdextension,*.cfg,*.map,*.pal,*.fgd,*.tres,*.ogg,*.gdshader,*.gdshaderinc,*.txt,*.json"
exclude_filter=""
export_path="dist/web/index.html"
encryption_include_filters=""
encryption_exclude_filters=""
encrypt_pck=false
encrypt_directory=false

[preset.0.options]

custom_template/debug="#{tpl_val}"
custom_template/release="#{tpl_val}"
variant/extensions_support=#{ext_val}
variant/thread_support=#{thr_val}
vram_texture_compression/for_desktop=true
vram_texture_compression/for_mobile=false
html/export_icon=true
html/custom_html_shell=""
html/head_include=""
html/canvas_resize_policy=2
html/focus_canvas_on_start=true
html/experimental_virtual_keyboard=false
progressive_web_app/enabled=false
CFG
          File.write(presets_file, content + "\n")
          return
        end

        raw_existing = File.read(presets_file)
        existing = raw_existing.lstrip('\uFEFF')
        if existing.includes?("name=\"Web\"") && existing.includes?("platform=\"Web\"")
          # Update Web preset options in-place cleanly
          lines = existing.lines
          in_web_preset = false
          in_web_options = false
          web_preset_idx : String? = nil
          updated_lines = lines.map do |line|
            stripped = line.strip
            if stripped =~ /^\[preset\.(\d+)\]$/
              in_web_preset = false
              in_web_options = false
              web_preset_idx = $1
              line
            elsif web_preset_idx && stripped == "name=\"Web\""
              in_web_preset = true
              line
            elsif web_preset_idx && in_web_preset && stripped == "[preset.#{web_preset_idx}.options]"
              in_web_options = true
              line
            elsif stripped.starts_with?("[") && stripped != "[preset.#{web_preset_idx}.options]"
              in_web_options = false
              web_preset_idx = nil if !in_web_preset
              line
            elsif in_web_options && stripped.starts_with?("variant/extensions_support=")
              "variant/extensions_support=#{ext_val}"
            elsif in_web_options && stripped.starts_with?("variant/thread_support=")
              "variant/thread_support=#{thr_val}"
            elsif in_web_options && custom_template && stripped.starts_with?("custom_template/release=")
              "custom_template/release=\"#{tpl_val}\""
            elsif in_web_options && custom_template && stripped.starts_with?("custom_template/debug=")
              "custom_template/debug=\"#{tpl_val}\""
            else
              line
            end
          end
          new_text = updated_lines.join("\n") + (existing.ends_with?("\n") ? "\n" : "")
          File.write(presets_file, new_text) if new_text != raw_existing
        else
          max_idx = -1
          existing.scan(/^\[preset\.(\d+)\]/m) do |m|
            idx = m[1].to_i? || 0
            max_idx = idx if idx > max_idx
          end
          next_idx = max_idx + 1
          block = <<-CFG

[preset.#{next_idx}]

name="Web"
platform="Web"
runnable=true
dedicated_server=false
custom_features=""
export_filter="all_resources"
include_filter="*.gdextension,*.cfg,*.map,*.pal,*.fgd,*.tres,*.ogg,*.gdshader,*.gdshaderinc,*.txt,*.json"
exclude_filter=""
export_path="dist/web/index.html"
encryption_include_filters=""
encryption_exclude_filters=""
encrypt_pck=false
encrypt_directory=false

[preset.#{next_idx}.options]

custom_template/debug="#{tpl_val}"
custom_template/release="#{tpl_val}"
variant/extensions_support=#{ext_val}
variant/thread_support=#{thr_val}
vram_texture_compression/for_desktop=true
vram_texture_compression/for_mobile=false
html/export_icon=true
html/custom_html_shell=""
html/head_include=""
html/canvas_resize_policy=2
html/focus_canvas_on_start=true
html/experimental_virtual_keyboard=false
progressive_web_app/enabled=false
CFG
          File.write(presets_file, existing.rstrip + "\n" + block + "\n")
        end
      end

      # Injects lightweight HTML5 browser lifecycle shims into Godot's exported index.html:
      # 1. Injects "--single-threaded-scene" into GODOT_CONFIG["args"] when GODOT_THREADS_ENABLED = false.
      # 2. Guards requestPointerLock, AudioContext resume/suspend, and serviceWorker.getRegistration against
      #    unhandled Promise rejections (DOMException: Operation is not supported) in sandboxed cross-origin iframes.
      # 3. Auto-suspends running WebAudio contexts when backgrounded (preventing Firefox AudioWorklet watchdog kills)
      #    and resumes them on visibility/focus or user gesture.
      # 4. Activates navigator.keyboard.lock in Fullscreen and guards accidental pointer-locked Ctrl+W / Ctrl+R tab kills.
      # 5. Captures lexical `engine` / `window.Engine` into `window.__lapisGodotEngine` and flushes IDBFS on hide/pagehide.
      def self.inject_web_browser_shims(html_src : String) : String
        return html_src if html_src.includes?("__lapisBrowserShimsInstalled")

        patched = html_src
        if patched.includes?("const GODOT_THREADS_ENABLED = false;") && !patched.includes?("--single-threaded-scene")
          if patched.includes?("\"args\":[]")
            patched = patched.sub("\"args\":[]", "\"args\":[\"--single-threaded-scene\"]")
          elsif patched.includes?("\"args\":[")
            patched = patched.sub("\"args\":[", "\"args\":[\"--single-threaded-scene\",")
          end
        end

        pre_shim = <<-HTML
<script>(function(){if(window.__lapisBrowserShimsInstalled)return;window.__lapisBrowserShimsInstalled=true;window.__lapisPointerLockGuarded=true;function guardPromiseMethod(proto,name){if(!proto||typeof proto[name]!=='function'||proto[name].__lapisGuarded)return;var orig=proto[name];var wrapped=function(){try{var p=orig.apply(this,arguments);if(p&&typeof p.catch==='function')p.catch(function(){});return p;}catch(_e){return Promise.resolve();}};wrapped.__lapisGuarded=true;proto[name]=wrapped;}if(typeof Element!=='undefined')guardPromiseMethod(Element.prototype,'requestPointerLock');if(typeof HTMLCanvasElement!=='undefined')guardPromiseMethod(HTMLCanvasElement.prototype,'requestPointerLock');if(typeof ServiceWorkerContainer!=='undefined')guardPromiseMethod(ServiceWorkerContainer.prototype,'getRegistration');var audioCtxs=[];window.__lapisAudioContexts=audioCtxs;function wrapAC(k){var Orig=window[k];if(typeof Orig!=='function'||Orig.__lapisWrapped)return;guardPromiseMethod(Orig.prototype,'resume');guardPromiseMethod(Orig.prototype,'suspend');var W=function(){var ctx=Reflect.construct(Orig,arguments);if(audioCtxs.indexOf(ctx)===-1)audioCtxs.push(ctx);return ctx;};W.prototype=Orig.prototype;Object.setPrototypeOf(W,Orig);W.__lapisWrapped=true;window[k]=W;}wrapAC('AudioContext');wrapAC('webkitAudioContext');function suspendBackgroundAudio(){for(var i=audioCtxs.length-1;i>=0;i--){var c=audioCtxs[i];if(!c||c.state==='closed'){audioCtxs.splice(i,1);continue;}if(c.state==='running'&&typeof c.suspend==='function'){c.__lapisAutoSuspended=true;try{var p=c.suspend();if(p&&typeof p.catch==='function')p.catch(function(){});}catch(_e){}}}}function resumeBackgroundAudio(fromGesture){for(var i=audioCtxs.length-1;i>=0;i--){var c=audioCtxs[i];if(!c||c.state==='closed'){audioCtxs.splice(i,1);continue;}if(c.state==='suspended'&&(fromGesture||c.__lapisAutoSuspended)&&typeof c.resume==='function'){c.__lapisAutoSuspended=false;try{var r=c.resume();if(r&&typeof r.catch==='function')r.catch(function(){});}catch(_e){}}}}function unlockAudio(){if(typeof document!=='undefined'&&document.visibilityState==='hidden')return;resumeBackgroundAudio(true);var eng=window.__lapisGodotEngine;if(eng&&eng.rtenv&&eng.rtenv.GodotAudio&&eng.rtenv.GodotAudio.ctx&&eng.rtenv.GodotAudio.ctx.state==='suspended'){try{var gr=eng.rtenv.GodotAudio.ctx.resume();if(gr&&typeof gr.catch==='function')gr.catch(function(){});}catch(_e){}}}['pointerdown','keydown','touchend'].forEach(function(ev){window.addEventListener(ev,unlockAudio,{capture:true,passive:true});});var lastPtrLockCtrlTs=0;window.addEventListener('keydown',function(e){if(typeof document!=='undefined'&&document.pointerLockElement!=null&&(e.ctrlKey||e.metaKey||e.key==='Control'||e.code==='ControlLeft'||e.code==='ControlRight')){lastPtrLockCtrlTs=Date.now();}},{capture:true,passive:true});if(typeof document!=='undefined'){document.addEventListener('fullscreenchange',function(){try{if(document.fullscreenElement!=null&&navigator.keyboard&&typeof navigator.keyboard.lock==='function'){var lp=navigator.keyboard.lock(['KeyW','KeyA','KeyS','KeyD','KeyR','Tab','Space','ControlLeft','ControlRight']);if(lp&&typeof lp.catch==='function')lp.catch(function(){});}else if(!document.fullscreenElement&&navigator.keyboard&&typeof navigator.keyboard.unlock==='function'){navigator.keyboard.unlock();}}catch(_e){}});}window.addEventListener('beforeunload',function(e){if(window.__lapisDisableBeforeUnloadGuard)return;if((typeof document!=='undefined'&&document.pointerLockElement!=null)||(Date.now()-lastPtrLockCtrlTs)<500){e.preventDefault();e.returnValue='';return '';}});window.__lapisSyncUserFs=function(){try{var eng=window.__lapisGodotEngine;var rt=eng&&eng.rtenv;if(rt&&rt.GodotFS&&typeof rt.GodotFS.sync==='function'){if(!rt.GodotFS.is_persistent||!rt.GodotFS.is_persistent())return false;if(rt.GodotFS._syncing){window.__lapisPendingFsSync=true;return true;}var p=rt.GodotFS.sync();if(p&&typeof p.then==='function'){p.then(function(){if(window.__lapisPendingFsSync){window.__lapisPendingFsSync=false;window.__lapisSyncUserFs();}},function(){window.__lapisPendingFsSync=false;});}return true;}if(typeof FS!=='undefined'&&typeof FS.syncfs==='function'){if(window.__lapisFsSyncInFlight){window.__lapisPendingFsSync=true;return true;}window.__lapisFsSyncInFlight=true;FS.syncfs(false,function(){window.__lapisFsSyncInFlight=false;if(window.__lapisPendingFsSync){window.__lapisPendingFsSync=false;window.__lapisSyncUserFs();}});return true;}}catch(_e){}return false;};if(typeof document!=='undefined'){document.addEventListener('visibilitychange',function(){if(document.visibilityState==='hidden'){suspendBackgroundAudio();window.__lapisSyncUserFs();}else if(document.visibilityState==='visible'){resumeBackgroundAudio(false);}});}window.addEventListener('focus',function(){if(typeof document==='undefined'||document.visibilityState!=='hidden')resumeBackgroundAudio(false);});window.addEventListener('pagehide',function(){suspendBackgroundAudio();window.__lapisSyncUserFs();});})();</script>
HTML
        post_shim = "\n<script>(function(){if(typeof window.Engine==='function'&&!window.Engine.__lapisWrapped){var OrigE=window.Engine;var WE=function(cfg){var inst=new OrigE(cfg);window.__lapisGodotEngine=inst;return inst;};Object.assign(WE,OrigE);WE.prototype=OrigE.prototype;WE.__lapisWrapped=true;window.Engine=WE;}})();</script>"
        tail_shim = "<script>(function(){try{if(!window.__lapisGodotEngine&&typeof engine==='object'&&engine)window.__lapisGodotEngine=engine;}catch(_e){}})();</script>"

        res = if patched.includes?("<script src=\"index.js\"></script>")
                patched.sub("<script src=\"index.js\"></script>", "#{pre_shim}\n<script src=\"index.js\"></script>#{post_shim}")
              elsif patched.includes?("<script src=\"index.js\">")
                patched.sub("<script src=\"index.js\">", "#{pre_shim}\n<script src=\"index.js\">")
              else
                "#{pre_shim}\n#{patched}#{post_shim}"
              end

        if res.includes?("</body>")
          res.sub("</body>", "#{tail_shim}\n</body>")
        else
          "#{res}\n#{tail_shim}"
        end
      end

      # Ensures the host platform's crystal_bridge, runtime dependencies, and compiled Crystal
      # GDExtension binary exist in `proj_dir` before invoking headless Godot (`--import` /
      # `--export-release`), so Godot's ClassDB registers all custom Crystal Node and Resource
      # classes during asset import and binary `.scn` / `.res` serialization without
      # `ClassDB::_instantiate_internal` errors.
      def self.ensure_host_gdextension_for_export(proj_dir : Path, without_benchmarks : Bool = true) : Nil
        return unless File.exists?(proj_dir.join("src/main.cr")) || Dir.exists?(proj_dir.join("addons"))

        Deps.ensure_bridge_and_plugin(proj_dir, need_plugin: false)

        proj_bin = proj_dir.join("bin")
        FileUtils.mkdir_p(proj_bin) unless Dir.exists?(proj_bin)
        File.write(proj_bin.join(".gdignore"), "") unless File.exists?(proj_bin.join(".gdignore"))
        Deps.run(["-t", proj_bin.to_s])
        if Dir.exists?(proj_dir.join("addons/crystal_integration"))
          addon_bin = proj_dir.join("addons/crystal_integration/bin")
          FileUtils.mkdir_p(addon_bin) unless Dir.exists?(addon_bin)
          Deps.run(["-t", addon_bin.to_s, "--addon"])
        end

        is_addon_project = false
        addon_subfolder : Path? = nil
        if File.exists?(proj_dir.join("shard.yml"))
          shard_txt = File.read(proj_dir.join("shard.yml")) rescue ""
          if shard_txt =~ /targets:\s*\n\s*addon:/
            is_addon_project = true
            if Dir.exists?(proj_dir.join("addons"))
              Dir.children(proj_dir.join("addons")).each do |child|
                next if child == "crystal_integration"
                if File.exists?(proj_dir.join("addons", child, "plugin.cfg"))
                  addon_subfolder = proj_dir.join("addons", child)
                  break
                end
              end
            end
          end
        end

        if !is_addon_project && !Core::Env.is_libgodot_repo?(proj_dir) && Dir.exists?(proj_dir.join("addons"))
          Build.build_addons(["-p", proj_dir.to_s])
        end

        if File.exists?(proj_dir.join("src/main.cr"))
          host_bin_dir = addon_subfolder ? addon_subfolder.join("bin") : proj_bin
          host_game_lib = host_bin_dir.join(Core::Env.game_file)
          unless File.exists?(host_game_lib) && File.size(host_game_lib) > 0
            Core::Logger.step("PackageExport", "Compiling host GDExtension library so headless Godot registers custom classes during export...")
            host_args = ["-p", proj_dir.to_s]
            host_args << "--without-benchmarks" if without_benchmarks
            Build.build_game(host_args)
            Deps.ensure_bridge_and_plugin(proj_dir, need_plugin: false)
          end
          if File.exists?(host_game_lib) && Dir.exists?(proj_dir.join("addons/crystal_integration/bin"))
            Deps.safe_copy(host_game_lib, proj_dir.join("addons/crystal_integration/bin", host_game_lib.basename))
          end
        end

        Sync.ensure_extension_list(proj_dir)
      end

      def self.package_web(
        project_path : Path,
        name : String? = nil,
        release : Bool = true,
        target_dir : Path? = nil,
        out_path : Path? = nil,
        force_compile : Bool = false,
        threads : Bool = false,
        monolithic : Bool = false,
        fibers : Bool? = nil,
        without_benchmarks : Bool = true,
        browser_shims : Bool = true,
      ) : Int32
        root = Core::Env::ROOT_DIR
        proj_dir = project_path.expand
        unless Dir.exists?(proj_dir) && File.exists?(proj_dir.join("project.godot"))
          Core::Logger.error("Web Packaging Error: No project.godot found in '#{proj_dir}'.")
          return 1
        end

        game_name = name || detect_project_name(proj_dir)
        clean_name = game_name.gsub(/[^a-zA-Z0-9_\-]/, "-").downcase
        Core::Logger.step("PackageWeb", "Packaging HTML5 / WebAssembly build for '#{game_name}' (#{threads ? "threads" : "nothreads"}#{monolithic ? ", monolithic" : ", GDExtension dlink"})...")

        build_args = ["-p", proj_dir.to_s]
        build_args << "-r" if release
        build_args << "-F" if force_compile
        build_args << "--threads" if threads
        if !(fb = fibers).nil?
          build_args << (fb ? "--fibers" : "--no-fibers")
        end
        build_args << (without_benchmarks ? "--without-benchmarks" : "--with-benchmarks")

        build_code = Build.build_web(build_args)
        return build_code if build_code != 0

        custom_tpl : String? = nil
        if monolithic
          godot_src = ENV["GODOT_SOURCE_DIR"]?
          if godot_src.nil? || godot_src.empty? || !Dir.exists?(godot_src)
            Core::Logger.error("Monolithic Web build (--monolithic) requires GODOT_SOURCE_DIR pointing to a Godot 4.8 source checkout.")
            Core::Logger.info("Standard zero-SCons Web builds work out of the box without --monolithic (`lapis package web -r`).")
            return 1
          end

          tc = WebToolchain.resolve(proj_dir)
          deps_dir = threads ? tc.threads_deps_dir : tc.nothreads_deps_dir
          em_dir = tc.empp_bin ? Path.new(tc.empp_bin.not_nil!).parent : nil
          emar_bin = em_dir ? (Core::Env.windows? ? em_dir.join("emar.exe").to_s : em_dir.join("emar").to_s) : Process.find_executable("emar")
          unless emar_bin && deps_dir
            Core::Logger.error("Could not locate emar / web static archives for monolithic link.")
            return 1
          end

          work_dir = proj_dir.join(".godot/lapis_web")
          mono_a = work_dir.join("liblapis_monolithic.a")
          File.delete(mono_a) if File.exists?(mono_a)
          Core::ProcessRunner.run(emar_bin, ["rcs", mono_a.to_s, work_dir.join("crystal_bridge.o").to_s, work_dir.join("game.o").to_s])

          scons_bin = Process.find_executable("scons") || "scons"
          scons_args = [
            "platform=web",
            "target=#{release ? "template_release" : "template_debug"}",
            "dlink_enabled=no",
            "threads=#{threads ? "yes" : "no"}",
            "LINKFLAGS=#{mono_a} #{!threads ? deps_dir.join("libgc.a") : ""} #{deps_dir.join("libpcre2-8.a")} -fwasm-exceptions",
          ]
          scons_status = Core::ProcessRunner.run(scons_bin, scons_args, chdir: godot_src)
          unless scons_status.success?
            Core::Logger.error("Monolithic Godot SCons Web build failed.")
            return 1
          end
          tpl_zip = Dir.glob(Path.new(godot_src, "bin").to_s.gsub('\\', '/') + "/godot.web*.zip").first?
          custom_tpl = tpl_zip if tpl_zip
        end

        ensure_web_export_preset(proj_dir, threads: threads, monolithic: monolithic, custom_template: custom_tpl)
        ensure_host_gdextension_for_export(proj_dir, without_benchmarks: without_benchmarks)
        Sync.ensure_extension_list(proj_dir)

        godot_exe = Commands::Setup.ensure_godot_binary(proj_dir)
        unless godot_exe && File.exists?(godot_exe)
          Core::Logger.error("Godot binary not found. Run 'lapis setup' first.")
          return 1
        end

        expected_ver = Core::GodotFinder.expected_version(proj_dir.to_s)
        ver_folder = expected_ver.gsub('-', '.')
        tpl_base = if Core::Env.windows?
                     Path.new(ENV["APPDATA"]? || Path.home.join("AppData/Roaming").to_s).join("Godot/export_templates", ver_folder)
                   elsif Core::Env.macos?
                     Path.home.join("Library/Application Support/Godot/export_templates", ver_folder)
                   else
                     Path.home.join(".local/share/godot/export_templates", ver_folder)
                   end
        dlink_tpl_name = "web_dlink_#{threads ? "threads" : "nothreads"}_#{release ? "release" : "debug"}.zip"
        if !File.exists?(tpl_base.join(dlink_tpl_name)) && custom_tpl.nil?
          Core::Logger.step("PackageWeb", "Installing Godot #{expected_ver} export templates...")
          Setup.install_templates(root, expected_ver)
        end

        # Ensure Godot's resource/import cache is warm before headless Web export
        if !Dir.exists?(proj_dir.join(".godot/imported"))
          Core::Logger.step("PackageWeb", "Importing project assets via headless Godot...")
          Core::ProcessRunner.run(godot_exe, ["--headless", "--path", proj_dir.to_s, "--import"])
        end

        web_dir = target_dir || proj_dir.join("dist/web")
        FileUtils.rm_rf(web_dir) if Dir.exists?(web_dir)
        FileUtils.mkdir_p(web_dir)
        if web_dir.parent.expand != proj_dir.expand && web_dir.expand.to_s.starts_with?(proj_dir.expand.to_s)
          gdignore = web_dir.parent.join(".gdignore")
          File.write(gdignore, "") unless File.exists?(gdignore)
        end

        index_html = web_dir.join("index.html")
        export_flag = release ? "--export-release" : "--export-debug"
        Core::Logger.step("PackageWeb", "Exporting HTML5 bundle -> #{index_html}...")
        exp_status = Core::ProcessRunner.run(
          godot_exe,
          ["--headless", "--path", proj_dir.to_s, export_flag, "Web", index_html.to_s.gsub('\\', '/')],
          env: {"LAPIS_SKIP_EXPORT_AUTO_BUILD" => "1"}
        )

        unless exp_status.success? && File.exists?(index_html)
          Core::Logger.error("Godot headless Web export failed (exit #{exp_status.exit_code? || -1}).")
          return 1
        end

        if browser_shims && File.exists?(index_html)
          html_src = File.read(index_html)
          patched_html = inject_web_browser_shims(html_src)
          File.write(index_html, patched_html) if patched_html != html_src
        end

        # Verify side module game.wasm was exported alongside index.wasm
        if !monolithic && !File.exists?(web_dir.join("game.wasm"))
          src_wasm = proj_dir.join("addons/crystal_integration/bin/web/game.wasm")
          safe_copy(src_wasm, web_dir.join("game.wasm")) if File.exists?(src_wasm)
        end

        zip_file = out_path || proj_dir.join("dist/#{clean_name}-web.zip")
        zip_directory(web_dir, zip_file, strip_prefix: web_dir)
        Core::Logger.success("Web bundle ready at #{web_dir} (archive: #{zip_file.basename})")
        0
      end

      def self.ensure_android_export_preset(
        proj_dir : Path,
        abis : Array(String),
        use_gradle : Bool = false,
        unique_pkg : String? = nil,
      ) : Nil
        presets_file = proj_dir.join("export_presets.cfg")
        arm64_val = abis.includes?("arm64-v8a") ? "true" : "false"
        x64_val = abis.includes?("x86_64") ? "true" : "false"
        gradle_val = use_gradle ? "true" : "false"
        export_fmt = use_gradle ? "1" : "0" # 1 = AAB when Gradle build requested via --aab, 0 = APK
        clean_slug = detect_project_name(proj_dir).gsub(/[^a-zA-Z0-9]/, "").downcase
        clean_slug = "game" if clean_slug.empty?
        default_pkg = unique_pkg || "org.lapis.#{clean_slug}"

        raw_existing = File.exists?(presets_file) ? File.read(presets_file) : ""
        existing = raw_existing.lstrip('\uFEFF')
        if existing.includes?("platform=\"Android\"")
          lines = existing.lines
          in_and_preset = false
          in_and_options = false
          and_preset_idx : String? = nil
          updated_lines = lines.map do |line|
            stripped = line.strip
            if stripped =~ /^\[preset\.(\d+)\]$/
              in_and_preset = false
              in_and_options = false
              and_preset_idx = $1
              line
            elsif and_preset_idx && stripped == "platform=\"Android\""
              in_and_preset = true
              line
            elsif and_preset_idx && in_and_preset && stripped.starts_with?("include_filter=")
              if stripped == "include_filter=\"\""
                "include_filter=\"*.gdextension,*.cfg\""
              else
                line
              end
            elsif and_preset_idx && in_and_preset && stripped == "[preset.#{and_preset_idx}.options]"
              in_and_options = true
              line
            elsif stripped.starts_with?("[") && stripped != "[preset.#{and_preset_idx}.options]"
              in_and_options = false
              and_preset_idx = nil if !in_and_preset
              line
            elsif in_and_options && stripped.starts_with?("architectures/arm64-v8a=")
              "architectures/arm64-v8a=#{arm64_val}"
            elsif in_and_options && stripped.starts_with?("architectures/x86_64=")
              "architectures/x86_64=#{x64_val}"
            elsif in_and_options && stripped.starts_with?("architectures/armeabi-v7a=")
              "architectures/armeabi-v7a=false"
            elsif in_and_options && stripped.starts_with?("architectures/x86=")
              "architectures/x86=false"
            elsif in_and_options && stripped.starts_with?("gradle_build/use_gradle_build=")
              "gradle_build/use_gradle_build=#{gradle_val}"
            elsif in_and_options && stripped.starts_with?("gradle_build/export_format=")
              "gradle_build/export_format=#{export_fmt}"
            elsif in_and_options && stripped.starts_with?("package/show_as_launcher_app=")
              "package/show_as_launcher_app=true"
            elsif in_and_options && unique_pkg && stripped.starts_with?("package/unique_name=")
              "package/unique_name=\"#{default_pkg}\""
            else
              line
            end
          end
          new_text = updated_lines.join("\n") + (existing.ends_with?("\n") ? "\n" : "")
          File.write(presets_file, new_text) if new_text != raw_existing
        else
          max_idx = -1
          existing.scan(/^\[preset\.(\d+)\]/m) do |m|
            idx = m[1].to_i? || 0
            max_idx = idx if idx > max_idx
          end
          next_idx = max_idx + 1
          block = <<-CFG

[preset.#{next_idx}]

name="Android"
platform="Android"
runnable=true
dedicated_server=false
custom_features=""
export_filter="all_resources"
include_filter="*.gdextension,*.cfg"
exclude_filter=""
export_path="dist/#{clean_slug}.apk"
encryption_include_filters=""
encryption_exclude_filters=""
encrypt_pck=false
encrypt_directory=false

[preset.#{next_idx}.options]

custom_template/debug=""
custom_template/release=""
gradle_build/use_gradle_build=#{gradle_val}
gradle_build/export_format=#{export_fmt}
gradle_build/compress_native_libraries=false
architectures/armeabi-v7a=false
architectures/arm64-v8a=#{arm64_val}
architectures/x86=false
architectures/x86_64=#{x64_val}
version/code=1
version/name="1.0.0"
package/unique_name="#{default_pkg}"
package/name=""
package/signed=true
package/show_in_android_tv=false
package/show_in_app_library=true
package/show_as_launcher_app=true
screen/immersive_mode=true
CFG
          File.write(presets_file, existing.rstrip + "\n" + block + "\n")
        end
      end

      def self.package_android(
        project_path : Path,
        name : String? = nil,
        release : Bool = true,
        target_dir : Path? = nil,
        out_path : Path? = nil,
        force_compile : Bool = false,
        abi_arg : String = "arm64-v8a",
        aab : Bool = false,
        include_testing : Bool = false,
        without_benchmarks : Bool = true,
        keystore_path : String? = nil,
        keystore_user : String? = nil,
        keystore_pass : String? = nil,
      ) : Int32
        root = Core::Env::ROOT_DIR
        proj_dir = project_path.expand
        unless Dir.exists?(proj_dir) && File.exists?(proj_dir.join("project.godot"))
          Core::Logger.error("Android Packaging Error: No project.godot found in '#{proj_dir}'.")
          return 1
        end

        requested_abis = if abi_arg.downcase == "all" || abi_arg.downcase == "universal"
                           ["arm64-v8a", "x86_64"]
                         else
                           abi_arg.split(',').map do |a|
                             norm = a.strip.downcase
                             norm == "arm64" || norm == "aarch64" ? "arm64-v8a" : norm
                           end.reject(&.empty?).uniq
                         end

        game_name = name || detect_project_name(proj_dir)
        clean_name = game_name.gsub(/[^a-zA-Z0-9_\-]/, "-").downcase
        ext = aab ? ".aab" : ".apk"
        Core::Logger.step("PackageAndroid", "Packaging Android #{aab ? "App Bundle (.aab)" : "APK (.apk)"} for '#{game_name}' (ABIs: #{requested_abis.join(", ")})...")

        build_args = ["-p", proj_dir.to_s, "--abi=#{requested_abis.join(",")}"]
        build_args << "-r" if release
        build_args << "-F" if force_compile
        build_args << "--testing" if include_testing
        build_args << (without_benchmarks ? "--without-benchmarks" : "--with-benchmarks")

        build_code = Build.build_android(build_args)
        return build_code if build_code != 0

        tc = AndroidToolchain.resolve(proj_dir)
        Setup.ensure_debug_keystore(tc)
        Setup.configure_godot_android_settings(tc)

        ensure_android_export_preset(proj_dir, requested_abis, use_gradle: aab)
        ensure_host_gdextension_for_export(proj_dir, without_benchmarks: without_benchmarks)
        Sync.ensure_extension_list(proj_dir)

        godot_exe = Commands::Setup.ensure_godot_binary(proj_dir)
        unless godot_exe && File.exists?(godot_exe)
          Core::Logger.error("Godot binary not found. Run 'lapis setup' first.")
          return 1
        end

        expected_ver = Core::GodotFinder.expected_version(proj_dir.to_s)
        ver_folder = expected_ver.gsub('-', '.')
        tpl_base = if Core::Env.windows?
                     Path.new(ENV["APPDATA"]? || Path.home.join("AppData/Roaming").to_s).join("Godot/export_templates", ver_folder)
                   elsif Core::Env.macos?
                     Path.home.join("Library/Application Support/Godot/export_templates", ver_folder)
                   else
                     Path.home.join(".local/share/godot/export_templates", ver_folder)
                   end
        tpl_apk_name = release ? "android_release.apk" : "android_debug.apk"
        if !File.exists?(tpl_base.join(tpl_apk_name))
          Core::Logger.step("PackageAndroid", "Installing Godot #{expected_ver} Android export templates...")
          Setup.install_templates(root, expected_ver)
        end

        if !Dir.exists?(proj_dir.join(".godot/imported"))
          Core::Logger.step("PackageAndroid", "Importing project assets via headless Godot...")
          Core::ProcessRunner.run(godot_exe, ["--headless", "--path", proj_dir.to_s, "--import"])
        end

        # Configure editor_settings AFTER --import because headless --import re-saves EditorSettings without export platform keys
        Setup.configure_godot_android_settings(tc)

        dist_dir = target_dir || proj_dir.join("dist")
        FileUtils.mkdir_p(dist_dir) unless Dir.exists?(dist_dir)
        if dist_dir.expand != proj_dir.expand && dist_dir.expand.to_s.starts_with?(proj_dir.expand.to_s)
          gdignore = dist_dir.join(".gdignore")
          File.write(gdignore, "") unless File.exists?(gdignore)
        end

        final_apk = out_path || dist_dir.join("#{clean_name}#{ext}")
        FileUtils.mkdir_p(final_apk.parent) unless Dir.exists?(final_apk.parent)
        File.delete(final_apk) if File.exists?(final_apk)

        ks_file = keystore_path || tc.debug_keystore.to_s
        ks_user = keystore_user || "androiddebugkey"
        ks_pass = keystore_pass || "android"

        export_env = {
          "PATH"                                    => tc.tool_env_path,
          "LAPIS_SKIP_EXPORT_AUTO_BUILD"            => "1",
          "GODOT_ANDROID_KEYSTORE_DEBUG_PATH"       => ks_file,
          "GODOT_ANDROID_KEYSTORE_DEBUG_USER"       => ks_user,
          "GODOT_ANDROID_KEYSTORE_DEBUG_PASSWORD"   => ks_pass,
          "GODOT_ANDROID_KEYSTORE_RELEASE_PATH"     => ks_file,
          "GODOT_ANDROID_KEYSTORE_RELEASE_USER"     => ks_user,
          "GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD" => ks_pass,
        }
        if sd = tc.sdk_dir
          export_env["ANDROID_HOME"] = sd.to_s
          export_env["ANDROID_SDK_ROOT"] = sd.to_s
        end
        if jb = tc.java_bin
          export_env["JAVA_HOME"] = Path.new(jb).parent.parent.to_s
        end

        # Strip editor-only plugin.dll / plugin.so / .pdb temporarily from addons/crystal_integration/bin during export if release
        export_flag = release ? "--export-release" : "--export-debug"
        Core::Logger.step("PackageAndroid", "Exporting signed Android package -> #{final_apk}...")
        exp_status = Core::ProcessRunner.run(
          godot_exe,
          ["--headless", "--path", proj_dir.to_s, export_flag, "Android", final_apk.to_s.gsub('\\', '/')],
          env: export_env
        )

        unless exp_status.success? && File.exists?(final_apk)
          Core::Logger.error("Godot headless Android export failed (exit #{exp_status.exit_code? || -1}).")
          return 1
        end

        # If Godot exported an unsigned APK (e.g. apksigner path wasn't picked up), align with 16KB page size and sign via apksigner
        if !aab
          pre_check = AndroidAudit.verify_apk(final_apk, expected_abis: requested_abis)
          if !pre_check.has_v2_or_v1_sig
            if (apksigner = tc.apksigner_bin) && File.exists?(ks_file)
              if zipalign = tc.zipalign_bin
                aligned_tmp = Path.new("#{final_apk}.aligned")
                File.delete(aligned_tmp) if File.exists?(aligned_tmp)
                if Core::ProcessRunner.run(zipalign, ["-P", "16", "-f", "4", final_apk.to_s, aligned_tmp.to_s], env: export_env).success? && File.exists?(aligned_tmp)
                  FileUtils.mv(aligned_tmp.to_s, final_apk.to_s)
                end
              end
              Core::Logger.step("PackageAndroid", "Signing #{final_apk.basename} with APK Signature Scheme v2/v3...")
              Core::ProcessRunner.run(apksigner, [
                "sign",
                "--ks", ks_file,
                "--ks-key-alias", ks_user,
                "--ks-pass", "pass:#{ks_pass}",
                "--key-pass", "pass:#{ks_pass}",
                final_apk.to_s,
              ], env: export_env)
            else
              Core::Logger.step("PackageAndroid", "Aligning (16KB) & signing #{final_apk.basename} via pure-Crystal Lapis::ApkSigner (APK Signature Scheme v2)...")
              Lapis::ApkSigner.align_and_sign_apk(final_apk, final_apk)
            end
          end

          verify_res = AndroidAudit.verify_apk(final_apk, expected_abis: requested_abis)
          unless verify_res.valid
            Core::Logger.error("PACKAGE VALIDITY CHECK FAILED for #{final_apk.basename}:")
            verify_res.errors.each { |e| puts "  \e[1;31m[FAIL]\e[0m #{e}" }
            return 1
          end
        end

        sz_mb = (File.size(final_apk).to_f64 / (1024.0 * 1024.0)).round(2)
        Core::Logger.success("Android package verified & ready: #{final_apk} (#{sz_mb} MB, signed, 16KB aligned, ABIs: #{requested_abis.join(", ")})")
        0
      end

      def self.print_help
        puts <<-HELP
\e[35m=== Lapis: Release & Archive Packaging Tool ===\e[0m

Usage: lapis package <target> [options]

Targets:
  installer             Package standalone game installer (.exe on Windows, .deb on Linux)
  game                  Package a playable standalone Godot game (PCK + runner + DLLs)
  android               Package a signed, 16KB page-aligned Android APK or AAB (dist/<name>.apk)
  web                   Package playable HTML5 / WebAssembly game bundle (dist/web/ + <name>-web.zip)
  source                Package portable project source into <name>-source.zip (excludes bin, lib, log, .godot, .git)
  pck                   Export standalone Godot pack file (.pck)
  template              Package the starter game template into template-project.zip
  template-addon        Package the addon starter template into template-addon-project.zip
  addon                 Package the official crystal_integration addon into godot-crystal-addon.zip
  lapis                 Package standalone Lapis CLI toolchain archive (zip or tar.gz)
  deb                   Package Lapis Debian (.deb) package [Linux only]
  windows-installer     Package standalone Windows GUI installer executable (.exe) [Windows only]
  examples              Package standalone examples into examples-<platform>.zip
  tests                 Package standalone test runner into tests-<platform>.zip
  perf                  Package performance benchmark into perf-<platform>.zip
  benchmarks            Package Crystal vs GDScript benchmarks into benchmarks-<platform>.zip
  release               Build and stage all release archives with SHA-256 checksums

Options:
  -p, --project=PATH    Target Godot project path (default: .) [game only]
  --platform=NAME       Target platform name (windows, linux, macos, android)
  -n, --name=NAME       Output executable/package name [game only]
  -t, --target-dir=DIR  Staging directory for output files
  -o, --output=PATH     Explicit output archive path (.zip, .tar.gz, .deb, or .exe)
  -v, --version=VER     Package version (for deb/installer package)
  -a, --arch=ARCH       Architecture (amd64, arm64) [deb on Linux only]
  -r, --release         Package/compile in release mode
  -f, --force           Force recompilation of game binary
  --bundle-binaries     Include compiled binaries in archive (template only)
  --skip-tests          Skip packaging tests in release target
  --skip-perf           Skip packaging perf in release target
  --skip-benchmarks     Skip packaging benchmarks in release target
  -h, --help            Show this help screen

Examples:
  lapis package lapis
  lapis package deb
  lapis package windows-installer
  lapis package addon --platform windows
  lapis package game -p template -n MyGame -r
  lapis package release -t bin/release_dist
HELP
      end

      def self.run(args : Array(String)) : Int32
        curr_dir = Path.new(Dir.current)
        is_godot_proj = File.exists?(curr_dir.join("project.godot"))

        if args.empty?
          if is_godot_proj
            target = "game"
            parse_args = [] of String
          else
            print_help
            return 0
          end
        elsif args.includes?("-h") || args.includes?("--help")
          print_help
          return 0
        elsif args[0].starts_with?("-")
          target = "game"
          parse_args = args
        else
          target = args[0]
          parse_args = args[1..]
        end

        output_file : String? = nil
        target_dir : String? = nil
        project_path : String? = nil
        name : String? = nil
        platform_arg : String? = nil
        version_arg : String? = nil
        arch_arg : String? = nil
        release = false
        force = false
        embed_pck = false
        portable = false
        bundle_binaries = false
        skip_tests = false
        skip_perf = false
        skip_benchmarks = false
        without_benchmarks = false
        debug_diagnostics = false
        web_threads = false
        web_monolithic = false
        web_fibers : Bool? = nil
        web_browser_shims = true
        android_abi = "arm64-v8a"
        android_aab = false
        android_testing = false
        keystore_path : String? = nil
        keystore_user : String? = nil
        keystore_pass : String? = nil

        parser = OptionParser.new do |opts|
          opts.banner = "Usage: lapis package #{target} [options]"
          opts.on("-p PATH", "--project=PATH", "Project directory path or platform") { |p| project_path = p }
          opts.on("--platform=NAME", "Target platform name (windows, linux, macos, android, web)") { |pl| platform_arg = pl }
          opts.on("-n NAME", "--name=NAME", "Target name") { |n| name = n }
          opts.on("-t DIR", "--target-dir=DIR", "Target staging directory") { |t| target_dir = t }
          opts.on("-o PATH", "--output=PATH", "Explicit output archive path") { |o| output_file = o }
          opts.on("-v VER", "--version=VER", "Package version") { |v| version_arg = v }
          opts.on("-a ARCH", "--arch=ARCH", "Package architecture (amd64, arm64)") { |a| arch_arg = a }
          opts.on("--abi=ABIS", "Android ABI(s): arm64-v8a, x86_64, or all (default: arm64-v8a)") { |ab| android_abi = ab }
          opts.on("--aab", "Export Google Play Android App Bundle (.aab) via Gradle") { android_aab = true }
          opts.on("--testing", "Include Lapis::Test runner apparatus in Android APK") { android_testing = true }
          opts.on("--keystore=PATH", "Custom Android signing keystore path") { |kp| keystore_path = kp }
          opts.on("--keystore-user=ALIAS", "Custom Android keystore key alias") { |ku| keystore_user = ku }
          opts.on("--keystore-pass=PASS", "Custom Android keystore password") { |kw| keystore_pass = kw }
          opts.on("-r", "--release", "Compile/package with optimizations") { release = true }
          opts.on("-f", "--force", "Force compilation") { force = true }
          opts.on("--threads", "Enable SharedArrayBuffer pthreads for Web packaging") { web_threads = true }
          opts.on("--monolithic", "Link monolithic WebAssembly template via Godot SCons") { web_monolithic = true }
          opts.on("--fibers", "Force full Binaryen Asyncify fiber instrumentation for Web") { web_fibers = true }
          opts.on("--no-fibers", "Skip full Asyncify call-graph transform for Web") { web_fibers = false }
          opts.on("--no-browser-shims", "Skip injecting Lapis WebAudio/PointerLock/IDBFS shims into index.html") { web_browser_shims = false }
          opts.on("--debug", "Package game with diagnostic crash reporter and portable radare2 harness") { debug_diagnostics = true }
          opts.on("--diagnostics", "Alias for --debug") { debug_diagnostics = true }
          opts.on("--pck", "Package project into a standalone Godot PCK (.pck)") { target = "pck" }
          opts.on("--source", "Package portable project source archive (.zip)") { target = "source" }
          opts.on("--embed-pck", "Embed PCK data directly into the executable binary") { embed_pck = true }
          opts.on("--portable", "Package portable distribution with embedded PCK") { portable = true; embed_pck = true }
          opts.on("--bundle-binaries", "Include compiled binaries in archive") { bundle_binaries = true }
          opts.on("--without-benchmarks", "Exclude benchmark definitions from game build") { without_benchmarks = true }
          opts.on("--with-benchmarks", "Include benchmark definitions in game build") { without_benchmarks = false }
          opts.on("--skip-tests", "Skip tests in release") { skip_tests = true }
          opts.on("--skip-perf", "Skip perf in release") { skip_perf = true }
          opts.on("--skip-benchmarks", "Skip benchmarks in release") { skip_benchmarks = true }
          opts.on("--verbose", "Enable verbose logging") { Core::Logger.verbose = true }
          opts.on("-h", "--help", "Show help") { print_help; exit 0 }
        end

        parser.parse(parse_args)

        root = Core::Env::ROOT_DIR
        out_path = (of = output_file) ? Path.new(of).expand : nil
        td_path = (td = target_dir) ? Path.new(td).expand : nil

        plat = platform_arg || (project_path && ["windows", "linux", "macos", "android"].includes?(project_path.to_s.downcase) ? project_path.to_s.downcase : nil) || (Core::Env.windows? ? "windows" : (Core::Env.macos? ? "macos" : "linux"))

        case target
        when "template"
          final_out = out_path || (td_path ? td_path.join("template-project.zip") : nil)
          package_template(root, final_out, bundle_binaries)
        when "template-addon", "template_addon"
          final_out = out_path || (td_path ? td_path.join("template-addon-project.zip") : nil)
          package_template_addon(root, final_out, bundle_binaries)
        when "addon"
          proj_p = (pp = project_path) && !["windows", "linux", "macos", "android"].includes?(pp.downcase) ? Path.new(pp).expand : nil
          target_plat = platform_arg || (project_path && ["windows", "linux", "macos", "android"].includes?(project_path.to_s.downcase) ? project_path.to_s.downcase : nil)
          final_out = out_path || (td_path ? td_path.join(target_plat ? "godot-crystal-addon-#{target_plat}.zip" : "godot-crystal-addon.zip") : nil)
          package_addon(root, final_out, name: name, project_path: proj_p, platform: target_plat)
        when "lapis"
          default_archive = Core::Env.windows? ? "lapis-windows-x86_64.zip" : (Core::Env.macos? ? "lapis-macos.zip" : "lapis-linux-x86_64.tar.gz")
          final_out = out_path || (td_path ? td_path.join(default_archive) : nil)
          package_lapis(root, final_out, platform_name: plat, release: release)
        when "deb"
          unless Core::Env.linux?
            Core::Logger.error("Target 'deb' is only available on Linux (Debian/Ubuntu). Current platform: #{Core::Env.current_platform}.")
            return 1
          end
          pkg_version = version_arg || Lapis::VERSION
          pkg_arch = arch_arg || "amd64"
          final_out = out_path || (td_path ? td_path.join("lapis_#{pkg_version}_#{pkg_arch}.deb") : nil)
          package_deb(root, final_out, version: pkg_version, arch: pkg_arch.to_s)
        when "installer"
          curr = Path.new((project_path || ".").to_s).expand
          if File.exists?(curr.join("project.godot")) && curr != root
            package_project_installer(curr, name: name, version: version_arg, release: release, out_path: out_path, without_benchmarks: without_benchmarks)
          else
            if Core::Env.windows?
              pkg_version = version_arg || Lapis::VERSION
              final_out = out_path || (td_path ? td_path.join("lapis-setup-windows-x86_64.exe") : nil)
              package_windows_installer(root, final_out, version: pkg_version, release: release)
            elsif Core::Env.linux?
              pkg_version = version_arg || Lapis::VERSION
              pkg_arch = arch_arg || "amd64"
              final_out = out_path || (td_path ? td_path.join("lapis_#{pkg_version}_#{pkg_arch}.deb") : nil)
              package_deb(root, final_out, version: pkg_version, arch: pkg_arch.to_s)
            else
              Core::Logger.error("Installer packaging is only supported on Windows (.exe) and Linux (.deb). Current platform: #{Core::Env.current_platform}")
              1
            end
          end
        when "windows-installer", "windows_installer"
          unless Core::Env.windows?
            Core::Logger.error("Target 'windows-installer' is only available on Windows. Current platform: #{Core::Env.current_platform}.")
            return 1
          end
          pkg_version = version_arg || Lapis::VERSION
          final_out = out_path || (td_path ? td_path.join("lapis-setup-windows-x86_64.exe") : nil)
          package_windows_installer(root, final_out, version: pkg_version, release: release)
        when "examples"
          final_out = out_path || (td_path ? td_path.join("examples-#{plat}-x86_64.zip") : nil)
          package_examples(root, final_out)
        when "tests", "test"
          final_out = out_path || (td_path ? td_path.join("test-suite-#{plat}.zip") : nil)
          package_tests(root, final_out, platform_name: plat, release: release)
        when "perf", "performance"
          final_out = out_path || (td_path ? td_path.join("perf-#{plat}.zip") : nil)
          package_perf(root, final_out, platform_name: plat, release: release)
        when "benchmarks", "benchmark"
          final_out = out_path || (td_path ? td_path.join("benchmarks-#{plat}.zip") : nil)
          package_benchmarks(root, final_out, platform_name: plat, release: release)
        when "game"
          if platform_arg.try(&.downcase) == "web"
            proj_str = (pp = project_path) && !["windows", "linux", "macos", "android", "web"].includes?(pp.downcase) ? pp : "."
            proj = Path.new(proj_str).expand
            package_web(proj, name: name, release: release, target_dir: td_path, out_path: out_path, force_compile: force, threads: web_threads, monolithic: web_monolithic, fibers: web_fibers, without_benchmarks: without_benchmarks, browser_shims: web_browser_shims)
          elsif platform_arg.try(&.downcase) == "android"
            proj_str = (pp = project_path) && !["windows", "linux", "macos", "android", "web"].includes?(pp.downcase) ? pp : "."
            proj = Path.new(proj_str).expand
            package_android(proj, name: name, release: release, target_dir: td_path, out_path: out_path, force_compile: force, abi_arg: android_abi, aab: android_aab, include_testing: android_testing, without_benchmarks: without_benchmarks, keystore_path: keystore_path, keystore_user: keystore_user, keystore_pass: keystore_pass)
          else
            proj_str = (pp = project_path) && !["windows", "linux", "macos", "android"].includes?(pp.downcase) ? pp : "."
            proj = Path.new(proj_str).expand
            package_game(proj, name: name, release: release, target_dir: td_path, force_compile: force, embed_pck: embed_pck, portable: portable, without_benchmarks: without_benchmarks, debug_diagnostics: debug_diagnostics)
          end
        when "android", "apk", "aab"
          proj_str = (pp = project_path) && !["windows", "linux", "macos", "android", "web"].includes?(pp.downcase) ? pp : "."
          proj = Path.new(proj_str).expand
          package_android(proj, name: name, release: release, target_dir: td_path, out_path: out_path, force_compile: force, abi_arg: android_abi, aab: android_aab || target == "aab", include_testing: android_testing, without_benchmarks: without_benchmarks, keystore_path: keystore_path, keystore_user: keystore_user, keystore_pass: keystore_pass)
        when "web", "html5", "wasm"
          proj_str = (pp = project_path) && !["windows", "linux", "macos", "android", "web"].includes?(pp.downcase) ? pp : "."
          proj = Path.new(proj_str).expand
          package_web(proj, name: name, release: release, target_dir: td_path, out_path: out_path, force_compile: force, threads: web_threads, monolithic: web_monolithic, fibers: web_fibers, without_benchmarks: without_benchmarks, browser_shims: web_browser_shims)
        when "debug"
          proj_str = (pp = project_path) && !["windows", "linux", "macos", "android"].includes?(pp.downcase) ? pp : "."
          proj = Path.new(proj_str).expand
          package_game(proj, name: name, release: false, target_dir: td_path, force_compile: force, embed_pck: embed_pck, portable: portable, without_benchmarks: without_benchmarks, debug_diagnostics: true)
        when "pck"
          proj_str = (pp = project_path) && !["windows", "linux", "macos", "android"].includes?(pp.downcase) ? pp : "."
          proj = Path.new(proj_str).expand
          final_out = out_path || (td_path ? td_path.join("#{name || proj.basename}.pck") : nil)
          package_pck(proj, name: name, output_path: final_out)
        when "source", "src"
          proj_str = (pp = project_path) && !["windows", "linux", "macos", "android"].includes?(pp.downcase) ? pp : "."
          proj = Path.new(proj_str).expand
          package_source(proj, name: name, output_path: out_path, target_dir: td_path)
        when "portable"
          proj_str = (pp = project_path) && !["windows", "linux", "macos", "android"].includes?(pp.downcase) ? pp : "."
          proj = Path.new(proj_str).expand
          package_game(proj, name: name, release: release, target_dir: td_path, force_compile: force, embed_pck: true, portable: true, without_benchmarks: without_benchmarks)
        when "release", "all"
          out_dir = td_path || out_path || root.join("bin/release_dist")
          package_release(out_dir, release: release, skip_tests: skip_tests, skip_perf: skip_perf, skip_benchmarks: skip_benchmarks)
        else
          Core::Logger.error("Unknown packaging target: '#{target}'.")
          puts
          print_help
          1
        end
      end
    end
  end
end
