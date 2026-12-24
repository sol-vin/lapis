#!/usr/bin/env bash
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
DEFAULT_CRYSTAL_REPO="$REPO_ROOT/../crystal"
if [ ! -d "$DEFAULT_CRYSTAL_REPO/src" ] && [ -n "${CRYSTAL_WASM_PATH:-}" ] && [ -d "$CRYSTAL_WASM_PATH" ]; then
  DEFAULT_CRYSTAL_REPO="$(dirname "$CRYSTAL_WASM_PATH")"
fi
CRYSTAL_REPO="${LAPIS_CRYSTAL_SRC_REPO:-$DEFAULT_CRYSTAL_REPO}"
LLVM_SRC="${LAPIS_LLVM24_SRC:-$REPO_ROOT/.godot/llvm-24-src}"
if [ ! -d "$LLVM_SRC/llvm" ] && [ -d "$REPO_ROOT/../llvm-project/llvm" ]; then
  LLVM_SRC="$REPO_ROOT/../llvm-project"
fi
LLVM_EMSCRIPTEN_BUILD="${LAPIS_LLVM_EMSCRIPTEN_BUILD:-$REPO_ROOT/.godot/llvm-24-emscripten}"
HOST_TBLGEN_DIR="${LAPIS_HOST_TBLGEN_DIR:-$LLVM_SRC/build/bin}"
BUILD_COMPILER_WASM="${LAPIS_BUILD_WEB_COMPILER_WASM:-0}"
SKIP_PLUGIN_WASM="${LAPIS_SKIP_WEB_PLUGIN_WASM:-0}"
JOBS="${LAPIS_BUILD_JOBS:-$(nproc 2>/dev/null || echo 8)}"

if [ -n "${EMSDK:-}" ] && [ -f "$EMSDK/emsdk_env.sh" ]; then
  # shellcheck disable=SC1091
  source "$EMSDK/emsdk_env.sh" >/dev/null 2>&1 || true
fi

if ! command -v em++ >/dev/null 2>&1; then
  echo "Error: em++ not found on PATH (set EMSDK or activate emsdk first)" >&2
  exit 1
fi

CRYSTAL_BIN="${CRYSTAL_WASM_BIN:-$CRYSTAL_REPO/.build/crystal}"
if [ ! -x "$CRYSTAL_BIN" ]; then
  CRYSTAL_BIN="$(command -v crystal)"
fi

WASM_OPT="$(command -v wasm-opt || echo "${EMSDK:-}/upstream/bin/wasm-opt")"

OUT_WEB_BIN="$REPO_ROOT/addons/crystal_integration/bin/web"
OUT_WEB_KIT_DIR="$REPO_ROOT/addons/crystal_integration/rsrc/web"
OUT_SDK_DIR="$REPO_ROOT/addons/crystal_integration/rsrc/sdk"
WORK_DIR="$REPO_ROOT/.godot/web_editor_build"
mkdir -p "$OUT_WEB_BIN" "$OUT_WEB_KIT_DIR" "$OUT_SDK_DIR" "$WORK_DIR"

if [ ! -f "$REPO_ROOT/rsrc/web/nothreads/libgc.a" ]; then
  bash "$REPO_ROOT/scripts/build_wasm_deps.sh"
fi

# 1. Precompile static crystal_bridge.o & package web_link_kit.zip + lapis_sdk.zip
for FLAVOR in nothreads threads; do
  FLAVOR_DIR="$REPO_ROOT/rsrc/web/$FLAVOR"
  mkdir -p "$FLAVOR_DIR"
  EXTRA_FLAGS=()
  if [ "$FLAVOR" = "threads" ]; then
    EXTRA_FLAGS+=("-pthread")
  fi
  em++ -c "$REPO_ROOT/src/bridge/crystal_bridge.cpp" \
    -std=c++17 -O3 -fPIC \
    -fvisibility=hidden -fvisibility-inlines-hidden \
    -fwasm-exceptions -DLAPIS_STATIC_BRIDGE=1 \
    -I"$REPO_ROOT/rsrc" -I"$REPO_ROOT/src/bridge" \
    "${EXTRA_FLAGS[@]}" \
    -o "$FLAVOR_DIR/crystal_bridge.o"
