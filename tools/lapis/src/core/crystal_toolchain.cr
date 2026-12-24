require "./env"
require "./process_runner"
require "yaml"

module Lapis
  module Core
    # Resolves the active Crystal compiler provider (`fork`: `sol-vin/crystal` vs
    # `upstream`: `crystal-lang/crystal`) from `crystal-toolchain.yml` + environment
    # overrides, and probes any Crystal compiler/stdlib tree for the 6 capabilities
    # required for embedded GDExtension, WebAssembly (`wasm32`), and Android builds.
    module CrystalToolchain
      EMBEDDED_MANIFEST_YAML = {{ read_file("#{__DIR__}/../../../../crystal-toolchain.yml") }}

      REQUIRED_CAPABILITIES = [
        "custom_linker_multi_module",
        "virtual_fs_stdlib",
        "wasm32_emscripten_fibers",
        "android_bionic_api_flags",
        "android_sandbox_stdlib",
        "dso_elf_callstack_dladdr",
      ]

      record ProviderConfig,
        name : String,
        repo : String,
        ref : String,
        bootstrap_version : String,
        min_version : String,
        llvm_major : Int32,
        sdk_release_repo : String do
        def fork? : Bool
          name == "fork"
        end

        def upstream? : Bool
          name == "upstream"
        end

        def display_spec : String
          "#{repo}@#{ref}"
        end
      end

      record CapabilityStatus,
        id : String,
        present : Bool,
        detail : String

      record CapabilityReport,
        crystal_bin : String?,
        stdlib_dir : String?,
        version_line : String?,
        llvm_major : Int32,
        capabilities : Array(CapabilityStatus) do
        def has?(cap_id : String) : Bool
          capabilities.any? { |c| c.id == cap_id && c.present }
        end

        def all_ready? : Bool
          capabilities.all?(&.present)
        end

        def wasm_ready? : Bool
          has?("wasm32_emscripten_fibers")
        end

        def android_ready? : Bool
          has?("android_bionic_api_flags") && has?("android_sandbox_stdlib") && has?("dso_elf_callstack_dladdr")
        end

        def embedded_compiler_ready? : Bool
          has?("custom_linker_multi_module") && has?("virtual_fs_stdlib")
        end

        def passed_count : Int32
          capabilities.count(&.present)
        end
      end

      def self.load_manifest_yaml(manifest_path : Path? = nil) : YAML::Any
        cand = manifest_path || Env::ROOT_DIR.join("crystal-toolchain.yml")
        raw = File.exists?(cand) ? File.read(cand) : EMBEDDED_MANIFEST_YAML
        YAML.parse(raw)
      rescue
        YAML.parse(EMBEDDED_MANIFEST_YAML)
      end

      def self.active_provider_name(manifest_path : Path? = nil, env : Hash(String, String)? = nil) : String
        raw_env = env ? env["LAPIS_CRYSTAL_PROVIDER"]? : ENV["LAPIS_CRYSTAL_PROVIDER"]?
        if (ov = raw_env.try(&.strip.downcase)) && (ov == "fork" || ov == "upstream")
          return ov
        end
        doc = load_manifest_yaml(manifest_path)
        (doc["active_provider"]?.try(&.as_s?) || "fork").strip.downcase
      end

      def self.provider_config(
        provider_name : String? = nil,
        manifest_path : Path? = nil,
        env : Hash(String, String)? = nil,
      ) : ProviderConfig
        doc = load_manifest_yaml(manifest_path)
        p_name = provider_name || active_provider_name(manifest_path, env)
        node = doc["providers"]?.try(&.[p_name]?)

        default_repo = p_name == "upstream" ? "crystal-lang/crystal" : "sol-vin/crystal"
        default_ref = p_name == "upstream" ? "1.24.0" : "wasm32-emscripten"
        default_llvm = p_name == "upstream" ? 20 : 24
        default_sdk = p_name == "upstream" ? "sol-vin/lapis" : "sol-vin/crystal"

        repo = (env ? env["LAPIS_CRYSTAL_REPO"]? : ENV["LAPIS_CRYSTAL_REPO"]?).presence ||
               node.try(&.["repo"]?.try(&.as_s?)) || default_repo
        ref = (env ? env["LAPIS_CRYSTAL_REF"]? : ENV["LAPIS_CRYSTAL_REF"]?).presence ||
              node.try(&.["ref"]?.try(&.as_s?)) || default_ref
        boot_ver = node.try(&.["bootstrap_version"]?.try(&.as_s?)) || "1.22.3"
        min_ver = node.try(&.["min_version"]?.try(&.as_s?)) || boot_ver
        llvm_maj = node.try(&.["llvm_major"]?.try(&.as_i?)) || default_llvm
        sdk_repo = node.try(&.["sdk_release_repo"]?.try(&.as_s?)) || default_sdk

        ProviderConfig.new(
          name: p_name,
          repo: repo,
          ref: ref,
          bootstrap_version: boot_ver,
          min_version: min_ver,
          llvm_major: llvm_maj,
          sdk_release_repo: sdk_repo
        )
      end

      def self.active_config(manifest_path : Path? = nil, env : Hash(String, String)? = nil) : ProviderConfig
        provider_config(nil, manifest_path, env)
      end

      # Probes a Crystal stdlib `src/` directory (and optional `crystal` binary) for all 6
      # capabilities needed to retire `sol-vin/crystal` in favor of upstream `crystal-lang/crystal`.
      def self.probe_capabilities(
        crystal_bin : String? = nil,
        stdlib_dir : Path? = nil,
        probe_env : Hash(String, String)? = nil,
      ) : CapabilityReport
        ver_line : String? = nil
        llvm_major = 0

        if (bin = crystal_bin) && File.exists?(bin)
          res = ProcessRunner.capture(bin, ["--version"], env: probe_env)
          if res[:status].success?
            ver_line = res[:output].lines.first?.try(&.strip)
            if res[:output] =~ /LLVM:\s*(\d+)/
              llvm_major = $1.to_i? || 0
            end
          end
        end

        resolved_src = resolve_stdlib_src_dir(crystal_bin, stdlib_dir)
        statuses = [] of CapabilityStatus

        # 1. custom_linker_multi_module
        comp_cr = resolved_src.try(&.join("compiler/crystal/compiler.cr"))
        has_custom_linker = if comp_cr && File.exists?(comp_cr)
                              txt = File.read(comp_cr) rescue ""
                              txt.includes?("custom_linker") && txt.includes?("emit_obj_only")
                            else
                              false
                            end
        statuses << CapabilityStatus.new(
          "custom_linker_multi_module",
          has_custom_linker,
          has_custom_linker ? "Compiler#custom_linker + multi-module cross-build present" : "Missing Compiler#custom_linker / multi-module cross-build hook"
        )

        # 2. virtual_fs_stdlib
        vfs_cr = resolved_src.try(&.join("compiler/crystal/virtual_fs.cr"))
        loader_vfs = resolved_src.try(&.join("compiler/crystal/crystal_path.cr"))
        has_vfs = (vfs_cr && File.exists?(vfs_cr)) ||
                  (loader_vfs && File.exists?(loader_vfs) && ((File.read(loader_vfs) rescue "").includes?("VirtualFS")))
        statuses << CapabilityStatus.new(
          "virtual_fs_stdlib",
          !!has_vfs,
          has_vfs ? "Embedded stdlib VirtualFS hook present" : "Missing embedded stdlib VirtualFS hook"
        )

        # 3. wasm32_emscripten_fibers
        wasm_fiber = resolved_src.try(&.join("crystal/system/wasm32/fiber.cr"))
        wasm_gc_cr = resolved_src.try(&.join("compiler/crystal/wasm_gc.cr"))
        target_cr = resolved_src.try(&.join("compiler/crystal/codegen/target.cr"))
        has_wasm_gc = !!(wasm_gc_cr && File.exists?(wasm_gc_cr))
        has_wasm_fibers = has_wasm_gc && if wasm_fiber && File.exists?(wasm_fiber)
          true
        elsif target_cr && File.exists?(target_cr)
          t_txt = File.read(target_cr) rescue ""
          t_txt.includes?("emscripten?") && ((File.read(comp_cr.not_nil!) rescue "").includes?("asyncify"))
        else
          false
        end
        statuses << CapabilityStatus.new(
          "wasm32_emscripten_fibers",
          has_wasm_fibers,
          has_wasm_fibers ? "wasm32-unknown-emscripten + LLVM WasmGC root spilling + Asyncify fiber support present" : "Missing wasm32-unknown-emscripten LLVM WasmGC root spilling or Asyncify fiber support"
        )

        # 4. android_bionic_api_flags
        flags_cr = resolved_src.try(&.join("compiler/crystal/semantic/flags.cr"))
        libc_cr = resolved_src.try(&.join("lib_c.cr"))
        has_android_api = if flags_cr && File.exists?(flags_cr) && libc_cr && File.exists?(libc_cr)
                            (File.read(flags_cr) rescue "").includes?("android_api_") &&
                              (File.read(libc_cr) rescue "").includes?("android_api_")
                          else
                            false
                          end
        statuses << CapabilityStatus.new(
          "android_bionic_api_flags",
          has_android_api,
          has_android_api ? "Deterministic android_api_<N> & 16KB ELF target support present" : "Missing deterministic android_api_<N> target flags"
        )

        # 5. android_sandbox_stdlib
        dir_cr = resolved_src.try(&.join("crystal/system/unix/dir.cr"))
        time_cr = resolved_src.try(&.join("crystal/system/unix/time.cr"))
        has_android_std = if dir_cr && File.exists?(dir_cr) && time_cr && File.exists?(time_cr)
                            (File.read(dir_cr) rescue "").includes?("/proc/self/cmdline") &&
                              (File.read(time_cr) rescue "").includes?("com.android.i18n")
                          else
                            false
                          end
        statuses << CapabilityStatus.new(
          "android_sandbox_stdlib",
          has_android_std,
          has_android_std ? "Android sandboxed Dir.tempdir/Path.home & APEX tzdata present" : "Missing Android sandboxed tempdir/home or APEX tzdata"
        )

        # 6. dso_elf_callstack_dladdr
        elf_cr = resolved_src.try(&.join("exception/call_stack/elf.cr"))
        has_dso_unwind = if elf_cr && File.exists?(elf_cr)
                           (File.read(elf_cr) rescue "").includes?("dladdr")
                         else
                           false
                         end
        statuses << CapabilityStatus.new(
          "dso_elf_callstack_dladdr",
          has_dso_unwind,
          has_dso_unwind ? "Shared-library (.so) DWARF CallStack via dladdr present" : "Missing shared-library (.so) dladdr CallStack resolution"
        )

        CapabilityReport.new(
          crystal_bin: crystal_bin,
          stdlib_dir: resolved_src.try(&.to_s),
          version_line: ver_line,
          llvm_major: llvm_major,
          capabilities: statuses
        )
      end

      def self.resolve_stdlib_src_dir(crystal_bin : String?, explicit_stdlib : Path?) : Path?
        if explicit_stdlib
          return explicit_stdlib if Dir.exists?(explicit_stdlib) && File.exists?(explicit_stdlib.join("prelude.cr"))
          src_sub = explicit_stdlib.join("src")
          return src_sub if Dir.exists?(src_sub) && File.exists?(src_sub.join("prelude.cr"))
        end

        if (bin = crystal_bin) && File.exists?(bin)
          bpath = Path.new(bin).expand
          candidates = [
            bpath.parent.basename == ".build" ? bpath.parent.parent.join("src") : bpath.parent.join("src"),
            bpath.parent.parent.join("share/crystal/src"),
            bpath.parent.parent.join("src"),
          ]
          candidates.each do |c|
            return c if Dir.exists?(c) && File.exists?(c.join("prelude.cr"))
          end
        end
        nil
      end
    end
  end
end
