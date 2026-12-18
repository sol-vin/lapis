require "./manifest"
require "./win32_bindings"
require "./engine"

{% if flag?(:win32) %}
  # Under /SUBSYSTEM:WINDOWS (double-clicked in Explorer via ShellExecuteExW or spawned without pipes),
  # Win32 GetStdHandle returns NULL (0) or an HMONITOR handle. Crystal's default win32
  # FileDescriptor.from_stdio wraps handle 0 directly (raising IO::Error in GetFileType(NULL)),
  # while IO::FileDescriptor.new(closed: true) calls UInt64.new(-1) on Windows (raising OverflowError).
  # Normalizing non-file handles to INVALID_HANDLE_VALUE yields a clean closed IO::FileDescriptor.
  module Crystal::System::FileDescriptor
    def self.from_stdio(fd)
      handle = case fd
               when 0 then LibC.GetStdHandle(LibC::STD_INPUT_HANDLE)
               when 1 then LibC.GetStdHandle(LibC::STD_OUTPUT_HANDLE)
               when 2 then LibC.GetStdHandle(LibC::STD_ERROR_HANDLE)
               else        LibC::INVALID_HANDLE_VALUE
               end

      if handle.null? || handle == LibC::INVALID_HANDLE_VALUE || LibC.GetFileType(handle) == LibC::FILE_TYPE_UNKNOWN
        return IO::FileDescriptor.new(handle: LibC::INVALID_HANDLE_VALUE.address, close_on_finalize: false, blocking: true)
      end

      console_handle = false
      old_mode = uninitialized LibC::DWORD
      if LibC.GetConsoleMode(handle, pointerof(old_mode)) != 0
        console_handle = true
        if fd == 1 || fd == 2
          if LibC.SetConsoleMode(handle, old_mode | LibC::ENABLE_VIRTUAL_TERMINAL_PROCESSING) != 0
            at_exit { LibC.SetConsoleMode(handle, old_mode) }
          end
        end
      end

      io = IO::FileDescriptor.new(handle: handle.address, close_on_finalize: false, blocking: true)
      if console_handle
        io.sync = true
      else
        io.flush_on_newline = true
      end
      io
    rescue
      IO::FileDescriptor.new(handle: LibC::INVALID_HANDLE_VALUE.address, close_on_finalize: false, blocking: true)
    end
  end

  @[Link(ldflags: "/SUBSYSTEM:WINDOWS /ENTRY:wmainCRTStartup \"#{__DIR__}\\..\\..\\rsrc\\windows\\installer_manifest.res\"")]
  lib LibWin32Installer
  end

  module Lapis::Installer
    struct CliArgs
      property silent : Bool = false
      property uninstall : Bool = false
      property dir : String? = nil
      property no_path : Bool = false
      property skip_deps : Bool = false
      property desktop_shortcut : Bool? = nil
      property start_menu_shortcut : Bool? = nil
      property force_user_scope : Bool = false
      property no_shortcuts : Bool = false
      property reg_prefix : String = Engine::DEFAULT_UNINSTALL_REG_PREFIX
      property elevated_resume_file : String? = nil

      def self.parse(argv : Array(String)) : CliArgs
        res = CliArgs.new
        i = 0
        while i < argv.size
          arg = argv[i]
          upper = arg.upcase
          case
          when arg == "--silent" || arg == "-s" || arg == "-q" || upper == "/SILENT" || upper == "/VERYSILENT" || upper == "/S" || upper == "/Q"
            res.silent = true
          when arg == "--uninstall" || upper == "/UNINSTALL"
            res.uninstall = true
          when arg == "--no-path" || upper == "/NOPATH"
            res.no_path = true
          when arg == "--skip-deps" || upper == "/SKIPDEPS=1" || upper == "/SKIPDEPS"
            res.skip_deps = true
          when arg == "--desktop-shortcut"
            res.desktop_shortcut = true
          when arg == "--no-desktop-shortcut"
            res.desktop_shortcut = false
          when arg == "--no-shortcuts"
            res.no_shortcuts = true
            res.start_menu_shortcut = false
            res.desktop_shortcut = false
          when arg == "--user-scope"
            res.force_user_scope = true
          when arg == "--dir" || arg == "-d"
            if i + 1 < argv.size
              i += 1
              res.dir = argv[i]
            end
          when arg.starts_with?("--dir=")
            res.dir = arg.lchop("--dir=").strip('"')
          when upper.starts_with?("/DIR=")
            res.dir = arg[5..].strip('"')
          when arg == "--reg-prefix"
            if i + 1 < argv.size
              i += 1
              res.reg_prefix = argv[i]
            end
          when arg.starts_with?("--reg-prefix=")
            res.reg_prefix = arg.lchop("--reg-prefix=")
          when arg == "--elevated-resume"
            if i + 1 < argv.size
              i += 1
              res.elevated_resume_file = argv[i]
            end
          when arg.starts_with?("--elevated-resume=")
            res.elevated_resume_file = arg.lchop("--elevated-resume=").strip('"')
          when upper == "/SUPPRESSMSGBOXES" || upper == "/NORESTART" || upper == "/SP-"
            # Accepted for backwards compatibility with automated scripts
          end
          i += 1
        end
        res
      end
    end

    class WizardApp
      # Control IDs
      ID_EDIT_DIR       = 1001
      ID_BTN_BROWSE     = 1002
      ID_CHK_STARTMENU  = 1003
      ID_CHK_DESKTOP    = 1004
      ID_CHK_PATH       = 1005
      ID_CHK_LAUNCH     = 1006
      ID_BTN_ACTION     = 1010
      ID_BTN_CANCEL     = 1011
      ID_COMPANION_BASE = 1100

      @@instance : WizardApp? = nil

      def self.instance : WizardApp?
        @@instance
      end

      getter hwnd : LibWin32Installer::HWND = LibWin32Installer::HWND.null
      @hinst : LibWin32Installer::HINSTANCE
      @dpi : Int32 = 96
      @uninstall_mode : Bool
      @self_exe : String
      @cli : CliArgs
      @trailer : TrailerInfo?
      @receipt : UninstallReceipt?
      @resume_state : ElevatedResumeState?

      # GDI resources
      @font_title : LibWin32Installer::HFONT = LibWin32Installer::HFONT.null
      @font_sub : LibWin32Installer::HFONT = LibWin32Installer::HFONT.null
      @font_section : LibWin32Installer::HFONT = LibWin32Installer::HFONT.null
      @font_body : LibWin32Installer::HFONT = LibWin32Installer::HFONT.null
      @brush_header : LibWin32Installer::HBRUSH = LibWin32Installer::HBRUSH.null
      @brush_accent : LibWin32Installer::HBRUSH = LibWin32Installer::HBRUSH.null
      @brush_body : LibWin32Installer::HBRUSH = LibWin32Installer::HBRUSH.null
      @brush_divider : LibWin32Installer::HBRUSH = LibWin32Installer::HBRUSH.null
      @icon_large : LibWin32Installer::HICON = LibWin32Installer::HICON.null
      @icon_small : LibWin32Installer::HICON = LibWin32Installer::HICON.null
      @icon_banner : LibWin32Installer::HICON = LibWin32Installer::HICON.null

      # Step 1 controls
      @lbl_intro : LibWin32Installer::HWND = LibWin32Installer::HWND.null
      @lbl_dir : LibWin32Installer::HWND = LibWin32Installer::HWND.null
      @edit_dir : LibWin32Installer::HWND = LibWin32Installer::HWND.null
      @btn_browse : LibWin32Installer::HWND = LibWin32Installer::HWND.null
      @lbl_space : LibWin32Installer::HWND = LibWin32Installer::HWND.null
      @lbl_opts : LibWin32Installer::HWND = LibWin32Installer::HWND.null
      @chk_start_menu : LibWin32Installer::HWND = LibWin32Installer::HWND.null
      @chk_desktop : LibWin32Installer::HWND = LibWin32Installer::HWND.null
      @chk_path : LibWin32Installer::HWND = LibWin32Installer::HWND.null
      @lbl_companions : LibWin32Installer::HWND = LibWin32Installer::HWND.null
      @companion_checks = [] of Tuple(CompanionTask, LibWin32Installer::HWND)

      # Step 2 (Progress) controls
      @lbl_prog_heading : LibWin32Installer::HWND = LibWin32Installer::HWND.null
      @lbl_prog_detail : LibWin32Installer::HWND = LibWin32Installer::HWND.null
      @progress_bar : LibWin32Installer::HWND = LibWin32Installer::HWND.null
      @edit_log : LibWin32Installer::HWND = LibWin32Installer::HWND.null

      # Step 3 (Finish) controls
      @lbl_finish_title : LibWin32Installer::HWND = LibWin32Installer::HWND.null
      @lbl_finish_body : LibWin32Installer::HWND = LibWin32Installer::HWND.null
      @chk_launch : LibWin32Installer::HWND = LibWin32Installer::HWND.null

      # Footer controls
      @btn_action : LibWin32Installer::HWND = LibWin32Installer::HWND.null
      @btn_cancel : LibWin32Installer::HWND = LibWin32Installer::HWND.null

      @step : Int32 = 1 # 1 = Config/Confirm, 2 = Working, 3 = Finished
      @busy : Bool = false
      @exit_code : Int32 = 0
      @final_install_dir : String = ""

      def initialize(
        @self_exe : String,
        @cli : CliArgs,
        @trailer : TrailerInfo?,
        @receipt : UninstallReceipt?,
        @uninstall_mode : Bool,
        @resume_state : ElevatedResumeState? = nil,
      )
        @hinst = LibWin32Installer.w32_GetModuleHandleW(nil)
        @@instance = self
      end

      private def sc(px : Int32) : Int32
        (px * @dpi + 48) // 96
      end

      private def app_title : String
        if @uninstall_mode
          name = @receipt.try(&.app_name) || "Application"
          "Uninstall #{name}"
        else
          name = @trailer.try(&.manifest.app_name) || "Lapis"
          "#{name} Setup"
        end
      end

      private def header_subtitle : String
        if @uninstall_mode
          ver = @receipt.try(&.app_version) || ""
          ver.empty? ? "Remove installed application and components" : "Version #{ver}  •  Remove installed components"
        else
          m = @trailer.not_nil!.manifest
          pub = m.publisher.presence
          pub ? "Version #{m.app_version}  •  #{pub}" : "Version #{m.app_version}"
        end
      end

      def run : Int32
        sys_dpi = LibWin32Installer.GetDpiForSystem
        @dpi = sys_dpi > 0 ? sys_dpi.to_i32 : 96

        init_gdi_resources

        cls_name = Win32.wstr("LapisNativeInstallerWndClass")
        wc = uninitialized LibWin32Installer::WNDCLASSEXW
        Pointer(UInt8).new(pointerof(wc).address).clear(sizeof(LibWin32Installer::WNDCLASSEXW))
        wc.cb_size = sizeof(LibWin32Installer::WNDCLASSEXW).to_u32
        wc.style = 0x0003_u32 # CS_HREDRAW | CS_VREDRAW
        wc.lpfn_wnd_proc = ->WizardApp.wnd_proc(LibWin32Installer::HWND, UInt32, LibWin32Installer::WPARAM, LibWin32Installer::LPARAM)
        wc.h_instance = @hinst
        # Load embedded multi-size Lapis icon ID 101 at DPI-matched sizes, falling back to IDI_APPLICATION (32512)
        cx_lg = LibWin32Installer.GetSystemMetrics(Win32::SM_CXICON)
        cy_lg = LibWin32Installer.GetSystemMetrics(Win32::SM_CYICON)
        cx_sm = LibWin32Installer.GetSystemMetrics(Win32::SM_CXSMICON)
        cy_sm = LibWin32Installer.GetSystemMetrics(Win32::SM_CYSMICON)
        @icon_large = LibWin32Installer.LoadImageW(@hinst, Pointer(UInt16).new(101_u64), Win32::IMAGE_ICON, cx_lg > 0 ? cx_lg : sc(32), cy_lg > 0 ? cy_lg : sc(32), 0_u32)
        @icon_small = LibWin32Installer.LoadImageW(@hinst, Pointer(UInt16).new(101_u64), Win32::IMAGE_ICON, cx_sm > 0 ? cx_sm : sc(16), cy_sm > 0 ? cy_sm : sc(16), 0_u32)
        @icon_banner = LibWin32Installer.LoadImageW(@hinst, Pointer(UInt16).new(101_u64), Win32::IMAGE_ICON, sc(44), sc(44), 0_u32)
        fallback_icon = LibWin32Installer.LoadIconW(@hinst, Pointer(UInt16).new(101_u64))
        fallback_icon = LibWin32Installer.LoadIconW(nil, Pointer(UInt16).new(32512_u64)) if fallback_icon.null?
        wc.h_icon = @icon_large.null? ? fallback_icon : @icon_large
        wc.h_icon_sm = @icon_small.null? ? wc.h_icon : @icon_small
        wc.h_cursor = LibWin32Installer.LoadCursorW(nil, Pointer(UInt16).new(32512_u64)) # IDC_ARROW
        wc.hbr_background = @brush_body
        wc.lpsz_class_name = cls_name.to_unsafe
        LibWin32Installer.RegisterClassExW(pointerof(wc))

        companion_count = @uninstall_mode ? 0 : (@trailer.try(&.manifest.companion_tasks.size) || 0)
        logical_w = 660
        logical_h = @uninstall_mode ? 340 : (companion_count > 0 ? 468 + companion_count * 24 : 420)
        win_w = sc(logical_w)
        win_h = sc(logical_h)
        scr_w = LibWin32Installer.GetSystemMetrics(0)
        scr_h = LibWin32Installer.GetSystemMetrics(1)
        pos_x = ((scr_w - win_w) // 2).clamp(0, 8192)
        pos_y = ((scr_h - win_h) // 2).clamp(0, 8192)

        w_title = Win32.wstr(app_title)
        style = Win32::WS_OVERLAPPED | Win32::WS_CAPTION | Win32::WS_SYSMENU | Win32::WS_MINIMIZEBOX
        @hwnd = LibWin32Installer.CreateWindowExW(
          0_u32,
          cls_name.to_unsafe,
          w_title.to_unsafe,
          style,
          pos_x,
          pos_y,
          win_w,
          win_h,
          nil,
          nil,
          @hinst,
          nil
        )
        return 1 if @hwnd.null?

        build_controls
        # Win32 ignores nCmdShow on the very first ShowWindow call if the parent launcher set
        # STARTF_USESHOWWINDOW in STARTUPINFO; calling SW_SHOWDEFAULT then SW_SHOWNORMAL guarantees visibility.
        LibWin32Installer.ShowWindow(@hwnd, Win32::SW_SHOWDEFAULT)
        LibWin32Installer.ShowWindow(@hwnd, Win32::SW_SHOWNORMAL)
        LibWin32Installer.SetForegroundWindow(@hwnd)
        LibWin32Installer.UpdateWindow(@hwnd)

        # If launched via --elevated-resume, jump straight into elevated installation!
        if resume = @resume_state
          apply_resume_state_and_start(resume)
        end

        msg = uninitialized LibWin32Installer::MSG
        while LibWin32Installer.GetMessageW(pointerof(msg), nil, 0_u32, 0_u32) > 0
          if LibWin32Installer.IsDialogMessageW(@hwnd, pointerof(msg)) == 0
            LibWin32Installer.TranslateMessage(pointerof(msg))
            LibWin32Installer.DispatchMessageW(pointerof(msg))
          end
        end

        cleanup_gdi_resources
        @exit_code
      end

      private def init_gdi_resources : Nil
        face_semibold = Win32.wstr("Segoe UI Semibold")
        face_regular = Win32.wstr("Segoe UI")
        @font_title = LibWin32Installer.CreateFontW(-sc(20), 0, 0, 0, 600, 0_u32, 0_u32, 0_u32, 1_u32, 0_u32, 0_u32, 5_u32, 0_u32, face_semibold.to_unsafe)
        @font_sub = LibWin32Installer.CreateFontW(-sc(12), 0, 0, 0, 400, 0_u32, 0_u32, 0_u32, 1_u32, 0_u32, 0_u32, 5_u32, 0_u32, face_regular.to_unsafe)
        @font_section = LibWin32Installer.CreateFontW(-sc(13), 0, 0, 0, 600, 0_u32, 0_u32, 0_u32, 1_u32, 0_u32, 0_u32, 5_u32, 0_u32, face_semibold.to_unsafe)
        @font_body = LibWin32Installer.CreateFontW(-sc(13), 0, 0, 0, 400, 0_u32, 0_u32, 0_u32, 1_u32, 0_u32, 0_u32, 5_u32, 0_u32, face_regular.to_unsafe)

        @brush_header = LibWin32Installer.CreateSolidBrush(Win32.rgb(18, 30, 54))
        @brush_accent = LibWin32Installer.CreateSolidBrush(Win32.rgb(56, 132, 255))
        @brush_body = LibWin32Installer.CreateSolidBrush(Win32.rgb(248, 250, 253))
        @brush_divider = LibWin32Installer.CreateSolidBrush(Win32.rgb(220, 226, 235))
      end

      private def cleanup_gdi_resources : Nil
        [@font_title, @font_sub, @font_section, @font_body].each do |f|
          LibWin32Installer.DeleteObject(f) unless f.null?
        end
        [@brush_header, @brush_accent, @brush_body, @brush_divider].each do |b|
          LibWin32Installer.DeleteObject(b) unless b.null?
        end
        [@icon_large, @icon_small, @icon_banner].each do |ic|
          LibWin32Installer.DestroyIcon(ic) unless ic.null?
        end
      end

      private def make_ctrl(
        cls : String,
        text : String,
        style : UInt32,
        x : Int32,
        y : Int32,
        w : Int32,
        h : Int32,
        id : Int32 = 0,
        ex_style : UInt32 = 0_u32,
        font : LibWin32Installer::HFONT? = nil,
      ) : LibWin32Installer::HWND
        display_text = cls == "BUTTON" ? text.gsub("&", "&&") : text
        w_cls = Win32.wstr(cls)
        w_txt = Win32.wstr(display_text)
        h_ctrl = LibWin32Installer.CreateWindowExW(
          ex_style,
          w_cls.to_unsafe,
          w_txt.to_unsafe,
          Win32::WS_CHILD | style,
          sc(x),
          sc(y),
          sc(w),
          sc(h),
          @hwnd,
          LibWin32Installer::HMENU.new(id.to_u64!),
          @hinst,
          nil
        )
        use_font = font || @font_body
        LibWin32Installer.SendMessageW(h_ctrl, Win32::WM_SETFONT, use_font.address, 1_i64) unless h_ctrl.null?
        h_ctrl
      end

      private def set_checked(ctrl : LibWin32Installer::HWND, checked : Bool) : Nil
        return if ctrl.null?
        LibWin32Installer.SendMessageW(ctrl, Win32::BM_SETCHECK, checked ? Win32::BST_CHECKED : Win32::BST_UNCHECKED, 0_i64)
      end

      private def checked?(ctrl : LibWin32Installer::HWND) : Bool
        return false if ctrl.null?
        LibWin32Installer.SendMessageW(ctrl, Win32::BM_GETCHECK, 0_u64, 0_i64) == Win32::BST_CHECKED.to_i64
      end

      private def ctrl_text(ctrl : LibWin32Installer::HWND) : String
        return "" if ctrl.null?
        len = LibWin32Installer.GetWindowTextLengthW(ctrl)
        return "" if len <= 0
        buf = Slice(UInt16).new(len + 2, 0_u16)
        LibWin32Installer.GetWindowTextW(ctrl, buf.to_unsafe, len + 1)
        Win32.from_wstr(buf.to_unsafe)
      end

      private def set_ctrl_text(ctrl : LibWin32Installer::HWND, text : String) : Nil
        return if ctrl.null?
        w = Win32.wstr(text)
        LibWin32Installer.SetWindowTextW(ctrl, w.to_unsafe)
      end

      private def show_ctrl(ctrl : LibWin32Installer::HWND, visible : Bool) : Nil
        return if ctrl.null?
        LibWin32Installer.ShowWindow(ctrl, visible ? Win32::SW_SHOW : Win32::SW_HIDE)
      end

      private def build_controls : Nil
        rc = uninitialized LibWin32Installer::RECT
        LibWin32Installer.GetClientRect(@hwnd, pointerof(rc))
        client_w_logical = ((rc.right - rc.left) * 96) // @dpi
        client_h_logical = ((rc.bottom - rc.top) * 96) // @dpi
        footer_y = client_h_logical - 44

        if @uninstall_mode
          rec = @receipt.not_nil!
          @lbl_intro = make_ctrl(
            "STATIC",
            "Click Uninstall to remove #{rec.app_name} (v#{rec.app_version}) and its shortcuts/registry entries from:\r\n\r\n#{rec.install_dir}",
            Win32::WS_VISIBLE | Win32::SS_LEFT,
            24, 92, client_w_logical - 48, 90
          )
        else
          m = @trailer.not_nil!.manifest
          preselected_dir = Engine.resolve_default_install_dir(m, @cli.dir, @cli.reg_prefix)

          @lbl_intro = make_ctrl(
            "STATIC",
            "Choose the destination folder and options for #{m.app_name}. Click Install to begin.",
            Win32::WS_VISIBLE | Win32::SS_LEFT,
            24, 86, client_w_logical - 48, 22
          )

          @lbl_dir = make_ctrl(
            "STATIC",
            "Destination Folder:",
            Win32::WS_VISIBLE | Win32::SS_LEFT,
            24, 114, 240, 20,
            font: @font_section
          )

          @edit_dir = make_ctrl(
            "EDIT",
            preselected_dir,
            Win32::WS_VISIBLE | Win32::WS_TABSTOP | Win32::ES_AUTOHSCROLL,
            24, 136, client_w_logical - 146, 26,
            id: ID_EDIT_DIR,
            ex_style: Win32::WS_EX_CLIENTEDGE
          )

          @btn_browse = make_ctrl(
            "BUTTON",
            "Browse...",
            Win32::WS_VISIBLE | Win32::WS_TABSTOP | Win32::BS_PUSHBUTTON,
            client_w_logical - 112, 135, 88, 28,
            id: ID_BTN_BROWSE
          )

          @lbl_space = make_ctrl(
            "STATIC",
            "",
            Win32::WS_VISIBLE | Win32::SS_LEFT,
            24, 168, client_w_logical - 48, 20
          )
          update_disk_space_label(preselected_dir)

          @lbl_opts = make_ctrl(
            "STATIC",
            "Installation Options:",
            Win32::WS_VISIBLE | Win32::SS_LEFT,
            24, 198, 260, 20,
            font: @font_section
          )

          opt_y = 222
          @chk_start_menu = make_ctrl(
            "BUTTON",
            "Create Start Menu shortcuts",
            Win32::WS_VISIBLE | Win32::WS_TABSTOP | Win32::BS_AUTOCHECKBOX,
            28, opt_y, client_w_logical - 56, 22,
            id: ID_CHK_STARTMENU
          )
          sm_init = @cli.start_menu_shortcut.nil? ? m.start_menu_default : @cli.start_menu_shortcut.not_nil!
          set_checked(@chk_start_menu, sm_init)
          opt_y += 25

          @chk_desktop = make_ctrl(
            "BUTTON",
            "Create a Desktop shortcut",
            Win32::WS_VISIBLE | Win32::WS_TABSTOP | Win32::BS_AUTOCHECKBOX,
            28, opt_y, client_w_logical - 56, 22,
            id: ID_CHK_DESKTOP
          )
          desk_init = @cli.desktop_shortcut.nil? ? m.desktop_shortcut_default : @cli.desktop_shortcut.not_nil!
          set_checked(@chk_desktop, desk_init)
          opt_y += 25

          if m.add_to_path_rel.presence
            @chk_path = make_ctrl(
              "BUTTON",
              "Add #{m.app_name} to PATH environment variable",
              Win32::WS_VISIBLE | Win32::WS_TABSTOP | Win32::BS_AUTOCHECKBOX,
              28, opt_y, client_w_logical - 56, 22,
              id: ID_CHK_PATH
            )
            set_checked(@chk_path, @cli.no_path ? false : m.add_to_path_default)
            opt_y += 28
          else
            opt_y += 6
          end

          if !m.companion_tasks.empty?
            @lbl_companions = make_ctrl(
              "STATIC",
              "Companion Development Tools (Optional):",
              Win32::WS_VISIBLE | Win32::SS_LEFT,
              24, opt_y, client_w_logical - 48, 20,
              font: @font_section
            )
            opt_y += 24
            m.companion_tasks.each_with_index do |task, idx|
              present = Engine.probe_companion_task(task)
              caption = present ? task.title_present : task.title_missing
              chk = make_ctrl(
                "BUTTON",
                caption,
                Win32::WS_VISIBLE | Win32::WS_TABSTOP | Win32::BS_AUTOCHECKBOX,
                28, opt_y, client_w_logical - 56, 22,
                id: ID_COMPANION_BASE + idx
              )
              default_chk = (!@cli.skip_deps) && (!present) && task.default_when_missing
              set_checked(chk, default_chk)
              @companion_checks << {task, chk}
              opt_y += 24
            end
          end
        end

        # Step 2 (Progress) controls — hidden initially
        prog_h = footer_y - 195
        @lbl_prog_heading = make_ctrl("STATIC", "", Win32::SS_LEFT, 24, 92, client_w_logical - 48, 22, font: @font_section)
        @lbl_prog_detail = make_ctrl("STATIC", "", Win32::SS_LEFT, 24, 118, client_w_logical - 48, 20)
        @progress_bar = make_ctrl("msctls_progress32", "", 0_u32, 24, 144, client_w_logical - 48, 22)
        LibWin32Installer.SendMessageW(@progress_bar, Win32::PBM_SETRANGE32, 0_u64, 1000_i64)
        @edit_log = make_ctrl(
          "EDIT",
          "",
          Win32::ES_MULTILINE | Win32::ES_READONLY | Win32::ES_AUTOVSCROLL | Win32::WS_VSCROLL,
          24, 176, client_w_logical - 48, prog_h.clamp(70, 320),
          ex_style: Win32::WS_EX_CLIENTEDGE
        )

        # Step 3 (Finish) controls — hidden initially
        @lbl_finish_title = make_ctrl("STATIC", "", Win32::SS_LEFT, 24, 96, client_w_logical - 48, 26, font: @font_section)
        @lbl_finish_body = make_ctrl("STATIC", "", Win32::SS_LEFT, 24, 130, client_w_logical - 48, 90)
        if !@uninstall_mode && (main_rel = @trailer.try(&.manifest.main_exe_rel).presence) && !main_rel.ends_with?("lapis.exe")
          m = @trailer.not_nil!.manifest
          @chk_launch = make_ctrl(
            "BUTTON",
            "Launch #{m.app_name} now",
            Win32::WS_TABSTOP | Win32::BS_AUTOCHECKBOX,
            28, 230, client_w_logical - 56, 24,
            id: ID_CHK_LAUNCH
          )
          set_checked(@chk_launch, m.launch_after_install_default)
        end

        # Footer buttons
        action_label = @uninstall_mode ? "Uninstall" : "Install"
        @btn_action = make_ctrl(
          "BUTTON",
          action_label,
          Win32::WS_VISIBLE | Win32::WS_TABSTOP | Win32::BS_DEFPUSHBUTTON,
          client_w_logical - 208, footer_y, 88, 30,
          id: ID_BTN_ACTION
        )
        @btn_cancel = make_ctrl(
          "BUTTON",
          "Cancel",
          Win32::WS_VISIBLE | Win32::WS_TABSTOP | Win32::BS_PUSHBUTTON,
          client_w_logical - 110, footer_y, 86, 30,
          id: ID_BTN_CANCEL
        )
      end

      private def update_disk_space_label(dir_text : String) : Nil
        return if @lbl_space.null? || @trailer.nil?
        req_bytes = @trailer.not_nil!.manifest.estimated_size_kb * 1024_u64
        req_str = Engine.format_bytes(req_bytes)
        if avail = Win32.free_disk_bytes(dir_text)
          avail_str = Engine.format_bytes(avail)
          set_ctrl_text(@lbl_space, "Space required: #{req_str}    •    Space available on drive: #{avail_str}")
        else
          set_ctrl_text(@lbl_space, "Space required: #{req_str}")
        end
      end

      private def append_log(line : String) : Nil
        return if @edit_log.null?
        len = LibWin32Installer.GetWindowTextLengthW(@edit_log)
        LibWin32Installer.SendMessageW(@edit_log, Win32::EM_SETSEL, len.to_u64!, len.to_i64!)
        w = Win32.wstr("#{line}\r\n")
        LibWin32Installer.SendMessageW(@edit_log, Win32::EM_REPLACESEL, 0_u64, w.to_unsafe.address.to_i64!)
        LibWin32Installer.SendMessageW(@edit_log, Win32::EM_SCROLLCARET, 0_u64, 0_i64)
      end

      private def pump_ui_messages : Nil
        msg = uninitialized LibWin32Installer::MSG
        while LibWin32Installer.PeekMessageW(pointerof(msg), nil, 0_u32, 0_u32, 1_u32) != 0
          if LibWin32Installer.IsDialogMessageW(@hwnd, pointerof(msg)) == 0
            LibWin32Installer.TranslateMessage(pointerof(msg))
            LibWin32Installer.DispatchMessageW(pointerof(msg))
          end
        end
      end

      private def switch_to_step2(heading : String) : Nil
        @step = 2
        @busy = true
        # Hide step 1 controls
        [
          @lbl_intro, @lbl_dir, @edit_dir, @btn_browse, @lbl_space,
          @lbl_opts, @chk_start_menu, @chk_desktop, @chk_path, @lbl_companions,
        ].each { |c| show_ctrl(c, false) }
        @companion_checks.each { |_, chk| show_ctrl(chk, false) }

        # Show step 2 controls
        set_ctrl_text(@lbl_prog_heading, heading)
        show_ctrl(@lbl_prog_heading, true)
        show_ctrl(@lbl_prog_detail, true)
        show_ctrl(@progress_bar, true)
        show_ctrl(@edit_log, true)

        LibWin32Installer.EnableWindow(@btn_action, 0)
        LibWin32Installer.EnableWindow(@btn_cancel, 0)
        LibWin32Installer.InvalidateRect(@hwnd, nil, 1)
        pump_ui_messages
      end

      private def switch_to_step3(title : String, body : String) : Nil
        @step = 3
        @busy = false
        show_ctrl(@lbl_prog_heading, false)
        show_ctrl(@lbl_prog_detail, false)
        show_ctrl(@progress_bar, false)
        show_ctrl(@edit_log, false)

        set_ctrl_text(@lbl_finish_title, title)
        set_ctrl_text(@lbl_finish_body, body)
        show_ctrl(@lbl_finish_title, true)
        show_ctrl(@lbl_finish_body, true)
        show_ctrl(@chk_launch, true) unless @chk_launch.null?

        set_ctrl_text(@btn_action, "Finish")
        LibWin32Installer.EnableWindow(@btn_action, 1)
        show_ctrl(@btn_cancel, false)
        LibWin32Installer.SetFocus(@btn_action)
        LibWin32Installer.InvalidateRect(@hwnd, nil, 1)
      end

      private def apply_resume_state_and_start(state : ElevatedResumeState) : Nil
        set_ctrl_text(@edit_dir, state.install_dir)
        set_checked(@chk_start_menu, state.create_start_menu)
        set_checked(@chk_desktop, state.create_desktop)
        set_checked(@chk_path, state.add_to_path)
        @companion_checks.each do |task, chk|
          set_checked(chk, state.selected_companion_ids.includes?(task.id))
        end
        execute_install_from_wizard
      end

      private def on_browse_clicked : Nil
        current = ctrl_text(@edit_dir)
        m = @trailer.not_nil!.manifest
        if picked = Win32.pick_folder_dialog(@hwnd, "Select Destination Folder for #{m.app_name}", current)
          resolved = Engine.apply_folder_pick(picked, m)
          set_ctrl_text(@edit_dir, resolved)
          update_disk_space_label(resolved)
        end
      end

      private def execute_install_from_wizard : Nil
        m = @trailer.not_nil!.manifest
        chosen_dir = Engine.normalize_win_path(ctrl_text(@edit_dir))
        if chosen_dir.empty? || chosen_dir.size < 4
          w_err = Win32.wstr("Please enter a valid installation folder path.")
          w_cap = Win32.wstr(app_title)
          LibWin32Installer.MessageBoxW(@hwnd, w_err.to_unsafe, w_cap.to_unsafe, Win32::MB_OK | Win32::MB_ICONWARNING)
          return
        end

        selected_companions = [] of String
        @companion_checks.each do |task, chk|
          selected_companions << task.id if checked?(chk)
        end

        # Probe write permission; if Access Denied & not elevated, request UAC elevation seamlessly!
        unless Engine.ensure_writable_install_dir(chosen_dir)
          if !Win32.process_elevated?
            state = ElevatedResumeState.new(
              install_dir: chosen_dir,
              create_start_menu: checked?(@chk_start_menu),
              create_desktop: checked?(@chk_desktop),
              add_to_path: checked?(@chk_path),
              selected_companion_ids: selected_companions,
              silent: false
            )
            state_path = File.join(Dir.tempdir, "lapis_elevate_#{Process.pid}.json")
            File.write(state_path, state.to_json)
            begin
              LibWin32Installer.ShowWindow(@hwnd, Win32::SW_HIDE)
              child_rc = Win32.run_elevated_and_wait(@self_exe, "--elevated-resume \"#{state_path}\"", @hwnd)
              if child_rc.nil?
                # User declined UAC prompt -> restore wizard so they can pick a per-user path!
                LibWin32Installer.ShowWindow(@hwnd, Win32::SW_SHOW)
                return
              else
                @exit_code = child_rc
                LibWin32Installer.DestroyWindow(@hwnd)
                return
              end
            ensure
              File.delete(state_path) if File.exists?(state_path)
            end
          else
            w_err = Win32.wstr("Cannot write to destination folder:\r\n#{chosen_dir}\r\n\r\nPlease choose another folder.")
            w_cap = Win32.wstr(app_title)
            LibWin32Installer.MessageBoxW(@hwnd, w_err.to_unsafe, w_cap.to_unsafe, Win32::MB_OK | Win32::MB_ICONERROR)
            return
          end
        end

        opts = Engine::InstallOptions.new(
          install_dir: chosen_dir,
          create_start_menu: checked?(@chk_start_menu),
          create_desktop: checked?(@chk_desktop),
          add_to_path: checked?(@chk_path),
          selected_companion_ids: selected_companions,
          skip_deps: @cli.skip_deps,
          silent: false,
          force_user_scope: @cli.force_user_scope,
          reg_prefix: @cli.reg_prefix,
          no_shortcuts: @cli.no_shortcuts
        )

        switch_to_step2("Installing #{m.app_name} v#{m.app_version}...")

        begin
          receipt = Engine.perform_install(@self_exe, @trailer.not_nil!, opts) do |cur, tot, status|
            pos = tot > 0 ? ((cur.to_i64 * 1000_i64) // tot.to_i64).clamp(0_i64, 1000_i64) : 0_i64
            LibWin32Installer.SendMessageW(@progress_bar, Win32::PBM_SETPOS, pos.to_u64, 0_i64)
            set_ctrl_text(@lbl_prog_detail, status)
            append_log(status)
            pump_ui_messages
          end
          @final_install_dir = receipt.install_dir
          switch_to_step3(
            "#{m.app_name} has been installed successfully!",
            "Installed location:\r\n#{receipt.install_dir}\r\n\r\nYou can manage or uninstall #{m.app_name} anytime from Windows Settings → Installed Apps."
          )
        rescue ex
          @busy = false
          @exit_code = 1
          w_err = Win32.wstr("Installation failed:\r\n#{ex.message}")
          w_cap = Win32.wstr(app_title)
          LibWin32Installer.MessageBoxW(@hwnd, w_err.to_unsafe, w_cap.to_unsafe, Win32::MB_OK | Win32::MB_ICONERROR)
          LibWin32Installer.DestroyWindow(@hwnd)
        end
      end

      private def execute_uninstall_from_wizard : Nil
        rec = @receipt.not_nil!
        if rec.registry_hive == "HKLM" && !Win32.process_elevated?
          LibWin32Installer.ShowWindow(@hwnd, Win32::SW_HIDE)
          child_rc = Win32.run_elevated_and_wait(@self_exe, "--uninstall --dir \"#{rec.install_dir}\"", @hwnd)
          if child_rc.nil?
            LibWin32Installer.ShowWindow(@hwnd, Win32::SW_SHOW)
            return
          else
            @exit_code = child_rc
            LibWin32Installer.DestroyWindow(@hwnd)
            return
          end
        end

        switch_to_step2("Uninstalling #{rec.app_name}...")
        begin
          Engine.perform_uninstall(@self_exe, rec, @cli.reg_prefix) do |cur, tot, status|
            pos = tot > 0 ? ((cur.to_i64 * 1000_i64) // tot.to_i64).clamp(0_i64, 1000_i64) : 0_i64
            LibWin32Installer.SendMessageW(@progress_bar, Win32::PBM_SETPOS, pos.to_u64, 0_i64)
            set_ctrl_text(@lbl_prog_detail, status)
            append_log(status)
            pump_ui_messages
          end
          switch_to_step3(
            "#{rec.app_name} was uninstalled.",
            "All installed files, shortcuts, and Windows registry entries for #{rec.app_name} have been removed."
          )
        rescue ex
          @busy = false
          @exit_code = 1
          w_err = Win32.wstr("Uninstall failed:\r\n#{ex.message}")
          w_cap = Win32.wstr(app_title)
          LibWin32Installer.MessageBoxW(@hwnd, w_err.to_unsafe, w_cap.to_unsafe, Win32::MB_OK | Win32::MB_ICONERROR)
          LibWin32Installer.DestroyWindow(@hwnd)
        end
      end

      private def on_finish_clicked : Nil
        if !@uninstall_mode && !@chk_launch.null? && checked?(@chk_launch) && !@final_install_dir.empty?
          if main_rel = @trailer.try(&.manifest.main_exe_rel).presence
            exe_to_launch = File.join(@final_install_dir, main_rel.gsub('/', '\\'))
            Win32.shell_open(exe_to_launch, @final_install_dir) if File.exists?(exe_to_launch)
          end
        end
        LibWin32Installer.DestroyWindow(@hwnd)
      end

      def handle_message(hwnd : LibWin32Installer::HWND, msg : UInt32, w_param : LibWin32Installer::WPARAM, l_param : LibWin32Installer::LPARAM) : LibWin32Installer::LRESULT
        case msg
        when Win32::WM_PAINT
          ps = uninitialized LibWin32Installer::PAINTSTRUCT
          hdc = LibWin32Installer.BeginPaint(hwnd, pointerof(ps))
          rc = uninitialized LibWin32Installer::RECT
          LibWin32Installer.GetClientRect(hwnd, pointerof(rc))

          # Top dark banner + 2px azure accent strip + bottom footer divider
          header_rc = LibWin32Installer::RECT.new(left: 0, top: 0, right: rc.right, bottom: sc(72))
          LibWin32Installer.FillRect(hdc, pointerof(header_rc), @brush_header)

          accent_rc = LibWin32Installer::RECT.new(left: 0, top: sc(72), right: rc.right, bottom: sc(75))
          LibWin32Installer.FillRect(hdc, pointerof(accent_rc), @brush_accent)

          div_y = rc.bottom - sc(56)
          div_rc = LibWin32Installer::RECT.new(left: sc(16), top: div_y, right: rc.right - sc(16), bottom: div_y + 1)
          LibWin32Installer.FillRect(hdc, pointerof(div_rc), @brush_divider)

          LibWin32Installer.SetBkMode(hdc, Win32::TRANSPARENT)

          text_left = sc(24)
          unless @icon_banner.null?
            icon_sz = sc(44)
            LibWin32Installer.DrawIconEx(hdc, sc(20), sc(14), @icon_banner, icon_sz, icon_sz, 0_u32, nil, Win32::DI_NORMAL)
            text_left = sc(76)
          end

          # Banner Title
          old_font = LibWin32Installer.SelectObject(hdc, @font_title)
          LibWin32Installer.SetTextColor(hdc, Win32.rgb(255, 255, 255))
          title_rc = LibWin32Installer::RECT.new(left: text_left, top: sc(14), right: rc.right - sc(24), bottom: sc(44))
          w_t = Win32.wstr(app_title)
          LibWin32Installer.DrawTextW(hdc, w_t.to_unsafe, -1, pointerof(title_rc), Win32::DT_LEFT | Win32::DT_SINGLELINE | Win32::DT_NOPREFIX)

          # Banner Subtitle
          LibWin32Installer.SelectObject(hdc, @font_sub)
          LibWin32Installer.SetTextColor(hdc, Win32.rgb(168, 198, 250))
          sub_rc = LibWin32Installer::RECT.new(left: text_left, top: sc(44), right: rc.right - sc(24), bottom: sc(66))
          w_s = Win32.wstr(header_subtitle)
          LibWin32Installer.DrawTextW(hdc, w_s.to_unsafe, -1, pointerof(sub_rc), Win32::DT_LEFT | Win32::DT_SINGLELINE | Win32::DT_NOPREFIX)

          LibWin32Installer.SelectObject(hdc, old_font)
          LibWin32Installer.EndPaint(hwnd, pointerof(ps))
          return 0_i64
        when Win32::WM_CTLCOLORSTATIC, Win32::WM_CTLCOLORBTN
          hdc = LibWin32Installer::HDC.new(w_param)
          ctrl_hwnd = Win32.lparam_to_handle(l_param)
          # Keep multi-line readonly log box white; static labels & checkboxes match body background cleanly
          if ctrl_hwnd != @edit_log
            LibWin32Installer.SetBkMode(hdc, Win32::TRANSPARENT)
            LibWin32Installer.SetBkColor(hdc, Win32.rgb(248, 250, 253))
            LibWin32Installer.SetTextColor(hdc, Win32.rgb(24, 32, 46))
            return Win32.handle_to_lresult(@brush_body)
          end
        when Win32::WM_COMMAND
          ctrl_id = (w_param & 0xFFFF_u64).to_i32!
          notif = ((w_param >> 16) & 0xFFFF_u64).to_u32!

          if ctrl_id == ID_EDIT_DIR && notif == Win32::EN_CHANGE
            update_disk_space_label(ctrl_text(@edit_dir))
            return 0_i64
          elsif notif == 0_u32
            case ctrl_id
            when ID_BTN_BROWSE
              on_browse_clicked unless @busy
              return 0_i64
            when ID_BTN_ACTION
              if @step == 1 && !@busy
                if @uninstall_mode
                  execute_uninstall_from_wizard
                else
                  execute_install_from_wizard
                end
              elsif @step == 3
                on_finish_clicked
              end
              return 0_i64
            when ID_BTN_CANCEL, Win32::IDCANCEL
              unless @busy
                @exit_code = 2
                LibWin32Installer.DestroyWindow(hwnd)
              end
              return 0_i64
            end
          end
        when Win32::WM_CLOSE
          return 0_i64 if @busy
          @exit_code = 2 if @step == 1
          LibWin32Installer.DestroyWindow(hwnd)
          return 0_i64
        when Win32::WM_DESTROY
          LibWin32Installer.PostQuitMessage(@exit_code)
          return 0_i64
        end

        LibWin32Installer.DefWindowProcW(hwnd, msg, w_param, l_param)
      end

      def self.wnd_proc(hwnd : LibWin32Installer::HWND, msg : UInt32, w_param : LibWin32Installer::WPARAM, l_param : LibWin32Installer::LPARAM) : LibWin32Installer::LRESULT
        if inst = @@instance
          inst.handle_message(hwnd, msg, w_param, l_param)
        else
          LibWin32Installer.DefWindowProcW(hwnd, msg, w_param, l_param)
        end
      rescue
        LibWin32Installer.DefWindowProcW(hwnd, msg, w_param, l_param)
      end
    end

    def self.safe_console_log(msg : String) : Nil
      STDOUT.puts(msg)
      STDOUT.flush
    rescue
    end

    def self.load_receipt_for_uninstall(self_exe : String, cli_dir : String?) : UninstallReceipt?
      candidates = [] of String
      if d = cli_dir.presence
        candidates << File.join(d, ".lapis_uninstall.json")
      end
      candidates << File.join(File.dirname(self_exe), ".lapis_uninstall.json")
      candidates.each do |cand|
        if File.exists?(cand)
          return UninstallReceipt.from_json(File.read(cand))
        end
      end
      nil
    rescue
      nil
    end

    def self.main(argv : Array(String)) : Int32
      # Enable Per-Monitor v2 DPI awareness + Common Controls + STA COM
      LibWin32Installer.SetProcessDpiAwarenessContext(Pointer(Void).new(0xFFFFFFFFFFFFFFFC_u64))
      icce = LibWin32Installer::INITCOMMONCONTROLSEX.new(
        dw_size: sizeof(LibWin32Installer::INITCOMMONCONTROLSEX).to_u32,
        dw_icc: Win32::ICC_PROGRESS_CLASS | Win32::ICC_STANDARD_CLASSES
      )
      LibWin32Installer.InitCommonControlsEx(pointerof(icce))
      LibWin32Installer.w32_CoInitializeEx(nil, Win32::COINIT_APARTMENTTHREADED)

      begin
        cli = CliArgs.parse(argv)
        self_exe = Win32.self_exe_path
        trailer = cli.uninstall ? nil : Trailer.read_from_exe(self_exe)

        # Resume state after UAC elevation
        resume_state : ElevatedResumeState? = nil
        if (rf = cli.elevated_resume_file.presence) && File.exists?(rf)
          resume_state = ElevatedResumeState.from_json(File.read(rf)) rescue nil
        end

        if trailer
          # INSTALL MODE
          m = trailer.manifest
          if cli.silent || resume_state.try(&.silent)
            target_dir = resume_state.try(&.install_dir) || Engine.resolve_default_install_dir(m, cli.dir, cli.reg_prefix)
            unless Engine.ensure_writable_install_dir(target_dir)
              if !Win32.process_elevated?
                state = ElevatedResumeState.new(
                  install_dir: target_dir,
                  create_start_menu: cli.start_menu_shortcut.nil? ? m.start_menu_default : cli.start_menu_shortcut.not_nil!,
                  create_desktop: cli.desktop_shortcut.nil? ? m.desktop_shortcut_default : cli.desktop_shortcut.not_nil!,
                  add_to_path: cli.no_path ? false : m.add_to_path_default,
                  selected_companion_ids: [] of String,
                  silent: true
                )
                sp = File.join(Dir.tempdir, "lapis_elevate_silent_#{Process.pid}.json")
                File.write(sp, state.to_json)
                begin
                  rc = Win32.run_elevated_and_wait(self_exe, "--elevated-resume \"#{sp}\"")
                  return rc || 1
                ensure
                  File.delete(sp) if File.exists?(sp)
                end
              else
                safe_console_log("[ERROR] Cannot write to destination folder: #{target_dir}")
                return 1
              end
            end

            selected_companions = if rs = resume_state
                                    rs.selected_companion_ids
                                  elsif cli.skip_deps
                                    [] of String
                                  else
                                    m.companion_tasks.select { |t| t.default_when_missing && !Engine.probe_companion_task(t) }.map(&.id)
                                  end

            opts = Engine::InstallOptions.new(
              install_dir: target_dir,
              create_start_menu: resume_state ? resume_state.create_start_menu : (cli.start_menu_shortcut.nil? ? m.start_menu_default : cli.start_menu_shortcut.not_nil!),
              create_desktop: resume_state ? resume_state.create_desktop : (cli.desktop_shortcut.nil? ? m.desktop_shortcut_default : cli.desktop_shortcut.not_nil!),
              add_to_path: resume_state ? resume_state.add_to_path : (cli.no_path ? false : m.add_to_path_default),
              selected_companion_ids: selected_companions,
              skip_deps: cli.skip_deps,
              silent: true,
              force_user_scope: cli.force_user_scope,
              reg_prefix: cli.reg_prefix,
              no_shortcuts: cli.no_shortcuts
            )

            Engine.perform_install(self_exe, trailer, opts) do |_cur, _tot, status|
              safe_console_log("[Setup] #{status}")
            end
            return 0
          else
            app = WizardApp.new(self_exe, cli, trailer, nil, uninstall_mode: false, resume_state: resume_state)
            return app.run
          end
        else
          # UNINSTALL MODE
          receipt = load_receipt_for_uninstall(self_exe, cli.dir)
          unless receipt
            if cli.silent
              safe_console_log("[ERROR] Uninstall metadata (.lapis_uninstall.json) was not found.")
            else
              w_msg = Win32.wstr("Uninstall metadata (.lapis_uninstall.json) was not found alongside this executable.\r\n\r\nIf this stub has not been packaged yet, run 'lapis package windows-installer' or 'lapis package installer' to produce a Setup executable.")
              w_cap = Win32.wstr("Lapis Windows Installer")
              LibWin32Installer.MessageBoxW(nil, w_msg.to_unsafe, w_cap.to_unsafe, Win32::MB_OK | Win32::MB_ICONINFORMATION)
            end
            return 1
          end

          if cli.silent
            if receipt.registry_hive == "HKLM" && !Win32.process_elevated?
              rc = Win32.run_elevated_and_wait(self_exe, "--uninstall --silent --dir \"#{receipt.install_dir}\"")
              return rc || 1
            end
            Engine.perform_uninstall(self_exe, receipt, cli.reg_prefix) do |_cur, _tot, status|
              safe_console_log("[Uninstall] #{status}")
            end
            return 0
          else
            app = WizardApp.new(self_exe, cli, nil, receipt, uninstall_mode: true)
            return app.run
          end
        end
      rescue ex
        safe_console_log("[FATAL] #{ex.class}: #{ex.message}")
        unless argv.any? { |a| u = a.upcase; a == "--silent" || a == "-s" || a == "-q" || u == "/SILENT" || u == "/VERYSILENT" || u == "/S" || u == "/Q" }
          w_err = Win32.wstr("Lapis Setup encountered an unexpected error:\r\n\r\n#{ex.class}: #{ex.message}")
          w_cap = Win32.wstr("Lapis Setup")
          LibWin32Installer.MessageBoxW(nil, w_err.to_unsafe, w_cap.to_unsafe, Win32::MB_OK | Win32::MB_ICONERROR)
        end
        1
      ensure
        LibWin32Installer.w32_CoUninitialize
      end
    end
  end

  exit(Lapis::Installer.main(ARGV))
{% else %}
  STDERR.puts "lapis_installer_stub is only supported on Windows targets."
  exit(1)
{% end %}