done

KIT_STAGE="$WORK_DIR/web_link_kit_stage"
rm -rf "$KIT_STAGE"
mkdir -p "$KIT_STAGE/nothreads" "$KIT_STAGE/threads"
for f in crystal_bridge.o libgc.a libpcre2-8.a libz.a; do
  [ -f "$REPO_ROOT/rsrc/web/nothreads/$f" ] && cp -f "$REPO_ROOT/rsrc/web/nothreads/$f" "$KIT_STAGE/nothreads/$f"
done
for f in crystal_bridge.o libpcre2-8.a libz.a; do
  [ -f "$REPO_ROOT/rsrc/web/threads/$f" ] && cp -f "$REPO_ROOT/rsrc/web/threads/$f" "$KIT_STAGE/threads/$f"
done

python3 - "$KIT_STAGE" "$OUT_WEB_KIT_DIR/web_link_kit.zip" <<'PY'
import os, sys, zipfile
stage_dir, out_zip = sys.argv[1], sys.argv[2]
if os.path.exists(out_zip):
    os.remove(out_zip)
with zipfile.ZipFile(out_zip, "w", compression=zipfile.ZIP_DEFLATED, compresslevel=9) as zf:
    for root, _, files in os.walk(stage_dir):
        for fn in sorted(files):
            full = os.path.join(root, fn)
            rel = os.path.relpath(full, stage_dir).replace("\\", "/")
            zf.write(full, rel)
PY

CRYSTAL_PATH="$CRYSTAL_REPO/src" "$CRYSTAL_BIN" run "$REPO_ROOT/scripts/pack_lapis_sdk.cr" -- "$REPO_ROOT" "$OUT_SDK_DIR/lapis_sdk.zip"

# 2. Cross-compile Crystal Web Editor Plugin (`src/editor/plugin.cr` -> `libplugin.wasm`)
if [ "$SKIP_PLUGIN_WASM" != "1" ]; then
  echo "[WebEditorCompiler] Cross-compiling Crystal Editor Plugin -> libplugin.wasm (SIDE_MODULE=2)..."
  CRYSTAL_PATH="$REPO_ROOT/lib:$REPO_ROOT/src:$CRYSTAL_REPO/src" \
  "$CRYSTAL_BIN" build "$REPO_ROOT/src/editor/plugin.cr" \
    --cross-compile \
    --target wasm32-unknown-emscripten \
    --mattr=+mutable-globals,+bulk-memory,+sign-ext,+nontrapping-fptoint \
    --single-module \
    --release \
    -Dweb -Dweb_editor -Dwasm_side_module -Deditor -Dlibgodot_addon \
    -Dno_debugger -Dno_crash_handler -Dno_testing -Dno_wasm_fibers -Dno_thread_safety \
    -Dwithout_iconv -Dwithout_openssl -Dwithout_zlib \
    -o "$WORK_DIR/plugin"

  NO_THREADS_DIR="$REPO_ROOT/rsrc/web/nothreads"
  em++ -sSIDE_MODULE=2 --profiling-funcs -fwasm-exceptions -sWASM_LEGACY_EXCEPTIONS=1 -fvisibility=hidden -Wl,--gc-sections -Wl,-Bsymbolic \
    -sEXPORTED_FUNCTIONS=_crystal_library_init,_crystal_godot_init,_lapis_web_load_game_dylib \
    "$NO_THREADS_DIR/crystal_bridge.o" \
    "$WORK_DIR/plugin.o" \
    "$NO_THREADS_DIR/libgc.a" \
    "$NO_THREADS_DIR/libpcre2-8.a" \
    -o "$WORK_DIR/libplugin.raw.wasm"

  "$WASM_OPT" "$WORK_DIR/libplugin.raw.wasm" \
    --no-validation \
    --enable-exception-handling \
    --enable-bulk-memory \
    --enable-sign-ext \
    --enable-mutable-globals \
    --enable-nontrapping-float-to-int \
    --enable-reference-types \
    --enable-multivalue \
    --asyncify \
    --pass-arg=asyncify-ignore-imports \
    --pass-arg=asyncify-onlylist@*__crystal_wasm_fiber_swap* \
    --dce --remove-unused-brs --vacuum --remove-unused-module-elements \
    -O2 --strip-debug --strip-producers \
    -o "$OUT_WEB_BIN/libplugin.wasm"
