#!/usr/bin/env python3
"""
Patches Godot's Web Editor HTML/iframe shell (`godot.editor.html` and
`godot.editor.iframe.html`) for Lapis GDExtension + In-Browser Compiler support:
  1. Verifies `godot.editor.wasm` contains the WebAssembly `dylink.0` section.
  2. Injects `lapis_web_editor_bridge.js` into `godot.editor.html`.
  3. Adds `'gdextensionLibs': ['libplugin.wasm']` to `editorConfig` when
     `libplugin.wasm` is staged alongside `godot.editor.wasm`.
  4. Wraps `gameState.start(gameConfig, ...)` with `__lapisPrepareGameConfig`
     so freshly compiled `game.wasm` / `<addon>.wasm` binaries load cleanly in
     `#game-iframe` on Play (`▶` / `F5`).
  5. Adds auto-open support for `/?project=<slug>` (`lapis editor --web-editor`)
     and bypasses aggressive PWA ServiceWorker caching on localhost.
  6. Adds a lightweight `window.fetch` interceptor to `godot.editor.iframe.html`
     serving in-memory compiled `.wasm` modules from `parent.__lapisDynamicWasmMap`.
"""

import json
import os
import re
import sys


def wasm_has_dylink0(wasm_path: str) -> bool:
    if not os.path.isfile(wasm_path):
        return False
    with open(wasm_path, "rb") as f:
        header = f.read(64)
    if len(header) < 16 or header[:4] != b"\x00asm":
        return False
    return b"dylink.0" in header


def patch_iframe_html(iframe_path: str) -> None:
    interceptor = """<!DOCTYPE html>
<html lang="en"><head><title></title><script>
(function () {
  function ensureAsyncifyImports(imports) {
    if (imports && typeof imports === 'object' && !imports.asyncify) {
      imports.asyncify = {
        start_unwind: function () {},
        stop_unwind: function () {},
        start_rewind: function () {},
        stop_rewind: function () {}
      };
    }
    return imports;
  }
  const origInstantiate = WebAssembly.instantiate.bind(WebAssembly);
  WebAssembly.instantiate = function (source, imports) {
    return origInstantiate(source, ensureAsyncifyImports(imports));
  };
  if (typeof WebAssembly.instantiateStreaming === 'function') {
    const origStreaming = WebAssembly.instantiateStreaming.bind(WebAssembly);
    WebAssembly.instantiateStreaming = function (source, imports) {
      return origStreaming(source, ensureAsyncifyImports(imports));
    };
  }
  const OrigInstance = WebAssembly.Instance;
  WebAssembly.Instance = function (mod, imports) {
    return new OrigInstance(mod, ensureAsyncifyImports(imports));
  };
  WebAssembly.Instance.prototype = OrigInstance.prototype;

  // Capture the Emscripten Module (`rtenv`) inside #editor-iframe so user Crystal
  // nodes (`game.wasm`) can be preloaded before callMain and hot-reloaded after Build!
  let _rawGodot = undefined;
  Object.defineProperty(window, 'Godot', {
    configurable: true,
    enumerable: true,
    get: function () { return _rawGodot; },
    set: function (fn) {
      if (typeof fn !== 'function') { _rawGodot = fn; return; }
      _rawGodot = function (moduleArg) {
        return fn(moduleArg).then(async function (mod) {
          window.__lapisEmscriptenModule = mod;
          try {
            const isEditorFrame = window.frameElement && window.frameElement.id === 'editor-iframe';
            const bootDylib = isEditorFrame && window.parent && window.parent.__lapisBootEditorGameDylib;
            if (bootDylib && mod && typeof mod.loadDynamicLibrary === 'function') {
              await mod.loadDynamicLibrary(bootDylib, { loadAsync: true, global: false, nodelete: true });
              if (typeof mod.copyToFS === 'function') {
                mod.copyToFS('/tmp/.lapis_boot_dylib', new TextEncoder().encode(bootDylib));
              }
            }
          } catch (err) {
            console.warn('[LapisWebEditor] Boot game.wasm preload skipped:', err);
          }
          return mod;
        });
      };
    }
  });

  window.__lapisPreloadState = 0;
  window.__lapisPreloadEditorDylib = function (dylibName) {
    const mod = window.__lapisEmscriptenModule;
    if (!mod || typeof mod.loadDynamicLibrary !== 'function' || !dylibName) {
      window.__lapisPreloadState = -1;
      return false;
    }
    window.__lapisPreloadState = 1;
    Promise.resolve()
      .then(function () {
        return mod.loadDynamicLibrary(dylibName, { loadAsync: true, global: false, nodelete: true });
      })
      .then(function () {
        window.__lapisPreloadState = 2;
      })
      .catch(function (err) {
        console.error('[LapisWebEditor] Failed hot-loading ' + dylibName + ':', err);
        window.__lapisPreloadState = -1;
      });
    return true;
  };
  window.__lapisCheckPreloadState = function () {
    return window.__lapisPreloadState || 0;
  };

  const origFetch = window.fetch.bind(window);
  window.fetch = function (input, init) {
    try {
      const urlStr = typeof input === 'string' ? input : (input && input.url ? input.url : '');
      const clean = urlStr.split('?')[0].split('#')[0];
      const base = clean.split('/').pop();
      const map = window.parent && window.parent.__lapisDynamicWasmMap;
      if (base && map && map[base]) {
        const bytes = map[base];
        return Promise.resolve(new Response(bytes.slice(0), {
          status: 200,
          headers: { 'Content-Type': 'application/wasm' }
        }));
      }
    } catch (_) {}
    return origFetch(input, init);
  };
})();
</script></head><body></body></html>
"""
    with open(iframe_path, "w", encoding="utf-8", newline="\n") as f:
        f.write(interceptor)


