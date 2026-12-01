require "./manifest"
require "./win32_bindings"

{% if flag?(:win32) %}
  module Lapis::Installer::Engine
    DEFAULT_UNINSTALL_REG_PREFIX = "Software\\Microsoft\\Windows\\CurrentVersion\\Uninstall"
    HKLM_ENV_SUBKEY              = "SYSTEM\\CurrentControlSet\\Control\\Session Manager\\Environment"
    HKCU_ENV_SUBKEY              = "Environment"

    struct InstallOptions
      property install_dir : String
      property create_start_menu : Bool
      property create_desktop : Bool
      property add_to_path : Bool
      property selected_companion_ids : Array(String)
      property skip_deps : Bool
      property silent : Bool
      property force_user_scope : Bool
      property reg_prefix : String
      property no_shortcuts : Bool

      def initialize(
        @install_dir : String,
        @create_start_menu : Bool = true,
        @create_desktop : Bool = false,
        @add_to_path : Bool = false,
        @selected_companion_ids : Array(String) = [] of String,
        @skip_deps : Bool = false,
        @silent : Bool = false,
        @force_user_scope : Bool = false,
        @reg_prefix : String = DEFAULT_UNINSTALL_REG_PREFIX,
        @no_shortcuts : Bool = false,
      )
      end
    end

    def self.normalize_win_path(path : String) : String
      s = path.strip.gsub('/', '\\')
      while s.size > 3 && s.ends_with?('\\')
        s = s[0...-1]
      end
      s
    end

    def self.format_bytes(bytes : UInt64) : String
      mb = bytes.to_f / (1024.0 * 1024.0)
      if mb >= 1024.0
        sprintf("%.1f GB", mb / 1024.0)
      elsif mb >= 1.0
        sprintf("%.1f MB", mb)
      else
        sprintf("%llu KB", (bytes + 1023_u64) // 1024_u64)
      end
    end

    def self.find_existing_install_location(app_id : String, reg_prefix : String = DEFAULT_UNINSTALL_REG_PREFIX) : String?
      [app_id, "#{app_id}_is1"].each do |id_cand|
        subkey = "#{reg_prefix}\\#{id_cand}"
        if loc = Win32.reg_read_string(Win32::HKEY_CURRENT_USER, subkey, "InstallLocation")
          clean = normalize_win_path(loc)
          return clean unless clean.empty?
        end
        if loc = Win32.reg_read_string(Win32::HKEY_LOCAL_MACHINE, subkey, "InstallLocation")
          clean = normalize_win_path(loc)
          return clean unless clean.empty?
        end
      end
      nil
    end

    def self.fresh_default_install_dir(default_dir_name : String) : String
      local_app = Win32.known_folder(Win32::CSIDL_LOCAL_APPDATA) ||
                  ENV["LOCALAPPDATA"]?.presence ||
                  File.join(ENV["USERPROFILE"]?.presence || "C:\\Users\\Public", "AppData\\Local")
      normalize_win_path(File.join(local_app, "Programs", default_dir_name))
    end

    def self.resolve_default_install_dir(
      manifest : Manifest,
      cli_dir : String? = nil,
      reg_prefix : String = DEFAULT_UNINSTALL_REG_PREFIX,
    ) : String
      if (explicit = cli_dir.presence)
        return normalize_win_path(File.expand_path(explicit))
      end
      if existing = find_existing_install_location(manifest.app_id, reg_prefix)
        return existing
      end
      fresh_default_install_dir(manifest.default_dir_name)
    end

    def self.apply_folder_pick(picked_dir : String, manifest : Manifest) : String
      clean = normalize_win_path(picked_dir)
      return clean if clean.empty?

      base = File.basename(clean)
      return clean if base.compare(manifest.default_dir_name, case_insensitive: true) == 0
      return clean if File.exists?(File.join(clean, ".lapis_uninstall.json"))
      if main_rel = manifest.main_exe_rel.presence
        return clean if File.exists?(File.join(clean, main_rel))
      end
      normalize_win_path(File.join(clean, manifest.default_dir_name))
    end

    def self.system_wide_install?(install_dir : String, force_user_scope : Bool = false) : Bool
      return false if force_user_scope
      return false unless Win32.process_elevated?
      norm = normalize_win_path(install_dir).downcase
      if local_app = (Win32.known_folder(Win32::CSIDL_LOCAL_APPDATA) || ENV["LOCALAPPDATA"]?).presence
        return false if norm.starts_with?(normalize_win_path(local_app).downcase)
      end
      if user_prof = ENV["USERPROFILE"]?.presence
        return false if norm.starts_with?(normalize_win_path(user_prof).downcase)
      end
      true
    end

    def self.ensure_writable_install_dir(target_dir : String) : Bool
      norm = normalize_win_path(target_dir)
      return false if norm.empty?
      FileUtils.mkdir_p(norm)
      probe_file = File.join(norm, ".lapis_write_probe_#{Process.pid}")
      File.write(probe_file, "ok")
      File.delete(probe_file) if File.exists?(probe_file)
      true
    rescue
      false
    end

    def self.probe_companion_task(task : CompanionTask) : Bool
      case task.probe_kind
      when "msvc"
        probe_msvc_installed?
      when "exe_in_path"
        parts = task.probe_arg.split('|', 2)
        exe_name = parts[0]? || ""
        ver_arg = parts[1]? || "--version"
        return false if exe_name.empty?
        if exe_path = Process.find_executable(exe_name)
          Win32.run_hidden_process("\"#{exe_path}\" #{ver_arg}") == 0
        else
          false
        end
      when "crystal"
        if exe_path = Process.find_executable("crystal")
          Win32.run_hidden_process("\"#{exe_path}\" --version") == 0
        else
          false
        end
      when "crystalline"
        return true if Process.find_executable("crystalline")
        user_prof = ENV["USERPROFILE"]? || ""
        local_app = ENV["LOCALAPPDATA"]? || ""
        pf = ENV["ProgramFiles"]? || "C:\\Program Files"
        candidates = [
          File.join(local_app, "Programs", "Lapis", "bin", "crystalline.exe"),
          File.join(pf, "Lapis", "bin", "crystalline.exe"),
          "C:\\crystalline\\bin\\crystalline.exe",
          File.join(user_prof, "scoop", "shims", "crystalline.exe"),
        ]
        candidates.any? { |c| !c.empty? && File.exists?(c) }
      else
        false
      end
    rescue
      false
    end

    private def self.probe_msvc_installed? : Bool
      pf86 = ENV["ProgramFiles(x86)"]? || "C:\\Program Files (x86)"
      pf = ENV["ProgramFiles"]? || "C:\\Program Files"
      vswhere_cands = [
        File.join(pf86, "Microsoft Visual Studio", "Installer", "vswhere.exe"),
        File.join(pf, "Microsoft Visual Studio", "Installer", "vswhere.exe"),
      ]
      if vswhere = vswhere_cands.find { |c| File.exists?(c) }
        tmp_out = File.join(Dir.tempdir, "lapis_vswhere_#{Process.pid}.txt")
        begin
          rc = Win32.run_hidden_process("cmd.exe /c \"\"#{vswhere}\" -latest -products * -requires Microsoft.VisualStudio.Component.VC.Tools.x86.x64 -property installationPath > \"#{tmp_out}\" 2>&1\"")
          if rc == 0 && File.exists?(tmp_out) && !File.read(tmp_out).strip.empty?
            return true
          end
        ensure
          File.delete(tmp_out) if File.exists?(tmp_out)
        end
      end

      [
        "C:\\Program Files\\Microsoft Visual Studio\\2022\\BuildTools\\VC\\Tools\\MSVC",
        "C:\\Program Files\\Microsoft Visual Studio\\2022\\Community\\VC\\Tools\\MSVC",
        "C:\\Program Files\\Microsoft Visual Studio\\2022\\Professional\\VC\\Tools\\MSVC",
        "C:\\Program Files\\Microsoft Visual Studio\\2022\\Enterprise\\VC\\Tools\\MSVC",
        "C:\\Program Files (x86)\\Microsoft Visual Studio\\2022\\BuildTools\\VC\\Tools\\MSVC",
        "C:\\Program Files (x86)\\Microsoft Visual Studio\\2019\\BuildTools\\VC\\Tools\\MSVC",
      ].any? { |d| Dir.exists?(d) }
    end

    def self.add_to_env_path(prefer_hklm : Bool, raw_entry : String) : Tuple(Bool, String)
      entry = normalize_win_path(raw_entry)
      return {false, "HKCU"} if entry.empty?

      if prefer_hklm
        existing = Win32.reg_read_string(Win32::HKEY_LOCAL_MACHINE, HKLM_ENV_SUBKEY, "Path") || ""
        segments = existing.split(';').map(&.strip).reject(&.empty?)
        if segments.any? { |s| normalize_win_path(s).compare(entry, case_insensitive: true) == 0 }
          return {false, "HKLM"}
        end
        updated = (segments + [entry]).join(";")
        if Win32.reg_write_string(Win32::HKEY_LOCAL_MACHINE, HKLM_ENV_SUBKEY, "Path", updated, expandable: true)
          Win32.broadcast_env_change
          return {true, "HKLM"}
        end
      end

      existing_cu = Win32.reg_read_string(Win32::HKEY_CURRENT_USER, HKCU_ENV_SUBKEY, "Path") || ""
      segments_cu = existing_cu.split(';').map(&.strip).reject(&.empty?)
      if segments_cu.any? { |s| normalize_win_path(s).compare(entry, case_insensitive: true) == 0 }
        return {false, "HKCU"}
      end
      updated_cu = (segments_cu + [entry]).join(";")
      if Win32.reg_write_string(Win32::HKEY_CURRENT_USER, HKCU_ENV_SUBKEY, "Path", updated_cu, expandable: true)
        Win32.broadcast_env_change
        return {true, "HKCU"}
      end
      {false, "HKCU"}
    end

    def self.remove_from_env_path(hive_name : String, raw_entry : String) : Bool
      entry = normalize_win_path(raw_entry)
      return false if entry.empty?
      changed = false

      # Always clean HKCU if present
      if existing_cu = Win32.reg_read_string(Win32::HKEY_CURRENT_USER, HKCU_ENV_SUBKEY, "Path")
        segs = existing_cu.split(';').map(&.strip).reject(&.empty?)
        filtered = segs.reject { |s| normalize_win_path(s).compare(entry, case_insensitive: true) == 0 }
        if filtered.size != segs.size
          Win32.reg_write_string(Win32::HKEY_CURRENT_USER, HKCU_ENV_SUBKEY, "Path", filtered.join(";"), expandable: true)
          changed = true
        end
      end

      if hive_name == "HKLM" && Win32.process_elevated?
        if existing_lm = Win32.reg_read_string(Win32::HKEY_LOCAL_MACHINE, HKLM_ENV_SUBKEY, "Path")
          segs_lm = existing_lm.split(';').map(&.strip).reject(&.empty?)
          filtered_lm = segs_lm.reject { |s| normalize_win_path(s).compare(entry, case_insensitive: true) == 0 }
          if filtered_lm.size != segs_lm.size
            Win32.reg_write_string(Win32::HKEY_LOCAL_MACHINE, HKLM_ENV_SUBKEY, "Path", filtered_lm.join(";"), expandable: true)
            changed = true
          end
        end
      end

      Win32.broadcast_env_change if changed
      changed
    end

    private def self.expand_shortcut_placeholders(str : String, install_dir : String) : String
      return "" if str.empty?
      sys_root = ENV["SystemRoot"]? || "C:\\Windows"
      cmd_exe = File.join(sys_root, "System32", "cmd.exe")
      user_prof = ENV["USERPROFILE"]? || install_dir
      str
        .gsub("{install_dir}", install_dir)
        .gsub("{app}", install_dir)
        .gsub("{cmd}", cmd_exe)
        .gsub("{userprofile}", user_prof)
    end

    private def self.resolve_shortcut_path(rel_or_token : String, install_dir : String) : String
      return "" if rel_or_token.empty?
      expanded = expand_shortcut_placeholders(rel_or_token, install_dir)
      if expanded != rel_or_token || Path.new(expanded).absolute?
        normalize_win_path(expanded)
      else
        normalize_win_path(File.join(install_dir, expanded))
      end
    end

    def self.perform_install(
      self_exe : String,
      trailer : TrailerInfo,
      opts : InstallOptions,
      &on_progress : (Int32, Int32, String) -> Nil
    ) : UninstallReceipt
      manifest = trailer.manifest
      install_dir = normalize_win_path(opts.install_dir)
      sys_scope = system_wide_install?(install_dir, opts.force_user_scope)
      reg_hive_name = sys_scope ? "HKLM" : "HKCU"
      reg_hive = sys_scope ? Win32::HKEY_LOCAL_MACHINE : Win32::HKEY_CURRENT_USER

      created_dirs = [] of String
      installed_files = [] of String
      created_shortcuts = [] of String

      # Track newly created directories from install_dir downwards
      track_mkdir_p(install_dir, created_dirs)

      temp_work_dir = File.join(Dir.tempdir, "lapis_setup_work_#{Process.pid}")
      FileUtils.rm_rf(temp_work_dir) if Dir.exists?(temp_work_dir)
      FileUtils.mkdir_p(temp_work_dir)

      begin
        total_steps = (manifest.file_count > 0 ? manifest.file_count : 1) + 4
        current_step = 0

        on_progress.call(0, total_steps, "Preparing installation directory #{install_dir}...")

        # 1. Stream-extract DEFLATE ZIP payload from self_exe
        File.open(self_exe, "rb") do |exe_io|
          exe_io.seek(trailer.zip_offset.to_i64, IO::Seek::Set)
          sized_zip = IO::Sized.new(exe_io, read_size: trailer.zip_size)
          Compress::Zip::Reader.open(sized_zip, sync_close: false) do |zip|
            zip.each_entry do |entry|
              next if entry.dir?
              rel_norm = entry.filename.gsub('\\', '/').lstrip('/')
              next if rel_norm.empty? || rel_norm.includes?("..")

              current_step += 1
              if rel_norm.starts_with?("_installer_temp/")
                sub_rel = rel_norm.lchop("_installer_temp/")
                dst_tmp = File.join(temp_work_dir, sub_rel.gsub('/', '\\'))
                FileUtils.mkdir_p(File.dirname(dst_tmp))
                File.open(dst_tmp, "wb") { |out_f| IO.copy(entry.io, out_f) }
                on_progress.call(current_step, total_steps, "Staging setup helper #{File.basename(dst_tmp)}...")
              else
                dst_path = normalize_win_path(File.join(install_dir, rel_norm))
                track_mkdir_p(File.dirname(dst_path), created_dirs)
                write_file_replacing_if_needed(dst_path, entry.io)
                installed_files << dst_path
                on_progress.call(current_step, total_steps, "Extracting #{rel_norm}...")
              end
            end
          end
        end

        # 2. Slice clean PE stub [0, zip_offset) -> <InstallDir>\uninstall.exe
        current_step += 1
        uninstall_exe = normalize_win_path(File.join(install_dir, "uninstall.exe"))
        on_progress.call(current_step, total_steps, "Creating standalone uninstaller (uninstall.exe)...")
        File.open(self_exe, "rb") do |src_io|
          limited = IO::Sized.new(src_io, read_size: trailer.zip_offset)
          write_file_replacing_if_needed(uninstall_exe, limited)
        end

        # 3. Create Start Menu & Desktop .lnk shortcuts
        current_step += 1
        start_menu_group_dir : String? = nil
        unless opts.no_shortcuts
          on_progress.call(current_step, total_steps, "Creating Windows shortcuts...")
          if opts.create_start_menu
            programs_base = if sys_scope
                              Win32.known_folder(Win32::CSIDL_COMMON_PROGRAMS) || Win32.known_folder(Win32::CSIDL_PROGRAMS)
                            else
                              Win32.known_folder(Win32::CSIDL_PROGRAMS)
                            end
            if programs_base
              group_name = manifest.start_menu_group.presence || manifest.app_name
              group_dir = normalize_win_path(File.join(programs_base, group_name))
              FileUtils.mkdir_p(group_dir)
              start_menu_group_dir = group_dir

              sm_specs = manifest.shortcuts.select { |s| s.location == "start_menu" }
              if sm_specs.empty? && (main_rel = manifest.main_exe_rel.presence)
                sm_specs = [
                  ShortcutSpec.new(
                    name: manifest.app_name,
                    target_rel: main_rel,
                    working_dir_rel: "",
                    icon_rel: manifest.display_icon_rel || main_rel,
                    description: "Launch #{manifest.app_name}",
                    location: "start_menu"
                  ),
                ]
              end

              sm_specs.each do |spec|
                lnk = normalize_win_path(File.join(group_dir, "#{spec.name}.lnk"))
                target = resolve_shortcut_path(spec.target_rel, install_dir)
                args = expand_shortcut_placeholders(spec.arguments, install_dir)
                wdir = spec.working_dir_rel.empty? ? install_dir : resolve_shortcut_path(spec.working_dir_rel, install_dir)
                icon = spec.icon_rel.empty? ? "" : resolve_shortcut_path(spec.icon_rel, install_dir)
                if Win32.create_shortcut(lnk, target, args, wdir, icon, spec.description)
                  created_shortcuts << lnk
                end
              end

              uninst_lnk = normalize_win_path(File.join(group_dir, "Uninstall #{manifest.app_name}.lnk"))
              if Win32.create_shortcut(uninst_lnk, uninstall_exe, "", install_dir, uninstall_exe, "Uninstall #{manifest.app_name}")
                created_shortcuts << uninst_lnk
              end
            end
          end

          if opts.create_desktop
            desktop_base = if sys_scope
                             Win32.known_folder(Win32::CSIDL_COMMON_DESKTOPDIRECTORY) || Win32.known_folder(Win32::CSIDL_DESKTOPDIRECTORY)
                           else
                             Win32.known_folder(Win32::CSIDL_DESKTOPDIRECTORY)
                           end
            if desktop_base
              desk_specs = manifest.shortcuts.select { |s| s.location == "desktop" }
              if desk_specs.empty?
                if main_rel = manifest.main_exe_rel.presence
                  desk_specs = [
                    ShortcutSpec.new(
                      name: manifest.app_name,
                      target_rel: main_rel,
                      working_dir_rel: "",
                      icon_rel: manifest.display_icon_rel || main_rel,
                      description: "Launch #{manifest.app_name}",
                      location: "desktop"
                    ),
                  ]
                elsif sm_first = manifest.shortcuts.first?
                  desk_specs = [
                    ShortcutSpec.new(
                      name: sm_first.name,
                      target_rel: sm_first.target_rel,
                      arguments: sm_first.arguments,
                      working_dir_rel: sm_first.working_dir_rel,
                      icon_rel: sm_first.icon_rel,
                      description: sm_first.description,
                      location: "desktop"
                    ),
                  ]
                end
              end

              desk_specs.each do |spec|
                lnk = normalize_win_path(File.join(desktop_base, "#{spec.name}.lnk"))
                target = resolve_shortcut_path(spec.target_rel, install_dir)
                args = expand_shortcut_placeholders(spec.arguments, install_dir)
                wdir = spec.working_dir_rel.empty? ? install_dir : resolve_shortcut_path(spec.working_dir_rel, install_dir)
                icon = spec.icon_rel.empty? ? "" : resolve_shortcut_path(spec.icon_rel, install_dir)
                if Win32.create_shortcut(lnk, target, args, wdir, icon, spec.description)
                  created_shortcuts << lnk
                end
              end
            end
          end
        end

        # 4. Update PATH if requested
        added_path_entry : String? = nil
        if opts.add_to_path && (path_rel = manifest.add_to_path_rel.presence)
          path_dir = (path_rel == ".") ? install_dir : normalize_win_path(File.join(install_dir, path_rel))
          added, _used_hive = add_to_env_path(sys_scope, path_dir)
          added_path_entry = path_dir if added
        end

        # 5. Write UninstallReceipt & Register with Windows Installed Apps (Uninstall\<AppId>)
        current_step += 1
        on_progress.call(current_step, total_steps, "Registering #{manifest.app_name} with Windows...")
        receipt = UninstallReceipt.new(
          app_id: manifest.app_id,
          app_name: manifest.app_name,
          app_version: manifest.app_version,
          install_dir: install_dir,
          registry_hive: reg_hive_name,
          installed_files: installed_files.uniq,
          created_dirs: created_dirs.uniq,
          shortcuts: created_shortcuts.uniq,
          added_path_entry: added_path_entry,
          start_menu_group_dir: start_menu_group_dir
        )

        receipt_path = File.join(install_dir, ".lapis_uninstall.json")
        File.write(receipt_path, receipt.to_pretty_json)

        reg_subkey = "#{opts.reg_prefix}\\#{manifest.app_id}"
        icon_target = if icon_rel = manifest.display_icon_rel.presence
                        "#{normalize_win_path(File.join(install_dir, icon_rel))},0"
                      else
                        "#{uninstall_exe},0"
                      end

        Win32.reg_write_string(reg_hive, reg_subkey, "DisplayName", manifest.app_name)
        Win32.reg_write_string(reg_hive, reg_subkey, "DisplayVersion", manifest.app_version)
        Win32.reg_write_string(reg_hive, reg_subkey, "Publisher", manifest.publisher.presence || manifest.app_name)
        Win32.reg_write_string(reg_hive, reg_subkey, "InstallLocation", install_dir)
        Win32.reg_write_string(reg_hive, reg_subkey, "InstallDate", Time.local.to_s("%Y%m%d"))
        Win32.reg_write_string(reg_hive, reg_subkey, "DisplayIcon", icon_target)
        Win32.reg_write_string(reg_hive, reg_subkey, "UninstallString", "\"#{uninstall_exe}\"")
        Win32.reg_write_string(reg_hive, reg_subkey, "QuietUninstallString", "\"#{uninstall_exe}\" --silent")
        Win32.reg_write_string(reg_hive, reg_subkey, "URLInfoAbout", manifest.publisher_url) unless manifest.publisher_url.empty?
        Win32.reg_write_string(reg_hive, reg_subkey, "HelpLink", manifest.support_url) unless manifest.support_url.empty?
        Win32.reg_write_string(reg_hive, reg_subkey, "URLUpdateInfo", manifest.updates_url) unless manifest.updates_url.empty?
        Win32.reg_write_dword(reg_hive, reg_subkey, "EstimatedSize", manifest.estimated_size_kb.clamp(1_u64, UInt32::MAX.to_u64).to_u32)
        Win32.reg_write_dword(reg_hive, reg_subkey, "NoModify", 1_u32)
        Win32.reg_write_dword(reg_hive, reg_subkey, "NoRepair", 1_u32)

        # Clean up legacy Inno Setup registry entry if upgrading in-place from an older Lapis version
        legacy_subkey = "#{opts.reg_prefix}\\#{manifest.app_id}_is1"
        if old_loc = Win32.reg_read_string(reg_hive, legacy_subkey, "InstallLocation")
          if normalize_win_path(old_loc).compare(install_dir, case_insensitive: true) == 0
            Win32.reg_delete_tree(reg_hive, legacy_subkey)
          end
        end

        # 6. Execute selected companion tasks (if any and not --skip-deps)
        if !opts.skip_deps && !opts.selected_companion_ids.empty? && (ps_rel = manifest.post_install_ps1_rel.presence)
          ps_sub = ps_rel.lchop("_installer_temp/").gsub('/', '\\')
          ps_script = File.join(temp_work_dir, ps_sub)
          if File.exists?(ps_script)
            on_progress.call(total_steps - 1, total_steps, "Installing selected companion tools (#{opts.selected_companion_ids.join(", ")})...")
            sys_root = ENV["SystemRoot"]? || "C:\\Windows"
            ps_exe = File.join(sys_root, "System32", "WindowsPowerShell", "v1.0", "powershell.exe")
            ps_exe = "powershell.exe" unless File.exists?(ps_exe)
            log_path = File.join(install_dir, "install_deps.log")
            bin_dir = File.join(install_dir, "bin")
            extra_crystal = opts.selected_companion_ids.includes?("crystal") ? " -ConfigureCrystalEnv" : ""
            cmd = "\"#{ps_exe}\" -NoProfile -ExecutionPolicy Bypass -File \"#{ps_script}\" -Tools \"#{opts.selected_companion_ids.join(",")}\" -InstallBinDir \"#{bin_dir}\" -LogPath \"#{log_path}\" -Silent#{extra_crystal}"
            Win32.run_hidden_process(cmd, install_dir, wait: true)
          end
        end

        on_progress.call(total_steps, total_steps, "Installation complete!")
        receipt
      ensure
        FileUtils.rm_rf(temp_work_dir) if Dir.exists?(temp_work_dir)
      end
    end

    def self.perform_uninstall(
      self_exe : String,
      receipt : UninstallReceipt,
      reg_prefix : String = DEFAULT_UNINSTALL_REG_PREFIX,
      schedule_self_delete : Bool = true,
      &on_progress : (Int32, Int32, String) -> Nil
    ) : Nil
      install_dir = normalize_win_path(receipt.install_dir)
      total = receipt.installed_files.size + receipt.shortcuts.size + 4
      step = 0

      # 1. Remove installed files
      receipt.installed_files.each do |file_path|
        step += 1
        on_progress.call(step, total, "Removing #{File.basename(file_path)}...")
        delete_file_quietly(file_path)
      end
      delete_file_quietly(File.join(install_dir, "install_deps.log"))

      # 2. Remove shortcuts & empty Start Menu group folder
      receipt.shortcuts.each do |lnk|
        step += 1
        on_progress.call(step, total, "Removing shortcut #{File.basename(lnk)}...")
        delete_file_quietly(lnk)
      end
      if (sm_dir = receipt.start_menu_group_dir.presence) && Dir.exists?(sm_dir)
        begin
          Dir.delete(sm_dir) if Dir.empty?(sm_dir)
        rescue
        end
      end

      # 3. Clean PATH entry if added during install
      step += 1
      if path_entry = receipt.added_path_entry.presence
        on_progress.call(step, total, "Removing #{receipt.app_name} from PATH...")
        remove_from_env_path(receipt.registry_hive, path_entry)
      end

      # 4. Remove Windows Uninstall registry key
      step += 1
      on_progress.call(step, total, "Unregistering #{receipt.app_name} from Windows...")
      hive = receipt.registry_hive == "HKLM" ? Win32::HKEY_LOCAL_MACHINE : Win32::HKEY_CURRENT_USER
      Win32.reg_delete_tree(hive, "#{reg_prefix}\\#{receipt.app_id}")
      # Also ensure HKCU is cleaned if present
      Win32.reg_delete_tree(Win32::HKEY_CURRENT_USER, "#{reg_prefix}\\#{receipt.app_id}")

      # 5. Remove empty created subdirectories deepest-first (excluding install_dir until self-delete)
      step += 1
      on_progress.call(step, total, "Cleaning up directories...")
      sorted_dirs = receipt.created_dirs
        .map { |d| normalize_win_path(d) }
        .uniq
        .sort_by { |d| -d.size }
      sorted_dirs.each do |dir|
        next if dir.compare(install_dir, case_insensitive: true) == 0
        begin
          Dir.delete(dir) if Dir.exists?(dir) && Dir.empty?(dir)
        rescue
        end
      end

      receipt_file = normalize_win_path(File.join(install_dir, ".lapis_uninstall.json"))
      uninstall_exe = normalize_win_path(File.join(install_dir, "uninstall.exe"))
      norm_self = normalize_win_path(self_exe)

      # If invoked from outside install_dir (e.g. setup.exe --uninstall --dir <dir>), we can delete everything synchronously!
      if norm_self.compare(uninstall_exe, case_insensitive: true) != 0
        delete_file_quietly(receipt_file)
        delete_file_quietly(uninstall_exe)
        begin
          Dir.delete(install_dir) if Dir.exists?(install_dir) && Dir.empty?(install_dir)
        rescue
        end
      elsif schedule_self_delete
        delete_file_quietly(receipt_file)
        sys_root = ENV["SystemRoot"]? || "C:\\Windows"
        cmd_exe = File.join(sys_root, "System32", "cmd.exe")
        cleanup_cmd = "\"#{cmd_exe}\" /c ping 127.0.0.1 -n 2 > nul & del /f /q \"#{receipt_file}\" \"#{uninstall_exe}\" > nul 2>&1 & rmdir \"#{install_dir}\" > nul 2>&1"
        Win32.run_hidden_process(cleanup_cmd, Dir.tempdir, wait: false)
      end

      on_progress.call(total, total, "Uninstallation complete!")
    end

    private def self.track_mkdir_p(dir : String, created : Array(String)) : Nil
      norm = normalize_win_path(dir)
      return if norm.empty? || Dir.exists?(norm)
      parent = File.dirname(norm)
      if parent != norm && !Dir.exists?(parent)
        track_mkdir_p(parent, created)
      end
      unless Dir.exists?(norm)
        Dir.mkdir(norm)
        created << norm
      end
    end

    private def self.write_file_replacing_if_needed(dst_path : String, src_io : IO) : Nil
      if File.exists?(dst_path)
        begin
          File.delete(dst_path)
        rescue
          # Running binary might be locked; rename aside to .old.<pid> so overwrite succeeds!
          old_bak = "#{dst_path}.old.#{Process.pid}"
          File.delete(old_bak) rescue nil
          File.rename(dst_path, old_bak) rescue nil
        end
      end
      File.open(dst_path, "wb") do |out_f|
        IO.copy(src_io, out_f)
      end
    end

    private def self.delete_file_quietly(path : String) : Nil
      File.delete(path) if File.exists?(path)
    rescue
    end
  end
{% end %}