fi

# 3. Cross-compile Embedded Crystal Compiler + LLD (`wasm-ld`) -> `lapis_compiler.js` + `lapis_compiler.wasm`
if [ "$BUILD_COMPILER_WASM" = "1" ]; then
  if [ ! -d "$LLVM_SRC/llvm/include" ] || [ ! -d "$LLVM_SRC/lld/include" ] || [ ! -d "$LLVM_SRC/libc" ]; then
    echo "[WebEditorCompiler] Sparse-cloning LLVM 24 (cmake + libc + libunwind + lld + llvm + third-party) into $LLVM_SRC..."
    rm -rf "$LLVM_SRC"
    git clone --depth 1 --filter=blob:none --sparse https://github.com/llvm/llvm-project.git "$LLVM_SRC"
    git -C "$LLVM_SRC" sparse-checkout set cmake libc libunwind lld llvm third-party
  fi

  if [ ! -f "$LLVM_EMSCRIPTEN_BUILD/lib/libLLVMCore.a" ] || [ ! -f "$LLVM_EMSCRIPTEN_BUILD/lib/liblldWasm.a" ]; then
    if [ ! -x "$HOST_TBLGEN_DIR/llvm-tblgen" ]; then
      echo "[WebEditorCompiler] Building host llvm-tblgen..."
      HOST_BUILD_DIR="$(dirname "$HOST_TBLGEN_DIR")"
      mkdir -p "$HOST_BUILD_DIR"
      HOST_CMAKE_COMPILERS=()
      if [ -x /usr/bin/gcc ] && [ -x /usr/bin/g++ ]; then
        HOST_CMAKE_COMPILERS=("-DCMAKE_C_COMPILER=/usr/bin/gcc" "-DCMAKE_CXX_COMPILER=/usr/bin/g++")
      fi
      cmake -G Ninja -S "$LLVM_SRC/llvm" -B "$HOST_BUILD_DIR" \
        "${HOST_CMAKE_COMPILERS[@]}" \
        -DCMAKE_BUILD_TYPE=Release \
        -DLLVM_TARGETS_TO_BUILD=WebAssembly \
        -DLLVM_INCLUDE_BENCHMARKS=OFF -DLLVM_INCLUDE_TESTS=OFF -DLLVM_INCLUDE_EXAMPLES=OFF
      cmake --build "$HOST_BUILD_DIR" --config Release --target llvm-tblgen llvm-min-tblgen -j "$JOBS"
    fi

    echo "[WebEditorCompiler] Cross-compiling LLVM 24 (WebAssembly) + lldWasm with Emscripten..."
    mkdir -p "$LLVM_EMSCRIPTEN_BUILD"
    emcmake cmake -G Ninja -S "$LLVM_SRC/llvm" -B "$LLVM_EMSCRIPTEN_BUILD" \
      -DCMAKE_BUILD_TYPE=Release \
      -DLLVM_ENABLE_PROJECTS=lld \
      -DLLVM_TARGETS_TO_BUILD=WebAssembly \
      -DLLVM_DEFAULT_TARGET_TRIPLE=wasm32-unknown-emscripten \
      -DLLVM_HOST_TRIPLE=wasm32-unknown-emscripten \
      -DLLVM_NATIVE_TOOL_DIR="$HOST_TBLGEN_DIR" \
      -DLLVM_TABLEGEN="$HOST_TBLGEN_DIR/llvm-tblgen" \
      -DLLVM_ENABLE_THREADS=OFF \
      -DLLVM_BUILD_TOOLS=OFF \
      -DLLD_BUILD_TOOLS=OFF \
      -DLLVM_ENABLE_BACKTRACES=OFF \
      -DLLVM_ENABLE_TERMINFO=OFF \
      -DLLVM_ENABLE_ZSTD=OFF \
      -DLLVM_ENABLE_ZLIB=OFF \
      -DLLVM_ENABLE_LIBXML2=OFF \
      -DLLVM_ENABLE_EH=OFF \
      -DLLVM_ENABLE_RTTI=OFF \
      -DLLVM_INCLUDE_BENCHMARKS=OFF \
      -DLLVM_INCLUDE_EXAMPLES=OFF \
      -DLLVM_INCLUDE_TESTS=OFF \
      -DLLVM_INCLUDE_DOCS=OFF \
      -DLLVM_INCLUDE_UTILS=OFF \
      -DLLVM_BUILD_UTILS=OFF \
      -DCMAKE_C_FLAGS="-Os -ffunction-sections -fdata-sections" \
      -DCMAKE_CXX_FLAGS="-Os -fno-rtti -ffunction-sections -fdata-sections"
    cmake --build "$LLVM_EMSCRIPTEN_BUILD" --config Release --target lldWasm lldCommon LLVMPasses LLVMOptDriver LLVMWebAssemblyCodeGen LLVMWebAssemblyAsmParser LLVMWebAssemblyDesc LLVMWebAssemblyDisassembler LLVMWebAssemblyInfo -j "$JOBS"
  fi

  if [ ! -f "$REPO_ROOT/src/compiler/stdlib_vfs_blob.c" ]; then
    CRYSTAL_PATH="$CRYSTAL_REPO/src" "$CRYSTAL_BIN" run "$REPO_ROOT/scripts/pack_stdlib_vfs.cr" -- \
      "$CRYSTAL_REPO/src" "$REPO_ROOT/rsrc/compiler/stdlib_vfs.zip" "$REPO_ROOT/src/compiler/stdlib_vfs_blob.c"
  fi

  emcc -Os -ffunction-sections -fdata-sections -c "$REPO_ROOT/src/compiler/stdlib_vfs_blob.c" -o "$WORK_DIR/stdlib_vfs_blob.o"
  em++ -Os -std=c++17 -fno-exceptions -fno-rtti -ffunction-sections -fdata-sections \
    -D__STDC_CONSTANT_MACROS -D__STDC_FORMAT_MACROS -D__STDC_LIMIT_MACROS \
    -I"$LLVM_SRC/llvm/include" -I"$LLVM_SRC/lld/include" \
    -I"$LLVM_EMSCRIPTEN_BUILD/include" -I"$LLVM_EMSCRIPTEN_BUILD/tools/lld/include" \
    -c "$REPO_ROOT/src/compiler/lld_bridge.cpp" -o "$WORK_DIR/lld_bridge.o"

  echo "[WebEditorCompiler] Emitting lapis_compiler_lib.o (wasm32-unknown-emscripten)..."
  COMPILER_CPATH="$CRYSTAL_REPO/src"
  if [ -d "$CRYSTAL_REPO/lib/markd" ] && [ -d "$CRYSTAL_REPO/lib/sanitize" ]; then
    COMPILER_CPATH="$CRYSTAL_REPO/lib:$COMPILER_CPATH"
  else
    COMPILER_DEPS_DIR="$WORK_DIR/compiler_deps"
    if [ ! -d "$COMPILER_DEPS_DIR/lib/markd" ] || [ ! -d "$COMPILER_DEPS_DIR/lib/sanitize" ]; then
      mkdir -p "$COMPILER_DEPS_DIR"
      cat > "$COMPILER_DEPS_DIR/shard.yml" <<'SHARD_EOF'
