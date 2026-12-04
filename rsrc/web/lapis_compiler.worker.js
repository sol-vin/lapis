// =============================================================================
// Lapis In-Browser Crystal + LLVM 24 + wasm-ld Dedicated Web Worker
// =============================================================================
// Runs `lapis_compiler.js` + `lapis_compiler.wasm` inside an isolated 4 GB
// linear-memory Web Worker with real BoehmGC (`rsrc/web/nothreads/libgc.a`).
// Unpacks `lapis_sdk.zip` and `web_link_kit.zip` once into Emscripten MEMFS on
// first boot, then compiles modified `.cr` files -> `.o` -> `SIDE_MODULE=2`
// `.wasm` completely client-side while streaming 60 FPS progress & JSON
// diagnostics back to `godot.editor.html` / `CompileProgressDialog`.
// =============================================================================
'use strict';

let compilerModule = null;
let initPromise = null;
let cancelView = null;

// Minimal pure-JS PKZIP (STORE + DEFLATE via DecompressionStream) extractor
// for staging `lapis_sdk.zip` and `web_link_kit.zip` into Worker MEMFS.
async function extractZipToMemFS(FS, zipBytes, destRoot) {
  const view = new DataView(zipBytes.buffer, zipBytes.byteOffset, zipBytes.byteLength);
  let eocdPos = -1;
  for (let i = zipBytes.byteLength - 22; i >= Math.max(0, zipBytes.byteLength - 65558); i--) {
    if (view.getUint32(i, true) === 0x06054b50) {
      eocdPos = i;
      break;
    }
  }
  if (eocdPos < 0) throw new Error('Invalid ZIP archive (missing EOCD)');
  const cdCount = view.getUint16(eocdPos + 10, true);
  let cdPos = view.getUint32(eocdPos + 16, true);
  const decoder = new TextDecoder('utf-8');

  function mkdirp(dirPath) {
    const parts = dirPath.split('/').filter(Boolean);
    let cur = '';
    for (const p of parts) {
      cur += '/' + p;
      try { FS.mkdir(cur); } catch (_) {}
    }
  }
  mkdirp(destRoot);

  for (let idx = 0; idx < cdCount; idx++) {
    if (view.getUint32(cdPos, true) !== 0x02014b50) break;
    const method = view.getUint16(cdPos + 10, true);
    const compSize = view.getUint32(cdPos + 20, true);
    const nameLen = view.getUint16(cdPos + 28, true);
    const extraLen = view.getUint16(cdPos + 30, true);
    const commentLen = view.getUint16(cdPos + 32, true);
    const lfhOffset = view.getUint32(cdPos + 42, true);
    const rawName = decoder.decode(zipBytes.subarray(cdPos + 46, cdPos + 46 + nameLen)).replace(/\\/g, '/');
    cdPos += 46 + nameLen + extraLen + commentLen;

    if (!rawName || rawName.includes('..')) continue;
    const fullDest = destRoot.replace(/\/+$/, '') + '/' + rawName.replace(/^\/+/, '');
    if (rawName.endsWith('/')) {
      mkdirp(fullDest);
      continue;
    }
    const lfhNameLen = view.getUint16(lfhOffset + 26, true);
    const lfhExtraLen = view.getUint16(lfhOffset + 28, true);
    const dataStart = lfhOffset + 30 + lfhNameLen + lfhExtraLen;
    const compSlice = zipBytes.subarray(dataStart, dataStart + compSize);

    let fileBytes = null;
    if (method === 0) {
      fileBytes = compSlice;
    } else if (method === 8) {
      const ds = new DecompressionStream('deflate-raw');
      const writer = ds.writable.getWriter();
      writer.write(compSlice);
      writer.close();
      const ab = await new Response(ds.readable).arrayBuffer();
      fileBytes = new Uint8Array(ab);
    } else {
      throw new Error('Unsupported ZIP compression method ' + method + ' in ' + rawName);
    }

    const slashIdx = fullDest.lastIndexOf('/');
    if (slashIdx > 0) mkdirp(fullDest.slice(0, slashIdx));
    FS.writeFile(fullDest, fileBytes);
  }
}

