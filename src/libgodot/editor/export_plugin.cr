# =============================================================================
# LibGodot - Crystal EditorExportPlugin
# =============================================================================
# Hooks into Godot's native Export pipeline (`Project -> Export...` and CLI
# `--export-release` / `--export-debug`):
#   1. `_export_begin`: Automatically cross-compiles Crystal game libraries
#      (`libgame.so` for Android arm64-v8a/x86_64, `game.wasm` for Web) before
#      Godot packs the export archive unless already built by `lapis package`.
#   2. `_export_file`: Excludes editor-only binaries (`plugin.dll`, `lapis.exe`,
#      `lapis_compiler.dll`, `LLVM-C.dll`, `.pdb` sidecars) from runtime exports.
# =============================================================================

module Godot
  @[Tool]
  node CrystalExportPlugin < EditorExportPlugin do
  end

  class CrystalExportPlugin
    @@instance : CrystalExportPlugin? = nil

    def initialize(pointer : Void* = Pointer(Void).null)
      super(pointer)
      @@instance = self
    end

    def self.instance : CrystalExportPlugin?
      @@instance
    end

    def self._godot_has_virtual_method(method_name : String) : Bool
      norm = method_name.starts_with?('_') ? method_name : "_#{method_name}"
      case norm
      when "_get_name", "_export_begin", "_export_file"
        true
      else
        false
      end
    end

    def _godot_call_virtual_with_data(method_name : String, args : Void**, ret : Void*) : Void
      norm = method_name.starts_with?('_') ? method_name : "_#{method_name}"
      case norm
      when "_get_name"
        return if ret.null?
        Bridge.ret_string(ret, "CrystalExportPlugin")
      when "_export_begin"
        return if args.null?
        features = Bridge.unpack_packed_array(34, args[0], Godot::PackedStringArray, destroy: false)
        is_debug = !args[1].null? && (args[1].as(UInt8*).value != 0_u8)
        export_path = Bridge.arg_to_string(args[2])
        flags = !args[3].null? ? args[3].as(UInt32*).value : 0_u32
        handle_export_begin(features.to_a, is_debug, export_path, flags)
      when "_export_file"
        return if args.null?
        file_path = Bridge.arg_to_string(args[0])
        file_type = Bridge.arg_to_string(args[1])
        features = Bridge.unpack_packed_array(34, args[2], Godot::PackedStringArray, destroy: false)
        handle_export_file(file_path, file_type, features.to_a)
      end
    end

    private def resolve_project_root : String
      return Dir.current if Godot::ProjectSettings.singleton_ptr.null?
      ps = Godot::ProjectSettings.new(Godot::ProjectSettings.singleton_ptr)
      root = ps.call_str("globalize_path", "res://").gsub('\\', '/').chomp('/')
      root.empty? ? Dir.current : root
    rescue
      Dir.current
    end

    private def handle_export_begin(features : Array(String), is_debug : Bool, export_path : String, _flags : UInt32) : Void
      return if ::ENV["LAPIS_SKIP_EXPORT_AUTO_BUILD"]? == "1"

      proj_root = resolve_project_root
      is_release = !is_debug

      if features.includes?("android")
        abis = [] of String
        abis << "arm64-v8a" if features.includes?("arm64")
        abis << "x86_64" if features.includes?("x86_64")
        abis << "arm64-v8a" if abis.empty?

        Godot.print("[CrystalExportPlugin] Preparing Crystal Android export (#{abis.join(", ")}, #{is_release ? "release" : "debug"}) -> #{export_path}")
        unless Lapis::Toolchain.run_export_build("android", proj_root, is_release, abis)
          Godot.printerr("[CrystalExportPlugin] Failed to compile Android Crystal game library for #{abis.join(", ")}.")
        end
      elsif features.includes?("web")
        Godot.print("[CrystalExportPlugin] Preparing Crystal Web/WASM export (#{is_release ? "release" : "debug"}) -> #{export_path}")
        unless Lapis::Toolchain.run_export_build("web", proj_root, is_release)
          Godot.printerr("[CrystalExportPlugin] Failed to compile Web/WASM Crystal game module.")
        end
      end
    rescue ex
      Godot.printerr("[CrystalExportPlugin] Error in _export_begin: #{ex.message}")
    end

    private def handle_export_file(file_path : String, _file_type : String, features : Array(String)) : Void
      return if features.includes?("editor")

      norm = file_path.gsub('\\', '/').downcase
      base = File.basename(norm)

      # Never pack offline link-kit archives or SDK zip bundles into exported games
      if norm.includes?("addons/crystal_integration/rsrc/") || norm.ends_with?(".a") || norm.ends_with?(".o")
        self.skip
        return
      end

      # Never pack editor-only host plugin DLLs, embedded compiler binaries, CLI tools, or debug symbol files
      if base.in?(
           "plugin.dll", "libplugin.so", "libplugin.dylib",
           "lapis_compiler.dll", "liblapis_compiler.so", "liblapis_compiler.dylib",
           "llvm-c.dll", "libllvm-24.so", "libllvm.dylib",
           "lapis.exe", "lapis"
         ) || norm.ends_with?(".pdb") || norm.ends_with?(".ilk") || norm.ends_with?(".exp")
        self.skip
        return
      end

      # Exclude desktop host bridge/runtime binaries (and Android editor-only dynamic bridge) from mobile/web exports
      if features.includes?("android") || features.includes?("web")
        if base.ends_with?(".dll") || base.ends_with?(".dylib") || base.ends_with?(".exe") || base == "libcrystal_bridge.so" || base == "crystal_bridge.so"
          self.skip
          return
        end
      end
    rescue ex
      Godot.log_debug("Editor", "[CrystalExportPlugin] Notice in _export_file(#{file_path}): #{ex.message}")
    end
  end
end