name: lapis_compiler_deps
version: 0.1.0
dependencies:
  markd:
    github: icyleaf/markd
    version: ~> 0.6.0
  sanitize:
    github: straight-shoota/sanitize
    commit: 75c141b619c77956e88f557149566cd28876398b
SHARD_EOF
      (cd "$COMPILER_DEPS_DIR" && shards install --skip-postinstall)
    fi
    COMPILER_CPATH="$COMPILER_DEPS_DIR/lib:$COMPILER_CPATH"
  fi
  CRYSTAL_HAS_WRAPPER=true \
  CRYSTAL_PATH="$COMPILER_CPATH" \
  CRYSTAL_CONFIG_TARGET="wasm32-unknown-emscripten" \
  LLVM_CONFIG="echo" \
  LLVM_VERSION="24.0.0git" \
  LLVM_TARGETS="WebAssembly" \
  LLVM_LDFLAGS=" " \
  "$CRYSTAL_BIN" build \
    --cross-compile \
    --target=wasm32-unknown-emscripten \
    --mattr=+mutable-globals,+bulk-memory,+sign-ext,+nontrapping-fptoint \
    --single-module --release --no-debug \
    -Dweb -Dwithout_mt -Dno_wasm_fibers -Dno_crash_handler \
    -Dstrict_multi_assign -Dpreview_overload_order -Di_know_what_im_doing \
    -Dwithout_interpreter -Dwithout_libxml2 -Dwithout_openssl -Dwithout_iconv \
    "$REPO_ROOT/src/compiler/lapis_compiler_lib.cr" -o "$WORK_DIR/lapis_compiler_lib"

  mapfile -t LLVM_ARCHIVES < <(find "$LLVM_EMSCRIPTEN_BUILD/lib" -maxdepth 1 \( -name 'libLLVM*.a' -o -name 'liblld*.a' \) \
    ! -name '*Windows*' ! -name '*LibDriver*' ! -name '*Dlltool*' \
    ! -name '*lldCOFF*' ! -name '*lldELF*' ! -name '*lldMachO*' ! -name '*lldMinGW*' \
    ! -name '*Exegesis*' ! -name '*ExecutionEngine*' ! -name '*Interpreter*' ! -name '*MCJIT*' ! -name '*Orc*' ! -name '*JITLink*' ! -name '*XRay*' | sort)

  NO_THREADS_DIR="$REPO_ROOT/rsrc/web/nothreads"
  em++ -Os --profiling-funcs -fwasm-exceptions -sWASM_LEGACY_EXCEPTIONS=1 \
    -sENVIRONMENT=worker,node \
    -sMODULARIZE=1 \
    -sEXPORT_NAME=LapisCompilerModule \
    -sINVOKE_RUN=0 \
    -sNO_EXIT_RUNTIME=1 \
    -sALLOW_MEMORY_GROWTH=1 \
    -sINITIAL_MEMORY=134217728 \
    -sMAXIMUM_MEMORY=2147483648 \
    -sSTACK_SIZE=16777216 \
    -sFILESYSTEM=1 \
    -sFORCE_FILESYSTEM=1 \
    -sERROR_ON_UNDEFINED_SYMBOLS=0 \
    -sBINARYEN_EXTRA_PASSES=--asyncify,--pass-arg=asyncify-ignore-imports,--pass-arg=asyncify-onlylist@__lapis_no_asyncify_fibers__,-O1,--strip-debug,--strip-producers \
    -sEXPORTED_FUNCTIONS=_lapis_compiler_wasm_init,_lapis_compiler_wasm_build,_lapis_compiler_lld,_lapis_compiler_version,_malloc,_free \
    -sEXPORTED_RUNTIME_METHODS=ccall,cwrap,FS,UTF8ToString,stringToUTF8,lengthBytesUTF8 \
    -Wl,--gc-sections \
    "$WORK_DIR/lapis_compiler_lib.o" \
    "$WORK_DIR/lld_bridge.o" \
    "$WORK_DIR/stdlib_vfs_blob.o" \
    "$NO_THREADS_DIR/libgc.a" \
    "$NO_THREADS_DIR/libpcre2-8.a" \
    "$NO_THREADS_DIR/libz.a" \
    "${LLVM_ARCHIVES[@]}" \
    -o "$OUT_WEB_BIN/lapis_compiler.js"

  "$WASM_OPT" "$OUT_WEB_BIN/lapis_compiler.wasm" \
    --no-validation \
    --enable-exception-handling \
    --enable-bulk-memory \
    --enable-sign-ext \
    --enable-mutable-globals \
    --enable-nontrapping-float-to-int \
    --enable-reference-types \
    --enable-multivalue \
    --strip-debug --strip-producers \
    -o "$OUT_WEB_BIN/lapis_compiler.wasm"
fi

echo "[WebEditorCompiler] Done!"