def patch_editor_html(stage_dir: str) -> None:
    html_path = os.path.join(stage_dir, "godot.editor.html")
    if not os.path.isfile(html_path):
        raise RuntimeError(f"Missing {html_path}")

    with open(html_path, "r", encoding="utf-8") as f:
        html = f.read()

    # 1. Inject lapis_web_editor_bridge.js right before godot.editor.js
    if "lapis_web_editor_bridge.js" not in html:
        html = html.replace(
            '<script src="godot.editor.js"></script>',
            '<script src="lapis_web_editor_bridge.js"></script>\n\t\t<script src="godot.editor.js"></script>',
            1,
        )

    # 2. Skip service worker registration on non-HTTPS LAN origins and localhost so live builds never cache-poison or warn
    html = html.replace(
        "if ('serviceWorker' in navigator) {",
        "if (window.isSecureContext && 'serviceWorker' in navigator && location.hostname !== 'localhost' && location.hostname !== '127.0.0.1') {",
        1,
    )

    # 3. Update fileSizes dictionary with actual staged wasm sizes
    sizes = {}
    for name in ("godot.editor.wasm", "godot.editor.side.wasm", "libplugin.wasm"):
        p = os.path.join(stage_dir, name)
        if os.path.isfile(p):
            sizes[name] = os.path.getsize(p)
    if sizes:
        html = re.sub(
            r"const fileSizes = \{[^\n]*\};",
            f"const fileSizes = {json.dumps(sizes)};",
            html,
            count=1,
        )

    # 4. Add gdextensionLibs strictly to editorConfig (never gameConfig; gameConfig is populated by __lapisPrepareGameConfig)
    has_plugin = os.path.isfile(os.path.join(stage_dir, "libplugin.wasm"))
    desired_gdext = "'gdextensionLibs': ['libplugin.wasm']," if has_plugin else "'gdextensionLibs': (window.__lapisHasPluginWasm ? ['libplugin.wasm'] : []),"
    html = re.sub(
        r"(const gameConfig = \{[\s\S]*?'fileSizes': fileSizes,)\s*'gdextensionLibs':\s*[^\n]+\n",
        r"\1\n",
        html,
        count=1,
    )
    editor_cfg_re = re.compile(r"(const editorConfig = \{[\s\S]*?'fileSizes': fileSizes,)(?:\s*'gdextensionLibs':\s*[^\n]+)?")
    if editor_cfg_re.search(html):
        html = editor_cfg_re.sub(rf"\1\n\t\t\t{desired_gdext}", html, count=1)
    else:
        raise RuntimeError("Could not locate `const editorConfig = { ... 'fileSizes': fileSizes, }` in godot.editor.html")

    # 5. Prepare gameConfig and editorConfig with compiled game.wasm before starting iframes
    old_game_start = """\t\tgameState.reset().then(() => {
\t\t\tsession = gameState.start(gameConfig, onmessage, true);
\t\t});"""
    new_game_start = """\t\tPromise.resolve(window.__lapisPrepareGameConfig ? window.__lapisPrepareGameConfig(gameConfig) : gameConfig).then((preparedCfg) => {
\t\t\treturn gameState.reset().then(() => {
\t\t\t\tsession = gameState.start(preparedCfg, onmessage, true);
\t\t\t});
\t\t});"""
    if "__lapisPrepareGameConfig" not in html and old_game_start in html:
        html = html.replace(old_game_start, new_game_start, 1)

    old_editor_start = "\t\teditorState.reset().then(() => editorState.start(editorConfig, onmessage));"
    new_editor_start = """\t\tPromise.resolve(window.__lapisPrepareEditorConfig ? window.__lapisPrepareEditorConfig(editorConfig) : editorConfig).then((preparedEditorCfg) => {
\t\t\treturn editorState.reset().then(() => editorState.start(preparedEditorCfg, onmessage));
\t\t});"""
    if "__lapisPrepareEditorConfig" not in html and old_editor_start in html:
        html = html.replace(old_editor_start, new_editor_start, 1)

    # 6. Auto-seed and auto-launch project when `/?project=<slug>` is passed (or `?autostart=1`)
    plugin_probe = (
        "\t\twindow.__lapisHasPluginWasm = true;"
        if has_plugin
        else """\t\ttry {
\t\t\tconst headResp = await fetch('libplugin.wasm', { method: 'HEAD', cache: 'no-store' });
\t\t\twindow.__lapisHasPluginWasm = headResp.ok;
\t\t} catch (_) {
\t\t\twindow.__lapisHasPluginWasm = false;
\t\t}"""
    )
    auto_boot_snippet = f"""\tbuttons.gameClose.ondblclick = () => closeGame(true);

\t// Lapis Web Editor: warm up compiler worker & auto-open project when ?project=<slug> is present
\t(async function () {{
{plugin_probe}
\t\tif (window.__lapisWebCompiler) {{
\t\t\twindow.__lapisWebCompiler.warmup();
\t\t}}
\t\tconst params = new URLSearchParams(window.location.search);
\t\tif (params.get('project') || params.get('autostart') === '1') {{
\t\t\tlocalStorage.setItem('welcomeModalDismissed', 'true');
\t\t\tconst modal = document.getElementById('welcome-modal');
\t\t\tif (modal) modal.style.display = 'none';
\t\t\tconst seededRoot = window.__lapisAutoSeedProjectIfPresent ? await window.__lapisAutoSeedProjectIfPresent() : null;
\t\t\tif (seededRoot) {{
\t\t\t\trunEditor(['--editor', '--path', seededRoot, '--single-window']);
\t\t\t}} else if (params.get('autostart') === '1') {{
\t\t\t\trunEditor(['--project-manager', '--single-window']);
\t\t\t}}
\t\t}}
\t}})();"""
    if "__lapisAutoSeedProjectIfPresent" not in html:
        html = html.replace("\tbuttons.gameClose.ondblclick = () => closeGame(true);", auto_boot_snippet, 1)

    with open(html_path, "w", encoding="utf-8", newline="\n") as f:
        f.write(html)


def main() -> int:
    if len(sys.argv) < 2:
        print("Usage: patch_godot_web_editor_html.py <stage_dir>", file=sys.stderr)
        return 1
    stage_dir = sys.argv[1]
    wasm_path = os.path.join(stage_dir, "godot.editor.wasm")
    if not wasm_has_dylink0(wasm_path):
        print(f"ERROR: {wasm_path} does not contain a 'dylink.0' custom section (dlink_enabled=yes required)!", file=sys.stderr)
        return 2
    iframe_path = os.path.join(stage_dir, "godot.editor.iframe.html")
    patch_iframe_html(iframe_path)
    patch_editor_html(stage_dir)
    print(f"[PatchWebEditor] Verified dylink.0 and patched {stage_dir} cleanly.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