function mkdirpSync(FS, dirPath) {
  const parts = dirPath.split('/').filter(Boolean);
  let cur = '';
  for (const p of parts) {
    cur += '/' + p;
    try { FS.mkdir(cur); } catch (_) {}
  }
}

async function ensureInitialized() {
  if (initPromise) return initPromise;
  initPromise = (async function () {
    self.__lapisWorkerCheckCancel = function () {
      return cancelView ? Atomics.load(cancelView, 0) : 0;
    };
    self.__lapisWorkerOnProgress = function (stageIdx, totalStages, stageName, elapsedMs, heapMb) {
      self.postMessage({
        type: 'progress',
        stageIdx: stageIdx,
        totalStages: totalStages,
        stageName: stageName,
        elapsedMs: elapsedMs,
        heapMb: heapMb,
      });
    };
    self.__lapisWorkerOnDiag = function (diagJson) {
      self.postMessage({
        type: 'diag',
        diagJson: diagJson,
      });
    };

    importScripts('lapis_compiler.js');
    compilerModule = await self.LapisCompilerModule({
      print: function (txt) { console.log('[LapisCompilerWorker]', txt); },
      printErr: function (txt) { console.warn('[LapisCompilerWorker]', txt); },
    });

    const FS = compilerModule.FS;
    mkdirpSync(FS, '/lapis_sdk');
    mkdirpSync(FS, '/web_link_kit');
    mkdirpSync(FS, '/cache');
    mkdirpSync(FS, '/work');

    const [sdkResp, kitResp] = await Promise.all([
      fetch('lapis_sdk.zip'),
      fetch('web_link_kit.zip'),
    ]);
    if (!sdkResp.ok) throw new Error('Failed to fetch lapis_sdk.zip (' + sdkResp.status + ')');
    if (!kitResp.ok) throw new Error('Failed to fetch web_link_kit.zip (' + kitResp.status + ')');

    const [sdkBuf, kitBuf] = await Promise.all([sdkResp.arrayBuffer(), kitResp.arrayBuffer()]);
    await extractZipToMemFS(FS, new Uint8Array(sdkBuf), '/lapis_sdk');
    await extractZipToMemFS(FS, new Uint8Array(kitBuf), '/web_link_kit');
    // Support both standalone `require "lapis"` and monorepo `examples/*` relative `require "../../../src/lapis"`
    try { FS.symlink('/lapis_sdk/lapis/src', '/src'); } catch (_) {}
    try { mkdirpSync(FS, '/home'); FS.symlink('/lapis_sdk/lapis/src', '/home/src'); } catch (_) {}

    const rc = compilerModule.ccall('lapis_compiler_wasm_init', 'number', ['string'], ['/cache']);
    if (rc !== 0) {
      throw new Error('lapis_compiler_wasm_init failed with exit code ' + rc);
    }
    self.postMessage({ type: 'ready' });
    return compilerModule;
  })();
  return initPromise;
}

