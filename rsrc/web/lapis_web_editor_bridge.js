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
        if (rel.startsWith('lib/') || rel.startsWith('addons/crystal_integration/') ||
            rel.startsWith('.godot/') || rel.endsWith('.gdextension')) {
          continue;
        }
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

  function createSeedProgressOverlay(slug) {
    let overlay = document.getElementById('lapis-seed-overlay');
    if (overlay) overlay.remove();
    overlay = document.createElement('div');
    overlay.id = 'lapis-seed-overlay';
    overlay.style.cssText = [
      'position:fixed', 'inset:0', 'z-index:99999', 'display:flex',
      'align-items:center', 'justify-content:center',
      'background:radial-gradient(circle at 50% 35%, #1f2433 0%, #11131a 75%)',
      'font-family:system-ui,-apple-system,Segoe UI,Roboto,sans-serif', 'color:#eef2ff'
    ].join(';');

    const card = document.createElement('div');
    card.style.cssText = [
      'width:min(500px,88vw)', 'padding:28px 30px', 'border-radius:14px',
      'background:rgba(24,28,39,0.95)', 'border:1px solid rgba(139,92,246,0.38)',
      'box-shadow:0 24px 60px rgba(0,0,0,0.55)'
    ].join(';');

    const title = document.createElement('div');
    title.style.cssText = 'font-size:17px;font-weight:600;letter-spacing:0.2px;margin-bottom:6px;color:#f8fafc;';
    title.textContent = 'Opening ' + slug + ' in Godot Crystal Web Editor';

    const status = document.createElement('div');
    status.style.cssText = 'font-size:13px;color:#94a3b8;margin-bottom:16px;min-height:18px;';
    status.textContent = 'Checking local IndexedDB project cache...';

    const track = document.createElement('div');
    track.style.cssText = 'width:100%;height:8px;border-radius:999px;background:#0f172a;overflow:hidden;border:1px solid rgba(148,163,184,0.18);';

    const bar = document.createElement('div');
    bar.style.cssText = 'width:4%;height:100%;border-radius:999px;background:linear-gradient(90deg,#8b5cf6,#06b6d4);transition:width 120ms ease-out;';
    track.appendChild(bar);

    const detail = document.createElement('div');
    detail.style.cssText = 'display:flex;justify-content:space-between;font-size:12px;color:#64748b;margin-top:10px;font-variant-numeric:tabular-nums;';
    const leftSpan = document.createElement('span');
    leftSpan.textContent = 'Lapis Companion Sync';
    const rightSpan = document.createElement('span');
    rightSpan.textContent = '0%';
    detail.appendChild(leftSpan);
    detail.appendChild(rightSpan);

    card.appendChild(title);
    card.appendChild(status);
    card.appendChild(track);
    card.appendChild(detail);
    overlay.appendChild(card);
    if (document.body) {
      document.body.appendChild(overlay);
    } else {
      document.documentElement.appendChild(overlay);
    }

    return {
      update: function (msg, pct, leftTxt, rightTxt) {
        if (msg != null) status.textContent = msg;
        if (typeof pct === 'number') {
          const clamped = Math.max(2, Math.min(100, pct));
          bar.style.width = clamped.toFixed(1) + '%';
          rightSpan.textContent = rightTxt != null ? rightTxt : (Math.round(clamped) + '%');
        } else if (rightTxt != null) {
          rightSpan.textContent = rightTxt;
        }
        if (leftTxt != null) leftSpan.textContent = leftTxt;
      },
      remove: function () {
        if (overlay && overlay.parentNode) {
          overlay.parentNode.removeChild(overlay);
        }
      },
    };
  }

  function cacheWasmBuffer(projRoot, rel, buf) {
    if (!rel.endsWith('.wasm') || rel.endsWith('libplugin.wasm')) return;
    const base = rel.split('/').pop();
    if (!base) return;
    window.__lapisDynamicWasmMap[base] = buf;
    if (!window.__lapisProjectWasmCache[projRoot]) {
      window.__lapisProjectWasmCache[projRoot] = Object.create(null);
    }
    window.__lapisProjectWasmCache[projRoot][base] = buf;
  }

  async function inspectExistingSeedState(db, projRoot, manifestKey) {
    const existingKeys = new Set();
    const cachedWasms = Object.create(null);
    let prevManifest = Object.create(null);

    if (!db.objectStoreNames.contains('FILE_DATA')) {
      return { existingKeys: existingKeys, prevManifest: prevManifest, cachedWasms: cachedWasms };
    }

    await new Promise(function (resolve) {
      const tx = db.transaction(['FILE_DATA'], 'readonly');
      const store = tx.objectStore('FILE_DATA');
      const prefix = projRoot + '/';
      const range = (typeof IDBKeyRange !== 'undefined')
        ? IDBKeyRange.bound(prefix, prefix + '\uffff', false, false)
        : null;
      const req = range ? store.openCursor(range) : store.openCursor();
      req.onsuccess = function (e) {
        const cursor = e.target.result;
        if (!cursor) {
          resolve();
          return;
        }
        const key = String(cursor.key || '');
        if (key.startsWith(prefix)) {
          existingKeys.add(key);
          if (key === manifestKey && cursor.value && cursor.value.contents) {
            try {
              const txt = new TextDecoder('utf-8').decode(cursor.value.contents);
              const parsed = JSON.parse(txt);
              if (parsed && typeof parsed === 'object') prevManifest = parsed;
            } catch (_) {}
          } else if (key.endsWith('.wasm') && !key.endsWith('/libplugin.wasm') && cursor.value && cursor.value.contents) {
            cachedWasms[key.slice(prefix.length)] = new Uint8Array(cursor.value.contents);
          }
        }
        cursor.continue();
      };
      req.onerror = function () { resolve(); };
    });

    return { existingKeys: existingKeys, prevManifest: prevManifest, cachedWasms: cachedWasms };
  }

  async function flushIdbSeedBatch(db, projRoot, items, deleteFullPaths, manifestRecord) {
    return new Promise(function (resolve, reject) {
      const tx = db.transaction(['FILE_DATA'], 'readwrite');
      const store = tx.objectStore('FILE_DATA');
      const now = new Date();
      const ensuredDirs = new Set(['/home/web_user', projRoot]);
      store.put({ timestamp: now, mode: 16895 }, '/home/web_user');
      store.put({ timestamp: now, mode: 16895 }, projRoot);

      for (let idx = 0; idx < items.length; idx++) {
        const item = items[idx];
        const parts = item.fullPath.split('/').filter(Boolean);
        let cur = '';
        for (let i = 0; i < parts.length - 1; i++) {
          cur += '/' + parts[i];
          if (cur.startsWith('/home/web_user') && !ensuredDirs.has(cur)) {
            ensuredDirs.add(cur);
            store.put({ timestamp: now, mode: 16895 }, cur);
          }
        }
        store.put({ timestamp: now, mode: 33206, contents: item.bytes }, item.fullPath);
      }

      if (deleteFullPaths && deleteFullPaths.length > 0) {
        for (let d = 0; d < deleteFullPaths.length; d++) {
          store.delete(deleteFullPaths[d]);
        }
      }

      if (manifestRecord) {
        store.put({ timestamp: now, mode: 33206, contents: manifestRecord.bytes }, manifestRecord.fullPath);
      }

      tx.oncomplete = function () { resolve(); };
      tx.onerror = function (e) { reject(e.target.error); };
    });
  }

  // Companion `lapis editor web` / `--web-editor` differential auto-seed with 16x concurrency & progress UI
  window.__lapisAutoSeedProjectIfPresent = async function () {
    const params = new URLSearchParams(window.location.search);
    const slug = params.get('project');
    if (!slug) return null;

    const ui = createSeedProgressOverlay(slug);
    let db = null;
    try {
      const resp = await fetch('/__lapis/project-manifest', { cache: 'no-store' });
      if (!resp.ok) return null;
      const manifest = await resp.json();
      window.__lapisCompanionEnabled = true;

      const projRoot = '/home/web_user/' + slug;
      const manifestKey = projRoot + '/.lapis_seed_manifest.json';
      db = await openIdb('/home/web_user');

      const rawEntries = Array.isArray(manifest.entries) && manifest.entries.length > 0
        ? manifest.entries
        : (Array.isArray(manifest.files) ? manifest.files.map(function (p) { return { path: p, size: -1, mtime: -1 }; }) : []);

      const hasMeta = Array.isArray(manifest.entries) && manifest.entries.length > 0;
      const seedState = await inspectExistingSeedState(db, projRoot, manifestKey);
      const nextManifest = Object.create(null);
      const toFetch = [];
      let totalFetchBytes = 0;

      for (let i = 0; i < rawEntries.length; i++) {
        const entry = rawEntries[i];
        const rel = entry.path;
        if (!rel) continue;
        const sig = hasMeta ? (String(entry.size) + ':' + String(entry.mtime)) : '';
        if (hasMeta) nextManifest[rel] = sig;
        const fullPath = projRoot + '/' + rel;
        const unchanged = hasMeta &&
                          seedState.prevManifest[rel] === sig &&
                          seedState.existingKeys.has(fullPath);
        if (unchanged) {
          if (seedState.cachedWasms[rel]) {
            cacheWasmBuffer(projRoot, rel, seedState.cachedWasms[rel]);
          }
        } else {
          toFetch.push({ rel: rel, fullPath: fullPath, size: entry.size > 0 ? entry.size : 0 });
          if (entry.size > 0) totalFetchBytes += entry.size;
        }
      }

      const toDelete = [];
      const prevRels = Object.keys(seedState.prevManifest);
      for (let i = 0; i < prevRels.length; i++) {
        const oldRel = prevRels[i];
        if (!(oldRel in nextManifest)) {
          toDelete.push(projRoot + '/' + oldRel);
        }
      }

      if (toFetch.length === 0 && toDelete.length === 0) {
        ui.update('Project cache up to date — booting Godot 4.8 Web Editor...', 100, rawEntries.length + ' files cached', '100%');
        await flushIdbSeedBatch(db, projRoot, [], [], null);
        db.close();
        db = null;
        return projRoot;
      }

      const totalCount = toFetch.length;
      const totalMbStr = totalFetchBytes > 0 ? (totalFetchBytes / (1024 * 1024)).toFixed(1) + ' MB' : '';
      let completedCount = 0;
      let completedBytes = 0;
      let cursorIdx = 0;

      let pendingBatch = [];
      let pendingBatchBytes = 0;
      let flushChain = Promise.resolve();
      const BATCH_MAX_FILES = 150;
      const BATCH_MAX_BYTES = 16 * 1024 * 1024;

      function scheduleBatchFlush(itemsToWrite) {
        if (!itemsToWrite || itemsToWrite.length === 0) return flushChain;
        flushChain = flushChain.then(function () {
          return flushIdbSeedBatch(db, projRoot, itemsToWrite, [], null);
        });
        return flushChain;
      }

      const concurrency = Math.min(16, Math.max(1, totalCount));
      ui.update(
        'Syncing project files into Web Editor (0 / ' + totalCount + ')...',
        4,
        totalMbStr ? ('0.0 / ' + totalMbStr) : (rawEntries.length + ' project files'),
        '4%'
      );

      async function workerLoop() {
        while (true) {
          const myIdx = cursorIdx++;
          if (myIdx >= totalCount) break;
          const item = toFetch[myIdx];
          const fResp = await fetch('/__lapis/project-file?path=' + encodeURIComponent(item.rel), { cache: 'no-store' });
          if (!fResp.ok) {
            delete nextManifest[item.rel];
            completedCount++;
            continue;
          }
          const buf = new Uint8Array(await fResp.arrayBuffer());
          cacheWasmBuffer(projRoot, item.rel, buf);

          pendingBatch.push({ fullPath: item.fullPath, bytes: buf });
          pendingBatchBytes += buf.byteLength;
          if (pendingBatch.length >= BATCH_MAX_FILES || pendingBatchBytes >= BATCH_MAX_BYTES) {
            const chunk = pendingBatch;
            pendingBatch = [];
            pendingBatchBytes = 0;
            await scheduleBatchFlush(chunk);
          }

          completedCount++;
          completedBytes += buf.byteLength;
          const pct = 5 + (completedCount / Math.max(1, totalCount)) * 90;
          const mbDone = (completedBytes / (1024 * 1024)).toFixed(1);
          ui.update(
            'Syncing project files (' + completedCount + ' / ' + totalCount + ')...',
            pct,
            totalMbStr ? (mbDone + ' / ' + totalMbStr) : (mbDone + ' MB synced'),
            Math.round(pct) + '%'
          );
        }
      }

      const workers = [];
      for (let w = 0; w < concurrency; w++) {
        workers.push(workerLoop());
      }
      await Promise.all(workers);
      await flushChain;

      ui.update('Finalizing IndexedDB filesystem & booting Godot 4.8 Web Editor...', 98, 'Saving sync manifest', '98%');
      const manifestRecord = hasMeta
        ? { fullPath: manifestKey, bytes: new TextEncoder().encode(JSON.stringify(nextManifest)) }
        : null;
      await flushIdbSeedBatch(db, projRoot, pendingBatch, toDelete, manifestRecord);
      pendingBatch = [];

      db.close();
      db = null;
      ui.update('Launching Godot 4.8 Web Editor...', 100, rawEntries.length + ' files ready', '100%');
      return projRoot;
    } catch (err) {
      console.warn('[LapisWebEditor] Companion project seed skipped:', err);
      if (db) { try { db.close(); } catch (_) {} }
      return null;
    } finally {
      setTimeout(function () { ui.remove(); }, 250);
    }
  };
})();
