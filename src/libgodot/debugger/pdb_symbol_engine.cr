# =============================================================================
# LibGodot - Cross-Platform PDB / DWARF Symbol, Line & Variable Engine
# =============================================================================
# Provides zero-external-dependency source-line breakpoint relocation,
# PC-to-source-line lookup, and scoped local/parameter/`self.@ivar` variable
# decoding across Windows (dynamic DbgHelp.dll) and POSIX (DWARF / CLj).

require "cradare2"
require "./r2_godot_plugin"

# Harden Cradare2::Model::Registers JSON deserialization against 64-bit unsigned
# register values >= 2^63 (e.g. 0xffffffffffffffff = 18446744073709551615 in drj),
# signed negative integers, and >64-bit SIMD hex strings, independent of shard.lock.
struct ::Cradare2::Model::Registers
  def initialize(pull : ::JSON::PullParser)
    @values = Hash(String, UInt64).new
    pull.read_object do |key|
      case pull.kind
      when .int?
        raw = pull.raw_value
        val = raw.to_u64? || raw.to_i64?.try(&.to_u64!) || 0_u64
        pull.read_next
        @values[key] = val
      when .string?
        str = pull.read_string
        if str.starts_with?("0x") || str.starts_with?("0X")
          @values[key] = str[2..].to_u64?(16) || 0_u64
        else
          @values[key] = str.to_u64? || str.to_i64?.try(&.to_u64!) || 0_u64
        end
      else
        pull.skip
      end
    end
  end
end

