require "../core/env"
require "../core/logger"
require "../core/process_runner"
require "../core/crystal_toolchain"
require "compress/zip"
require "file_utils"
require "json"

module Lapis
  module Commands
    module AndroidToolchain
      ALLOWED_NDK_DT_NEEDED = Set{
        "libc.so",
        "libm.so",
        "libdl.so",
        "liblog.so",
        "libandroid.so",
        "libz.so",
        "libEGL.so",
        "libGLESv1_CM.so",
        "libGLESv2.so",
        "libGLESv3.so",
        "libvulkan.so",
        "libOpenSLES.so",
        "libaaudio.so",
        "libmediandk.so",
        "libnativewindow.so",
        "libsync.so",
      }

      record ToolchainInfo,
        crystal_bin : String?,
        crystal_stdlib_path : String?,
        llvm_dll_dir : String?,
        lld_bin : String?,
        lld_is_multicall : Bool,
        llvm_strip_bin : String?,
        sdk_dir : Path?,
        ndk_dir : Path?,
        ndk_clangxx_bin : String?,
        apksigner_bin : String?,
        zipalign_bin : String?,
        adb_bin : String?,
        java_bin : String?,
        keytool_bin : String?,
        android_cli_bin : String?,
        debug_keystore : Path,
        arm64_deps_dir : Path?,
        x86_64_deps_dir : Path?,
        tool_env_path : String do
        def deps_ready?(abi : String) : Bool
          case abi
          when "arm64-v8a", "arm64", "aarch64"
            !arm64_deps_dir.nil?
          when "x86_64"
            !x86_64_deps_dir.nil?
          else
            false
          end
        end
      end

      def self.resolve(project_dir : Path = Core::Env::ROOT_DIR) : ToolchainInfo
        root = Core::Env::ROOT_DIR
        exe_ext = Core::Env.exe_ext
        sep = Core::Env.path_sep
        cache_base = Core::Env.windows? ? Path.new(ENV["LOCALAPPDATA"]? || Path.home.join("AppData/Local").to_s) : Path.home.join(".cache")

        # 1. Resolve LLVM 24 DLL directory (Windows)
        llvm_dll_dir : String? = nil
        if Core::Env.windows?
          [
            ENV["LAPIS_LLVM24_DLL_DIR"]?,
            "C:/SolVinCache/tools/llvm-24-wasm/dlls",
            "C:/SolVinCache/tools/llvm-24-src/build/bin",
          ].compact.each do |d|
            if !d.empty? && Dir.exists?(d) && File.exists?(Path.new(d).join("LLVM-C.dll"))
              llvm_dll_dir = Path.new(d).expand.to_s
              break
            end
          end
        end

        probe_env = Hash(String, String).new
        if ldir = llvm_dll_dir
          probe_env["PATH"] = "#{ldir}#{sep}#{ENV["PATH"]? || ""}"
        end

        # 2. Resolve Crystal compiler capable of targeting aarch64-linux-android & x86_64-linux-android
        crystal_candidates = [] of String
        [ENV["CRYSTAL_ANDROID_BIN"]?, ENV["CRYSTAL_WASM_BIN"]?].compact.each do |eb|
          crystal_candidates << eb unless eb.empty?
        end
        crystal_candidates << cache_base.join("lapis", "crystal-wasm", "crystal#{exe_ext}").to_s
        crystal_candidates << root.parent.join("crystal", ".build", "crystal#{exe_ext}").to_s
        crystal_candidates << project_dir.parent.join("crystal", ".build", "crystal#{exe_ext}").to_s
        if Core::Env.windows?
          crystal_candidates << "C:/Users/sol.vin/GitHub/crystal/.build/crystal.exe"
          crystal_candidates << "C:/SolVinCache/tools/crystal-wasm/crystal.exe"
        end
        if path_cr = Process.find_executable("crystal")
          crystal_candidates << path_cr
        end

        resolved_crystal : String? = nil
        resolved_stdlib : String? = nil

        crystal_candidates.uniq.each do |cand|
          next unless File.exists?(cand)
          ver_res = Core::ProcessRunner.capture(cand, ["--version"], env: probe_env)
          next unless ver_res[:status].success?
          c_path = Path.new(cand).expand
          repo_dir = c_path.parent.basename == ".build" ? c_path.parent.parent : c_path.parent
          cap_rep = Core::CrystalToolchain.probe_capabilities(nil, repo_dir, probe_env)
          # Prefer a compiler whose stdlib passes full Android readiness (or has x86_64-android + aarch64-android)
          has_full_and = cap_rep.android_ready? || Dir.exists?(repo_dir.join("src/lib_c/x86_64-android"))
          if resolved_crystal.nil? || has_full_and
            resolved_crystal = c_path.to_s
            if (env_std = ENV["CRYSTAL_ANDROID_PATH"]? || ENV["CRYSTAL_WASM_PATH"]?) && !env_std.empty?
              resolved_stdlib = env_std
            elsif Dir.exists?(repo_dir.join("src"))
              parts = [repo_dir.join("src").to_s]
              parts << repo_dir.join("lib").to_s if Dir.exists?(repo_dir.join("lib"))
              resolved_stdlib = parts.join(sep)
            end
            break if has_full_and
          end
        end

        # 3. Resolve Android CLI, SDK, and NDK
        android_cli_candidates = [] of Path
        if Core::Env.windows?
          if up = ENV["USERPROFILE"]?
            android_cli_candidates << Path.new(up, "AppData", "AndroidCLI", "android.exe")
          end
        else
          android_cli_candidates << Path.home.join(".local/bin/android")
        end
        if p_acli = Process.find_executable("android")
          android_cli_candidates << Path.new(p_acli)
        end
        android_cli_bin = android_cli_candidates.find { |p| File.exists?(p) }.try(&.expand.to_s)

        sdk_candidates = [] of Path
        [ENV["ANDROID_HOME"]?, ENV["ANDROID_SDK_ROOT"]?].compact.each do |es|
          sdk_candidates << Path.new(es).expand unless es.empty?
        end
        if Core::Env.windows?
          sdk_candidates << cache_base.join("Android/Sdk")
          sdk_candidates << Path.new("C:/SolVinCache/tools/android-sdk")
        elsif Core::Env.macos?
          sdk_candidates << Path.home.join("Library/Android/sdk")
        else
          sdk_candidates << Path.home.join("Android/Sdk")
          sdk_candidates << Path.new("/usr/local/lib/android/sdk")
        end
        sdk_candidates << cache_base.join("lapis/android-sdk")
        sdk_dir = sdk_candidates.find { |d| Dir.exists?(d) }

        ndk_candidates = [] of Path
        [ENV["ANDROID_NDK_HOME"]?, ENV["ANDROID_NDK_ROOT"]?].compact.each do |en|
          ndk_candidates << Path.new(en).expand unless en.empty?
        end
        if sd = sdk_dir
          ndk_parent = sd.join("ndk")
          if Dir.exists?(ndk_parent)
            Dir.children(ndk_parent).sort.reverse_each do |ver|
              ndk_candidates << ndk_parent.join(ver)
            end
          end
          ndk_candidates << sd.join("ndk-bundle")
        end
        ndk_dir = ndk_candidates.find { |d| File.exists?(d.join("build/cmake/android.toolchain.cmake")) }

        ndk_clangxx_bin : String? = nil
        ndk_bin_dir : Path? = nil
        if nd = ndk_dir
          prebuilt_root = nd.join("toolchains/llvm/prebuilt")
          if Dir.exists?(prebuilt_root)
            if host_sub = Dir.children(prebuilt_root).sort.first?
              ndk_bin_dir = prebuilt_root.join(host_sub, "bin")
              cand_cxx = Core::Env.windows? ? [ndk_bin_dir.join("clang++.exe"), ndk_bin_dir.join("clang++.cmd")] : [ndk_bin_dir.join("clang++")]
              ndk_clangxx_bin = cand_cxx.find { |p| File.exists?(p) }.try(&.to_s)
            end
          end
        end

        # 4. Resolve LLD (ld.lld or multi-call lld -flavor gnu) and llvm-strip
        lld_bin : String? = nil
        lld_is_multicall = false
        lld_search_dirs = [] of Path
        lld_search_dirs << ndk_bin_dir if ndk_bin_dir
        lld_search_dirs << Path.new(llvm_dll_dir) if llvm_dll_dir
        if Core::Env.windows?
          lld_search_dirs << Path.new("C:/SolVinCache/tools/llvm-24-src/build/bin")
          lld_search_dirs << Path.new("C:/SolVinCache/tools/emsdk/upstream/bin")
        end
        if (em_env = ENV["EMSDK"]?) && !em_env.empty?
          lld_search_dirs << Path.new(em_env, "upstream/bin")
        end

        lld_search_dirs.each do |ldir|
          next unless Dir.exists?(ldir)
          ld_lld = ldir.join("ld.lld#{exe_ext}")
          if File.exists?(ld_lld)
            lld_bin = ld_lld.expand.to_s
            lld_is_multicall = false
            break
          end
          multicall = ldir.join("lld#{exe_ext}")
          if File.exists?(multicall)
            lld_bin = multicall.expand.to_s
            lld_is_multicall = true
            break
          end
        end
        if lld_bin.nil?
          if sys_ld_lld = (Process.find_executable("ld.lld") || Process.find_executable("ld.lld-24"))
            lld_bin = sys_ld_lld
            lld_is_multicall = false
          elsif sys_lld = (Process.find_executable("lld") || Process.find_executable("lld-24"))
            lld_bin = sys_lld
            lld_is_multicall = true
          end
        end

        llvm_strip_bin : String? = nil
        lld_search_dirs.each do |ldir|
          cand_strip = ldir.join("llvm-strip#{exe_ext}")
          if File.exists?(cand_strip)
            llvm_strip_bin = cand_strip.expand.to_s
            break
          end
        end
        llvm_strip_bin ||= Process.find_executable("llvm-strip") || Process.find_executable("llvm-strip-24")

        # 5. Resolve build-tools (apksigner, zipalign), platform-tools (adb), and Java / keytool
        apksigner_bin : String? = nil
        zipalign_bin : String? = nil
        adb_bin : String? = nil
        extra_paths = [] of String
        extra_paths << llvm_dll_dir if llvm_dll_dir

        if sd = sdk_dir
          bt_root = sd.join("build-tools")
          if Dir.exists?(bt_root)
            Dir.children(bt_root).sort.reverse_each do |ver|
              bt_dir = bt_root.join(ver)
              cand_apk = Core::Env.windows? ? bt_dir.join("apksigner.bat") : bt_dir.join("apksigner")
              cand_zip = bt_dir.join("zipalign#{exe_ext}")
              apksigner_bin ||= cand_apk.to_s if File.exists?(cand_apk)
              zipalign_bin ||= cand_zip.to_s if File.exists?(cand_zip)
              if apksigner_bin || zipalign_bin
                extra_paths << bt_dir.to_s
                break
              end
            end
          end
          pt_adb = sd.join("platform-tools", "adb#{exe_ext}")
          if File.exists?(pt_adb)
            adb_bin = pt_adb.to_s
            extra_paths << pt_adb.parent.to_s
          end
        end
        apksigner_bin ||= Process.find_executable("apksigner")
        zipalign_bin ||= Process.find_executable("zipalign")
        adb_bin ||= Process.find_executable("adb")

        java_bin = Process.find_executable("java")
        keytool_bin = Process.find_executable("keytool")
        if java_bin.nil? || keytool_bin.nil?
          jdk_search_roots = [] of Path
          if (jh = ENV["JAVA_HOME"]?) && !jh.empty?
            jdk_search_roots << Path.new(jh)
          end
          jdk_cache = cache_base.join("lapis/jdk")
          jdk_search_roots << jdk_cache
          if Dir.exists?(jdk_cache)
            Dir.children(jdk_cache).sort.reverse_each do |sub|
              sub_p = jdk_cache.join(sub)
              jdk_search_roots << sub_p if Dir.exists?(sub_p)
            end
          end
          if Core::Env.windows?
            if up = ENV["USERPROFILE"]?
              acli_dir = Path.new(up, "AppData", "AndroidCLI")
              if Dir.exists?(acli_dir)
                Dir.glob(acli_dir.to_s.gsub('\\', '/') + "/**/java.exe").each do |j|
                  jdk_search_roots << Path.new(j).parent.parent
                end
              end
            end
            jdk_search_roots << Path.new("C:/SolVinCache/tools/jdk")
          end
          jdk_search_roots.each do |jr|
            j_cand = jr.join("bin", "java#{exe_ext}")
            k_cand = jr.join("bin", "keytool#{exe_ext}")
            if File.exists?(j_cand)
              java_bin ||= j_cand.expand.to_s
              extra_paths << j_cand.parent.expand.to_s
            end
            if File.exists?(k_cand)
              keytool_bin ||= k_cand.expand.to_s
            end
          end
        end

        # 6. Resolve rsrc/android/{arm64-v8a,x86_64} static archives & Bionic stubs
        dep_roots = [
          project_dir.join("lib/lapis/rsrc/android"),
          root.join("rsrc/android"),
          cache_base.join("lapis/android-deps"),
        ]
        if (env_deps = ENV["LAPIS_ANDROID_DEPS_DIR"]?) && !env_deps.empty?
          dep_roots.unshift(Path.new(env_deps).expand)
        end
        if global_lp = Core::Env.global_libgodot_path
          dep_roots << global_lp.join("rsrc/android")
        end

        arm64_dir : Path? = nil
        x86_64_dir : Path? = nil
        dep_roots.each do |dr|
          c_arm = dr.join("arm64-v8a")
          if arm64_dir.nil? && File.exists?(c_arm.join("libgc.a")) && File.exists?(c_arm.join("libpcre2-8.a")) && File.exists?(c_arm.join("sysroot/libz.so"))
            arm64_dir = c_arm.expand
          end
          c_x64 = dr.join("x86_64")
          if x86_64_dir.nil? && File.exists?(c_x64.join("libgc.a")) && File.exists?(c_x64.join("libpcre2-8.a")) && File.exists?(c_x64.join("sysroot/libz.so"))
            x86_64_dir = c_x64.expand
          end
        end

        debug_ks = if (env_ks = ENV["GODOT_ANDROID_KEYSTORE_DEBUG_PATH"]?) && !env_ks.empty?
                     Path.new(env_ks).expand
                   else
                     Path.home.join(".android/debug.keystore")
                   end

        ToolchainInfo.new(
          crystal_bin: resolved_crystal,
          crystal_stdlib_path: resolved_stdlib,
          llvm_dll_dir: llvm_dll_dir,
          lld_bin: lld_bin,
          lld_is_multicall: lld_is_multicall,
          llvm_strip_bin: llvm_strip_bin,
          sdk_dir: sdk_dir,
          ndk_dir: ndk_dir,
          ndk_clangxx_bin: ndk_clangxx_bin,
          apksigner_bin: apksigner_bin,
          zipalign_bin: zipalign_bin,
          adb_bin: adb_bin,
          java_bin: java_bin,
          keytool_bin: keytool_bin,
          android_cli_bin: android_cli_bin,
          debug_keystore: debug_ks,
          arm64_deps_dir: arm64_dir,
          x86_64_deps_dir: x86_64_dir,
          tool_env_path: (extra_paths.uniq + [ENV["PATH"]? || ""]).reject(&.empty?).join(sep)
        )
      end
    end

    module AndroidAudit
      record Finding, file : String, line : Int32, severity : Symbol, pattern : String, hint : String

      record ElfVerifyResult,
        valid : Bool,
        machine : UInt16,
        min_load_align : UInt64,
        exports_init : Bool,
        needed_libs : Array(String),
        disallowed_libs : Array(String),
        errors : Array(String)

      record ApkVerifyResult,
        valid : Bool,
        size_bytes : Int64,
        has_manifest : Bool,
        has_dex : Bool,
        has_godot_so : Bool,
        has_v2_or_v1_sig : Bool,
        verified_abis : Array(String),
        elf_results : Hash(String, ElfVerifyResult),
        errors : Array(String)

      RULES = [
        {regex: /^\s*require\s+"emerald(?:"|\/)/, severity: :error, label: "Desktop LibVLC (`emerald`) import", hint: "Wrap `require \"emerald\"` in `{% if flag?(:windows) || (flag?(:linux) && !flag?(:android)) || flag?(:darwin) %}`."},
        {regex: /^\s*require\s+"cradare2(?:"|\/)/, severity: :error, label: "Desktop radare2 (`cradare2`) import", hint: "Wrap debugger imports in `{% unless flag?(:android) || flag?(:wasm) || flag?(:web) %}`."},
        {regex: /\bProcess\.(?:run|new|fork|exec)\b/, severity: :warn, label: "OS subprocess spawn (`Process.*`)", hint: "Android SELinux blocks `execve` of app-writable binaries (`targetSdk >= 29`); guard behind `unless Lapis.android?`."},
      ]

      def self.audit_project(project_dir : Path) : Array(Finding)
        findings = [] of Finding
        scan_roots = [project_dir.join("src")]
        addons_dir = project_dir.join("addons")
        if Dir.exists?(addons_dir)
          Dir.each_child(addons_dir) do |child|
            next if child == "crystal_integration"
            addon_src = addons_dir.join(child, "src")
            scan_roots << addon_src if Dir.exists?(addon_src)
          end
        end

        android_guard_re = /flag\?\(:(?:android|mobile|windows|win32|darwin|macos)\)/
        scan_roots.each do |sroot|
          next unless Dir.exists?(sroot)
          Dir.glob(sroot.join("**/*.cr").to_s.gsub('\\', '/')).sort.each do |file|
            rel = Path.new(file).relative_to(project_dir).to_s.gsub('\\', '/') rescue file
            macro_stack = [] of Tuple(Bool, Bool) # {is_platform_cond, active_on_android}
            (File.read(file) rescue "").each_line.with_index(1) do |line, line_no|
              stripped = line.lstrip
              next if stripped.starts_with?("#")
              if stripped.starts_with?("{%")
                if m = stripped.match(/^\{\%-?\s*(if|unless)\b(.*?)\%\}/)
                  kw = m[1]
                  cond = m[2]
                  if cond.matches?(android_guard_re)
                    mentions_android = cond.includes?(":android") || cond.includes?(":mobile")
                    active = if mentions_android
                               neg = cond.includes?("!flag?(:android)") || cond.includes?("!flag?(:mobile)")
                               kw == "if" ? !neg : neg
                             else
                               # e.g. `if flag?(:windows)` -> inactive on Android; `unless flag?(:windows)` -> active
                               kw == "unless"
                             end
                    macro_stack << {true, active}
                  else
                    macro_stack << {false, true}
                  end
                  next
                elsif stripped.matches?(/^\{\%-?\s*else\b/)
                  if !macro_stack.empty?
                    is_pc, act = macro_stack.pop
                    macro_stack << (is_pc ? {true, !act} : {false, true})
                  end
                  next
                elsif stripped.matches?(/^\{\%-?\s*(?:for|begin)\b/)
                  macro_stack << {false, true}
                  next
                elsif stripped.matches?(/^\{\%-?\s*end\b/)
                  macro_stack.pop unless macro_stack.empty?
                  next
                end
              end

              next unless macro_stack.all?(&.[1])

              # Check @[Link(...)] for non-NDK libraries
              if lm = stripped.match(/^\s*@\[Link\(([^)]+)\)\]/)
                link_arg = lm[1]
                unless link_arg.includes?("\"c\"") || link_arg.includes?("\"m\"") || link_arg.includes?("\"dl\"") ||
                       link_arg.includes?("\"log\"") || link_arg.includes?("\"android\"") || link_arg.includes?("\"gc\"") ||
                       link_arg.includes?("\"pcre2-8\"") || link_arg.includes?("\"z\"")
                  findings << Finding.new(rel, line_no, :error, "Native @[Link(#{link_arg})]", "Gate desktop native libraries behind `{% unless flag?(:android) || flag?(:wasm) %}` or provide an Android `.a` archive.")
                end
              end

              RULES.each do |rule|
                if stripped.matches?(rule[:regex])
                  findings << Finding.new(rel, line_no, rule[:severity], rule[:label], rule[:hint])
                end
              end
            end
          end
        end
        findings
      end

      def self.verify_elf_file(path : Path | String, expected_abi : String, expected_symbol : String = "crystal_library_init") : ElfVerifyResult
        bytes = File.open(path.to_s, "rb") { |f| io = IO::Memory.new; IO.copy(f, io); io.to_slice }
        verify_elf_bytes(bytes, expected_abi, expected_symbol: expected_symbol)
      end

      # Pure-Crystal ELF64 shared library verifier for Android (checks machine, 16KB PT_LOAD alignment, entry symbol export, and DT_NEEDED allowlist)
      def self.verify_elf_bytes(bytes : Bytes, expected_abi : String, expected_symbol : String = "crystal_library_init") : ElfVerifyResult
        errors = [] of String
        needed = [] of String
        disallowed = [] of String

        if bytes.size < 64
          return ElfVerifyResult.new(false, 0_u16, 0_u64, false, needed, disallowed, ["File too small (#{bytes.size} bytes) to be a valid ELF64 binary"])
        end

        unless bytes[0] == 0x7f_u8 && bytes[1] == 'E'.ord.to_u8 && bytes[2] == 'L'.ord.to_u8 && bytes[3] == 'F'.ord.to_u8
          return ElfVerifyResult.new(false, 0_u16, 0_u64, false, needed, disallowed, ["Invalid ELF magic header"])
        end

        ei_class = bytes[4]
        ei_data = bytes[5]
        errors << "Expected 64-bit ELF (EI_CLASS=2), got #{ei_class}" unless ei_class == 2_u8
        errors << "Expected little-endian ELF (EI_DATA=1), got #{ei_data}" unless ei_data == 1_u8

        e_type = IO::ByteFormat::LittleEndian.decode(UInt16, bytes[16, 2])
        e_machine = IO::ByteFormat::LittleEndian.decode(UInt16, bytes[18, 2])
        e_phoff = IO::ByteFormat::LittleEndian.decode(UInt64, bytes[32, 8])
        e_shoff = IO::ByteFormat::LittleEndian.decode(UInt64, bytes[40, 8])
        e_phentsize = IO::ByteFormat::LittleEndian.decode(UInt16, bytes[54, 2])
        e_phnum = IO::ByteFormat::LittleEndian.decode(UInt16, bytes[56, 2])
        e_shentsize = IO::ByteFormat::LittleEndian.decode(UInt16, bytes[58, 2])
        e_shnum = IO::ByteFormat::LittleEndian.decode(UInt16, bytes[60, 2])

        errors << "Expected shared object ET_DYN (e_type=3), got #{e_type}" unless e_type == 3_u16

        expected_mach = case expected_abi
                        when "arm64-v8a", "arm64", "aarch64" then 183_u16 # EM_AARCH64
                        when "x86_64"                        then 62_u16  # EM_X86_64
                        else                                      0_u16
                        end
        if expected_mach != 0_u16 && e_machine != expected_mach
          errors << "ELF machine mismatch for #{expected_abi}: expected #{expected_mach}, got #{e_machine}"
        end

        # Inspect Program Headers for PT_LOAD 16KB alignment
        min_align = UInt64::MAX
        load_count = 0
        if e_phoff > 0 && e_phentsize >= 56
          e_phnum.times do |i|
            off = e_phoff + i.to_u64 * e_phentsize.to_u64
            break if off + 56 > bytes.size.to_u64
            p_type = IO::ByteFormat::LittleEndian.decode(UInt32, bytes[off.to_i, 4])
            if p_type == 1_u32 # PT_LOAD
              load_count += 1
              p_align = IO::ByteFormat::LittleEndian.decode(UInt64, bytes[(off + 48).to_i, 8])
              min_align = p_align if p_align < min_align
            end
          end
        end
        min_align = 0_u64 if load_count == 0
        if min_align < 16384_u64
          errors << "Android 15+ 16KB page-size violation: minimum PT_LOAD p_align is #{min_align} bytes (must be >= 16384)"
        end

        # Inspect Section Headers (.dynsym, .dynstr, .dynamic)
        exports_init = false
        if e_shoff > 0 && e_shentsize >= 64 && e_shnum > 0
          sections = Array({UInt32, UInt64, UInt64, UInt32, UInt64}).new(e_shnum.to_i)
          e_shnum.times do |i|
            off = e_shoff + i.to_u64 * e_shentsize.to_u64
            break if off + 64 > bytes.size.to_u64
            sh_type = IO::ByteFormat::LittleEndian.decode(UInt32, bytes[(off + 4).to_i, 4])
            sh_offset = IO::ByteFormat::LittleEndian.decode(UInt64, bytes[(off + 24).to_i, 8])
            sh_size = IO::ByteFormat::LittleEndian.decode(UInt64, bytes[(off + 32).to_i, 8])
            sh_link = IO::ByteFormat::LittleEndian.decode(UInt32, bytes[(off + 40).to_i, 4])
            sh_entsize = IO::ByteFormat::LittleEndian.decode(UInt64, bytes[(off + 56).to_i, 8])
            sections << {sh_type, sh_offset, sh_size, sh_link, sh_entsize}
          end

          read_cstr = ->(strtab_off : UInt64, strtab_sz : UInt64, idx : UInt64) : String do
            return "" if idx >= strtab_sz
            start = (strtab_off + idx).to_i
            max_end = (strtab_off + strtab_sz).to_i.clamp(0, bytes.size)
            return "" if start >= max_end
            cur = start
            while cur < max_end && bytes[cur] != 0_u8
              cur += 1
            end
            String.new(bytes[start, cur - start])
          end

          sections.each do |(sh_type, sh_offset, sh_size, sh_link, sh_entsize)|
            if sh_type == 11_u32 && sh_link < sections.size # SHT_DYNSYM
              _, str_off, str_sz, _, _ = sections[sh_link.to_i]
              ent_sz = sh_entsize > 0 ? sh_entsize : 24_u64
              count = sh_size // ent_sz
              count.times do | idx |
                soff = sh_offset + idx * ent_sz
                break if soff + 24 > bytes.size.to_u64
                st_name = IO::ByteFormat::LittleEndian.decode(UInt32, bytes[soff.to_i, 4])
                st_info = bytes[(soff + 4).to_i]
                st_shndx = IO::ByteFormat::LittleEndian.decode(UInt16, bytes[(soff + 6).to_i, 2])
                bind = st_info >> 4
                if st_shndx != 0_u16 && (bind == 1_u8 || bind == 2_u8)
                  sym_name = read_cstr.call(str_off, str_sz, st_name.to_u64)
                  exports_init = true if sym_name == expected_symbol
                end
              end
            elsif sh_type == 6_u32 && sh_link < sections.size # SHT_DYNAMIC
              _, str_off, str_sz, _, _ = sections[sh_link.to_i]
              ent_sz = sh_entsize > 0 ? sh_entsize : 16_u64
              count = sh_size // ent_sz
              count.times do |idx|
                doff = sh_offset + idx * ent_sz
                break if doff + 16 > bytes.size.to_u64
                d_tag = IO::ByteFormat::LittleEndian.decode(Int64, bytes[doff.to_i, 8])
                d_val = IO::ByteFormat::LittleEndian.decode(UInt64, bytes[(doff + 8).to_i, 8])
                break if d_tag == 0_i64 # DT_NULL
                if d_tag == 1_i64       # DT_NEEDED
                  lib_name = read_cstr.call(str_off, str_sz, d_val)
                  unless lib_name.empty?
                    needed << lib_name
                    unless AndroidToolchain::ALLOWED_NDK_DT_NEEDED.includes?(lib_name)
                      disallowed << lib_name
                    end
                  end
                end
              end
            end
          end
        end

        errors << "Missing exported GDExtension entry point symbol '#{expected_symbol}'" unless exports_init
        unless disallowed.empty?
          errors << "Disallowed non-NDK DT_NEEDED dependencies in Android .so: #{disallowed.join(", ")}"
        end

        ElfVerifyResult.new(errors.empty?, e_machine, min_align, exports_init, needed.uniq, disallowed.uniq, errors)
      end

      def self.verify_apk(apk_path : Path, expected_abis : Array(String) = ["arm64-v8a"]) : ApkVerifyResult
        errors = [] of String
        elf_results = Hash(String, ElfVerifyResult).new
        verified_abis = [] of String

        unless File.exists?(apk_path)
          return ApkVerifyResult.new(false, 0_i64, false, false, false, false, verified_abis, elf_results, ["APK file does not exist: #{apk_path}"])
        end

        sz = File.size(apk_path) rescue 0_i64
        if sz < 5_000_000_i64
          errors << "APK size (#{sz} bytes) is suspiciously small (< 5 MB); real Godot Android APKs contain libgodot_android.so + DEX + PCK"
        end

        has_manifest = false
        has_dex = false
        has_godot_so = false
        has_v1_sig = false
        found_game_sos = Hash(String, Bytes).new

        begin
          File.open(apk_path, "rb") do |f|
            Compress::Zip::Reader.open(f) do |zip|
              zip.each_entry do |entry|
                name = entry.filename
                has_manifest = true if name == "AndroidManifest.xml"
                has_dex = true if name == "classes.dex"
                has_v1_sig = true if name.starts_with?("META-INF/") && (name.ends_with?(".RSA") || name.ends_with?(".DSA") || name.ends_with?(".EC"))
                if m = name.match(/^lib\/([^\/]+)\/libgodot_android\.so$/)
                  has_godot_so = true
                elsif m = name.match(/^lib\/([^\/]+)\/libgame\.so$/)
                  abi = m[1]
                  io = IO::Memory.new
                  IO.copy(entry.io, io)
                  found_game_sos[abi] = io.to_slice
                end
              end
            end
          end
        rescue ex
          errors << "APK is not a valid readable ZIP archive: #{ex.message}"
        end

        # Check APK Signature Scheme v2/v3 magic ("APK Sig Block 42") immediately preceding Central Directory
        has_v2_sig = false
        begin
          File.open(apk_path, "rb") do |f|
            eocd_scan = Math.min(sz, 65557_i64).to_i
            f.seek(sz - eocd_scan)
            tail = Bytes.new(eocd_scan)
            f.read_fully(tail)
            pos = tail.size - 22
            while pos >= 0
              if tail[pos] == 0x50_u8 && tail[pos + 1] == 0x4b_u8 && tail[pos + 2] == 0x05_u8 && tail[pos + 3] == 0x06_u8
                cd_off = tail[pos + 16].to_u64 | (tail[pos + 17].to_u64 << 8) | (tail[pos + 18].to_u64 << 16) | (tail[pos + 19].to_u64 << 24)
                if cd_off >= 32_u64 && cd_off < sz.to_u64
                  f.seek(cd_off.to_i64 - 16_i64)
                  magic_buf = Bytes.new(16)
                  f.read_fully(magic_buf)
                  has_v2_sig = (String.new(magic_buf) == "APK Sig Block 42")
                end
                break
              end
              pos -= 1
            end
          end
        rescue
        end

        has_sig = has_v2_sig || has_v1_sig
        errors << "APK is missing AndroidManifest.xml" unless has_manifest
        errors << "APK is missing classes.dex (Android ART bytecode)" unless has_dex
        errors << "APK is missing lib/<abi>/libgodot_android.so (Godot Android engine library)" unless has_godot_so
        errors << "APK is unsigned (missing APK Signature Scheme v2/v3 block and META-INF signature)" unless has_sig

        expected_abis.each do |abi|
          if so_bytes = found_game_sos[abi]?
            elf_res = verify_elf_bytes(so_bytes, abi)
            elf_results[abi] = elf_res
            if elf_res.valid
              verified_abis << abi
            else
              elf_res.errors.each { |e| errors << "[lib/#{abi}/libgame.so] #{e}" }
            end
          else
            errors << "APK is missing Crystal native library 'lib/#{abi}/libgame.so'!"
          end
        end

        ApkVerifyResult.new(errors.empty?, sz, has_manifest, has_dex, has_godot_so, has_sig, verified_abis, elf_results, errors)
      end

      def self.run_cli(target_path : Path, json_mode : Bool = false) : Int32
        if File.file?(target_path) && target_path.extension.downcase == ".apk"
          res = verify_apk(target_path, expected_abis: [] of String)
          # Also verify every lib/<abi>/libgame.so discovered inside the APK
          discovered_abis = [] of String
          File.open(target_path, "rb") do |f|
            Compress::Zip::Reader.open(f) do |zip|
              zip.each_entry do |e|
                if m = e.filename.match(/^lib\/([^\/]+)\/libgame\.so$/)
                  discovered_abis << m[1]
                end
              end
            end
          end rescue nil
          effective_abis = discovered_abis.empty? ? ["arm64-v8a"] : discovered_abis.uniq
          res = verify_apk(target_path, expected_abis: effective_abis)

          if json_mode
            puts({
              "apk"           => target_path.to_s,
              "valid"         => res.valid,
              "size_bytes"    => res.size_bytes,
              "signed"        => res.has_v2_or_v1_sig,
              "verified_abis" => res.verified_abis,
              "errors"        => res.errors,
            }.to_json)
          else
            if res.valid
              mb = (res.size_bytes.to_f64 / (1024.0 * 1024.0)).round(2)
              Core::Logger.success("APK verified: #{target_path.basename} (#{mb} MB, signed, 16KB aligned, ABIs: #{res.verified_abis.join(", ")})")
            else
              Core::Logger.error("APK verification FAILED for #{target_path.basename}:")
              res.errors.each { |e| puts "  \e[1;31m[FAIL]\e[0m #{e}" }
            end
          end
          return res.valid ? 0 : 1
        elsif File.file?(target_path) && target_path.extension.downcase == ".so"
          bytes = File.read(target_path).to_slice
          abi_guess = target_path.to_s.includes?("x86_64") ? "x86_64" : "arm64-v8a"
          elf_res = verify_elf_bytes(bytes, abi_guess)
          if json_mode
            puts({
              "binary"         => target_path.to_s,
              "valid"          => elf_res.valid,
              "machine"        => elf_res.machine,
              "min_load_align" => elf_res.min_load_align,
              "exports_init"   => elf_res.exports_init,
              "needed_libs"    => elf_res.needed_libs,
              "errors"         => elf_res.errors,
            }.to_json)
          else
            if elf_res.valid
              Core::Logger.success("Android ELF64 verified: #{target_path.basename} (p_align=#{elf_res.min_load_align}, exports crystal_library_init, DT_NEEDED=#{elf_res.needed_libs.join(",")})")
            else
              Core::Logger.error("Android ELF64 verification FAILED for #{target_path.basename}:")
              elf_res.errors.each { |e| puts "  \e[1;31m[FAIL]\e[0m #{e}" }
            end
          end
          return elf_res.valid ? 0 : 1
        end

        findings = audit_project(target_path)
        errors = findings.select { |f| f.severity == :error }
        warns = findings.select { |f| f.severity == :warn }

        if json_mode
          puts({
            "project"  => target_path.to_s,
            "valid"    => errors.empty?,
            "errors"   => errors.size,
            "warnings" => warns.size,
            "findings" => findings.map { |f| {"file" => f.file, "line" => f.line, "severity" => f.severity.to_s, "pattern" => f.pattern, "hint" => f.hint} },
          }.to_json)
        else
          if findings.empty?
            Core::Logger.success("Android source compatibility check passed cleanly for '#{target_path.basename}' (0 errors, 0 warnings).")
          else
            findings.each do |f|
              tag = f.severity == :error ? "\e[1;31m[ERROR]\e[0m" : "\e[1;33m[WARN ]\e[0m"
              puts "  #{tag} #{f.file}:#{f.line} — #{f.pattern}"
              puts "          Hint: #{f.hint}"
            end
            if errors.empty?
              Core::Logger.success("Android source check passed for '#{target_path.basename}' (#{warns.size} advisory warning(s)).")
            else
              Core::Logger.error("Android source check failed with #{errors.size} blocking error(s).")
            end
          end
        end
        errors.empty? ? 0 : 1
      end
    end
  end
end