self.onmessage = async function (e) {
  const data = e.data || {};
  if (data.cancelBuffer) {
    try { cancelView = new Int32Array(data.cancelBuffer); } catch (_) {}
  }
  if (data.cmd === 'init') {
    try {
      await ensureInitialized();
    } catch (err) {
      self.postMessage({
        type: 'diag',
        diagJson: JSON.stringify({
          severity: 'error',
          file: '',
          line: 0,
          column: 0,
          message: 'Compiler Worker init failed: ' + (err && err.message ? err.message : String(err)),
        }),
      });
    }
    return;
  }

  if (data.cmd === 'build') {
    try {
      const mod = await ensureInitialized();
      const FS = mod.FS;
      const req = JSON.parse(data.requestJson || '{}');
      const projDir = req.working_dir || req.project_dir || '/work/project';
      mkdirpSync(FS, projDir);

      // Sync project source files passed from `#editor-iframe` into Worker MEMFS
      const files = data.files || {};
      const encoder = new TextEncoder();
      for (const relPath of Object.keys(files)) {
        const cleanRel = relPath.replace(/\\/g, '/').replace(/^\/+/, '');
        if (!cleanRel || cleanRel.includes('..')) continue;
        const fullPath = projDir.replace(/\/+$/, '') + '/' + cleanRel;
        const slash = fullPath.lastIndexOf('/');
        if (slash > 0) mkdirpSync(FS, fullPath.slice(0, slash));
        const val = files[relPath];
        if (typeof val === 'string') {
          FS.writeFile(fullPath, encoder.encode(val));
        } else if (val) {
          FS.writeFile(fullPath, new Uint8Array(val));
        }
      }

      const workerOutWasm = '/work/out_module.wasm';
      try { FS.unlink(workerOutWasm); } catch (_) {}

      // Augment CRYSTAL_PATH with project `lib` / `addons` / `src` and extracted `/lapis_sdk`
      const cpaths = Array.isArray(req.crystal_paths) ? req.crystal_paths.slice() : [];
      for (const p of [projDir + '/lib', projDir + '/addons', projDir + '/src', '/lapis_sdk', '/lapis_sdk/lapis/src']) {
        if (!cpaths.includes(p)) cpaths.push(p);
      }

      const defaultFlags = [
        'web', 'wasm_side_module', 'no_editor', 'no_debugger', 'no_crash_handler',
        'no_testing', 'no_doc', 'without_iconv', 'without_openssl', 'without_zlib',
        'no_thread_safety', 'no_wasm_fibers'
      ];
      const mergedFlags = Array.isArray(req.flags) ? req.flags.slice() : [];
      for (const df of defaultFlags) {
        if (!mergedFlags.includes(df)) mergedFlags.push(df);
      }

      const rawEntry = req.entry || 'src/main.cr';
      const resolvedEntry = rawEntry.startsWith('/') ? rawEntry : (projDir.replace(/\/+$/, '') + '/' + rawEntry);

      const workerReq = Object.assign({}, req, {
        entry: resolvedEntry,
        working_dir: projDir,
        crystal_paths: cpaths,
        cache_dir: '/cache',
        target_triple: 'wasm32-unknown-emscripten',
        mattr: req.mattr || '+mutable-globals,+bulk-memory,+sign-ext,+nontrapping-fptoint',
        flags: mergedFlags,
        output: workerOutWasm,
        release: false,
        debug: false,
        single_module: true,
        wasm_side_module: true,
        web_link_kit_dir: '/web_link_kit/' + (req.threads ? 'threads' : 'nothreads'),
      });

      const exitCode = mod.ccall(
        'lapis_compiler_wasm_build',
        'number',
        ['string'],
        [JSON.stringify(workerReq)]
      );

      if (exitCode === 0) {
        const outBytes = FS.readFile(workerOutWasm);
        const copy = outBytes.slice().buffer;
        self.postMessage(
          {
            type: 'done',
            exitCode: 0,
            outputPath: req.output || req.output_wasm || (projDir + '/addons/crystal_integration/bin/web/game.wasm'),
            wasmBytes: copy,
          },
          [copy]
        );
      } else {
        self.postMessage({ type: 'done', exitCode: exitCode });
      }
    } catch (err) {
      self.postMessage({
        type: 'diag',
        diagJson: JSON.stringify({
          severity: 'error',
          file: '',
          line: 0,
          column: 0,
          message: 'In-browser build exception: ' + (err && err.message ? err.message : String(err)),
        }),
      });
      self.postMessage({ type: 'done', exitCode: 1 });
    }
  }
};
