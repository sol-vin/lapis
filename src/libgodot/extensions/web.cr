module Godot
  # Browser / HTML5 runtime helpers backed by `Godot::JavaScriptBridge`.
  # Safe to call on all platforms (gracefully returns defaults / `false` on Desktop and Mobile).
  module Web
    extend self

    @[AlwaysInline]
    def active? : Bool
      Platform.web?
    end

    # Evaluates JavaScript code and returns the result as a `Variant` (or `Variant.new(nil)` off-Web).
    def eval(code : String, use_global_execution_context : Bool = true) : Variant
      {% if flag?(:wasm) || flag?(:web) || flag?(:emscripten) %}
        return Variant.new(nil) unless Bridge.init_done?
        ptr = JavaScriptBridge.singleton_ptr
        return Variant.new(nil) if ptr.null?
        Bridge.object_call_ret_variant(ptr, "eval", code, use_global_execution_context)
      {% else %}
        Variant.new(nil)
      {% end %}
    end

    # Evaluates JavaScript code and returns a `String` result (or `default` off-Web).
    def eval_str(code : String, default : String = "", use_global_execution_context : Bool = true) : String
      v = eval(code, use_global_execution_context)
      v.is_nil? ? default : v.to_s
    end

    # Flushes Godot's Emscripten `user://` (`IDBFS`) virtual filesystem into browser `IndexedDB`
    # so saves and settings persist immediately across tab reloads.
    # Uses `window.__lapisSyncUserFs` (hooked into `engine.rtenv.GodotFS.sync()`) with an in-flight
    # queue lock so rapid consecutive saves never race or warn `"Already syncing!"`.
    def sync_userfs! : Bool
      {% if flag?(:wasm) || flag?(:web) || flag?(:emscripten) %}
        return false unless Bridge.init_done?
        eval(<<-JS, true).as_bool(false)
          (function() {
            try {
              if (typeof window !== 'undefined' && typeof window.__lapisSyncUserFs === 'function') {
                return !!window.__lapisSyncUserFs();
              }
              if (typeof FS !== 'undefined' && typeof FS.syncfs === 'function') {
                if (window.__lapisFsSyncInFlight) {
                  window.__lapisPendingFsSync = true;
                  return true;
                }
                window.__lapisFsSyncInFlight = true;
                FS.syncfs(false, function(_err) {
                  window.__lapisFsSyncInFlight = false;
                  if (window.__lapisPendingFsSync) {
                    window.__lapisPendingFsSync = false;
                    if (typeof FS.syncfs === 'function') FS.syncfs(false, function() {});
                  }
                });
                return true;
              }
            } catch (_e) {}
            return false;
          })()
        JS
      {% else %}
        false
      {% end %}
    end

    # Captures the current browser JS / WebAssembly call stack at the call site (demangled when
    # linked with `--profiling-funcs` in debug builds). Returns `""` off-Web.
    def js_stack_trace : String
      {% if flag?(:wasm) || flag?(:web) || flag?(:emscripten) %}
        return "" unless Bridge.init_done?
        eval_str("(function(){ try { return String((new Error()).stack || ''); } catch (_e) { return ''; } })()", "", true)
      {% else %}
        ""
      {% end %}
    end

    # Returns true when the browser page is cross-origin isolated (`COOP` + `COEP` headers active,
    # required for `SharedArrayBuffer` / `--threads`). Always returns `true` on native platforms.
    def cross_origin_isolated? : Bool
      {% if flag?(:wasm) || flag?(:web) || flag?(:emscripten) %}
        return false unless Bridge.init_done?
        eval("typeof window !== 'undefined' && window.crossOriginIsolated === true", true).as_bool(false)
      {% else %}
        true
      {% end %}
    end

    # Queries whether the browser document currently holds an active HTML5 Pointer Lock.
    def pointer_locked? : Bool
      {% if flag?(:wasm) || flag?(:web) || flag?(:emscripten) %}
        return false unless Bridge.init_done?
        eval("typeof document !== 'undefined' && document.pointerLockElement !== null", true).as_bool(false)
      {% else %}
        Input.get_mouse_mode == Input::MouseMode::Captured
      {% end %}
    end

    # Triggers a browser file download from raw bytes via `JavaScriptBridge.download_buffer`.
    def download_bytes(bytes : Bytes | PackedByteArray, filename : String, mime : String = "application/octet-stream") : Bool
      {% if flag?(:wasm) || flag?(:web) || flag?(:emscripten) %}
        return false unless Bridge.init_done?
        JavaScriptBridge.download_buffer(bytes, filename, mime)
        true
      {% else %}
        false
      {% end %}
    end

    # Opens an external URL in a new browser tab (or OS default browser on Desktop).
    def open_url(url : String) : Bool
      return false if url.empty? || !Bridge.init_done?
      OS.shell_open(url) == Error::Ok
    end
  end
end
