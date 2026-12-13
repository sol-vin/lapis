require "../core/env"
require "../core/logger"
require "../core/process_runner"
require "../core/godot_finder"
require "../core/tool_checker"
require "../core/crystal_toolchain"
require "../core/workspace_relocator"
require "./shard_manager"
require "./build"
require "./install"
require "./sync"
require "./web_audit"
require "./android_audit"
require "option_parser"
require "opal"

module Lapis
  module Commands
    module Doctor
      record CheckItem, name : String, status : Symbol, detail : String, tip : String? = nil

      # Fast zero-dependency binary symbol table scan verifying that a compiled Boehm-GC
      # Crystal GDExtension shared library wires `GC.init` (`GC_set_push_other_roots` + `GC_push_all_eager`).
      # Catches stale pre-fix binaries (e.g. Lapis 0.6.50 / 0.7.9 external-Crystal builds) with zero false positives.
      def self.binary_missing_fiber_gc_roots?(bin_path : Path) : Bool
        return false unless File.exists?(bin_path)
        bytes = File.read(bin_path).to_slice
        return false unless bytes_contains?(bytes, "crystal_godot_init")
        return false unless bytes_contains?(bytes, "GC_malloc")
        !bytes_contains?(bytes, "GC_set_push_other_roots") || !bytes_contains?(bytes, "GC_push_all_eager")
      rescue
        false
      end

      def self.bytes_contains?(haystack : Bytes, needle : String) : Bool
        nb = needle.to_slice
        nlen = nb.size
        return true if nlen == 0
        limit = haystack.size - nlen
        return false if limit < 0
        first = nb[0]
        i = 0
        while i <= limit
          if haystack[i] == first && haystack[i, nlen] == nb
            return true
          end
          i += 1
        end
        false
      end

      def self.print_help
        puts <<-HELP
