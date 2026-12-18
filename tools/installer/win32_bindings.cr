{% if flag?(:win32) %}
  @[Link("user32")]
  @[Link("gdi32")]
  @[Link("comctl32")]
  @[Link("advapi32")]
  @[Link("shell32")]
  @[Link("ole32")]
  lib LibWin32Installer
    alias HWND = Void*
    alias HINSTANCE = Void*
    alias HMENU = Void*
    alias HICON = Void*
    alias HCURSOR = Void*
    alias HBRUSH = Void*
    alias HFONT = Void*
    alias HDC = Void*
    alias HGDIOBJ = Void*
    alias HKEY = LibC::HKEY
    alias HANDLE = LibC::HANDLE
    alias WPARAM = UInt64
    alias LPARAM = Int64
    alias LRESULT = Int64
    alias WNDPROC = (HWND, UInt32, WPARAM, LPARAM) -> LRESULT

    struct GUID
      data1 : UInt32
      data2 : UInt16
      data3 : UInt16
      data4 : StaticArray(UInt8, 8)
    end

    struct POINT
      x : Int32
      y : Int32
    end

    struct RECT
      left : Int32
      top : Int32
      right : Int32
      bottom : Int32
    end

    struct MSG
      hwnd : HWND
      message : UInt32
      w_param : WPARAM
      l_param : LPARAM
      time : UInt32
      pt : POINT
      l_private : UInt32
    end

    struct WNDCLASSEXW
      cb_size : UInt32
      style : UInt32
      lpfn_wnd_proc : WNDPROC
      cb_cls_extra : Int32
      cb_wnd_extra : Int32
      h_instance : HINSTANCE
      h_icon : HICON
      h_cursor : HCURSOR
      hbr_background : HBRUSH
      lpsz_menu_name : UInt16*
      lpsz_class_name : UInt16*
      h_icon_sm : HICON
    end

    struct PAINTSTRUCT
      hdc : HDC
      f_erase : Int32
      rc_paint : RECT
      f_restore : Int32
      f_inc_update : Int32
      rgb_reserved : StaticArray(UInt8, 32)
    end

    struct INITCOMMONCONTROLSEX
      dw_size : UInt32
      dw_icc : UInt32
    end

    struct SHELLEXECUTEINFOW
      cb_size : UInt32
      f_mask : UInt32
      hwnd : HWND
      lp_verb : UInt16*
      lp_file : UInt16*
      lp_parameters : UInt16*
      lp_directory : UInt16*
      n_show : Int32
      h_inst_app : HINSTANCE
      lp_id_list : Void*
      lp_class : UInt16*
      hkey_class : HKEY
      dw_hot_key : UInt32
      h_icon_or_monitor : HANDLE
      h_process : HANDLE
    end

    # Kernel32 (non-LibC functions)
    fun w32_GetModuleHandleW = GetModuleHandleW(lp_module_name : UInt16*) : HINSTANCE
    fun w32_GetDiskFreeSpaceExW = GetDiskFreeSpaceExW(
      lp_directory_name : UInt16*,
      lp_free_bytes_available_to_caller : UInt64*,
      lp_total_number_of_bytes : UInt64*,
      lp_total_number_of_free_bytes : UInt64*,
    ) : Int32

    # User32
    fun SetProcessDpiAwarenessContext(value : Void*) : Int32
    fun GetDpiForWindow(hwnd : HWND) : UInt32
    fun GetDpiForSystem : UInt32
    fun GetSystemMetrics(n_index : Int32) : Int32
    fun RegisterClassExW(lpwcx : WNDCLASSEXW*) : UInt16
    fun CreateWindowExW(
      dw_ex_style : UInt32,
      lp_class_name : UInt16*,
      lp_window_name : UInt16*,
      dw_style : UInt32,
      x : Int32,
      y : Int32,
      n_width : Int32,
      n_height : Int32,
      h_wnd_parent : HWND,
      h_menu : HMENU,
      h_instance : HINSTANCE,
      lp_param : Void*,
    ) : HWND
    fun DefWindowProcW(h_wnd : HWND, msg : UInt32, w_param : WPARAM, l_param : LPARAM) : LRESULT
    fun ShowWindow(h_wnd : HWND, n_cmd_show : Int32) : Int32
    fun SetForegroundWindow(h_wnd : HWND) : Int32
    fun UpdateWindow(h_wnd : HWND) : Int32
    fun DestroyWindow(h_wnd : HWND) : Int32
    fun PostQuitMessage(n_exit_code : Int32) : Void
    fun GetMessageW(lp_msg : MSG*, h_wnd : HWND, w_msg_filter_min : UInt32, w_msg_filter_max : UInt32) : Int32
    fun PeekMessageW(lp_msg : MSG*, h_wnd : HWND, w_msg_filter_min : UInt32, w_msg_filter_max : UInt32, w_remove_msg : UInt32) : Int32
    fun TranslateMessage(lp_msg : MSG*) : Int32
    fun DispatchMessageW(lp_msg : MSG*) : LRESULT
    fun IsDialogMessageW(h_dlg : HWND, lp_msg : MSG*) : Int32
    fun SendMessageW(h_wnd : HWND, msg : UInt32, w_param : WPARAM, l_param : LPARAM) : LRESULT
    fun PostMessageW(h_wnd : HWND, msg : UInt32, w_param : WPARAM, l_param : LPARAM) : Int32
    fun SendMessageTimeoutW(
      h_wnd : HWND,
      msg : UInt32,
      w_param : WPARAM,
      l_param : LPARAM,
      fu_flags : UInt32,
      u_timeout : UInt32,
      lpdw_result : UInt64*,
    ) : LRESULT
    fun SetWindowTextW(h_wnd : HWND, lp_string : UInt16*) : Int32
    fun GetWindowTextLengthW(h_wnd : HWND) : Int32
    fun GetWindowTextW(h_wnd : HWND, lp_string : UInt16*, n_max_count : Int32) : Int32
    fun EnableWindow(h_wnd : HWND, b_enable : Int32) : Int32
    fun SetFocus(h_wnd : HWND) : HWND
    fun InvalidateRect(h_wnd : HWND, lp_rect : RECT*, b_erase : Int32) : Int32
    fun GetClientRect(h_wnd : HWND, lp_rect : RECT*) : Int32
    fun BeginPaint(h_wnd : HWND, lp_paint : PAINTSTRUCT*) : HDC
    fun EndPaint(h_wnd : HWND, lp_paint : PAINTSTRUCT*) : Int32
    fun FillRect(h_dc : HDC, lprc : RECT*, hbr : HBRUSH) : Int32
    fun DrawTextW(h_dc : HDC, lpch_text : UInt16*, cch_text : Int32, lprc : RECT*, format : UInt32) : Int32
    fun LoadCursorW(h_instance : HINSTANCE, lp_cursor_name : UInt16*) : HCURSOR
    fun LoadIconW(h_instance : HINSTANCE, lp_icon_name : UInt16*) : HICON
    fun LoadImageW(h_inst : HINSTANCE, name : UInt16*, type : UInt32, cx : Int32, cy : Int32, fu_load : UInt32) : HANDLE
    fun DrawIconEx(
      hdc : HDC,
      x_left : Int32,
      y_top : Int32,
      h_icon : HICON,
      cx_width : Int32,
      cy_width : Int32,
      istep_if_ani_cur : UInt32,
      hbr_flicker_free_draw : HBRUSH,
      di_flags : UInt32,
    ) : Int32
    fun DestroyIcon(h_icon : HICON) : Int32
    fun FindWindowW(lp_class_name : UInt16*, lp_window_name : UInt16*) : HWND
    fun IsWindowVisible(h_wnd : HWND) : Int32
    fun GetDC(h_wnd : HWND) : HDC
    fun ReleaseDC(h_wnd : HWND, h_dc : HDC) : Int32
    fun MessageBoxW(h_wnd : HWND, lp_text : UInt16*, lp_caption : UInt16*, u_type : UInt32) : Int32

    # Gdi32
    fun CreateFontW(
      c_height : Int32,
      c_width : Int32,
      c_escapement : Int32,
      c_orientation : Int32,
      c_weight : Int32,
      b_italic : UInt32,
      b_underline : UInt32,
      b_strike_out : UInt32,
      i_char_set : UInt32,
      i_out_precision : UInt32,
      i_clip_precision : UInt32,
      i_quality : UInt32,
      i_pitch_and_family : UInt32,
      psz_face_name : UInt16*,
    ) : HFONT
    fun CreateSolidBrush(color : UInt32) : HBRUSH
    fun SelectObject(hdc : HDC, h : HGDIOBJ) : HGDIOBJ
    fun DeleteObject(ho : HGDIOBJ) : Int32
    fun SetBkMode(hdc : HDC, mode : Int32) : Int32
    fun SetBkColor(hdc : HDC, color : UInt32) : UInt32
    fun SetTextColor(hdc : HDC, color : UInt32) : UInt32

    # Comctl32
    fun InitCommonControlsEx(picce : INITCOMMONCONTROLSEX*) : Int32

    # Advapi32 (non-LibC functions)
    fun w32_OpenProcessToken = OpenProcessToken(process_handle : HANDLE, desired_access : UInt32, token_handle : HANDLE*) : Int32
    fun w32_GetTokenInformation = GetTokenInformation(
      token_handle : HANDLE,
      token_information_class : Int32,
      token_information : Void*,
      token_information_length : UInt32,
      return_length : UInt32*,
    ) : Int32
    fun w32_RegCreateKeyExW = RegCreateKeyExW(
      h_key : HKEY,
      lp_sub_key : UInt16*,
      reserved : UInt32,
      lp_class : UInt16*,
      dw_options : UInt32,
      sam_desired : UInt32,
      lp_security_attributes : Void*,
      phk_result : HKEY*,
      lpdw_disposition : UInt32*,
    ) : Int32
    fun w32_RegSetValueExW = RegSetValueExW(
      h_key : HKEY,
      lp_value_name : UInt16*,
      reserved : UInt32,
      dw_type : UInt32,
      lp_data : UInt8*,
      cb_data : UInt32,
    ) : Int32
    fun w32_RegDeleteValueW = RegDeleteValueW(h_key : HKEY, lp_value_name : UInt16*) : Int32
    fun w32_RegDeleteTreeW = RegDeleteTreeW(h_key : HKEY, lp_sub_key : UInt16*) : Int32

    # Shell32 & Ole32 (non-LibC functions)
    fun w32_ShellExecuteExW = ShellExecuteExW(p_exec_info : SHELLEXECUTEINFOW*) : Int32
    fun w32_SHGetFolderPathW = SHGetFolderPathW(hwnd : HWND, csidl : Int32, h_token : HANDLE, dw_flags : UInt32, psz_path : UInt16*) : Int32
    fun w32_SHCreateItemFromParsingName = SHCreateItemFromParsingName(psz_path : UInt16*, pbc : Void*, riid : GUID*, ppv : Void**) : Int32
    fun w32_CoInitializeEx = CoInitializeEx(pv_reserved : Void*, dw_co_init : UInt32) : Int32
    fun w32_CoUninitialize = CoUninitialize : Void
    fun w32_CoCreateInstance = CoCreateInstance(rclsid : GUID*, p_unk_outer : Void*, dw_cls_context : UInt32, riid : GUID*, ppv : Void**) : Int32
  end

  module Lapis::Installer::Win32
    # Registry Hives (64-bit sign-extended ULONG_PTR constants)
    HKEY_CURRENT_USER  = Pointer(Void).new(0xFFFFFFFF80000001_u64).as(LibC::HKEY)
    HKEY_LOCAL_MACHINE = Pointer(Void).new(0xFFFFFFFF80000002_u64).as(LibC::HKEY)

    KEY_READ       = 0x20019_u32
    KEY_WRITE      = 0x20006_u32
    KEY_ALL_ACCESS = 0xF003F_u32

    REG_SZ        = 1_u32
    REG_EXPAND_SZ = 2_u32
    REG_DWORD     = 4_u32

    # Window Styles & Messages
    WS_OVERLAPPED  = 0x00000000_u32
    WS_CAPTION     = 0x00C00000_u32
    WS_SYSMENU     = 0x00080000_u32
    WS_MINIMIZEBOX = 0x00020000_u32
    WS_VISIBLE     = 0x10000000_u32
    WS_CHILD       = 0x40000000_u32
    WS_TABSTOP     = 0x00010000_u32
    WS_GROUP       = 0x00020000_u32
    WS_BORDER      = 0x00800000_u32
    WS_VSCROLL     = 0x00200000_u32
    WS_DISABLED    = 0x08000000_u32

    WS_EX_CLIENTEDGE = 0x00000200_u32

    BS_PUSHBUTTON    = 0x00000000_u32
    BS_DEFPUSHBUTTON = 0x00000001_u32
    BS_AUTOCHECKBOX  = 0x00000003_u32
    BS_GROUPBOX      = 0x00000007_u32

    ES_AUTOHSCROLL = 0x0080_u32
    ES_AUTOVSCROLL = 0x0040_u32
    ES_MULTILINE   = 0x0004_u32
    ES_READONLY    = 0x0800_u32

    SS_LEFT = 0x00000000_u32

    SW_HIDE        =  0
    SW_SHOWNORMAL  =  1
    SW_SHOW        =  5
    SW_SHOWDEFAULT = 10

    WM_CREATE         = 0x0001_u32
    WM_DESTROY        = 0x0002_u32
    WM_CLOSE          = 0x0010_u32
    WM_PAINT          = 0x000F_u32
    WM_SETFONT        = 0x0030_u32
    WM_SETTINGCHANGE  = 0x001A_u32
    WM_COMMAND        = 0x0111_u32
    WM_CTLCOLORSTATIC = 0x0138_u32
    WM_CTLCOLORBTN    = 0x0135_u32
    WM_APP            = 0x8000_u32

    BM_GETCHECK   = 0x00F0_u32
    BM_SETCHECK   = 0x00F1_u32
    BST_UNCHECKED =      0_u64
    BST_CHECKED   =      1_u64

    EM_SETSEL      = 0x00B1_u32
    EM_REPLACESEL  = 0x00C2_u32
    EM_SCROLLCARET = 0x00B7_u32
    EN_CHANGE      = 0x0300_u32

    PBM_SETRANGE32 = 0x0406_u32
    PBM_SETPOS     = 0x0402_u32

    ICC_PROGRESS_CLASS   = 0x00000020_u32
    ICC_STANDARD_CLASSES = 0x00004000_u32

    HWND_BROADCAST   = LibWin32Installer::HWND.new(0xFFFF_u64)
    SMTO_ABORTIFHUNG = 0x0002_u32

    MB_OK              = 0x00000000_u32
    MB_OKCANCEL        = 0x00000001_u32
    MB_YESNO           = 0x00000004_u32
    MB_ICONERROR       = 0x00000010_u32
    MB_ICONQUESTION    = 0x00000020_u32
    MB_ICONWARNING     = 0x00000030_u32
    MB_ICONINFORMATION = 0x00000040_u32
    IDOK               =              1
    IDCANCEL           =              2
    IDYES              =              6

    DT_LEFT       = 0x00000000_u32
    DT_VCENTER    = 0x00000004_u32
    DT_SINGLELINE = 0x00000020_u32
    DT_WORDBREAK  = 0x00000010_u32
    DT_NOPREFIX   = 0x00000800_u32

    TRANSPARENT = 1
    OPAQUE      = 2

    CSIDL_PROGRAMS                = 0x0002
    CSIDL_DESKTOPDIRECTORY        = 0x0010
    CSIDL_LOCAL_APPDATA           = 0x001C
    CSIDL_COMMON_PROGRAMS         = 0x0017
    CSIDL_COMMON_DESKTOPDIRECTORY = 0x0019

    COINIT_APARTMENTTHREADED = 0x2_u32
    CLSCTX_INPROC_SERVER     = 0x1_u32

    FOS_PICKFOLDERS     = 0x00000020_u32
    FOS_FORCEFILESYSTEM = 0x00000040_u32
    FOS_PATHMUSTEXIST   = 0x00000800_u32
    SIGDN_FILESYSPATH   = 0x80058000_u32

    SEE_MASK_NOCLOSEPROCESS = 0x00000040_u32
    CREATE_NO_WINDOW        = 0x08000000_u32
    DETACHED_PROCESS        = 0x00000008_u32
    STARTF_USESHOWWINDOW    = 0x00000001_u32
    INFINITE                = 0xFFFFFFFF_u32

    TOKEN_QUERY     = 0x0008_u32
    TOKEN_ELEVATION =         20

    IMAGE_ICON  =      1_u32
    DI_NORMAL   = 0x0003_u32
    SM_CXICON   =         11
    SM_CYICON   =         12
    SM_CXSMICON =         49
    SM_CYSMICON =         50

    # Bit-preserving conversion from signed 64-bit Win32 LPARAM to a handle/pointer.
    # Avoids Crystal OverflowError when Windows sign-extends 32-bit HWNDs (0xFFFFFFFF_8xxxxxxx).
    @[AlwaysInline]
    def self.lparam_to_handle(l_param : LibWin32Installer::LPARAM) : Void*
      Pointer(Void).new(l_param.to_u64!)
    end

    # Bit-preserving conversion from a Win32 handle/pointer (such as sign-extended GDI HBRUSH
    # 0xFFFFFFFF_FC100F98) to signed 64-bit LRESULT without raising Crystal OverflowError.
    @[AlwaysInline]
    def self.handle_to_lresult(handle : Void*) : LibWin32Installer::LRESULT
      handle.address.to_i64!
    end

    def self.rgb(r : Int32, g : Int32, b : Int32) : UInt32
      (r.to_u32 & 0xFF_u32) | ((g.to_u32 & 0xFF_u32) << 8) | ((b.to_u32 & 0xFF_u32) << 16)
    end

    def self.wstr(s : String) : Slice(UInt16)
      raw = s.to_utf16
      buf = Slice(UInt16).new(raw.size + 1, 0_u16)
      raw.copy_to(buf[0, raw.size]) if raw.size > 0
      buf
    end

    def self.run_hidden_process(cmd_line : String, work_dir : String? = nil, wait : Bool = true) : Int32
      si = uninitialized LibC::STARTUPINFOW
      pi = uninitialized LibC::PROCESS_INFORMATION
      Pointer(UInt8).new(pointerof(si).address).clear(sizeof(LibC::STARTUPINFOW))
      Pointer(UInt8).new(pointerof(pi).address).clear(sizeof(LibC::PROCESS_INFORMATION))
      si.cb = sizeof(LibC::STARTUPINFOW).to_u32
      si.dwFlags = STARTF_USESHOWWINDOW
      si.wShowWindow = SW_HIDE.to_u16

      w_cmd = wstr(cmd_line)
      w_dir_buf = work_dir ? wstr(work_dir) : Slice(UInt16).empty
      w_dir_ptr = work_dir ? w_dir_buf.to_unsafe : Pointer(UInt16).null
      # Note: Never combine CREATE_NO_WINDOW with DETACHED_PROCESS — MSDN specifies that
      # CREATE_NO_WINDOW is ignored when DETACHED_PROCESS is set, causing child console
      # utilities (such as cmd.exe -> ping.exe during self-delete) to flash a visible console window!
      flags = CREATE_NO_WINDOW

      ok = LibC.CreateProcessW(
        nil,
        w_cmd.to_unsafe,
        nil,
        nil,
        0,
        flags,
        nil,
        w_dir_ptr,
        pointerof(si),
        pointerof(pi)
      )
      return -1 if ok == 0

      if wait
        LibC.WaitForSingleObject(pi.hProcess, INFINITE)
        exit_code = 0_u32
        LibC.GetExitCodeProcess(pi.hProcess, pointerof(exit_code))
        LibC.CloseHandle(pi.hProcess)
        LibC.CloseHandle(pi.hThread)
        exit_code.to_i32!
      else
        LibC.CloseHandle(pi.hProcess)
        LibC.CloseHandle(pi.hThread)
        0
      end
    end

    def self.from_wstr(ptr : UInt16*) : String
      return "" if ptr.null?
      len = 0
      while ptr[len] != 0_u16
        len += 1
      end
      String.from_utf16(Slice.new(ptr, len))
    end

    def self.self_exe_path : String
      buf = Slice(UInt16).new(4096)
      len = LibC.GetModuleFileNameW(nil, buf.to_unsafe, buf.size.to_u32)
      return Process.executable_path || "" if len == 0
      String.from_utf16(buf[0, len.to_i32])
    end

    def self.process_elevated? : Bool
      token = LibC::HANDLE.null
      if LibWin32Installer.w32_OpenProcessToken(LibC.GetCurrentProcess, TOKEN_QUERY, pointerof(token)) == 0
        return false
      end
      begin
        elevation = 0_u32
        ret_len = 0_u32
        ok = LibWin32Installer.w32_GetTokenInformation(token, TOKEN_ELEVATION, pointerof(elevation).as(Void*), 4_u32, pointerof(ret_len))
        ok != 0 && elevation != 0_u32
      ensure
        LibC.CloseHandle(token)
      end
    end

    def self.known_folder(csidl : Int32) : String?
      buf = Slice(UInt16).new(1024)
      hr = LibWin32Installer.w32_SHGetFolderPathW(nil, csidl, nil, 0_u32, buf.to_unsafe)
      return nil if hr < 0
      from_wstr(buf.to_unsafe).presence
    end

    def self.free_disk_bytes(dir_path : String) : UInt64?
      probe = dir_path
      while !probe.empty? && !Dir.exists?(probe)
        parent = File.dirname(probe)
        break if parent == probe
        probe = parent
      end
      return nil if probe.empty? || !Dir.exists?(probe)
      free_avail = 0_u64
      total_bytes = 0_u64
      total_free = 0_u64
      w = wstr(probe)
      if LibWin32Installer.w32_GetDiskFreeSpaceExW(w.to_unsafe, pointerof(free_avail), pointerof(total_bytes), pointerof(total_free)) != 0
        free_avail
      else
        nil
      end
    end

    # Registry helpers
    def self.reg_read_string(hive : LibC::HKEY, subkey : String, value_name : String) : String?
      hkey = Pointer(Void).null.as(LibC::HKEY)
      w_sub = wstr(subkey)
      return nil if LibC.RegOpenKeyExW(hive, w_sub.to_unsafe, 0_u32, LibC::REGSAM.new(KEY_READ.to_i32!), pointerof(hkey)) != 0
      begin
        val_type = LibC::RegistryRoutineFlags::NONE
        cb_data = 0_u32
        w_val = wstr(value_name)
        rc = LibC.RegQueryValueExW(hkey, w_val.to_unsafe, nil, pointerof(val_type), nil, pointerof(cb_data))
        return nil if rc != 0 || cb_data == 0 || (!val_type.sz? && !val_type.expand_sz?)
        buf = Bytes.new(cb_data.to_i32 + 2)
        rc2 = LibC.RegQueryValueExW(hkey, w_val.to_unsafe, nil, pointerof(val_type), buf.to_unsafe, pointerof(cb_data))
        return nil if rc2 != 0
        from_wstr(buf.to_unsafe.as(UInt16*))
      ensure
        LibC.RegCloseKey(hkey)
      end
    end

    def self.reg_write_string(hive : LibC::HKEY, subkey : String, value_name : String, data : String, expandable : Bool = false) : Bool
      hkey = Pointer(Void).null.as(LibC::HKEY)
      disp = 0_u32
      w_sub = wstr(subkey)
      return false if LibWin32Installer.w32_RegCreateKeyExW(hive, w_sub.to_unsafe, 0_u32, nil, 0_u32, KEY_WRITE, nil, pointerof(hkey), pointerof(disp)) != 0
      begin
        w_val = wstr(value_name)
        w_data = wstr(data)
        byte_len = (w_data.size * 2).to_u32
        reg_type = expandable ? REG_EXPAND_SZ : REG_SZ
        LibWin32Installer.w32_RegSetValueExW(hkey, w_val.to_unsafe, 0_u32, reg_type, w_data.to_unsafe.as(UInt8*), byte_len) == 0
      ensure
        LibC.RegCloseKey(hkey)
      end
    end

    def self.reg_read_dword(hive : LibC::HKEY, subkey : String, value_name : String) : UInt32?
      hkey = Pointer(Void).null.as(LibC::HKEY)
      w_sub = wstr(subkey)
      return nil if LibC.RegOpenKeyExW(hive, w_sub.to_unsafe, 0_u32, LibC::REGSAM.new(KEY_READ.to_i32!), pointerof(hkey)) != 0
      begin
        val_type = LibC::RegistryRoutineFlags::NONE
        cb_data = 4_u32
        out_val = 0_u32
        w_val = wstr(value_name)
        rc = LibC.RegQueryValueExW(hkey, w_val.to_unsafe, nil, pointerof(val_type), pointerof(out_val).as(UInt8*), pointerof(cb_data))
        return nil if rc != 0 || !val_type.dword?
        out_val
      ensure
        LibC.RegCloseKey(hkey)
      end
    end

    def self.reg_write_dword(hive : LibC::HKEY, subkey : String, value_name : String, value : UInt32) : Bool
      hkey = Pointer(Void).null.as(LibC::HKEY)
      disp = 0_u32
      w_sub = wstr(subkey)
      return false if LibWin32Installer.w32_RegCreateKeyExW(hive, w_sub.to_unsafe, 0_u32, nil, 0_u32, KEY_WRITE, nil, pointerof(hkey), pointerof(disp)) != 0
      begin
        w_val = wstr(value_name)
        val_copy = value
        LibWin32Installer.w32_RegSetValueExW(hkey, w_val.to_unsafe, 0_u32, REG_DWORD, pointerof(val_copy).as(UInt8*), 4_u32) == 0
      ensure
        LibC.RegCloseKey(hkey)
      end
    end

    def self.reg_delete_tree(hive : LibC::HKEY, subkey : String) : Bool
      w_sub = wstr(subkey)
      LibWin32Installer.w32_RegDeleteTreeW(hive, w_sub.to_unsafe) == 0
    end

    def self.broadcast_env_change : Nil
      w_env = wstr("Environment")
      res = 0_u64
      LibWin32Installer.SendMessageTimeoutW(
        HWND_BROADCAST,
        WM_SETTINGCHANGE,
        0_u64,
        w_env.to_unsafe.address.to_i64!,
        SMTO_ABORTIFHUNG,
        2000_u32,
        pointerof(res)
      )
    end

    private def self.make_guid(d1 : UInt32, d2 : UInt16, d3 : UInt16, b0 : UInt8, b1 : UInt8, b2 : UInt8, b3 : UInt8, b4 : UInt8, b5 : UInt8, b6 : UInt8, b7 : UInt8) : LibWin32Installer::GUID
      g = uninitialized LibWin32Installer::GUID
      g.data1 = d1
      g.data2 = d2
      g.data3 = d3
      g.data4 = StaticArray[b0, b1, b2, b3, b4, b5, b6, b7]
      g
    end

    def self.pick_folder_dialog(owner : LibWin32Installer::HWND, title : String, initial_dir : String) : String?
      clsid_fod = make_guid(0xDC1C5A9C_u32, 0xE88A_u16, 0x4DDE_u16, 0xA5_u8, 0xA1_u8, 0x60_u8, 0xF8_u8, 0x2A_u8, 0x20_u8, 0xAE_u8, 0xF7_u8)
      iid_fod = make_guid(0xD57C7288_u32, 0xD4AD_u16, 0x4768_u16, 0xBE_u8, 0x02_u8, 0x9D_u8, 0x96_u8, 0x95_u8, 0x32_u8, 0xD9_u8, 0x60_u8)
      iid_shell_item = make_guid(0x43826D1E_u32, 0xE718_u16, 0x42EE_u16, 0xBC_u8, 0x55_u8, 0xA1_u8, 0xE2_u8, 0x61_u8, 0xC3_u8, 0x7B_u8, 0xFE_u8)

      dlg = Pointer(Void).null
      hr = LibWin32Installer.w32_CoCreateInstance(pointerof(clsid_fod), nil, CLSCTX_INPROC_SERVER, pointerof(iid_fod), pointerof(dlg))
      return nil if hr < 0 || dlg.null?

      vtable = dlg.as(Void**)[0].as(Void**)
      begin
        get_opts = Proc(Void*, UInt32*, Int32).new(vtable[10], Pointer(Void).null)
        set_opts = Proc(Void*, UInt32, Int32).new(vtable[9], Pointer(Void).null)
        opts = 0_u32
        get_opts.call(dlg, pointerof(opts))
        set_opts.call(dlg, opts | FOS_PICKFOLDERS | FOS_FORCEFILESYSTEM | FOS_PATHMUSTEXIST)

        set_title = Proc(Void*, UInt16*, Int32).new(vtable[17], Pointer(Void).null)
        w_title = wstr(title)
        set_title.call(dlg, w_title.to_unsafe)

        existing = initial_dir
        while !existing.empty? && !Dir.exists?(existing)
          parent = File.dirname(existing)
          break if parent == existing
          existing = parent
        end
        if !existing.empty? && Dir.exists?(existing)
          psi_init = Pointer(Void).null
          w_init = wstr(existing.gsub('/', '\\'))
          if LibWin32Installer.w32_SHCreateItemFromParsingName(w_init.to_unsafe, nil, pointerof(iid_shell_item), pointerof(psi_init)) >= 0 && !psi_init.null?
            set_folder = Proc(Void*, Void*, Int32).new(vtable[12], Pointer(Void).null)
            set_folder.call(dlg, psi_init)
            psi_vt = psi_init.as(Void**)[0].as(Void**)
            Proc(Void*, UInt32).new(psi_vt[2], Pointer(Void).null).call(psi_init)
          end
        end

        show_fn = Proc(Void*, LibWin32Installer::HWND, Int32).new(vtable[3], Pointer(Void).null)
        return nil if show_fn.call(dlg, owner) < 0

        psi = Pointer(Void).null
        get_res = Proc(Void*, Void**, Int32).new(vtable[20], Pointer(Void).null)
        return nil if get_res.call(dlg, pointerof(psi)) < 0 || psi.null?

        begin
          psi_vt = psi.as(Void**)[0].as(Void**)
          get_dn = Proc(Void*, UInt32, UInt16**, Int32).new(psi_vt[5], Pointer(Void).null)
          psz = Pointer(UInt16).null
          if get_dn.call(psi, SIGDN_FILESYSPATH, pointerof(psz)) >= 0 && !psz.null?
            res_str = from_wstr(psz)
            LibC.CoTaskMemFree(psz.as(Void*))
            return res_str
          end
        ensure
          psi_vt2 = psi.as(Void**)[0].as(Void**)
          Proc(Void*, UInt32).new(psi_vt2[2], Pointer(Void).null).call(psi)
        end
        nil
      ensure
        Proc(Void*, UInt32).new(vtable[2], Pointer(Void).null).call(dlg)
      end
    end

    def self.create_shortcut(
      lnk_path : String,
      target_path : String,
      arguments : String = "",
      working_dir : String = "",
      icon_path : String = "",
      description : String = "",
    ) : Bool
      clsid_sl = make_guid(0x00021401_u32, 0x0000_u16, 0x0000_u16, 0xC0_u8, 0x00_u8, 0x00_u8, 0x00_u8, 0x00_u8, 0x00_u8, 0x00_u8, 0x46_u8)
      iid_slw = make_guid(0x000214F9_u32, 0x0000_u16, 0x0000_u16, 0xC0_u8, 0x00_u8, 0x00_u8, 0x00_u8, 0x00_u8, 0x00_u8, 0x00_u8, 0x46_u8)
      iid_pf = make_guid(0x0000010B_u32, 0x0000_u16, 0x0000_u16, 0xC0_u8, 0x00_u8, 0x00_u8, 0x00_u8, 0x00_u8, 0x00_u8, 0x00_u8, 0x46_u8)

      FileUtils.mkdir_p(File.dirname(lnk_path))

      sl = Pointer(Void).null
      hr = LibWin32Installer.w32_CoCreateInstance(pointerof(clsid_sl), nil, CLSCTX_INPROC_SERVER, pointerof(iid_slw), pointerof(sl))
      return false if hr < 0 || sl.null?

      vt = sl.as(Void**)[0].as(Void**)
      begin
        w_target = wstr(target_path.gsub('/', '\\'))
        Proc(Void*, UInt16*, Int32).new(vt[20], Pointer(Void).null).call(sl, w_target.to_unsafe)

        unless arguments.empty?
          w_args = wstr(arguments)
          Proc(Void*, UInt16*, Int32).new(vt[11], Pointer(Void).null).call(sl, w_args.to_unsafe)
        end

        unless working_dir.empty?
          w_wd = wstr(working_dir.gsub('/', '\\'))
          Proc(Void*, UInt16*, Int32).new(vt[9], Pointer(Void).null).call(sl, w_wd.to_unsafe)
        end

        unless description.empty?
          w_desc = wstr(description)
          Proc(Void*, UInt16*, Int32).new(vt[7], Pointer(Void).null).call(sl, w_desc.to_unsafe)
        end

        unless icon_path.empty?
          w_icon = wstr(icon_path.gsub('/', '\\'))
          Proc(Void*, UInt16*, Int32, Int32).new(vt[17], Pointer(Void).null).call(sl, w_icon.to_unsafe, 0)
        end

        pf = Pointer(Void).null
        qi = Proc(Void*, LibWin32Installer::GUID*, Void**, Int32).new(vt[0], Pointer(Void).null)
        return false if qi.call(sl, pointerof(iid_pf), pointerof(pf)) < 0 || pf.null?

        begin
          pf_vt = pf.as(Void**)[0].as(Void**)
          w_lnk = wstr(lnk_path.gsub('/', '\\'))
          save_hr = Proc(Void*, UInt16*, Int32, Int32).new(pf_vt[6], Pointer(Void).null).call(pf, w_lnk.to_unsafe, 1)
          save_hr >= 0
        ensure
          pf_vt2 = pf.as(Void**)[0].as(Void**)
          Proc(Void*, UInt32).new(pf_vt2[2], Pointer(Void).null).call(pf)
        end
      ensure
        Proc(Void*, UInt32).new(vt[2], Pointer(Void).null).call(sl)
      end
    end

    def self.read_shortcut_target(lnk_path : String) : String?
      clsid_sl = make_guid(0x00021401_u32, 0x0000_u16, 0x0000_u16, 0xC0_u8, 0x00_u8, 0x00_u8, 0x00_u8, 0x00_u8, 0x00_u8, 0x00_u8, 0x46_u8)
      iid_slw = make_guid(0x000214F9_u32, 0x0000_u16, 0x0000_u16, 0xC0_u8, 0x00_u8, 0x00_u8, 0x00_u8, 0x00_u8, 0x00_u8, 0x00_u8, 0x46_u8)
      iid_pf = make_guid(0x0000010B_u32, 0x0000_u16, 0x0000_u16, 0xC0_u8, 0x00_u8, 0x00_u8, 0x00_u8, 0x00_u8, 0x00_u8, 0x00_u8, 0x46_u8)

      sl = Pointer(Void).null
      return nil if LibWin32Installer.w32_CoCreateInstance(pointerof(clsid_sl), nil, CLSCTX_INPROC_SERVER, pointerof(iid_slw), pointerof(sl)) < 0 || sl.null?

      vt = sl.as(Void**)[0].as(Void**)
      begin
        pf = Pointer(Void).null
        return nil if Proc(Void*, LibWin32Installer::GUID*, Void**, Int32).new(vt[0], Pointer(Void).null).call(sl, pointerof(iid_pf), pointerof(pf)) < 0 || pf.null?
        begin
          pf_vt = pf.as(Void**)[0].as(Void**)
          w_lnk = wstr(lnk_path.gsub('/', '\\'))
          return nil if Proc(Void*, UInt16*, UInt32, Int32).new(pf_vt[5], Pointer(Void).null).call(pf, w_lnk.to_unsafe, 0_u32) < 0
        ensure
          pf_vt2 = pf.as(Void**)[0].as(Void**)
          Proc(Void*, UInt32).new(pf_vt2[2], Pointer(Void).null).call(pf)
        end

        buf = Slice(UInt16).new(1024)
        hr = Proc(Void*, UInt16*, Int32, Void*, UInt32, Int32).new(vt[3], Pointer(Void).null).call(sl, buf.to_unsafe, buf.size, Pointer(Void).null, 0_u32)
        return nil if hr < 0
        from_wstr(buf.to_unsafe).presence
      ensure
        Proc(Void*, UInt32).new(vt[2], Pointer(Void).null).call(sl)
      end
    end

    def self.run_elevated_and_wait(exe_path : String, args : String, owner : LibWin32Installer::HWND = LibWin32Installer::HWND.null) : Int32?
      sei = uninitialized LibWin32Installer::SHELLEXECUTEINFOW
      Pointer(UInt8).new(pointerof(sei).address).clear(sizeof(LibWin32Installer::SHELLEXECUTEINFOW))
      sei.cb_size = sizeof(LibWin32Installer::SHELLEXECUTEINFOW).to_u32
      sei.f_mask = SEE_MASK_NOCLOSEPROCESS
      sei.hwnd = owner
      w_verb = wstr("runas")
      w_file = wstr(exe_path)
      w_args = wstr(args)
      sei.lp_verb = w_verb.to_unsafe
      sei.lp_file = w_file.to_unsafe
      sei.lp_parameters = w_args.to_unsafe
      sei.n_show = SW_SHOWNORMAL

      return nil if LibWin32Installer.w32_ShellExecuteExW(pointerof(sei)) == 0
      if !sei.h_process.null?
        LibC.WaitForSingleObject(sei.h_process, INFINITE)
        exit_code = 0_u32
        LibC.GetExitCodeProcess(sei.h_process, pointerof(exit_code))
        LibC.CloseHandle(sei.h_process)
        exit_code.to_i32!
      else
        0
      end
    end

    def self.shell_open(file_or_url : String, working_dir : String = "") : Nil
      sei = uninitialized LibWin32Installer::SHELLEXECUTEINFOW
      Pointer(UInt8).new(pointerof(sei).address).clear(sizeof(LibWin32Installer::SHELLEXECUTEINFOW))
      sei.cb_size = sizeof(LibWin32Installer::SHELLEXECUTEINFOW).to_u32
      w_verb = wstr("open")
      w_file = wstr(file_or_url)
      sei.lp_verb = w_verb.to_unsafe
      sei.lp_file = w_file.to_unsafe
      if !working_dir.empty?
        w_dir = wstr(working_dir)
        sei.lp_directory = w_dir.to_unsafe
      end
      sei.n_show = SW_SHOWNORMAL
      LibWin32Installer.w32_ShellExecuteExW(pointerof(sei))
    end
  end
{% end %}
