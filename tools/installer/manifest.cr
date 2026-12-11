require "json"
require "compress/zip"
require "file_utils"

module Lapis
  module Installer
    LPSI_MAGIC     = 0x4953504C_u32 # "LPSI" in little-endian ASCII
    FORMAT_VERSION =           1_u32
    FOOTER_SIZE    =             32

    struct ShortcutSpec
      include ::JSON::Serializable

      property name : String
      property target_rel : String
      property arguments : String = ""
      property working_dir_rel : String = ""
      property icon_rel : String = ""
      property description : String = ""
      property location : String = "start_menu" # "start_menu" | "desktop"

      def initialize(
        @name : String,
        @target_rel : String,
        @arguments : String = "",
        @working_dir_rel : String = "",
        @icon_rel : String = "",
        @description : String = "",
        @location : String = "start_menu",
      )
      end
    end

    struct CompanionTask
      include ::JSON::Serializable

      property id : String
      property title_missing : String
      property title_present : String
      property probe_kind : String
      property probe_arg : String = ""
      property default_when_missing : Bool = false

      def initialize(
        @id : String,
        @title_missing : String,
        @title_present : String,
        @probe_kind : String,
        @probe_arg : String = "",
        @default_when_missing : Bool = false,
      )
      end
    end

    class Manifest
      include ::JSON::Serializable

      property app_id : String
      property app_name : String
      property app_version : String
      property publisher : String = ""
      property publisher_url : String = ""
      property support_url : String = ""
      property updates_url : String = ""
      property default_dir_name : String
      property start_menu_group : String = ""
      property main_exe_rel : String? = nil
      property display_icon_rel : String? = nil
      property estimated_size_kb : UInt64 = 0_u64
      property file_count : Int32 = 0
      property add_to_path_rel : String? = nil
      property add_to_path_default : Bool = false
      property start_menu_default : Bool = true
      property desktop_shortcut_default : Bool = false
      property launch_after_install_default : Bool = false
      property shortcuts : Array(ShortcutSpec) = [] of ShortcutSpec
      property companion_tasks : Array(CompanionTask) = [] of CompanionTask
      property post_install_ps1_rel : String? = nil

      def initialize(
        @app_id : String,
        @app_name : String,
        @app_version : String,
        @default_dir_name : String,
        @publisher : String = "",
        @publisher_url : String = "",
        @support_url : String = "",
        @updates_url : String = "",
        @start_menu_group : String = "",
        @main_exe_rel : String? = nil,
        @display_icon_rel : String? = nil,
        @estimated_size_kb : UInt64 = 0_u64,
        @file_count : Int32 = 0,
        @add_to_path_rel : String? = nil,
        @add_to_path_default : Bool = false,
        @start_menu_default : Bool = true,
        @desktop_shortcut_default : Bool = false,
        @launch_after_install_default : Bool = false,
        @shortcuts : Array(ShortcutSpec) = [] of ShortcutSpec,
        @companion_tasks : Array(CompanionTask) = [] of CompanionTask,
        @post_install_ps1_rel : String? = nil,
      )
      end
    end

    struct UninstallReceipt
      include ::JSON::Serializable

      property app_id : String
      property app_name : String
      property app_version : String
      property install_dir : String
      property registry_hive : String # "HKCU" | "HKLM"
      property installed_files : Array(String) = [] of String
      property created_dirs : Array(String) = [] of String
      property shortcuts : Array(String) = [] of String
      property added_path_entry : String? = nil
      property start_menu_group_dir : String? = nil

      def initialize(
        @app_id : String,
        @app_name : String,
        @app_version : String,
        @install_dir : String,
        @registry_hive : String,
        @installed_files : Array(String) = [] of String,
        @created_dirs : Array(String) = [] of String,
        @shortcuts : Array(String) = [] of String,
        @added_path_entry : String? = nil,
        @start_menu_group_dir : String? = nil,
      )
      end
    end

    struct ElevatedResumeState
      include ::JSON::Serializable

      property install_dir : String
      property create_start_menu : Bool
      property create_desktop : Bool
      property add_to_path : Bool
      property selected_companion_ids : Array(String) = [] of String
      property silent : Bool = false

      def initialize(
        @install_dir : String,
        @create_start_menu : Bool,
        @create_desktop : Bool,
        @add_to_path : Bool,
        @selected_companion_ids : Array(String) = [] of String,
        @silent : Bool = false,
      )
      end
    end

    struct TrailerInfo
      getter zip_offset : UInt64
      getter zip_size : UInt64
      getter manifest_size : UInt64
      getter manifest : Manifest

      def initialize(@zip_offset : UInt64, @zip_size : UInt64, @manifest_size : UInt64, @manifest : Manifest)
      end
    end

    module Trailer
      def self.collect_files(stage_dir : Path) : Array(Tuple(String, Path, UInt64))
        entries = [] of Tuple(String, Path, UInt64)
        walk_dir(stage_dir, "", entries)
        entries.sort_by!(&.[0])
        entries
      end

      private def self.walk_dir(base : Path, prefix : String, acc : Array(Tuple(String, Path, UInt64))) : Nil
        return unless Dir.exists?(base)
        children = Dir.children(base).sort!
        children.each do |child|
          full = base.join(child)
          rel = prefix.empty? ? child : "#{prefix}/#{child}"
          if File.directory?(full)
            walk_dir(full, rel, acc)
          elsif File.file?(full)
            acc << {rel, full, File.size(full).to_u64}
          end
        end
      end

      def self.pack_installer(
        stub_path : Path | String,
        stage_dir : Path | String,
        manifest : Manifest,
        dest_exe : Path | String,
      ) : UInt64
        stub_p = Path.new(stub_path.to_s)
        stage_p = Path.new(stage_dir.to_s)
        dest_p = Path.new(dest_exe.to_s)

        raise "Installer stub executable not found: #{stub_p}" unless File.exists?(stub_p)
        raise "Installer stage directory not found: #{stage_p}" unless Dir.exists?(stage_p)

        files = collect_files(stage_p)
        total_uncompressed = 0_u64
        permanent_count = 0
        files.each do |rel, _full, sz|
          unless rel.starts_with?("_installer_temp/")
            total_uncompressed += sz
          end
          permanent_count += 1
        end

        manifest.estimated_size_kb = ((total_uncompressed + 1023_u64) // 1024_u64).clamp(1_u64, UInt64::MAX)
        manifest.file_count = permanent_count

        FileUtils.mkdir_p(dest_p.parent) unless Dir.exists?(dest_p.parent)
        tmp_dest = dest_p.parent.join("#{dest_p.basename}.tmp.#{Process.pid}")

        begin
          File.open(tmp_dest, "wb") do |out_io|
            File.open(stub_p, "rb") do |stub_io|
              IO.copy(stub_io, out_io)
            end

            zip_offset = out_io.pos.to_u64

            Compress::Zip::Writer.open(out_io, sync_close: false) do |zip|
              files.each do |rel, full, _sz|
                zip.add(rel) do |entry_io|
                  File.open(full, "rb") do |src_io|
                    IO.copy(src_io, entry_io)
                  end
                end
              end
            end

            out_io.flush
            zip_end = out_io.pos.to_u64
            zip_size = zip_end - zip_offset

            manifest_json = manifest.to_json
            manifest_bytes = manifest_json.to_slice
            out_io.write(manifest_bytes)
            manifest_size = manifest_bytes.size.to_u64

            out_io.write_bytes(zip_offset, IO::ByteFormat::LittleEndian)
            out_io.write_bytes(zip_size, IO::ByteFormat::LittleEndian)
            out_io.write_bytes(manifest_size, IO::ByteFormat::LittleEndian)
            out_io.write_bytes(FORMAT_VERSION, IO::ByteFormat::LittleEndian)
            out_io.write_bytes(LPSI_MAGIC, IO::ByteFormat::LittleEndian)
            out_io.flush
          end

          File.delete(dest_p) if File.exists?(dest_p)
          File.rename(tmp_dest, dest_p)
          File.size(dest_p).to_u64
        ensure
          File.delete(tmp_dest) if File.exists?(tmp_dest)
        end
      end

      def self.read_from_exe(exe_path : Path | String) : TrailerInfo?
        p = Path.new(exe_path.to_s)
        return nil unless File.exists?(p)
        file_size = File.size(p).to_u64
        return nil if file_size <= FOOTER_SIZE.to_u64

        File.open(p, "rb") do |io|
          io.seek((file_size - FOOTER_SIZE.to_u64).to_i64, IO::Seek::Set)
          zip_offset = io.read_bytes(UInt64, IO::ByteFormat::LittleEndian)
          zip_size = io.read_bytes(UInt64, IO::ByteFormat::LittleEndian)
          manifest_size = io.read_bytes(UInt64, IO::ByteFormat::LittleEndian)
          version = io.read_bytes(UInt32, IO::ByteFormat::LittleEndian)
          magic = io.read_bytes(UInt32, IO::ByteFormat::LittleEndian)

          return nil unless magic == LPSI_MAGIC && version == FORMAT_VERSION
          return nil if zip_offset == 0_u64 || manifest_size == 0_u64
          max_manifest_bytes = 16_u64 * 1024 * 1024
          return nil if manifest_size > max_manifest_bytes
          footer_pos = file_size - FOOTER_SIZE.to_u64
          return nil if zip_offset > footer_pos || zip_size > footer_pos - zip_offset
          return nil unless (zip_offset + zip_size + manifest_size) == footer_pos

          io.seek((zip_offset + zip_size).to_i64, IO::Seek::Set)
          manifest_buf = Bytes.new(manifest_size.to_i32)
          io.read_fully(manifest_buf)
          manifest = Manifest.from_json(String.new(manifest_buf))
          TrailerInfo.new(zip_offset, zip_size, manifest_size, manifest)
        end
      rescue
        nil
      end
    end
  end
end
