// =============================================================================
// Lapis Web Editor Outer-Shell Orchestrator & Compiler Worker Bridge
// =============================================================================
// Injected into `godot.editor.html` inside `godot-crystal-web-editor-<VER>.zip`:
// 1. Manages the persistent background Web Worker (`lapis_compiler.worker.js`)
//    running `lapis_compiler.wasm` (Crystal Compiler + LLVM 24 WebAssembly +
//    in-process `lld::wasm::link`) in its own isolated 4 GB linear memory.
// 2. Caches freshly compiled `game.wasm` / `<addon>.wasm` bytes in memory
//    (`window.__lapisDynamicWasmMap`) AND persists them into IndexedDB
//    `/home/web_user` so clicking Play (`▶`) in `#editor-iframe` hands off
//    the updated `.wasm` to `#game-iframe` in 0ms without IndexedDB races.
// 3. When served via `lapis editor --web-editor` (`/?project=<slug>`),
//    automatically pre-seeds `/home/web_user/<slug>` from `/__lapis/project.zip`
//    and optionally syncs saved files back to disk via `/__lapis/sync-file`.
// =============================================================================
(function () {
  if (window.__lapisWebEditorBridgeLoaded) return;
  window.__lapisWebEditorBridgeLoaded = true;

  // Map of basename (e.g. 'game.wasm') -> Uint8Array for 0ms iframe fetch handoff
  window.__lapisDynamicWasmMap = window.__lapisDynamicWasmMap || Object.create(null);
  // Per-project map: '/home/web_user/<slug>' -> { 'game.wasm': Uint8Array, ... }
  window.__lapisProjectWasmCache = window.__lapisProjectWasmCache || Object.create(null);

  const eventQueue = [];
  let worker = null;
  let workerReady = false;
  let activeBuild = false;
  let activeProjectRoot = '';
  let activeOutputPath = '';
  let editorGameDylibSeq = 0;
  let cancelBuffer = null;
  let cancelView = null;

  if (typeof SharedArrayBuffer !== 'undefined') {
    try {
      cancelBuffer = new SharedArrayBuffer(4);
      cancelView = new Int32Array(cancelBuffer);
    } catch (_) {
      cancelBuffer = null;
      cancelView = null;
    }
  }

  function pushEvent(ev) {
    eventQueue.push(ev);
  }

  function ensureWorker() {
    if (worker) return worker;
    worker = new Worker('lapis_compiler.worker.js');
    workerReady = false;
    worker.onmessage = function (e) {
      const data = e.data || {};
      if (data.type === 'ready') {
        workerReady = true;
      } else if (data.type === 'progress') {
        pushEvent(data);
      } else if (data.type === 'diag') {
        pushEvent(data);
      } else if (data.type === 'done') {
        activeBuild = false;
        const finishedWorker = worker;
        worker = null;
        workerReady = false;
        if (finishedWorker) {
          try { finishedWorker.terminate(); } catch (_) {}
        }
        if (data.exitCode === 0 && data.wasmBytes && data.wasmBytes.byteLength > 0) {
          const bytes = new Uint8Array(data.wasmBytes.slice(0));
          const outPath = data.outputPath || activeOutputPath || '';
          const baseName = outPath.split('/').pop() || 'game.wasm';
          const reloadDylibName = 'lapis_editor_game_' + (++editorGameDylibSeq) + '.wasm';
          window.__lapisDynamicWasmMap[baseName] = bytes;
          window.__lapisDynamicWasmMap[reloadDylibName] = bytes;
          window.__lapisBootEditorGameDylib = reloadDylibName;
          if (activeProjectRoot) {
            if (!window.__lapisProjectWasmCache[activeProjectRoot]) {
              window.__lapisProjectWasmCache[activeProjectRoot] = Object.create(null);
            }
            window.__lapisProjectWasmCache[activeProjectRoot][baseName] = bytes;
          }
          // Note: `#editor-iframe` (`WebCompilerClient.stage_wasm_into_editor_vfs!`) writes
          // `bytes` into Godot's MEMFS and triggers `JavaScriptBridge.force_fs_sync()`, avoiding
          // concurrent IndexedDB write transactions while keeping IDBFS 100% consistent.
          // Also notify local companion CLI server if running:
          syncFileToCompanionServer(activeProjectRoot, outPath, bytes);
          pushEvent({
            type: 'done',
            exitCode: 0,
            outputPath: outPath,
            baseName: baseName,
            reloadDylibName: reloadDylibName,
            byteLength: bytes.byteLength,
          });
        } else {
          pushEvent({
            type: 'done',
            exitCode: typeof data.exitCode === 'number' ? data.exitCode : 1,
            error: data.error || '',
          });
        }
      }
    };
    worker.onerror = function (err) {
      activeBuild = false;
      pushEvent({
        type: 'diag',
        diagJson: JSON.stringify({
          severity: 'error',
          file: '',
          line: 0,
          column: 0,
          message: 'WebWorker compiler error: ' + (err && err.message ? err.message : String(err)),
        }),
      });
      pushEvent({ type: 'done', exitCode: 1 });
    };
    worker.postMessage({
      cmd: 'init',
      cancelBuffer: cancelBuffer,
    });
    return worker;
  }

  function openIdb(dbName) {
    return new Promise(function (resolve, reject) {
      const req = indexedDB.open(dbName);
      req.onupgradeneeded = function (e) {
        const db = e.target.result;
        if (!db.objectStoreNames.contains('FILE_DATA')) {
          const store = db.createObjectStore('FILE_DATA');
          store.createIndex('timestamp', 'timestamp', { unique: false });
        }
      };
      req.onsuccess = function (e) { resolve(e.target.result); };
      req.onerror = function (e) { reject(e.target.error); };
    });
  }

  async function writeFileToIdb(dbName, fullPath, uint8Bytes) {
    const db = await openIdb(dbName);
    return new Promise(function (resolve, reject) {
      const tx = db.transaction(['FILE_DATA'], 'readwrite');
      const store = tx.objectStore('FILE_DATA');
      const now = new Date();
      // Ensure parent directories exist as S_IFDIR (0o040777 = 16895)
      const parts = fullPath.split('/').filter(Boolean);
      let cur = '';
      for (let i = 0; i < parts.length - 1; i++) {
        cur += '/' + parts[i];
        if (cur.startsWith('/home/web_user')) {
          store.put({ timestamp: now, mode: 16895 }, cur);
        }
      }
      // S_IFREG | 0o666 = 33206
      store.put({ timestamp: now, mode: 33206, contents: new Uint8Array(uint8Bytes) }, fullPath);
      tx.oncomplete = function () { db.close(); resolve(); };
      tx.onerror = function (e) { db.close(); reject(e.target.error); };
    });
  }

  async function scanProjectWasmFromIdb(projRoot) {
    const found = Object.create(null);
    if (!projRoot) return found;
    let db = null;
    try {
      db = await openIdb('/home/web_user');
      if (!db.objectStoreNames.contains('FILE_DATA')) {
        db.close();
        return found;
      }
      await new Promise(function (resolve) {
        const tx = db.transaction(['FILE_DATA'], 'readonly');
        const store = tx.objectStore('FILE_DATA');
        const req = store.openCursor();
        req.onsuccess = function (e) {
          const cursor = e.target.result;
          if (!cursor) {
            resolve();
            return;
          }
          const key = String(cursor.key || '');
          if (key.startsWith(projRoot + '/') && key.endsWith('.wasm')) {
            const base = key.split('/').pop();
            if (base && base !== 'libplugin.wasm' && cursor.value && cursor.value.contents) {
              found[base] = new Uint8Array(cursor.value.contents);
            }
          }
          cursor.continue();
        };
        req.onerror = function () { resolve(); };
      });
      db.close();
    } catch (_) {
      if (db) { try { db.close(); } catch (_) {} }
    }
    return found;
  }

  function syncFileToCompanionServer(projRoot, fullPath, bytes) {
    if (!window.__lapisCompanionEnabled || !projRoot || !fullPath.startsWith(projRoot + '/')) {
      return;
    }
    const relPath = fullPath.slice(projRoot.length + 1);
    fetch('/__lapis/sync-file?path=' + encodeURIComponent(relPath), {
      method: 'POST',
      headers: { 'Content-Type': 'application/octet-stream' },
      body: bytes,
    }).catch(function () {});
  }

  // Public API invoked from `#editor-iframe` (`libplugin.wasm` via `JavaScriptBridge`)
  window.__lapisWebCompiler = {
    isAvailable: function () {
      return true;
    },
    isBusy: function () {
      return activeBuild;
    },
    warmup: function () {
      // Spawn worker on-demand during startBuild so idle editor & #game-iframe
      // never share V8 WasmCodeManager / ArrayBuffer quota with an idle compiler.
      return true;
    },
    startBuild: function (payloadJson, filesMap) {
      if (activeBuild) return 2;
      eventQueue.length = 0;
      activeBuild = true;
      if (cancelView) Atomics.store(cancelView, 0, 0);
      let parsed = {};
      try { parsed = JSON.parse(payloadJson); } catch (_) {}
      activeProjectRoot = (parsed.project_dir || parsed.working_dir || '').replace(/\/+$/, '');
      activeOutputPath = parsed.output || parsed.output_wasm || parsed.output_obj || '';
      const w = ensureWorker();
      w.postMessage({
        cmd: 'build',
        requestJson: payloadJson,
        files: filesMap || {},
        cancelBuffer: cancelBuffer,
      });
      return 0;
    },
    pollEventsJson: function () {
      if (eventQueue.length === 0) return '[]';
      const batch = eventQueue.splice(0, eventQueue.length);
      return JSON.stringify(batch);
    },
    getLatestWasmBytes: function (baseName) {
      return window.__lapisDynamicWasmMap[baseName || 'game.wasm'] || null;
    },
    cancelBuild: function () {
      if (!activeBuild) return;
      if (cancelView) {
        Atomics.store(cancelView, 0, 1);
      }
      // If no SharedArrayBuffer (static host without COOP/COEP), hard-terminate and respawn clean worker!
      if (!cancelView && worker) {
        worker.terminate();
        worker = null;
        workerReady = false;
        activeBuild = false;
        pushEvent({
          type: 'diag',
          diagJson: JSON.stringify({
            severity: 'warning',
            file: '',
            line: 0,
            column: 0,
            message: 'Compilation cancelled by user.',
          }),
        });
        pushEvent({ type: 'done', exitCode: 130 });
        ensureWorker();
      }
    },
    syncFilesToCompanion: function (projRoot, filesObj) {
      if (!window.__lapisCompanionEnabled || !filesObj) return;
      for (const rel of Object.keys(filesObj)) {
        if (rel.startsWith('lib/') || rel.startsWith('addons/crystal_integration/')) continue;
        const content = filesObj[rel];
        const bytes = typeof content === 'string' ? new TextEncoder().encode(content) : content;
        fetch('/__lapis/sync-file?path=' + encodeURIComponent(rel), {
          method: 'POST',
          headers: { 'Content-Type': 'application/octet-stream' },
          body: bytes,
        }).catch(function () {});
      }
    },
  };

  // Prepares `gameConfig` right before `#game-iframe` starts on Play (`▶`)
  window.__lapisPrepareGameConfig = async function (gameConfig) {
    const args = Array.isArray(gameConfig.args) ? gameConfig.args : [];
    let projRoot = '';
    for (let i = 0; i < args.length; i++) {
      if (args[i] === '--path' && i + 1 < args.length) {
        projRoot = args[i + 1].replace(/\/+$/, '');
        break;
      }
    }
    const idbWasms = await scanProjectWasmFromIdb(projRoot);
    const memWasms = (projRoot && window.__lapisProjectWasmCache[projRoot]) || {};
    const mergedNames = new Set([...Object.keys(idbWasms), ...Object.keys(memWasms)]);
    const gdextList = Array.isArray(gameConfig.gdextensionLibs) ? gameConfig.gdextensionLibs.slice() : [];

    for (const baseName of mergedNames) {
      if (baseName === 'libplugin.wasm') continue;
      const bytes = memWasms[baseName] || idbWasms[baseName];
      if (bytes && bytes.byteLength > 0) {
        window.__lapisDynamicWasmMap[baseName] = bytes;
        if (!gdextList.includes(baseName)) {
          gdextList.push(baseName);
        }
      }
    }
    gameConfig.gdextensionLibs = gdextList;
    return gameConfig;
  };

  // Prepares `editorConfig` right before `#editor-iframe` boots a project (`--editor --path <root>`)
  // so `game.wasm` is pre-loaded into `#editor-iframe`'s LDSO before `callMain` opens any scenes!
  window.__lapisPrepareEditorConfig = async function (editorConfig) {
    window.__lapisBootEditorGameDylib = '';
    const args = Array.isArray(editorConfig.args) ? editorConfig.args : [];
    const isEditor = args.includes('--editor') || args.includes('-e');
    if (!isEditor) return editorConfig;

    let projRoot = '';
    for (let i = 0; i < args.length; i++) {
      if (args[i] === '--path' && i + 1 < args.length) {
        projRoot = args[i + 1].replace(/\/+$/, '');
        break;
      }
    }
    if (!projRoot) return editorConfig;

    const idbWasms = await scanProjectWasmFromIdb(projRoot);
    const memWasms = window.__lapisProjectWasmCache[projRoot] || {};
    const gameBytes = memWasms['game.wasm'] || idbWasms['game.wasm'];
    if (gameBytes && gameBytes.byteLength > 0) {
      const bootName = 'lapis_editor_game_' + (++editorGameDylibSeq) + '.wasm';
      window.__lapisDynamicWasmMap['game.wasm'] = gameBytes;
      window.__lapisDynamicWasmMap[bootName] = gameBytes;
      window.__lapisBootEditorGameDylib = bootName;
    }
    return editorConfig;
  };

  // Companion `--web-editor` auto-seed from `/__lapis/project.json` + `/__lapis/files`
  window.__lapisAutoSeedProjectIfPresent = async function () {
    const params = new URLSearchParams(window.location.search);
    const slug = params.get('project');
    if (!slug) return null;
    try {
      const resp = await fetch('/__lapis/project-manifest', { cache: 'no-store' });
      if (!resp.ok) return null;
      const manifest = await resp.json();
      window.__lapisCompanionEnabled = true;
      const projRoot = '/home/web_user/' + slug;
      const db = await openIdb('/home/web_user');
      const files = Array.isArray(manifest.files) ? manifest.files : [];
      const fetchedEntries = [];
      for (const rel of files) {
        const fResp = await fetch('/__lapis/project-file?path=' + encodeURIComponent(rel), { cache: 'no-store' });
        if (!fResp.ok) continue;
        const buf = new Uint8Array(await fResp.arrayBuffer());
        fetchedEntries.push({ fullPath: projRoot + '/' + rel, bytes: buf, rel: rel });
        if (rel.endsWith('.wasm') && !rel.endsWith('libplugin.wasm')) {
          const base = rel.split('/').pop();
          window.__lapisDynamicWasmMap[base] = buf;
          if (!window.__lapisProjectWasmCache[projRoot]) {
            window.__lapisProjectWasmCache[projRoot] = Object.create(null);
          }
          window.__lapisProjectWasmCache[projRoot][base] = buf;
        }
      }
      await new Promise(function (resolve, reject) {
        const tx = db.transaction(['FILE_DATA'], 'readwrite');
        const store = tx.objectStore('FILE_DATA');
        const now = new Date();
        store.put({ timestamp: now, mode: 16895 }, '/home/web_user');
        store.put({ timestamp: now, mode: 16895 }, projRoot);
        for (const item of fetchedEntries) {
          const parts = item.fullPath.split('/').filter(Boolean);
          let cur = '';
          for (let i = 0; i < parts.length - 1; i++) {
            cur += '/' + parts[i];
            if (cur.startsWith('/home/web_user')) {
              store.put({ timestamp: now, mode: 16895 }, cur);
            }
          }
          store.put({ timestamp: now, mode: 33206, contents: item.bytes }, item.fullPath);
        }
        tx.oncomplete = function () { db.close(); resolve(); };
        tx.onerror = function (e) { db.close(); reject(e.target.error); };
      });
      return projRoot;
    } catch (err) {
      console.warn('[LapisWebEditor] Companion project seed skipped:', err);
      return null;
    }
  };
})();