\e[35m=== Lapis: Environment & Toolchain Diagnostics ===\e[0m

Usage:
  lapis doctor [options]
  lapis doctor autofix

Options:
  autofix, -f, --fix    Automatically triage and remediate detectable warnings, missing tools & gaps
  --crystal-readiness   Probe Crystal compiler/stdlib capabilities for upstream crystal-lang/crystal transition
  -v, --verbose         Display extended diagnostic information
  -h, --help            Show this help screen

Examples:
  lapis doctor
  lapis doctor autofix
  lapis doctor --crystal-readiness
  lapis doctor --verbose
HELP
      end

      def self.print_crystal_readiness : Int32
        prov = Core::CrystalToolchain.active_config
        puts "\e[35m=== Lapis: Crystal Compiler Provider & Upstream Readiness ===\e[0m"
        puts "  Active Provider : \e[1m#{prov.name}\e[0m (#{prov.display_spec}, LLVM >= #{prov.llvm_major})"
        emb = Core::ToolChecker.find_embedded_compiler
        puts "  Embedded Plugin : #{emb ? "\e[32m#{emb}\e[0m" : "\e[33mnot found\e[0m"}"

        android_tc = Commands::AndroidToolchain.resolve
        probe_bin = android_tc.crystal_bin || Process.find_executable("crystal")
        probe_std = android_tc.crystal_stdlib_path.try { |s| Path.new(s.split(Core::Env.path_sep).first) }
        rep = Core::CrystalToolchain.probe_capabilities(probe_bin, probe_std)

        puts "  Probed Compiler : #{rep.version_line || probe_bin || "(none)"}"
        puts "  Probed Stdlib   : #{rep.stdlib_dir || "(none)"}"
        puts
        rep.capabilities.each do |cap|
          badge = cap.present ? "\e[32m[PASS]\e[0m" : "\e[33m[MISS]\e[0m"
          puts "  #{badge} #{cap.id.ljust(28)} — #{cap.detail}"
        end
        puts
        puts "  Readiness Score : #{rep.passed_count}/#{rep.capabilities.size} capabilities present#{rep.all_ready? ? " (100% ready!)" : ""}"
        0
      end

      # Runs comprehensive toolchain diagnostics and prints an actionable report.
      def self.run(args : Array(String)) : Int32
        verbose = args.includes?("-v") || args.includes?("--verbose")
        fix = args.includes?("autofix") || args.includes?("--autofix") || args.includes?("-f") || args.includes?("--fix")
        if args.includes?("-h") || args.includes?("--help")
          print_help
          return 0
        end
        if args.includes?("--crystal-readiness")
          return print_crystal_readiness
        end

        remediations = [] of String
        Core::Logger.step("Doctor", "Diagnosing Lapis development environment...\n")

        items = [] of CheckItem
        has_critical_failure = false

        # 0. Lapis CLI & PATH Consistency
        local_lapis_repo = Core::Env.is_libgodot_repo?(Core::Env::ROOT_DIR) ? Core::Env::ROOT_DIR : Core::Env.global_libgodot_path
        expected_cli_ver = (local_lapis_repo ? Commands::Install.repo_version(local_lapis_repo) : nil) || Lapis::VERSION
        path_bins = Commands::Install.all_binaries_in_path
        if !path_bins.empty?
          bin_vers = path_bins.map { |pb| {pb, Commands::Install.binary_version(pb) || "unknown"} }
          active_bin, active_ver = bin_vers.first
          has_mismatch = bin_vers.any? { |_, v| v != active_ver }
          outdated_vs_repo = active_ver != "unknown" && Core::BakedFileSystem.version_older?(active_ver, expected_cli_ver)

          if fix && (has_mismatch || outdated_vs_repo)
            src_for_sync : Path? = nil
            if local_lapis_repo
              repo_bin = local_lapis_repo.join("bin", "lapis#{Core::Env.exe_ext}")
              if Commands::Install.binary_version(repo_bin) == expected_cli_ver || Commands::Install.compile_cli_binary(local_lapis_repo, repo_bin)
                src_for_sync = repo_bin
              end
            elsif self_exe = Process.executable_path
              src_for_sync = Path.new(self_exe) if File.exists?(self_exe)
            end
            if sbin = src_for_sync
              default_dest = Commands::Install.resolve_install_dir(nil, nil).join(sbin.basename)
              Commands::Install.sync_global_installations(sbin, default_dest)
              if local_lapis_repo
                Commands::Install.sync_global_runtime_cache(local_lapis_repo, sbin, default_dest.parent)
                Commands::Install.save_config(local_lapis_repo, default_dest, expected_cli_ver)
              end
              remediations << "Synchronized all PATH 'lapis' binaries to v#{expected_cli_ver}"
              path_bins = Commands::Install.all_binaries_in_path
              bin_vers = path_bins.map { |pb| {pb, Commands::Install.binary_version(pb) || "unknown"} }
              active_bin, active_ver = bin_vers.first
              has_mismatch = bin_vers.any? { |_, v| v != active_ver }
              outdated_vs_repo = active_ver != "unknown" && Core::BakedFileSystem.version_older?(active_ver, expected_cli_ver)
            end
          end

          if has_mismatch || outdated_vs_repo
            details = bin_vers.map { |pb, v| "#{pb} (v#{v})" }.join(", ")
            items << CheckItem.new(
              "Lapis CLI (PATH)",
              :warn,
              "Out-of-sync or shadowed CLI binaries (expected v#{expected_cli_ver}): #{details}",
              "Run 'lapis install' (in Lapis repo) or 'lapis doctor autofix' to synchronize all PATH copies."
            )
          else
            extra_note = path_bins.size > 1 ? " [#{path_bins.size} PATH entries synced]" : ""
            items << CheckItem.new("Lapis CLI (PATH)", :pass, "v#{active_ver} (#{active_bin})#{extra_note}")
          end
        else
          items << CheckItem.new(
            "Lapis CLI (PATH)",
            :info,
            "v#{Lapis::VERSION} (not installed in global PATH)",
            "Run 'lapis install' to add Lapis CLI to your PATH."
          )
        end

        # 1. Crystal Compiler (Embedded liblapis_compiler + optional external crystal CLI)
        root = Core::Env::ROOT_DIR
        curr = Path.new(Dir.current).expand
        target_dir = Core::Env.find_project_dir(curr) || (File.exists?(curr.join("project.godot")) ? curr : root)
        emb_compiler = Core::ToolChecker.find_embedded_compiler(target_dir)
        crystal_exe = Process.find_executable("crystal")
        if emb_compiler
          ext_note = if crystal_exe
                       c_ver_out = Core::ProcessRunner.capture("crystal", ["--version"])[:output]
                       first_line = c_ver_out.lines.first?.try(&.strip) || "installed"
                       " + external CLI (#{first_line})"
                     else
                       ""
                     end
          items << CheckItem.new("Crystal Compiler", :pass, "Embedded liblapis_compiler (#{emb_compiler})#{ext_note}")
          items << CheckItem.new("Crystal Environment", :pass, "Embedded stdlib VFS + In-Process LLD (no external Crystal required)")
        elsif crystal_exe
          c_ver_out = Core::ProcessRunner.capture("crystal", ["--version"])[:output]
          first_line = c_ver_out.lines.first?.try(&.strip) || "Unknown version"
          detected_ver = first_line[/Crystal\s+(\d+\.\d+\.\d+)/i, 1]?
          if detected_ver && !Core::ToolChecker.crystal_version_supported?(detected_ver)
            has_critical_failure = true
            items << CheckItem.new(
              "Crystal Compiler",
              :fail,
              "#{first_line} (requires >= #{Core::ToolChecker::MIN_CRYSTAL_VERSION})",
              "Upgrade Crystal to #{Core::ToolChecker::TARGET_CRYSTAL_VERSION} via 'lapis update crystal' or reinstall Lapis with embedded liblapis_compiler."
            )
          else
            items << CheckItem.new("Crystal Compiler", :pass, first_line)
          end

          # 1b. Crystal Environment (CRYSTAL_ENV & crystal env paths)
          c_env_out = Core::ProcessRunner.capture("crystal", ["env"])[:output]
          c_env_map = Hash(String, String).new
          c_env_out.each_line do |line|
            if line.includes?('=')
              k, v = line.split('=', 2)
              c_env_map[k.strip] = v.strip.gsub(/^"|"$/, "")
            end
          end

          crystal_env_val = ENV["CRYSTAL_ENV"]?
          cpath_val = c_env_map["CRYSTAL_PATH"]? || ENV["CRYSTAL_PATH"]? || ""
          clib_val = c_env_map["CRYSTAL_LIBRARY_PATH"]? || ENV["CRYSTAL_LIBRARY_PATH"]? || ""
          cexec_val = c_env_map["CRYSTAL_EXEC_PATH"]? || ENV["CRYSTAL_EXEC_PATH"]? || ""

          if fix && Core::Env.windows? && (crystal_env_val.nil? || crystal_env_val.empty? || ENV["CRYSTAL_PATH"]?.nil? || ENV["CRYSTAL_LIBRARY_PATH"]?.nil?)
            crystal_root = if !cexec_val.empty? && Dir.exists?(cexec_val)
                             p = Path.new(cexec_val)
                             p.basename.downcase == "bin" ? p.parent : p
                           else
                             p = Path.new(crystal_exe).parent
                             p.basename.downcase == "bin" ? p.parent : p
                           end
            env_val_to_set = (crystal_env_val && !crystal_env_val.empty?) ? crystal_env_val : "development"
            cpath_to_set = !cpath_val.empty? ? cpath_val : "lib;#{crystal_root.join("src")}"
            clib_to_set = !clib_val.empty? ? clib_val : crystal_root.join("lib").to_s
            ccache_to_set = c_env_map["CRYSTAL_CACHE_DIR"]? || Path.new(ENV["LOCALAPPDATA"]? || Dir.tempdir).join("crystal", "cache").to_s

            ENV["CRYSTAL_ENV"] = env_val_to_set
            ENV["CRYSTAL_PATH"] = cpath_to_set
            ENV["CRYSTAL_LIBRARY_PATH"] = clib_to_set
            ENV["CRYSTAL_CACHE_DIR"] = ccache_to_set
            ENV["CRYSTAL_EXEC_PATH"] = crystal_root.to_s
            crystal_env_val = env_val_to_set

            ps_cmd = [
              "[Environment]::SetEnvironmentVariable('CRYSTAL_ENV', #{env_val_to_set.inspect.gsub('"', '\'')}, 'User')",
              "[Environment]::SetEnvironmentVariable('CRYSTAL_PATH', #{cpath_to_set.inspect.gsub('"', '\'')}, 'User')",
              "[Environment]::SetEnvironmentVariable('CRYSTAL_LIBRARY_PATH', #{clib_to_set.inspect.gsub('"', '\'')}, 'User')",
              "[Environment]::SetEnvironmentVariable('CRYSTAL_CACHE_DIR', #{ccache_to_set.inspect.gsub('"', '\'')}, 'User')",
              "[Environment]::SetEnvironmentVariable('CRYSTAL_EXEC_PATH', #{crystal_root.to_s.inspect.gsub('"', '\'')}, 'User')",
            ].join("; ")
            Core::ProcessRunner.capture("powershell.exe", ["-NoProfile", "-NonInteractive", "-Command", ps_cmd]) rescue nil
            remediations << "Registered CRYSTAL_ENV=#{env_val_to_set} and Crystal toolchain paths in User Environment"
          end

          stdlib_ok = cpath_val.split(Core::Env.path_sep).any? { |seg| seg != "lib" && !seg.empty? && Dir.exists?(seg) }
          lib_ok = !Core::Env.windows? || clib_val.split(';').any? { |seg| !seg.empty? && Dir.exists?(seg) }
          if Core::Env.windows? && (crystal_env_val.nil? || crystal_env_val.empty?)
            items << CheckItem.new(
              "Crystal Environment",
              :warn,
              "CRYSTAL_ENV is not registered (CRYSTAL_PATH=#{cpath_val})",
              "Run 'lapis doctor autofix' or install bundled liblapis_compiler."
            )
          elsif !stdlib_ok || !lib_ok
            items << CheckItem.new(
              "Crystal Environment",
              :warn,
              "Incomplete Crystal paths (CRYSTAL_PATH=#{cpath_val})",
              "Run 'lapis doctor autofix' to configure CRYSTAL_PATH and CRYSTAL_LIBRARY_PATH."
            )
          else
            env_label = (crystal_env_val && !crystal_env_val.empty?) ? "CRYSTAL_ENV=#{crystal_env_val}, " : ""
            items << CheckItem.new("Crystal Environment", :pass, "#{env_label}CRYSTAL_PATH verified")
          end
        else
          has_critical_failure = true
          items << CheckItem.new(
            "Crystal Compiler",
            :fail,
            "Neither embedded liblapis_compiler nor external crystal CLI found",
            "Reinstall Lapis (embedded compiler) or install Crystal #{Core::ToolChecker::TARGET_CRYSTAL_VERSION}."
          )
        end

        # 2. Godot Engine Binary
        expected_ver = Core::GodotFinder.expected_version(target_dir.to_s)
        godot_exe = Core::GodotFinder.resolve(nil, target_dir.to_s, filter_version: false)

        if godot_exe && File.exists?(godot_exe)
          res = Core::ProcessRunner.capture(godot_exe, ["--version"])
          g_ver = res[:output].strip
          if Core::GodotFinder.verify_version(godot_exe, expected_ver, strict: false)
            items << CheckItem.new("Godot Engine", :pass, "#{godot_exe} (v#{g_ver})")
          else
            items << CheckItem.new(
              "Godot Engine",
              :warn,
              "Detected v#{g_ver} at #{godot_exe}, expected target #{expected_ver}",
              "Run 'lapis setup' to download and configure the targeted Godot engine binary."
            )
          end
        else
          items << CheckItem.new(
            "Godot Engine",
            :fail,
            "Godot binary not found in PATH or project directory",
            "Run 'lapis setup' to automatically download and configure Godot."
          )
        end

        # 3. C++ Compiler (GCC / Clang)
        cxx_candidates = Core::Env.windows? ? ["g++", "clang++", "cl"] : ["g++", "clang++"]
        found_cxx : String? = nil
        cxx_version : String? = nil
        cxx_candidates.each do |cand|
          if path = Process.find_executable(cand)
            found_cxx = cand
            ver_res = Core::ProcessRunner.capture(cand, ["--version"])
            cxx_version = ver_res[:output].lines.first?.try(&.strip) || cand
            break
          end
        end

        precompiled_bridge = Core::Env.candidate_runtime_dirs(target_dir).any? { |d| File.exists?(d.join(Core::Env.bridge_file)) }
        if found_cxx
          items << CheckItem.new("C++ Bridge Compiler", :pass, "#{found_cxx} (#{cxx_version})")
        elsif precompiled_bridge
          items << CheckItem.new("C++ Bridge Compiler (Optional)", :info, "Precompiled #{Core::Env.bridge_file} present; C++ compiler only needed to rebuild bridge")
        else
          has_critical_failure = true
          tip_msg = Core::Env.windows? ? "Install MSVC C++ Build Tools or Clang." : "Install build tools: 'sudo apt install build-essential' (Ubuntu) or 'xcode-select --install' (macOS)."
          items << CheckItem.new("C++ Bridge Compiler", :fail, "No C++ compiler (g++/clang++) found in PATH", tip_msg)
        end

        # 4. Native Debugger (radare2 / cradare2)
        r2_status = Core::ToolChecker.check_radare2
        if r2_status.installed
          items << CheckItem.new("Native Debugger (radare2)", :pass, "#{r2_status.path} (#{r2_status.version}) [native decompiler: pdc]")
        else
          tip_msg = Core::Env.windows? ? "Install via 'scoop install radare2' or 'winget install radare2.radare2' for in-editor debugging and pdc decompilation." : "Install via 'sudo apt install radare2' (Debian/Ubuntu) or 'brew install radare2' (macOS)."
          items << CheckItem.new(
            "Native Debugger (radare2)",
            :warn,
            "radare2 not found (recommended for native debugging, breakpoint sync & pdc decompiler)",
            tip_msg
          )
        end

        # 5. Build Utilities (make [optional], git, shards)
        make_exe = Process.find_executable("make") || Process.find_executable("mingw32-make")
        if make_exe
          items << CheckItem.new("GNU Make (Optional)", :pass, "Found at #{make_exe}")
        else
          items << CheckItem.new("GNU Make (Optional)", :info, "Not installed — 'lapis' CLI builds natively without Make")
        end

        git_exe = Process.find_executable("git")
        if git_exe
          items << CheckItem.new("Git Version Control", :pass, "Found at #{git_exe}")
        else
          items << CheckItem.new("Git Version Control", :warn, "git not found in PATH", "Install Git for dependency management and versioning.")
        end

        shards_exe = Process.find_executable("shards")
        if shards_exe
          items << CheckItem.new("Crystal Shards Manager", :pass, "Found at #{shards_exe}")
        else
          items << CheckItem.new("Crystal Shards Manager", :info, "Lapis native ShardManager active (external 'shards' CLI optional)")
        end

        # 6. Language Server & Security Linter (Built-in Ameba LSP)
        lsp_status = Core::ToolChecker.check_lsp
        items << CheckItem.new("Ameba & Security LSP", :pass, "#{lsp_status.path} (#{lsp_status.version})")

        # 7. Platform Packaging Tools (Native Windows GUI Stub / dpkg-deb)
        if Core::Env.windows?
          if stub_p = Commands::Package.find_prebuilt_installer_stub(root)
            items << CheckItem.new("Windows GUI Packager", :pass, "Built-in Lapis installer stub ready (#{stub_p})")
          elsif Core::BakedFileSystem.has_file?("tools/installer/lapis_installer_stub.cr") || File.exists?(root.join("tools/installer/lapis_installer_stub.cr"))
            items << CheckItem.new("Windows GUI Packager", :pass, "Built-in Lapis installer sources embedded (on-demand compilation ready)")
          else
            items << CheckItem.new(
              "Windows GUI Packager",
              :warn,
              "Lapis Windows installer stub not found",
              "Rebuild Lapis to restore native Windows GUI installer packaging."
            )
          end
        elsif Core::Env.linux?
          if dpkg = Process.find_executable("dpkg-deb")
            items << CheckItem.new("Debian Packager (dpkg-deb)", :pass, "Found at #{dpkg}")
          else
            items << CheckItem.new(
              "Debian Packager (dpkg-deb)",
              :info,
              "dpkg-deb not detected (.deb packaging unavailable)",
              "Install via 'sudo apt install dpkg' to package Debian (.deb) distributions."
            )
          end
        end

        # 7. Core Runtime Libraries Check
        bin_dir = root.join("bin")
        runtime_search_dirs = Core::Env.candidate_runtime_dirs(target_dir)
        runtime_search_dirs << Path.new("/usr/share/lapis/addons/crystal_integration/bin") if Dir.exists?("/usr/share/lapis/addons/crystal_integration/bin")
        required_libs = Core::Env.is_libgodot_repo?(target_dir) ? Core::Env.platform_bin_files(include_static_libs: false) : (Core::Env.windows? ? ["crystal_bridge.dll", "gc.dll", "iconv-2.dll", "pcre2-8.dll"] : [Core::Env.bridge_file])
        missing_libs = [] of String
        required_libs.each do |lib_name|
          found = File.exists?(bin_dir.join(lib_name)) ||
                  File.exists?(root.join("addons/crystal_integration/bin", lib_name)) ||
                  runtime_search_dirs.any? { |d| File.exists?(d.join(lib_name)) }
          missing_libs << lib_name unless found
        end

        if missing_libs.empty?
          items << CheckItem.new("Runtime Libraries", :pass, "All #{required_libs.size} platform libraries verified")
        else
          items << CheckItem.new(
            "Runtime Libraries",
            :warn,
            "Missing runtime libraries: #{missing_libs.join(", ")}",
            "Run 'lapis deps' to verify and copy required runtime libraries."
          )
        end

        # 7b. WebAssembly / HTML5 Toolchain Readiness
        active_prov = Core::CrystalToolchain.active_config
        items << CheckItem.new("Crystal Provider", :pass, "#{active_prov.name} (#{active_prov.display_spec})")
        web_tc = Commands::WebToolchain.resolve(target_dir)
        if emb_compiler
          items << CheckItem.new("WASM Crystal Compiler", :pass, "Embedded liblapis_compiler (LLVM 24 WebAssembly + wasm-ld)")
        elsif w_cr = web_tc.crystal_bin
          items << CheckItem.new("WASM Crystal Compiler", :pass, "#{w_cr} (#{active_prov.display_spec})")
        else
          items << CheckItem.new(
            "WASM Crystal Compiler",
            :info,
            "Not configured (optional — needed for 'lapis build web')",
            "Set CRYSTAL_WASM_BIN (#{active_prov.display_spec}) or use embedded liblapis_compiler."
          )
        end

        if (w_em = web_tc.empp_bin) && (w_opt = web_tc.wasm_opt_bin)
          items << CheckItem.new("Web Linker & Optimizer", :pass, "#{w_em} + #{File.basename(w_opt)}")
        elsif emb_compiler && (w_opt = web_tc.wasm_opt_bin)
          items << CheckItem.new("Web Linker & Optimizer", :pass, "Embedded in-process wasm-ld + #{w_opt} (zero-EMSDK mode)")
        elsif emb_compiler
          items << CheckItem.new(
            "Web Linker & Optimizer",
            :info,
            "Embedded wasm-ld ready; Binaryen wasm-opt will be auto-cached on first Web build",
            "Run 'lapis setup web' to pre-cache standalone Binaryen wasm-opt and web_dlink templates."
          )
        else
          items << CheckItem.new(
            "Web Linker & Optimizer",
            :info,
            "em++ / wasm-opt not detected (optional — needed for Web exports)",
            "Run 'lapis setup web' or set EMSDK."
          )
        end

        if nt_deps = web_tc.nothreads_deps_dir
          mt_label = web_tc.threads_deps_dir ? "nothreads + threads" : "nothreads"
          has_bridge = File.exists?(nt_deps.join("crystal_bridge.o"))
          kit_detail = has_bridge ? "crystal_bridge.o, libgc.a, libpcre2-8.a, libz.a" : "libgc.a & libpcre2-8.a"
          items << CheckItem.new("Web Link Kit", :pass, "#{kit_detail} (#{mt_label}) in #{nt_deps.parent}")
        else
          items << CheckItem.new(
            "Web Link Kit",
            :info,
            "rsrc/web/ link kit not cached yet (auto-fetched on first Web build)",
            "Run 'lapis setup web' to pre-cache WebAssembly static runtime archives."
          )
        end

        # 7c. Android Toolchain Readiness
        android_tc = Commands::AndroidToolchain.resolve(target_dir)
        if emb_compiler
          items << CheckItem.new("Android Crystal Compiler", :pass, "Embedded liblapis_compiler (LLVM 24 AArch64 + X86_64)")
          items << CheckItem.new("Android ELF Linker (LLD)", :pass, "Embedded in-process ld.lld (16KB page-aligned)")
        else
          if a_cr = android_tc.crystal_bin
            items << CheckItem.new("Android Crystal Compiler", :pass, "#{a_cr} (AArch64 + X86_64)")
          else
            items << CheckItem.new(
              "Android Crystal Compiler",
              :info,
              "Not configured (optional — needed for 'lapis build android')",
              "Run 'lapis setup android' or build unified LLVM 24 Crystal toolchain."
            )
          end

          if a_ld = android_tc.lld_bin
            ndk_label = android_tc.ndk_dir ? "NDK: #{android_tc.ndk_dir}" : "zero-NDK link kit"
            items << CheckItem.new("Android ELF Linker (LLD)", :pass, "#{a_ld} (#{ndk_label})")
          else
            items << CheckItem.new(
              "Android ELF Linker (LLD)",
              :info,
              "ld.lld / NDK clang++ not detected (optional — needed for Android exports)",
              "Run 'lapis setup android' to provision LLD / Android NDK."
            )
          end
        end

        if android_tc.deps_ready?("arm64-v8a") && android_tc.deps_ready?("x86_64")
          items << CheckItem.new("Android Link Kit", :pass, "arm64-v8a + x86_64 (libgc.a, libpcre2-8.a, crystal_bridge.o, Bionic stubs)")
        else
          items << CheckItem.new(
            "Android Link Kit",
            :info,
            "rsrc/android/ link kit incomplete (optional — needed for Android exports)",
            "Run 'lapis setup android' or 'scripts/build_android_deps.ps1'."
          )
        end

        if adb_bin = android_tc.adb_bin
          skip_adb_probe = ENV["LAPIS_SKIP_ADB_PROBE"]? == "1" || (ENV["CI"]? == "true" && ENV["LAPIS_ALLOW_CI_ADB"]? != "1")
          if skip_adb_probe
            items << CheckItem.new("Android ADB Devices", :info, "ADB ready (#{File.basename(adb_bin)}); live USB probe skipped in headless CI")
          else
            adb_out = Core::ProcessRunner.capture(adb_bin, ["devices", "-l"])[:output] rescue ""
            adb_entries = Commands::Editor.parse_adb_devices(adb_out)
            online_usb = adb_entries.select { |e| e.state == "device" && !e.is_emulator }
            online_emu = adb_entries.select { |e| e.state == "device" && e.is_emulator }
            unauth_usb = adb_entries.select { |e| e.state == "unauthorized" || e.state == "authorizing" }
            if !online_usb.empty?
              desc = online_usb.map { |e| e.model.empty? ? e.serial : "#{e.model} (#{e.serial})" }.join(", ")
              items << CheckItem.new("Android ADB Devices", :pass, "USB-C hardware online: #{desc}")
            elsif !unauth_usb.empty?
              desc = unauth_usb.map { |e| e.model.empty? ? "#{e.serial} [#{e.state}]" : "#{e.model} (#{e.serial}) [#{e.state}]" }.join(", ")
              items << CheckItem.new(
                "Android ADB Devices",
                :warn,
                "Connected USB device awaiting authorization: #{desc}",
                "Unlock phone, disable Samsung Auto Blocker (Settings -> Security), and tap 'Allow' on USB debugging prompt."
              )
            elsif !online_emu.empty?
              desc = online_emu.map { |e| e.model.empty? ? e.serial : "#{e.model} (#{e.serial})" }.join(", ")
              items << CheckItem.new("Android ADB Devices", :pass, "Emulator online: #{desc}")
            else
              items << CheckItem.new("Android ADB Devices", :info, "ADB ready (#{File.basename(adb_bin)}); no USB phone or emulator currently attached")
            end
          end
        end

        # 8. Project Health Diagnostics (if inside a Godot project)
        proj = Core::Env.find_project_dir(curr) || (File.exists?(curr.join("project.godot")) || File.exists?(curr.join("src/main.cr")) ? curr : nil)
        if proj
          curr = proj
          proj_name = File.exists?(curr.join("project.godot")) ? "Godot project (#{curr.basename})" : "Crystal game project"
          issues = [] of String

          issues << "Missing shard.yml" unless File.exists?(curr.join("shard.yml"))
          issues << "Missing src/main.cr entry point" unless File.exists?(curr.join("src/main.cr"))

          ext_manifest = curr.join("addons/crystal_integration/crystal.gdextension")
          issues << "Missing crystal.gdextension manifest" unless File.exists?(ext_manifest)

          ext_list = curr.join(".godot/extension_list.cfg")
          if File.exists?(ext_list)
            lines = File.read(ext_list)
            issues << "extension_list.cfg missing crystal.gdextension entry" unless lines.includes?("crystal.gdextension")
          else
            issues << "Missing .godot/extension_list.cfg"
          end

          issues << "Missing bin/.gdignore (Godot will scan output binaries)" unless File.exists?(curr.join("bin/.gdignore"))

          reloc_audit = Core::WorkspaceRelocator.audit(curr)
          if fix && !reloc_audit.clean?
            healed = Core::WorkspaceRelocator.heal!(curr, write_stamp: !reloc_audit.needs_rebuild?)
            if healed.links_removed > 0 || healed.shards_materialized > 0
              remediations << "Removed #{healed.links_removed} dead/host-bound reparse point(s) and materialized #{healed.shards_materialized} local shard(s)"
            end
            if healed.metadata_repaired > 0
              remediations << "Repaired #{healed.metadata_repaired} host-specific editor/IDE configuration file(s)"
            end
            if healed.manifests_invalidated > 0 || healed.caches_purged > 0
              remediations << "Invalidated #{healed.manifests_invalidated} relocated build manifest(s) and #{healed.caches_purged} stale cache item(s)"
            end
            if !Core::Env.is_libgodot_repo?(curr) && healed.needs_rebuild && File.exists?(curr.join("src/main.cr"))
              Commands::Build.build_addons(["-p", curr.to_s, "-F"]) if Dir.exists?(curr.join("addons"))
              if Commands::Build.run(["game", "-p", curr.to_s, "-F"]) == 0
                Core::WorkspaceRelocator.write_workspace_stamp!(curr)
                remediations << "Rebuilt Crystal addons and game binary for relocated workspace (#{healed.normalized_root})"
              end
            end
            reloc_audit = Core::WorkspaceRelocator.audit(curr)
          end

          if reloc_audit.clean?
            items << CheckItem.new("Workspace Links & Portability", :pass, "Symlink-free lib/ and workspace root verified (#{reloc_audit.normalized_root})")
          else
            reloc_parts = [] of String
            reloc_parts << "#{reloc_audit.link_issues.size} dead/unportable link(s)" unless reloc_audit.link_issues.empty?
            reloc_parts << "relocated root (#{reloc_audit.previous_root || "previous host"} -> #{reloc_audit.normalized_root})" if reloc_audit.relocated
            reloc_parts << "#{reloc_audit.stale_metadata_files.size + reloc_audit.stale_ide_files.size} stale metadata path(s)" if (reloc_audit.stale_metadata_files.size + reloc_audit.stale_ide_files.size) > 0
            items << CheckItem.new(
              "Workspace Links & Portability",
              :warn,
              reloc_parts.join(", "),
              "Run 'lapis doctor --fix' or open project in Godot to repair dead links and remake binaries."
            )
          end

          # Apply Automated Remediations if --fix is active
          if fix
            # 1. Ensure bin/ and bin/.gdignore exist
            FileUtils.mkdir_p(curr.join("bin")) unless Dir.exists?(curr.join("bin"))
            if !File.exists?(curr.join("bin/.gdignore"))
              File.write(curr.join("bin/.gdignore"), "") rescue nil
              remediations << "Created missing bin/.gdignore"
              issues.delete("Missing bin/.gdignore (Godot will scan output binaries)")
            end

            # 1b. Ensure shard.yml dependencies are installed in lib/
            if !Core::Env.is_libgodot_repo?(curr) && File.exists?(curr.join("shard.yml")) && !Commands::ShardManager.missing_dependencies(curr).empty?
              if Commands::ShardManager.ensure_dependencies(curr)
                remediations << "Installed missing Crystal shard dependencies into lib/"
              end
            end

            # 2. Ensure .godot/extension_list.cfg is populated
            if File.exists?(curr.join("project.godot"))
              Commands::Sync.ensure_extension_list(curr)
              ext_cfg = curr.join(".godot/extension_list.cfg")
              if File.exists?(ext_cfg) && File.read(ext_cfg).includes?("crystal.gdextension")
                remediations << "Populated .godot/extension_list.cfg" if issues.includes?("Missing .godot/extension_list.cfg") || issues.includes?("extension_list.cfg missing crystal.gdextension entry")
                issues.delete("Missing .godot/extension_list.cfg")
                issues.delete("extension_list.cfg missing crystal.gdextension entry")
              end
            end

            # 3. Clean stale shadow DLLs
            bin_dir = curr.join("bin")
            if Dir.exists?(bin_dir)
              shadows = Dir.glob(bin_dir.join("*_loaded_*.dll").to_s)
              shadows.each { |s| File.delete(s) rescue nil }
              remediations << "Purged #{shadows.size} stale Windows shadow DLL(s)" if shadows.size > 0
            end

            # 4. Copy missing runtime DLLs from root if in subproject
            if missing_libs.size > 0 && curr != root
              root_bin = root.join("bin")
              copied = 0
              missing_libs.each do |lib_name|
                src_f = root_bin.join(lib_name)
                dst_f = curr.join("bin", lib_name)
                if File.exists?(src_f) && !File.exists?(dst_f)
                  Dir.mkdir_p(curr.join("bin")) unless Dir.exists?(curr.join("bin"))
                  FileUtils.cp(src_f.to_s, dst_f.to_s) rescue nil
                  copied += 1
                end
              end
              remediations << "Copied #{copied} missing runtime DLL(s) into bin/" if copied > 0
            end
          end

          if issues.empty?
            items << CheckItem.new("Project Configuration", :pass, "#{proj_name} is fully configured for Crystal!")
          else
            items << CheckItem.new(
              "Project Configuration",
              :warn,
              "#{issues.size} configuration warning(s) in #{curr.basename}",
              fix ? "Manual intervention required for remaining issues" : "Run 'lapis doctor --fix' to automatically resolve configuration gaps."
            )
          end

          # Verify compiled GDExtension libraries have Boehm GC parked-fiber root scanning wired (Issue #12 guard)
          gdext_candidates = [
            curr.join("bin", Core::Env.game_file),
            curr.join("addons/crystal_integration/bin", Core::Env.game_file),
            curr.join("bin", Core::Env.plugin_file),
            curr.join("addons/crystal_integration/bin", Core::Env.plugin_file),
          ].uniq
          existing_gdext = gdext_candidates.select { |bin_path| File.exists?(bin_path) }
          stale_gc_bins = existing_gdext.select { |bin_path| binary_missing_fiber_gc_roots?(bin_path) }
          if fix && !stale_gc_bins.empty? && File.exists?(curr.join("src/main.cr"))
            if Commands::Build.run(["game", "-p", curr.to_s, "-F"]) == 0
              Commands::Sync.run(["-p", curr.to_s]) rescue nil
              remediations << "Rebuilt project GDExtension binary to restore Boehm GC fiber root scanning (GC_set_push_other_roots)"
              stale_gc_bins = existing_gdext.select { |bin_path| binary_missing_fiber_gc_roots?(bin_path) }
            end
          end
          if !stale_gc_bins.empty?
            names = stale_gc_bins.map { |bin_path| bin_path.relative_to(curr).to_s rescue bin_path.basename }.join(", ")
            items << CheckItem.new(
              "GDExtension GC & Fiber Roots",
              :fail,
              "Missing Boehm GC fiber root scanner (GC_set_push_other_roots) in: #{names}",
              "Run 'lapis build -F && lapis sync' (or 'lapis doctor autofix') to rebuild against patched gc_safety.cr."
            )
            has_critical_failure = true
          elsif !existing_gdext.empty?
            items << CheckItem.new("GDExtension GC & Fiber Roots", :pass, "Parked-fiber Boehm GC root scanning verified (#{existing_gdext.size} binary artifact(s))")
          end
        end

        # Apply triage autofixes for engine, runtime libraries, and dev tools if requested
        if fix
          # 1. Godot Engine auto-triage
          if (godot_exe.nil? || !File.exists?(godot_exe.to_s)) && ENV["LAPIS_NO_AUTO_GODOT"]? != "1"
            Core::Logger.step("Doctor:Autofix", "Attempting automatic Godot engine resolution...")
            resolved_godot = if Core::Env.is_libgodot_repo?(target_dir)
                               Commands::Setup.run(["--skip-dump", "--yes"]) == 0 ? target_dir.join("godot#{Core::Env.exe_ext}").to_s : nil
                             else
                               Commands::Setup.ensure_godot_binary(target_dir, filter_version: false)
                             end
            if resolved_godot && File.exists?(resolved_godot)
              remediations << "Downloaded and configured Godot engine binary"
              has_critical_failure = false
            end
          end

          # 2. Runtime libraries auto-triage
          if missing_libs.size > 0
            Core::Logger.step("Doctor:Autofix", "Restoring runtime libraries via 'lapis deps'...")
            Commands::Deps.run(["-t", bin_dir.to_s]) rescue nil
            remediations << "Restored missing runtime dependencies into bin/"
          end

          # 3. Missing debugger tools on Windows auto-triage
          if Core::Env.windows?
            if !Process.find_executable("radare2") && !Process.find_executable("r2") && (choco = Process.find_executable("choco"))
              Core::Logger.step("Doctor:Autofix", "Installing 'radare2' via Chocolatey...")
              Core::ProcessRunner.run(choco, ["install", "radare2", "-y"])
              remediations << "Installed radare2 native debugger"
            end
          end
        end

        # Print Formatted Report with Opal
        puts "\e[1mDiagnostic Results:\e[0m"

        tbl = Opal::UI::Table.new(
          headers: ["Status", "Component", "Diagnostic Detail", "Action / Recommendation"],
          header_fg: :cyan,
          border_fg: :bright_black
        )

        items.each do |item|
          status_badge = case item.status
                         when :pass
                           Opal.style.bold.bg(:green).fg(:white).render(" PASS ")
                         when :warn
                           Opal.style.bold.bg(:yellow).fg(:black).render(" WARN ")
                         when :fail
                           Opal.style.bold.bg(:red).fg(:white).render(" FAIL ")
                         when :info
                           Opal.style.bold.bg(:blue).fg(:white).render(" INFO ")
                         else
                           " [-] "
                         end

          comp_str = case item.status
                     when :pass then Opal.style.bold.fg(:green).render(item.name)
                     when :warn then Opal.style.bold.fg(:yellow).render(item.name)
                     when :fail then Opal.style.bold.fg(:red).render(item.name)
                     else            item.name
                     end

          detail_str = case item.status
                       when :pass then Opal.style.fg(:green).render(item.detail)
                       when :warn then Opal.style.fg(:yellow).render(item.detail)
                       when :fail then Opal.style.fg(:red).render(item.detail)
                       else            item.detail
                       end

          tip_str = if t = item.tip
                      case item.status
                      when :warn then Opal.style.fg(:yellow).render(t)
                      when :fail then Opal.style.bold.fg(:red).render(t)
                      else            t
                      end
                    else
                      Opal.style.fg(:green).render("Ready")
                    end

          tbl.row([status_badge, comp_str, detail_str, tip_str])
        end

        cols = begin
          [Opal::Terminal.default_driver.size[0] - 2, 110].max
        rescue
          110
        end

        puts tbl.to_print_s(width: cols)
        puts

        pass_count = items.count { |i| i.status == :pass }
        ratio = items.empty? ? 1.0 : (pass_count.to_f64 / items.size.to_f64)
        gauge_color = has_critical_failure ? Opal::Color.red : (ratio < 1.0 ? Opal::Color.yellow : Opal::Color.green)
        gauge = Opal::UI::Gauge.new(ratio, label: "Toolchain Readiness: #{(ratio * 100).to_i}% (#{pass_count}/#{items.size})", color: gauge_color)
        puts gauge.to_print_s(width: Math.min(cols, 60))
        puts

        if fix && !remediations.empty?
          puts "\e[1;32mRemediations Applied:\e[0m"
          remediations.each do |rem|
            puts "  \e[32m✔\e[0m #{rem}"
          end
          puts
        elsif !fix && items.any? { |i| i.status == :warn || i.status == :fail }
          puts "\e[1;36m💡 Tip: Run 'lapis doctor autofix' to automatically triage and resolve environment issues.\e[0m"
          puts
        end

        if has_critical_failure
          Core::Logger.error("Doctor detected critical configuration issues. Please review tips above.")
          1
        else
          pass_count = items.count { |i| i.status == :pass }
          Core::Logger.success("Doctor diagnosis complete: #{pass_count}/#{items.size} checks passed cleanly!")
          0
        end
      end
    end
  end
end