module Lapis
  module Debugger
    class VariableInfo
      property name : String
      property type_name : String
      property value : String
      property address : UInt64
      property size : Int32
      property scope : String
      property children : Array(VariableInfo)

      def initialize(
        @name : String,
        @type_name : String,
        @value : String,
        @address : UInt64 = 0_u64,
        @size : Int32 = 0,
        @scope : String = "local",
        @children : Array(VariableInfo) = [] of VariableInfo,
      )
      end
    end

    struct ResolvedLine
      getter file : String
      getter line : Int32
      getter address : UInt64
      getter module_name : String

      def initialize(@file : String, @line : Int32, @address : UInt64, @module_name : String = "")
      end
    end

    struct ResolvedLocation
      getter file : String
      getter line : Int32
      getter function : String
      getter module_name : String
      getter address : UInt64

      def initialize(
        @file : String,
        @line : Int32,
        @function : String,
        @module_name : String = "",
        @address : UInt64 = 0_u64,
      )
      end
    end

    {% if flag?(:wasm) || flag?(:web) || flag?(:android) || flag?(:no_debugger) %}
      class SymbolEngine
        def refresh_modules(client : Cradare2::Client, extra_search_dirs : Array(String) = [] of String) : Nil
        end

        def loaded_module_count : Int32
          0
        end

        def loaded_bases_version : UInt64
          0_u64
        end

        def indexed_line_count : Int32
          0
        end

        def resolve_line_to_address(file : String, line : Int32, client : Cradare2::Client? = nil) : ResolvedLine?
          nil
        end

        def resolve_line_to_addresses(file : String, line : Int32, client : Cradare2::Client? = nil) : Array(ResolvedLine)
          [] of ResolvedLine
        end

        def resolve_address_to_location(address : UInt64, client : Cradare2::Client? = nil) : ResolvedLocation?
          nil
        end

        def inspect_variables(client : Cradare2::Client, pc : UInt64 = 0_u64) : Array(VariableInfo)
          [] of VariableInfo
        end

        def read_typed_value_at(client : Cradare2::Client, address : UInt64, type_name : String, byte_size : Int32) : String
          ""
        end

        def find_variable(vars : Array(VariableInfo), query : String) : VariableInfo?
          nil
        end

        def cleanup : Nil
        end
      end
    {% else %}
      {% if flag?(:win32) %}
        lib LibDbgHelpDyn
          SYMOPT_UNDNAME              = 0x00000002_u32
          SYMOPT_LOAD_LINES           = 0x00000010_u32
          SYMOPT_FAIL_CRITICAL_ERRORS = 0x00000200_u32
          SYMOPT_NO_PROMPTS           = 0x00080000_u32

          SYMFLAG_REGISTER  = 0x00000008_u32
          SYMFLAG_REGREL    = 0x00000010_u32
          SYMFLAG_FRAMEREL  = 0x00000020_u32
          SYMFLAG_PARAMETER = 0x00000040_u32
          SYMFLAG_LOCAL     = 0x00000080_u32
          SYMFLAG_NULL      = 0x00080000_u32

          # _IMAGEHLP_SYMBOL_TYPE_INFO (Windows SDK DbgHelp.h)
          TI_GET_SYMTAG        =  0
          TI_GET_SYMNAME       =  1
          TI_GET_LENGTH        =  2
          TI_GET_TYPE          =  3
          TI_GET_TYPEID        =  4
          TI_GET_BASETYPE      =  5
          TI_FINDCHILDREN      =  7
          TI_GET_DATAKIND      =  8
          TI_GET_OFFSET        = 10
          TI_GET_CHILDRENCOUNT = 13

          # SymTagEnum (cvconst.h)
          SYMTAG_DATA         =  7_u32
          SYMTAG_UDT          = 11_u32
          SYMTAG_ENUM         = 12_u32
          SYMTAG_POINTER_TYPE = 14_u32
          SYMTAG_ARRAY_TYPE   = 15_u32
          SYMTAG_BASE_TYPE    = 16_u32
          SYMTAG_TYPEDEF      = 17_u32

          # BasicType (cvconst.h)
          BT_VOID  =  1_u32
          BT_CHAR  =  2_u32
          BT_WCHAR =  3_u32
          BT_INT   =  6_u32
          BT_UINT  =  7_u32
          BT_FLOAT =  8_u32
          BT_BOOL  = 10_u32
          BT_LONG  = 13_u32
          BT_ULONG = 14_u32

          struct SrcCodeInfo
            size_of_struct : UInt32
            key : Void*
            mod_base : UInt64
            obj : StaticArray(UInt8, 261)
            file_name : StaticArray(UInt8, 261)
            line_number : UInt32
            address : UInt64
          end

          struct ImagehlpLine64
            size_of_struct : UInt32
            key : Void*
            line_number : UInt32
            file_name : UInt8*
            address : UInt64
          end

          struct SymbolInfoHeader
            size_of_struct : UInt32
            type_index : UInt32
            reserved : StaticArray(UInt64, 2)
            index : UInt32
            size : UInt32
            mod_base : UInt64
            flags : UInt32
            value : UInt64
            address : UInt64
            register : UInt32
            scope : UInt32
            tag : UInt32
            name_len : UInt32
            max_name_len : UInt32
            name : StaticArray(UInt8, 1)
          end

          struct SymbolInfoBuf
            header : SymbolInfoHeader
            extra_name : StaticArray(UInt8, 512)
          end

          struct ImagehlpStackFrame
            instruction_offset : UInt64
            return_offset : UInt64
            frame_offset : UInt64
            stack_offset : UInt64
            backing_store_offset : UInt64
            func_table_entry : UInt64
            params : StaticArray(UInt64, 4)
            reserved : StaticArray(UInt64, 5)
            virtual : Int32
            reserved2 : Int32
          end

          struct FindChildrenParams64
            count : UInt32
            start : UInt32
            child_id : StaticArray(UInt32, 64)
          end

          fun LoadLibraryA(lpLibFileName : LibC::Char*) : Void*
          fun GetModuleHandleA(lpModuleName : LibC::Char*) : Void*
          fun GetProcAddress(hModule : Void*, lpProcName : LibC::Char*) : Void*
        end
      {% end %}

      class SymbolEngine
        record LineEntry, file : String, norm_file : String, base_name : String, line : Int32, address : UInt64, module_name : String

        {% if flag?(:win32) %}
          alias EnumLinesCb = (LibDbgHelpDyn::SrcCodeInfo*, Void*) -> Int32
          alias EnumSymsCb = (LibDbgHelpDyn::SymbolInfoHeader*, UInt32, Void*) -> Int32

          alias SymInitFn = (Void*, UInt8*, Int32) -> Int32
          alias SymCleanupFn = (Void*) -> Int32
          alias SymSetOptionsFn = (UInt32) -> UInt32
          alias SymLoadModuleExFn = (Void*, Void*, UInt8*, UInt8*, UInt64, UInt32, Void*, UInt32) -> UInt64
          alias SymUnloadModule64Fn = (Void*, UInt64) -> Int32
          alias SymEnumLinesFn = (Void*, UInt64, UInt8*, UInt8*, Void*, Void*) -> Int32
          alias SymGetLineFromAddr64Fn = (Void*, UInt64, UInt32*, LibDbgHelpDyn::ImagehlpLine64*) -> Int32
          alias SymGetLineFromName64Fn = (Void*, UInt8*, UInt8*, UInt32, Int64*, LibDbgHelpDyn::ImagehlpLine64*) -> Int32
          alias SymFromAddrFn = (Void*, UInt64, UInt64*, LibDbgHelpDyn::SymbolInfoBuf*) -> Int32
          alias SymSetContextFn = (Void*, LibDbgHelpDyn::ImagehlpStackFrame*, Void*) -> Int32
          alias SymEnumSymbolsFn = (Void*, UInt64, UInt8*, Void*, Void*) -> Int32
          alias SymGetTypeInfoFn = (Void*, UInt64, UInt32, Int32, Void*) -> Int32

          @@dbg_mutex : ::Thread::Mutex = ::Thread::Mutex.new
          @@next_session_id : UInt64 = 0x51A0_0000_u64
          @@procs_loaded : Bool = false

          @@fn_sym_init : SymInitFn? = nil
          @@fn_sym_cleanup : SymCleanupFn? = nil
          @@fn_sym_set_opts : SymSetOptionsFn? = nil
          @@fn_sym_load_mod : SymLoadModuleExFn? = nil
          @@fn_sym_unload_mod : SymUnloadModule64Fn? = nil
          @@fn_sym_enum_lines : SymEnumLinesFn? = nil
          @@fn_sym_get_line : SymGetLineFromAddr64Fn? = nil
          @@fn_sym_get_line_name : SymGetLineFromName64Fn? = nil
          @@fn_sym_from_addr : SymFromAddrFn? = nil
          @@fn_sym_set_ctx : SymSetContextFn? = nil
          @@fn_sym_enum_syms : SymEnumSymbolsFn? = nil
          @@fn_sym_get_type : SymGetTypeInfoFn? = nil

          @session_handle : Void* = Pointer(Void).null
          @session_initialized : Bool = false
          @loaded_bases : Hash(UInt64, String) = Hash(UInt64, String).new

          protected def self.ensure_dbghelp_loaded! : Bool
            return true if @@procs_loaded
            h_dbg = LibDbgHelpDyn.GetModuleHandleA("dbghelp.dll")
            if h_dbg.null?
              h_dbg = LibDbgHelpDyn.LoadLibraryA("dbghelp.dll")
            end
            return false if h_dbg.null?

            p_init = LibDbgHelpDyn.GetProcAddress(h_dbg, "SymInitialize")
            p_clean = LibDbgHelpDyn.GetProcAddress(h_dbg, "SymCleanup")
            p_opts = LibDbgHelpDyn.GetProcAddress(h_dbg, "SymSetOptions")
            p_load = LibDbgHelpDyn.GetProcAddress(h_dbg, "SymLoadModuleEx")
            p_unload = LibDbgHelpDyn.GetProcAddress(h_dbg, "SymUnloadModule64")
            p_elines = LibDbgHelpDyn.GetProcAddress(h_dbg, "SymEnumLines")
            p_gline = LibDbgHelpDyn.GetProcAddress(h_dbg, "SymGetLineFromAddr64")
            p_gline_name = LibDbgHelpDyn.GetProcAddress(h_dbg, "SymGetLineFromName64")
            p_faddr = LibDbgHelpDyn.GetProcAddress(h_dbg, "SymFromAddr")
            p_sctx = LibDbgHelpDyn.GetProcAddress(h_dbg, "SymSetContext")
            p_esyms = LibDbgHelpDyn.GetProcAddress(h_dbg, "SymEnumSymbols")
            p_gtype = LibDbgHelpDyn.GetProcAddress(h_dbg, "SymGetTypeInfo")

            if p_init.null? || p_clean.null? || p_opts.null? || p_load.null? ||
               p_unload.null? || p_elines.null? || p_gline.null? || p_faddr.null? ||
               p_sctx.null? || p_esyms.null? || p_gtype.null?
              return false
            end

            @@fn_sym_init = SymInitFn.new(p_init, Pointer(Void).null)
            @@fn_sym_cleanup = SymCleanupFn.new(p_clean, Pointer(Void).null)
            @@fn_sym_set_opts = SymSetOptionsFn.new(p_opts, Pointer(Void).null)
            @@fn_sym_load_mod = SymLoadModuleExFn.new(p_load, Pointer(Void).null)
            @@fn_sym_unload_mod = SymUnloadModule64Fn.new(p_unload, Pointer(Void).null)
            @@fn_sym_enum_lines = SymEnumLinesFn.new(p_elines, Pointer(Void).null)
            @@fn_sym_get_line = SymGetLineFromAddr64Fn.new(p_gline, Pointer(Void).null)
            @@fn_sym_get_line_name = p_gline_name.null? ? nil : SymGetLineFromName64Fn.new(p_gline_name, Pointer(Void).null)
            @@fn_sym_from_addr = SymFromAddrFn.new(p_faddr, Pointer(Void).null)
            @@fn_sym_set_ctx = SymSetContextFn.new(p_sctx, Pointer(Void).null)
            @@fn_sym_enum_syms = SymEnumSymbolsFn.new(p_esyms, Pointer(Void).null)
            @@fn_sym_get_type = SymGetTypeInfoFn.new(p_gtype, Pointer(Void).null)
            @@procs_loaded = true
            true
          end
        {% end %}

        @lines_by_file : Hash(String, Array(LineEntry)) = Hash(String, Array(LineEntry)).new
        @lines_by_basename : Hash(String, Array(LineEntry)) = Hash(String, Array(LineEntry)).new
        @indexed_files : Set(String) = Set(String).new
        @loaded_bases_version : UInt64 = 0_u64
        @project_dirs : Array(String) = [] of String
        @data_mutex : ::Thread::Mutex = ::Thread::Mutex.new

        IGNORED_MODULE_SUBSTRINGS = [
          "ntdll", "kernel32", "kernelbase", "ucrtbase", "msvcrt", "vcruntime",
          "msvcp", "user32", "gdi32", "ole32", "oleaut32", "combase", "shell32",
          "advapi32", "rpcrt4", "sechost", "ws2_32", "dbghelp", "imm32", "win32u",
          "bcrypt", "cryptbase", "opengl32", "vulkan", "d3d11", "d3d12", "dxgi",
          "nvoglv", "atio6axx", "igxelpicd", "gc.dll", "libgc", "iconv", "pcre2",
          "libcrypto", "libssl", "libffi", "yaml.dll", "libz", "lapis_compiler",
        ]

        def self.normalize_source_path(path : String) : String
          clean = path.strip.gsub('\\', '/')
          clean = clean.lchop("res://") if clean.starts_with?("res://")
          clean = clean.lchop("./") if clean.starts_with?("./")
          clean.downcase
        end

        def add_project_dir(dir : String) : Nil
          clean = dir.strip.gsub('\\', '/').rstrip('/')
          return if clean.empty?
          @data_mutex.synchronize do
            @project_dirs << clean unless @project_dirs.includes?(clean)
          end
        end

        def loaded_module_count : Int32
          {% if flag?(:win32) %}
            @@dbg_mutex.synchronize { @loaded_bases.size }
          {% else %}
            @data_mutex.synchronize { @lines_by_file.empty? ? 0 : 1 }
          {% end %}
        end

        def loaded_bases_version : UInt64
          @data_mutex.synchronize { @loaded_bases_version }
        end

        def indexed_line_count : Int32
          @data_mutex.synchronize { @lines_by_file.values.sum(&.size) }
        end

        # Scans loaded modules in the debugged process and indexes their source line tables
        # relocated to their exact live ASLR base addresses.
        def refresh_modules(client : Cradare2::Client, extra_search_dirs : Array(String) = [] of String) : Nil
          extra_search_dirs.each { |d| add_project_dir(d) }
          mods = client.debug.modules rescue [] of Cradare2::Model::ModuleInfo
          return if mods.empty?

          candidate_mods = mods.select { |m| debuggable_module?(m) }
          return if candidate_mods.empty?

          {% if flag?(:win32) %}
            refresh_modules_win32(candidate_mods)
          {% else %}
            refresh_modules_dwarf(client, candidate_mods)
          {% end %}
        end

        private def debuggable_module?(mod : Cradare2::Model::ModuleInfo) : Bool
          return false if mod.base_address == 0_u64
          lower_name = mod.name.downcase
          lower_path = (mod.path || "").downcase
          return false if IGNORED_MODULE_SUBSTRINGS.any? { |pat| lower_name.includes?(pat) }
          # Skip huge godot engine host binary unless explicitly requested; focus on Crystal game/plugin/addon modules & standalone executables
          if (lower_name == "godot.exe" || lower_name == "godot" || lower_name.starts_with?("godot_v") || lower_name.includes?("godot.windows") || lower_name.includes?("godot.linux")) &&
             !lower_name.includes?("game") && !lower_name.includes?("test")
            return false
          end
          return true if lower_name.includes?("game") || lower_name.includes?("plugin") || lower_name.includes?("addon") || lower_name.includes?("target") || lower_name.includes?("test")
          return true if lower_path.includes?("/bin/") || lower_path.includes?("\\bin\\") || lower_path.includes?("/addons/") || lower_path.includes?("\\addons\\")
          # Also allow main executable of standalone targets
          lower_name.ends_with?(".exe") || !lower_name.includes?(".")
        end

        # Resolves a source file and 1-based line number to its primary live target virtual memory address.
        def resolve_line_to_address(file : String, line : Int32, client : Cradare2::Client? = nil) : ResolvedLine?
          resolve_line_to_addresses(file, line, client).first?
        end

        # Resolves a source file and 1-based line number to ALL live target virtual memory addresses
        # across every monomorphized specialization / inlined copy of that line (1 post-prologue address
        # per distinct enclosing function, capped at 32 specializations).
        def resolve_line_to_addresses(file : String, line : Int32, client : Cradare2::Client? = nil) : Array(ResolvedLine)
          results = [] of ResolvedLine
          return results if line <= 0

          {% if flag?(:win32) %}
            if loaded_module_count == 0 && client
              refresh_modules(client)
            end
            ensure_file_lines_indexed_win32(file)
            entries = @data_mutex.synchronize { matching_file_entries_unlocked(file) }
          {% else %}
            if @data_mutex.synchronize { @lines_by_file.empty? } && client
              refresh_modules(client)
            end
            entries = @data_mutex.synchronize { matching_file_entries_unlocked(file) }
            if entries.empty? && client
              refresh_modules(client)
              entries = @data_mutex.synchronize { matching_file_entries_unlocked(file) }
            end
          {% end %}

          if !entries.empty?
            # 1. Exact line matches
            exact = entries.select { |e| e.line == line }.sort_by(&.address)
            if !exact.empty?
              return pick_per_function_entries(exact)
            end

            # 2. Snap forward within 10 lines for comment / blank / signature lines
            nearby = entries.select { |e| e.line > line && e.line <= (line + 10) }.sort_by { |e| {e.line, e.address} }
            if first_near = nearby.first?
              same_near = nearby.select { |e| e.line == first_near.line }.sort_by(&.address)
              return pick_per_function_entries(same_near)
            end
          end

          {% unless flag?(:win32) %}
            # Fallback: query Cradare2 DWARF/CLj directly on POSIX where DWARF is present
            if c = client
              mappings = c.crystal.lines.for_line(file, line) rescue [] of Cradare2::Lines::InstructionMapping
              seen = Set(UInt64).new
              mappings.each do |m|
                next if m.address == 0_u64 || seen.includes?(m.address)
                seen.add(m.address)
                results << ResolvedLine.new(file, line, m.address, "")
                break if results.size >= 32
              end
            end
          {% end %}

          results
        end

        private def pick_per_function_entries(sorted_entries : Array(LineEntry)) : Array(ResolvedLine)
          return [] of ResolvedLine if sorted_entries.empty?

          groups = [] of Array(LineEntry)
          {% if flag?(:win32) %}
            by_fn_base = Hash(UInt64, Array(LineEntry)).new
            fn_order = [] of UInt64
            @@dbg_mutex.synchronize do
              faddr_fn = @session_initialized ? @@fn_sym_from_addr : nil
              sym_buf = LibDbgHelpDyn::SymbolInfoBuf.new
              sorted_entries.each do |e|
                key = 0_u64
                if faddr_fn
                  sym_buf.header.size_of_struct = sizeof(LibDbgHelpDyn::SymbolInfoHeader).to_u32
                  sym_buf.header.max_name_len = 512_u32
                  disp = 0_u64
                  ok = faddr_fn.call(@session_handle, e.address, pointerof(disp), pointerof(sym_buf))
                  if ok != 0 && e.address >= disp
                    key = e.address - disp
                  end
                end
                if key == 0_u64
                  # Fallback cluster by 64-byte gap if SymFromAddr didn't resolve a symbol
                  if last_key = fn_order.last?
                    last_addr = by_fn_base[last_key].last.address
                    if e.address >= last_addr && (e.address - last_addr) <= 64_u64
                      key = last_key
                    end
                  end
                  key = e.address if key == 0_u64
                end
                unless by_fn_base.has_key?(key)
                  by_fn_base[key] = [] of LineEntry
                  fn_order << key
                end
                by_fn_base[key] << e
              end
            end
            fn_order.each { |k| groups << by_fn_base[k] }
          {% else %}
            current = [sorted_entries.first]
            sorted_entries[1..].each do |e|
              prev = current.last
              if e.address >= prev.address && (e.address - prev.address) <= 64_u64
                current << e
              else
                groups << current
                current = [e]
              end
            end
            groups << current
          {% end %}

          seen_addrs = Set(UInt64).new
          resolved = [] of ResolvedLine
          groups.each do |grp|
            chosen = select_post_prologue_entry(grp)
            next if chosen.address == 0_u64 || seen_addrs.includes?(chosen.address)
            seen_addrs.add(chosen.address)
            resolved << ResolvedLine.new(chosen.file, chosen.line, chosen.address, chosen.module_name)
            break if resolved.size >= 32
          end
          resolved
        end

        # Resolves a live instruction pointer to its original Crystal source file, 1-based line, and demangled function.
        def resolve_address_to_location(address : UInt64, client : Cradare2::Client? = nil) : ResolvedLocation?
          return nil if address == 0_u64

          {% if flag?(:win32) %}
            if loc = resolve_address_win32(address, client)
              return loc
            end
            return nil
          {% else %}
            if c = client
              line_info = c.cmd("CL. @ 0x#{address.to_s(16)}").strip rescue ""
              file_path = ""
              line_num = 0
              if m = line_info.match(/(.+):(\d+)/)
                cand_f = m[1].strip.gsub('\\', '/')
                if cand_f != "??" && !cand_f.includes?("Cannot")
                  file_path = cand_f
                  line_num = m[2].to_i32? || 0
                end
              end
              if file_path.empty?
                if loc_m = (c.crystal.lines.at(address) rescue nil)
                  file_path = loc_m.normalized_file
                  line_num = loc_m.line
                end
              end
              raw_fn = c.cmd("fd @ 0x#{address.to_s(16)}").strip rescue ""
              demangled = raw_fn.empty? ? "0x#{address.to_s(16)}" : Cradare2::Util::Demangler.demangle(raw_fn, c.transport)
              mod = c.debug.module_at(address) rescue nil
              mod_name = mod ? mod.name : ""
              if !file_path.empty? && line_num > 0
                return ResolvedLocation.new(file_path, line_num, demangled, mod_name, address)
              end
            end

            nil
          {% end %}
        end

        # Inspects all scoped parameters, local variables, and `self.@ivar` fields at the current execution point.
        def inspect_variables(client : Cradare2::Client, pc : UInt64 = 0_u64) : Array(VariableInfo)
          regs = client.debug.registers
          active_pc = pc > 0_u64 ? pc : regs.pc
          return [] of VariableInfo if active_pc == 0_u64

          if loaded_module_count == 0
            refresh_modules(client)
          end

          {% if flag?(:win32) %}
            vars = inspect_variables_win32(client, active_pc, regs)
            return vars unless vars.empty?
          {% end %}

          inspect_variables_fallback(client, regs)
        end

        # Searches a hierarchical variable snapshot by variable name, `@ivar`, or `self.@ivar`.
        def find_variable(vars : Array(VariableInfo), query : String) : VariableInfo?
          clean = query.strip
          return nil if clean.empty?

          if clean.starts_with?("self.")
            sub = clean.lchop("self.")
            if self_var = vars.find { |v| v.name == "self" }
              return find_variable(self_var.children, sub)
            end
          end

          alt_ivar = clean.starts_with?('@') ? clean.lchop('@') : "@#{clean}"
          vars.each do |v|
            return v if v.name == clean || v.name == alt_ivar
          end

          if self_var = vars.find { |v| v.name == "self" }
            self_var.children.each do |ch|
              return ch if ch.name == clean || ch.name == alt_ivar
            end
          end

          vars.each do |v|
            if found = find_variable(v.children, clean)
              return found
            end
          end

          nil
        end

        # Reads and formats a typed value directly from target process memory at `address`.
        def read_typed_value_at(
          client : Cradare2::Client,
          address : UInt64,
          type_name : String,
          byte_size : Int32,
        ) : String
          return "<unmapped 0x0>" if address == 0_u64
          t = type_name.strip
          tl = t.downcase

          begin
            # 1. Crystal String pointer (stored at stack/ivar slot as a 64-bit pointer to CrystalString)
            if t == "String" || t == "::String" || tl == "string*"
              str_ptr = client.memory.read_u64(address)
              return format_crystal_string(client, str_ptr)
            end

            # 2. Godot Vector / Color structs stored inline
            if (t.ends_with?("Vector2") || tl == "godot::vector2") && byte_size >= 8
              bytes = client.memory.read_bytes(address, 8)
              x = IO::ByteFormat::LittleEndian.decode(Float32, bytes[0, 4])
              y = IO::ByteFormat::LittleEndian.decode(Float32, bytes[4, 4])
              return "(#{x.round(4)}, #{y.round(4)})"
            elsif (t.ends_with?("Vector2i") || tl == "godot::vector2i") && byte_size >= 8
              bytes = client.memory.read_bytes(address, 8)
              x = IO::ByteFormat::LittleEndian.decode(Int32, bytes[0, 4])
              y = IO::ByteFormat::LittleEndian.decode(Int32, bytes[4, 4])
              return "(#{x}, #{y})"
            elsif (t.ends_with?("Vector3") || tl == "godot::vector3") && byte_size >= 12
              bytes = client.memory.read_bytes(address, 12)
              x = IO::ByteFormat::LittleEndian.decode(Float32, bytes[0, 4])
              y = IO::ByteFormat::LittleEndian.decode(Float32, bytes[4, 4])
              z = IO::ByteFormat::LittleEndian.decode(Float32, bytes[8, 4])
              return "(#{x.round(4)}, #{y.round(4)}, #{z.round(4)})"
            elsif (t.ends_with?("Color") || tl == "godot::color") && byte_size >= 16
              bytes = client.memory.read_bytes(address, 16)
              r = IO::ByteFormat::LittleEndian.decode(Float32, bytes[0, 4])
              g = IO::ByteFormat::LittleEndian.decode(Float32, bytes[4, 4])
              b = IO::ByteFormat::LittleEndian.decode(Float32, bytes[8, 4])
              a = IO::ByteFormat::LittleEndian.decode(Float32, bytes[12, 4])
              return "Color(#{r.round(3)}, #{g.round(3)}, #{b.round(3)}, #{a.round(3)})"
            end

            # 3. Primitives by type name & byte size
            if tl == "bool" || (byte_size == 1 && tl.includes?("bool"))
              return (client.memory.read_u8(address) != 0_u8).to_s
            elsif tl.includes?("float32") || tl == "float" || (tl.includes?("float") && byte_size == 4)
              bytes = client.memory.read_bytes(address, 4)
              return IO::ByteFormat::LittleEndian.decode(Float32, bytes[0, 4]).to_s
            elsif tl.includes?("float64") || tl == "double" || (tl.includes?("float") && byte_size == 8)
              bytes = client.memory.read_bytes(address, 8)
              return IO::ByteFormat::LittleEndian.decode(Float64, bytes[0, 8]).to_s
            elsif tl.starts_with?("uint8") || tl == "u8" || tl == "unsigned char"
              return client.memory.read_u8(address).to_s
            elsif tl.starts_with?("int8") || tl == "i8" || tl == "signed char" || tl == "char"
              return client.memory.read_i8(address).to_s
            elsif tl.starts_with?("uint16") || tl == "u16"
              return client.memory.read_u16(address).to_s
            elsif tl.starts_with?("int16") || tl == "i16"
              return client.memory.read_i16(address).to_s
            elsif tl.starts_with?("uint32") || tl == "u32" || (tl.includes?("unsigned") && byte_size == 4)
              return client.memory.read_u32(address).to_s
            elsif tl.starts_with?("int32") || tl == "i32" || tl == "int" || (byte_size == 4 && !tl.includes?("*"))
              return client.memory.read_i32(address).to_s
            elsif tl.starts_with?("uint64") || tl == "u64" || (tl.includes?("unsigned") && byte_size == 8)
              val = client.memory.read_u64(address)
              return "#{val} (0x#{val.to_s(16)})"
            elsif tl.starts_with?("int64") || tl == "i64" || tl == "__int64"
              return client.memory.read_i64(address).to_s
            end

            # 4. Pointers & Crystal reference objects (8 bytes on 64-bit)
            if byte_size == 8 || tl.ends_with?("*") || tl.includes?("pointer")
              ptr = client.memory.read_u64(address)
              return "nil (0x0)" if ptr == 0_u64
              return "0x#{ptr.to_s(16)}"
            elsif byte_size == 1
              return client.memory.read_u8(address).to_s
            elsif byte_size == 2
              return client.memory.read_i16(address).to_s
            elsif byte_size == 4
              return client.memory.read_i32(address).to_s
            else
              val = client.memory.read_u64(address)
              return "0x#{val.to_s(16)}"
            end
          rescue
            "<unreadable @ 0x#{address.to_s(16)}>"
          end
        end

        def cleanup : Nil
          {% if flag?(:win32) %}
            @@dbg_mutex.synchronize do
              if @session_initialized && !@session_handle.null?
                if unload_fn = @@fn_sym_unload_mod
                  @loaded_bases.each_key do |b|
                    unload_fn.call(@session_handle, b)
                  end
                end
                if clean_fn = @@fn_sym_cleanup
                  clean_fn.call(@session_handle)
                end
              end
              @loaded_bases.clear
              @session_initialized = false
              @session_handle = Pointer(Void).null
            end
          {% end %}
          @data_mutex.synchronize do
            @lines_by_file.clear
            @lines_by_basename.clear
            @indexed_files.clear
            @loaded_bases_version = 0_u64
          end
        end

        private def format_crystal_string(client : Cradare2::Client, str_ptr : UInt64) : String
          return "nil" if str_ptr == 0_u64
          return "0x#{str_ptr.to_s(16)}" if str_ptr < 0x10000_u64
          cstr = client.crystal.read_string(str_ptr, max_bytes: 256)
          if cstr.bytesize >= 0 && cstr.bytesize <= 256 && cstr.length >= 0 && cstr.length <= cstr.bytesize
            cstr.value.inspect
          else
            "0x#{str_ptr.to_s(16)}"
          end
        rescue
          "0x#{str_ptr.to_s(16)}"
        end

        private def matching_file_entries_unlocked(file : String) : Array(LineEntry)
          norm = self.class.normalize_source_path(file)
          if exact = @lines_by_file[norm]?
            return exact.dup
          end

          # Suffix match (e.g. "src/main.cr" matching "z:/lapis/spec/fixtures/.../src/main.cr")
          suffix = norm.starts_with?('/') ? norm : "/#{norm}"
          @lines_by_file.each do |k, list|
            if k == norm || k.ends_with?(suffix) || norm.ends_with?("/#{k}")
              return list.dup
            end
          end

          base = File.basename(norm)
          if by_base = @lines_by_basename[base]?
            return by_base.dup
          end
          [] of LineEntry
        end

        private def select_post_prologue_entry(entries : Array(LineEntry)) : LineEntry
          return entries.first if entries.size <= 1
          first = entries[0]
          second = entries[1]
          {% if flag?(:win32) %}
            # If `first` sits right at offset 0 of a function prologue (`displacement == 0`)
            # and `second` is on the exact same line within 64 bytes, prefer `second` so stack args are spilled!
            is_fn_entry = @@dbg_mutex.synchronize do
              if @session_initialized && (faddr_fn = @@fn_sym_from_addr)
                sym_buf = LibDbgHelpDyn::SymbolInfoBuf.new
                sym_buf.header.size_of_struct = sizeof(LibDbgHelpDyn::SymbolInfoHeader).to_u32
                sym_buf.header.max_name_len = 512_u32
                disp = 0_u64
                ok = faddr_fn.call(@session_handle, first.address, pointerof(disp), pointerof(sym_buf))
                ok != 0 && disp == 0_u64
              else
                false
              end
            end
            if is_fn_entry && second.address > first.address && (second.address - first.address) <= 64_u64
              return second
            end
          {% else %}
            if second.address > first.address && (second.address - first.address) <= 32_u64
              return second
            end
          {% end %}
          first
        end

        private def record_line_entry(file : String, line : Int32, address : UInt64, module_name : String) : Nil
          return if file.empty? || line <= 0 || address == 0_u64
          norm = self.class.normalize_source_path(file)
          base = File.basename(norm)
          entry = LineEntry.new(file.gsub('\\', '/'), norm, base, line, address, module_name)
          @data_mutex.synchronize do
            (@lines_by_file[norm] ||= [] of LineEntry) << entry
            (@lines_by_basename[base] ||= [] of LineEntry) << entry
          end
        end

        private def inspect_variables_fallback(client : Cradare2::Client, regs : Cradare2::Model::Registers) : Array(VariableInfo)
          vars = [] of VariableInfo
          output = client.cmd("afvd") rescue ""
          output.each_line do |raw_line|
            line = raw_line.strip
            next if line.empty?
            if m = line.match(/^var\s+([a-zA-Z0-9_]+)\s*=\s*(0x[0-9a-fA-F]+)\s*(.*)$/)
              vname = m[1]
              addr = m[2][2..].to_u64?(16) || 0_u64
              val = addr > 0_u64 ? read_typed_value_at(client, addr, "Int64", 8) : m[3].strip
              vars << VariableInfo.new(vname, "stack", val, address: addr, size: 8)
            elsif m = line.match(/^([a-zA-Z0-9_]+)\s*:\s*([^\s=]+)\s*=\s*(.*)$/)
              vars << VariableInfo.new(m[1], m[2], m[3])
            end
          end

          # Expose ABI first argument (`self` candidate in RCX on Win64 / RDI on SysV x86_64) when non-zero
          self_cand = {% if flag?(:win32) %} regs.rcx {% else %} regs.rdi {% end %}
          if vars.none? { |v| v.name == "self" } && self_cand > 0x10000_u64
            vars.unshift(VariableInfo.new("self", "Pointer", "0x#{self_cand.to_s(16)}", address: self_cand, size: 8, scope: "parameter"))
          end
          vars
        end

        {% unless flag?(:win32) %}
          private def refresh_modules_dwarf(client : Cradare2::Client, mods : Array(Cradare2::Model::ModuleInfo)) : Nil
            @data_mutex.synchronize do
              @lines_by_file.clear
              @lines_by_basename.clear
              @indexed_files.clear
              @loaded_bases_version += 1_u64
            end

            # Query live r2 CLj if already populated
            clj_raw = client.cmd("CLj").strip rescue ""
            if !clj_raw.empty? && clj_raw != "[]"
              if parsed = (::JSON.parse(clj_raw) rescue nil)
                if arr = parsed.as_a?
                  arr.each do |item|
                    addr = item["addr"]?.try(&.as_i64?.try(&.to_u64)) || item["offset"]?.try(&.as_i64?.try(&.to_u64)) || 0_u64
                    file = item["file"]?.try(&.as_s?) || ""
                    ln = item["line"]?.try(&.as_i?) || 0
                    record_line_entry(file, ln, addr, "") if addr > 0_u64 && !file.empty? && ln > 0
                  end
                end
              end
            end

            return unless @data_mutex.synchronize { @lines_by_file.empty? }

            # Offline DWARF CLj extraction per loaded module, relocated to mod.base_address
            mods.each do |mod|
              mpath = mod.path
              next unless mpath && File.file?(mpath)
              Cradare2.open(mpath) do |sub|
                info_baddr = (sub.info.base_address rescue 0_u64)
                sub_clj = sub.cmd("CLj").strip rescue ""
                next if sub_clj.empty? || sub_clj == "[]"
                if parsed = (::JSON.parse(sub_clj) rescue nil)
                  if arr = parsed.as_a?
                    arr.each do |item|
                      raw_addr = item["addr"]?.try(&.as_i64?.try(&.to_u64)) || item["offset"]?.try(&.as_i64?.try(&.to_u64)) || 0_u64
                      file = item["file"]?.try(&.as_s?) || ""
                      ln = item["line"]?.try(&.as_i?) || 0
                      next if raw_addr == 0_u64 || file.empty? || ln <= 0
                      rva = raw_addr >= info_baddr ? (raw_addr - info_baddr) : raw_addr
                      record_line_entry(file, ln, mod.base_address + rva, mod.name)
                    end
                  end
                end
              end
            rescue
            end
          end
        {% end %}

        {% if flag?(:win32) %}
          private class WinLineCollector
            property engine : SymbolEngine
            property mod_name : String

            def initialize(@engine : SymbolEngine, @mod_name : String)
            end
          end

          private struct RawWinLocal
            getter name : String
            getter type_index : UInt32
            getter mod_base : UInt64
            getter flags : UInt32
            getter register : UInt32
            getter offset : Int64
            getter sym_size : UInt32

            def initialize(
              @name : String,
              @type_index : UInt32,
              @mod_base : UInt64,
              @flags : UInt32,
              @register : UInt32,
              @offset : Int64,
              @sym_size : UInt32,
            )
            end
          end

          private class WinSymCollector
            property items : Array(RawWinLocal) = [] of RawWinLocal
          end

          private def refresh_modules_win32(mods : Array(Cradare2::Model::ModuleInfo)) : Nil
            @@dbg_mutex.synchronize do
              return unless self.class.ensure_dbghelp_loaded!

              proj_dirs_snap = @data_mutex.synchronize { @project_dirs.dup }
              search_dirs = [] of String
              proj_dirs_snap.each do |pd|
                search_dirs << pd.gsub('/', '\\')
                search_dirs << File.join(pd, "bin").gsub('/', '\\')
                search_dirs << File.join(pd, "addons", "crystal_integration", "bin").gsub('/', '\\')
              end
              mods.each do |m|
                if (mpath = m.path) && !mpath.empty? && File.file?(mpath)
                  dir = File.dirname(mpath).gsub('/', '\\')
                  search_dirs << dir
                  # If inside addons/crystal_integration/bin, also add project root bin/ for shadow PDB resolution
                  parent3 = File.expand_path(File.join(dir, "..", "..", "..", "bin")).gsub('/', '\\')
                  search_dirs << parent3 if Dir.exists?(parent3)
                end
              end
              search_path = search_dirs.uniq.select { |d| Dir.exists?(d) }.join(";")

              unless @session_initialized
                @@next_session_id += 1_u64
                @session_handle = Pointer(Void).new(@@next_session_id)
                opts = LibDbgHelpDyn::SYMOPT_UNDNAME |
                       LibDbgHelpDyn::SYMOPT_LOAD_LINES |
                       LibDbgHelpDyn::SYMOPT_FAIL_CRITICAL_ERRORS |
                       LibDbgHelpDyn::SYMOPT_NO_PROMPTS
                @@fn_sym_set_opts.not_nil!.call(opts)
                sp_ptr = search_path.empty? ? Pointer(UInt8).null : search_path.to_unsafe
                ok = @@fn_sym_init.not_nil!.call(@session_handle, sp_ptr, 0)
                return if ok == 0
                @session_initialized = true
              end

              load_fn = @@fn_sym_load_mod.not_nil!
              unload_fn = @@fn_sym_unload_mod.not_nil!
              bases_changed = false

              # Unload any stale module bases that changed across hot-reload
              current_bases = mods.map(&.base_address).to_set
              stale_bases = @loaded_bases.keys.reject { |b| current_bases.includes?(b) }
              stale_bases.each do |sb|
                unload_fn.call(@session_handle, sb)
                @loaded_bases.delete(sb)
                bases_changed = true
              end

              # Load PDB headers only (O(modules), ~30ms) — never eagerly enumerate all PDB lines!
              # Individual source files are indexed lazily on demand via file-filtered SymEnumLines.
              mods.each do |mod|
                next if @loaded_bases.has_key?(mod.base_address)
                mod_path = resolve_disk_module_path(mod)
                next unless mod_path && File.file?(mod_path)

                fsize = File.size(mod_path).to_u32
                loaded_base = load_fn.call(
                  @session_handle,
                  Pointer(Void).null,
                  mod_path.to_unsafe,
                  mod.name.to_unsafe,
                  mod.base_address,
                  fsize,
                  Pointer(Void).null,
                  0_u32
                )
                if loaded_base != 0_u64
                  @loaded_bases[loaded_base] = mod.name
                  bases_changed = true
                end
              end

              if bases_changed
                @data_mutex.synchronize do
                  @lines_by_file.clear
                  @lines_by_basename.clear
                  @indexed_files.clear
                  @loaded_bases_version += 1_u64
                end
              end
            end
          end

          # Lazily indexes PDB line entries for a single requested source file via file-filtered SymEnumLines.
          # Caches both hits and misses per `@loaded_bases_version` so large PDBs (45+ MB) resolve in ~15-30ms
          # with hundreds of entries instead of scanning 900,000+ stdlib/engine lines.
          private def ensure_file_lines_indexed_win32(file : String) : Nil
            norm = self.class.normalize_source_path(file)
            return if norm.empty?
            already = @data_mutex.synchronize { @indexed_files.includes?(norm) }
            return if already

            @@dbg_mutex.synchronize do
              return unless @session_initialized
              enum_lines_fn = @@fn_sym_enum_lines
              return unless enum_lines_fn
              return if @loaded_bases.empty?

              already_locked = @data_mutex.synchronize { @indexed_files.includes?(norm) }
              return if already_locked

              proj_dirs_snap = @data_mutex.synchronize { @project_dirs.dup }
              clean_fwd = file.strip.gsub('\\', '/')
              clean_fwd = clean_fwd.lchop("res://") if clean_fwd.starts_with?("res://")
              clean_fwd = clean_fwd.lchop("./") if clean_fwd.starts_with?("./")
              base_name = File.basename(clean_fwd)

              # Build ordered filter masks: exact Windows path first (~25ms), then wildcard basename (~90ms)
              masks = [] of String
              if clean_fwd.size >= 2 && clean_fwd[1] == ':'
                win_exact = clean_fwd[0].upcase.to_s + clean_fwd[1..].gsub('/', '\\')
                masks << win_exact
              else
                proj_dirs_snap.each do |pd|
                  cand = File.join(pd, clean_fwd).gsub('/', '\\')
                  if cand.size >= 2 && cand[1] == ':'
                    cand = cand[0].upcase.to_s + cand[1..]
                  end
                  masks << cand unless masks.includes?(cand)
                end
              end
              wildcard_mask = "*#{base_name}"
              masks << wildcard_mask unless base_name.empty? || masks.includes?(wildcard_mask)

              cb = ->(info_ptr : LibDbgHelpDyn::SrcCodeInfo*, ctx_ptr : Void*) : Int32 {
                c = ctx_ptr.as(WinLineCollector)
                fname = String.new(info_ptr.value.file_name.to_unsafe)
                lnum = info_ptr.value.line_number.to_i32
                addr = info_ptr.value.address
                c.engine.record_win_line_from_cb(fname, lnum, addr, c.mod_name)
                1
              }

              found_any = false
              masks.each do |mask|
                @loaded_bases.each do |mod_base, mod_name|
                  before_cnt = @data_mutex.synchronize { @lines_by_file.values.sum(&.size) }
                  collector = WinLineCollector.new(self, mod_name)
                  enum_lines_fn.call(@session_handle, mod_base, Pointer(UInt8).null, mask.to_unsafe, cb.pointer, collector.as(Void*))
                  after_cnt = @data_mutex.synchronize { @lines_by_file.values.sum(&.size) }
                  found_any = true if after_cnt > before_cnt
                end
                break if found_any
              end

              @data_mutex.synchronize { @indexed_files.add(norm) }
            end
          end

          protected def record_win_line_from_cb(file : String, line : Int32, address : UInt64, mod_name : String) : Nil
            record_line_entry(file, line, address, mod_name)
          end

          private def resolve_disk_module_path(mod : Cradare2::Model::ModuleInfo) : String?
            if (mpath = mod.path) && !mpath.empty? && File.file?(mpath)
              return mpath
            end
            proj_dirs_snap = @data_mutex.synchronize { @project_dirs.dup }
            proj_dirs_snap.each do |pd|
              [
                File.join(pd, "addons", "crystal_integration", "bin", mod.name),
                File.join(pd, "bin", mod.name),
                File.join(pd, mod.name),
              ].each do |cand|
                return cand if File.file?(cand)
              end
            end
            nil
          end

          private def resolve_address_win32(address : UInt64, client : Cradare2::Client?) : ResolvedLocation?
            @@dbg_mutex.synchronize do
              return nil unless @session_initialized
              gline_fn = @@fn_sym_get_line
              faddr_fn = @@fn_sym_from_addr
              return nil unless gline_fn && faddr_fn

              line_rec = LibDbgHelpDyn::ImagehlpLine64.new
              line_rec.size_of_struct = sizeof(LibDbgHelpDyn::ImagehlpLine64).to_u32
              disp32 = 0_u32
              line_ok = gline_fn.call(@session_handle, address, pointerof(disp32), pointerof(line_rec))

              file_str = ""
              line_num = 0
              if line_ok != 0 && !line_rec.file_name.null?
                file_str = String.new(line_rec.file_name).gsub('\\', '/')
                line_num = line_rec.line_number.to_i32
              end

              sym_buf = LibDbgHelpDyn::SymbolInfoBuf.new
              sym_buf.header.size_of_struct = sizeof(LibDbgHelpDyn::SymbolInfoHeader).to_u32
              sym_buf.header.max_name_len = 512_u32
              disp64 = 0_u64
              sym_ok = faddr_fn.call(@session_handle, address, pointerof(disp64), pointerof(sym_buf))

              fn_name = if sym_ok != 0 && sym_buf.header.name_len > 0
                          raw_sym = String.new(pointerof(sym_buf.header.@name).as(UInt8*), sym_buf.header.name_len)
                          Cradare2::Util::Demangler.clean_crystal_symbol(raw_sym)
                        elsif c = client
                          raw = c.cmd("fd @ 0x#{address.to_s(16)}").strip rescue ""
                          raw.empty? ? "0x#{address.to_s(16)}" : Cradare2::Util::Demangler.demangle(raw, c.transport)
                        else
                          "0x#{address.to_s(16)}"
                        end

              mod_name = ""
              best_base = 0_u64
              @loaded_bases.each do |b, mname|
                if address >= b && b >= best_base
                  best_base = b
                  mod_name = mname
                end
              end
              if mod_name.empty? && (c = client)
                mod_name = (c.debug.module_at(address) rescue nil).try(&.name) || ""
              end

              return nil if file_str.empty? && sym_ok == 0
              ResolvedLocation.new(file_str, line_num, fn_name, mod_name, address)
            end
          end

          private def inspect_variables_win32(
            client : Cradare2::Client,
            pc : UInt64,
            regs : Cradare2::Model::Registers,
          ) : Array(VariableInfo)
            raw_locals = [] of RawWinLocal
            type_meta = Hash(Tuple(UInt64, UInt32), NamedTuple(
              type_name: String,
              byte_size: Int32,
              is_pointer: Bool,
              pointee_name: String,
              fields: Array(NamedTuple(name: String, type_name: String, offset: Int32, size: Int32)),
            )).new

            @@dbg_mutex.synchronize do
              return [] of VariableInfo unless @session_initialized
              sctx_fn = @@fn_sym_set_ctx
              esyms_fn = @@fn_sym_enum_syms
              return [] of VariableInfo unless sctx_fn && esyms_fn

              frame = LibDbgHelpDyn::ImagehlpStackFrame.new
              frame.instruction_offset = pc
              frame.stack_offset = regs.sp
              frame.frame_offset = regs.bp
              sctx_fn.call(@session_handle, pointerof(frame), Pointer(Void).null)

              col = WinSymCollector.new
              cb = ->(sym_ptr : LibDbgHelpDyn::SymbolInfoHeader*, _sym_size : UInt32, ctx_ptr : Void*) : Int32 {
                c = ctx_ptr.as(WinSymCollector)
                hdr = sym_ptr.value
                if (hdr.flags & LibDbgHelpDyn::SYMFLAG_NULL) == 0_u32 && hdr.name_len > 0_u32
                  nm = String.new(pointerof(sym_ptr.value.@name).as(UInt8*), hdr.name_len)
                  c.items << RawWinLocal.new(
                    name: nm,
                    type_index: hdr.type_index,
                    mod_base: hdr.mod_base,
                    flags: hdr.flags,
                    register: hdr.register,
                    offset: hdr.address.to_i64!,
                    sym_size: hdr.size
                  )
                end
                1
              }
              esyms_fn.call(@session_handle, 0_u64, "*".to_unsafe, cb.pointer, col.as(Void*))
              raw_locals = col.items

              raw_locals.each do |rl|
                next if rl.type_index == 0_u32 || rl.mod_base == 0_u64
                key = {rl.mod_base, rl.type_index}
                unless type_meta.has_key?(key)
                  type_meta[key] = query_type_metadata_locked(rl.mod_base, rl.type_index)
                end
              end
            end

            results = [] of VariableInfo
            seen_names = Set(String).new

            raw_locals.each do |rl|
              next if rl.name.starts_with?("__temp_")
              next if seen_names.includes?(rl.name)
              seen_names.add(rl.name)

              meta = type_meta[{rl.mod_base, rl.type_index}]?
              tname = meta ? meta[:type_name] : "unknown"
              bsize = meta && meta[:byte_size] > 0 ? meta[:byte_size] : (rl.sym_size > 0 ? rl.sym_size.to_i32 : 8)
              scope_str = (rl.flags & LibDbgHelpDyn::SYMFLAG_PARAMETER) != 0_u32 ? "parameter" : "local"

              is_reg = (rl.flags & LibDbgHelpDyn::SYMFLAG_REGISTER) != 0_u32
              var_addr = compute_variable_address_win32(rl, regs)
              val_str = if is_reg && var_addr == 0_u64
                          reg_val = read_cv_register(rl.register, regs)
                          format_register_value(client, reg_val, tname)
                        elsif var_addr > 0_u64
                          read_typed_value_at(client, var_addr, tname, bsize)
                        else
                          "<optimized>"
                        end

              children = [] of VariableInfo
              if meta && !meta[:fields].empty? && (var_addr > 0_u64 || (is_reg && meta[:is_pointer]))
                # For Crystal reference objects (like `self : Player*`), dereference stack slot or read register pointer directly!
                obj_base = if is_reg && meta[:is_pointer]
                             read_cv_register(rl.register, regs)
                           elsif meta[:is_pointer]
                             client.memory.read_u64(var_addr) rescue 0_u64
                           else
                             var_addr
                           end
                if obj_base > 0x10000_u64
                  if meta[:is_pointer]
                    tname = meta[:pointee_name] unless meta[:pointee_name].empty?
                    val_str = "#{tname} @ 0x#{obj_base.to_s(16)}"
                  end
                  children = expand_object_fields(client, obj_base, meta[:fields], is_self: rl.name == "self")
                end
              end

              results << VariableInfo.new(
                name: rl.name,
                type_name: tname,
                value: val_str,
                address: var_addr,
                size: bsize,
                scope: scope_str,
                children: children
              )
            end

            results
          end

          private def expand_object_fields(
            client : Cradare2::Client,
            obj_base : UInt64,
            fields : Array(NamedTuple(name: String, type_name: String, offset: Int32, size: Int32)),
            is_self : Bool,
          ) : Array(VariableInfo)
            children = [] of VariableInfo
            godot_ptr = 0_u64
            godot_id = 0_u64

            fields.each do |fld|
              fname = fld[:name]
              next if fname == "type_id" || fname == "@type_id"
              faddr = obj_base + fld[:offset].to_u64
              fval = read_typed_value_at(client, faddr, fld[:type_name], fld[:size])

              if fname == "pointer" || fname == "@pointer"
                godot_ptr = client.memory.read_u64(faddr) rescue 0_u64
              elsif fname == "instance_id" || fname == "@instance_id"
                godot_id = client.memory.read_u64(faddr) rescue 0_u64
              end

              display_name = fname.starts_with?('@') ? fname : "@#{fname}"
              children << VariableInfo.new(
                name: display_name,
                type_name: fld[:type_name],
                value: fval,
                address: faddr,
                size: fld[:size],
                scope: "ivar"
              )
            end

            if is_self && (godot_ptr > 0x10000_u64 || godot_id > 0_u64)
              alive_badge = if godot_ptr > 0x10000_u64
                              hdr = R2GodotPlugin.read_object_header(client, godot_ptr) rescue nil
                              if hdr && hdr.is_alive
                                "[ALIVE] ObjectID=#{godot_id > 0 ? godot_id : hdr.instance_id} (native=0x#{godot_ptr.to_s(16)})"
                              elsif godot_id > 0_u64
                                "[ALIVE] ObjectID=#{godot_id} (native=0x#{godot_ptr.to_s(16)})"
                              else
                                "[DEAD POINTER] native=0x#{godot_ptr.to_s(16)}"
                              end
                            else
                              "ObjectID=#{godot_id} (detached/null pointer)"
                            end
              children.unshift(VariableInfo.new(
                name: "[Godot Object]",
                type_name: "ObjectDB",
                value: alive_badge,
                address: godot_ptr,
                size: 8,
                scope: "engine"
              ))
            end

            children
          end

          private def format_register_value(client : Cradare2::Client, reg_val : UInt64, type_name : String) : String
            tl = type_name.downcase
            if type_name == "String" || type_name == "::String"
              format_crystal_string(client, reg_val)
            elsif tl == "bool"
              ((reg_val & 1_u64) != 0_u64).to_s
            elsif tl == "int32" || tl == "i32" || tl == "int"
              reg_val.to_u32!.to_i32!.to_s
            elsif tl == "uint32" || tl == "u32"
              reg_val.to_u32!.to_s
            elsif tl == "int64" || tl == "i64"
              reg_val.to_i64!.to_s
            else
              "0x#{reg_val.to_s(16)}"
            end
          end

          private def compute_variable_address_win32(rl : RawWinLocal, regs : Cradare2::Model::Registers) : UInt64
            if (rl.flags & LibDbgHelpDyn::SYMFLAG_REGREL) != 0_u32
              base_reg = read_cv_register(rl.register, regs)
              return 0_u64 if base_reg == 0_u64
              (base_reg.to_i64! + rl.offset).to_u64!
            elsif (rl.flags & LibDbgHelpDyn::SYMFLAG_FRAMEREL) != 0_u32
              return 0_u64 if regs.bp == 0_u64
              (regs.bp.to_i64! + rl.offset).to_u64!
            elsif (rl.flags & LibDbgHelpDyn::SYMFLAG_REGISTER) != 0_u32
              0_u64
            else
              rl.offset > 0 ? rl.offset.to_u64 : 0_u64
            end
          end

          # Maps CodeView CV_HREG_e AMD64 register IDs (328..343) to live CPU register values.
          private def read_cv_register(cv_reg : UInt32, regs : Cradare2::Model::Registers) : UInt64
            case cv_reg
            when 328_u32 then regs.rax
            when 329_u32 then regs.rbx
            when 330_u32 then regs.rcx
            when 331_u32 then regs.rdx
            when 332_u32 then regs.rsi
            when 333_u32 then regs.rdi
            when 334_u32 then regs.bp
            when 335_u32 then regs.sp
            when 336_u32 then regs.r8
            when 337_u32 then regs.r9
            when 338_u32 then regs.r10
            when 339_u32 then regs.values["r11"]? || 0_u64
            when 340_u32 then regs.values["r12"]? || 0_u64
            when 341_u32 then regs.values["r13"]? || 0_u64
            when 342_u32 then regs.values["r14"]? || 0_u64
            when 343_u32 then regs.values["r15"]? || 0_u64
            else
              regs.sp
            end
          end

          private def query_type_metadata_locked(mod_base : UInt64, type_id : UInt32)
            empty_fields = [] of NamedTuple(name: String, type_name: String, offset: Int32, size: Int32)
            gtype_fn = @@fn_sym_get_type
            unless gtype_fn
              return {type_name: "unknown", byte_size: 8, is_pointer: false, pointee_name: "", fields: empty_fields}
            end

            tag = 0_u32
            gtype_fn.call(@session_handle, mod_base, type_id, LibDbgHelpDyn::TI_GET_SYMTAG, pointerof(tag).as(Void*))
            len = 0_u64
            gtype_fn.call(@session_handle, mod_base, type_id, LibDbgHelpDyn::TI_GET_LENGTH, pointerof(len).as(Void*))
            byte_sz = len > 0_u64 ? len.to_i32 : 8

            if tag == LibDbgHelpDyn::SYMTAG_POINTER_TYPE
              inner_id = 0_u32
              gtype_fn.call(@session_handle, mod_base, type_id, LibDbgHelpDyn::TI_GET_TYPE, pointerof(inner_id).as(Void*))
              inner_name = resolve_simple_type_name_locked(mod_base, inner_id)
              fields = inner_id != 0_u32 ? query_udt_fields_locked(mod_base, inner_id) : empty_fields
              tlabel = inner_name == "String" ? "String" : (inner_name.empty? ? "Pointer" : "#{inner_name}*")
              return {
                type_name:    tlabel,
                byte_size:    8,
                is_pointer:   inner_name != "String",
                pointee_name: inner_name,
                fields:       fields,
              }
            elsif tag == LibDbgHelpDyn::SYMTAG_UDT
              uname = resolve_simple_type_name_locked(mod_base, type_id)
              fields = query_udt_fields_locked(mod_base, type_id)
              return {
                type_name:    uname.empty? ? "Struct" : uname,
                byte_size:    byte_sz,
                is_pointer:   false,
                pointee_name: "",
                fields:       fields,
              }
            else
              sname = resolve_simple_type_name_locked(mod_base, type_id)
              return {
                type_name:    sname.empty? ? "Int#{byte_sz * 8}" : sname,
                byte_size:    byte_sz,
                is_pointer:   false,
                pointee_name: "",
                fields:       empty_fields,
              }
            end
          end

          private def resolve_simple_type_name_locked(mod_base : UInt64, type_id : UInt32) : String
            return "" if type_id == 0_u32
            gtype_fn = @@fn_sym_get_type.not_nil!

            tag = 0_u32
            gtype_fn.call(@session_handle, mod_base, type_id, LibDbgHelpDyn::TI_GET_SYMTAG, pointerof(tag).as(Void*))
            len = 0_u64
            gtype_fn.call(@session_handle, mod_base, type_id, LibDbgHelpDyn::TI_GET_LENGTH, pointerof(len).as(Void*))

            if tag == LibDbgHelpDyn::SYMTAG_BASE_TYPE
              bt = 0_u32
              gtype_fn.call(@session_handle, mod_base, type_id, LibDbgHelpDyn::TI_GET_BASETYPE, pointerof(bt).as(Void*))
              bits = (len > 0 ? len * 8 : 32).to_i32
              return case bt
              when LibDbgHelpDyn::BT_VOID  then "Void"
              when LibDbgHelpDyn::BT_BOOL  then "Bool"
              when LibDbgHelpDyn::BT_CHAR  then "UInt8"
              when LibDbgHelpDyn::BT_WCHAR then "UInt16"
              when LibDbgHelpDyn::BT_INT, LibDbgHelpDyn::BT_LONG
                "Int#{bits}"
              when LibDbgHelpDyn::BT_UINT, LibDbgHelpDyn::BT_ULONG
                "UInt#{bits}"
              when LibDbgHelpDyn::BT_FLOAT
                "Float#{bits}"
              else
                "Int#{bits}"
              end
            elsif tag == LibDbgHelpDyn::SYMTAG_POINTER_TYPE
              inner = 0_u32
              gtype_fn.call(@session_handle, mod_base, type_id, LibDbgHelpDyn::TI_GET_TYPE, pointerof(inner).as(Void*))
              in_name = resolve_simple_type_name_locked(mod_base, inner)
              return in_name == "String" ? "String" : (in_name.empty? ? "Void*" : "#{in_name}*")
            end

            wptr = Pointer(UInt16).null
            if gtype_fn.call(@session_handle, mod_base, type_id, LibDbgHelpDyn::TI_GET_SYMNAME, pointerof(wptr).as(Void*)) != 0 && !wptr.null?
              str, _ = String.from_utf16(wptr)
              LibC.LocalFree(wptr.as(LibC::HLOCAL))
              return str
            end
            ""
          end

          private def query_udt_fields_locked(
            mod_base : UInt64,
            udt_type_id : UInt32,
          ) : Array(NamedTuple(name: String, type_name: String, offset: Int32, size: Int32))
            fields = [] of NamedTuple(name: String, type_name: String, offset: Int32, size: Int32)
            gtype_fn = @@fn_sym_get_type.not_nil!

            inner_tag = 0_u32
            gtype_fn.call(@session_handle, mod_base, udt_type_id, LibDbgHelpDyn::TI_GET_SYMTAG, pointerof(inner_tag).as(Void*))
            return fields unless inner_tag == LibDbgHelpDyn::SYMTAG_UDT

            child_count = 0_u32
            if gtype_fn.call(@session_handle, mod_base, udt_type_id, LibDbgHelpDyn::TI_GET_CHILDRENCOUNT, pointerof(child_count).as(Void*)) == 0
              return fields
            end
            return fields if child_count == 0_u32

            capped = child_count > 64_u32 ? 64_u32 : child_count
            params = LibDbgHelpDyn::FindChildrenParams64.new
            params.count = capped
            params.start = 0_u32

            if gtype_fn.call(@session_handle, mod_base, udt_type_id, LibDbgHelpDyn::TI_FINDCHILDREN, pointerof(params).as(Void*)) == 0
              return fields
            end

            capped.times do |idx|
              cid = params.child_id[idx]
              ctag = 0_u32
              gtype_fn.call(@session_handle, mod_base, cid, LibDbgHelpDyn::TI_GET_SYMTAG, pointerof(ctag).as(Void*))
              next unless ctag == LibDbgHelpDyn::SYMTAG_DATA

              wptr = Pointer(UInt16).null
              fname = ""
              if gtype_fn.call(@session_handle, mod_base, cid, LibDbgHelpDyn::TI_GET_SYMNAME, pointerof(wptr).as(Void*)) != 0 && !wptr.null?
                fname, _ = String.from_utf16(wptr)
                LibC.LocalFree(wptr.as(LibC::HLOCAL))
              end
              next if fname.empty?

              off = 0_u32
              gtype_fn.call(@session_handle, mod_base, cid, LibDbgHelpDyn::TI_GET_OFFSET, pointerof(off).as(Void*))

              ftype_id = 0_u32
              gtype_fn.call(@session_handle, mod_base, cid, LibDbgHelpDyn::TI_GET_TYPE, pointerof(ftype_id).as(Void*))
              flen = 0_u64
              if ftype_id != 0_u32
                gtype_fn.call(@session_handle, mod_base, ftype_id, LibDbgHelpDyn::TI_GET_LENGTH, pointerof(flen).as(Void*))
              end
              ftname = resolve_simple_type_name_locked(mod_base, ftype_id)
              fsize = flen > 0_u64 ? flen.to_i32 : 8

              fields << {name: fname, type_name: ftname.empty? ? "Int#{fsize * 8}" : ftname, offset: off.to_i32, size: fsize}
            end

            fields
          end
        {% end %}
      end
    {% end %}
  end
end
