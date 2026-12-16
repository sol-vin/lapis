#!/usr/bin/env bash
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
WORK_DIR="${WASM_DEPS_WORK_DIR:-${HOME}/.cache/lapis/wasm-deps}"
BDWGC_REF="${BDWGC_REF:-v8.2.8}"
PCRE2_REF="${PCRE2_REF:-pcre2-10.44}"

OUT_NOTHREADS="${REPO_ROOT}/rsrc/web/nothreads"
OUT_THREADS="${REPO_ROOT}/rsrc/web/threads"
mkdir -p "${OUT_NOTHREADS}" "${OUT_THREADS}" "${WORK_DIR}/src" "${WORK_DIR}/build"

if ! command -v emcmake >/dev/null 2>&1; then
  echo "Error: emcmake not found in PATH. Activate emsdk first." >&2
  exit 1
fi

if [ ! -d "${WORK_DIR}/src/bdwgc" ]; then
  git clone --depth 1 --branch "${BDWGC_REF}" https://github.com/ivmai/bdwgc.git "${WORK_DIR}/src/bdwgc"
fi

if [ ! -d "${WORK_DIR}/src/pcre2" ]; then
  git clone --depth 1 --branch "${PCRE2_REF}" https://github.com/PCRE2Project/pcre2.git "${WORK_DIR}/src/pcre2"
fi

# 1. bdwgc (nothreads, -fPIC -fwasm-exceptions -DPLATFORM_GETMEM)
emcmake cmake -S "${WORK_DIR}/src/bdwgc" -B "${WORK_DIR}/build/bdwgc-nothreads" \
  -DCMAKE_BUILD_TYPE=Release \
  -DBUILD_SHARED_LIBS=OFF \
  -Denable_threads=OFF \
  -Denable_emscripten_asyncify=OFF \
  -Denable_mmap=OFF \
  -DCMAKE_POSITION_INDEPENDENT_CODE=ON \
  -DCMAKE_C_FLAGS="-fPIC -fwasm-exceptions -DPLATFORM_GETMEM -DALWAYS_SMALL_CLEAR_STACK -DNO_CLOCK"
cmake --build "${WORK_DIR}/build/bdwgc-nothreads" --target gc -j "$(nproc 2>/dev/null || echo 4)"
cp "${WORK_DIR}/build/bdwgc-nothreads/libgc.a" "${OUT_NOTHREADS}/libgc.a"

# 2. pcre2-8 (nothreads, -fPIC -fwasm-exceptions)
emcmake cmake -S "${WORK_DIR}/src/pcre2" -B "${WORK_DIR}/build/pcre2-nothreads" \
  -DCMAKE_BUILD_TYPE=Release \
  -DBUILD_SHARED_LIBS=OFF \
  -DPCRE2_BUILD_PCRE2_8=ON \
  -DPCRE2_BUILD_PCRE2_16=OFF \
  -DPCRE2_BUILD_PCRE2_32=OFF \
  -DPCRE2_BUILD_PCRE2GREP=OFF \
  -DPCRE2_BUILD_TESTS=OFF \
  -DPCRE2_SUPPORT_JIT=OFF \
  -DCMAKE_POSITION_INDEPENDENT_CODE=ON \
  -DCMAKE_C_FLAGS="-fPIC -fwasm-exceptions"
cmake --build "${WORK_DIR}/build/pcre2-nothreads" --target pcre2-8-static -j "$(nproc 2>/dev/null || echo 4)"
find "${WORK_DIR}/build/pcre2-nothreads" -name "libpcre2-8.a" -exec cp {} "${OUT_NOTHREADS}/libpcre2-8.a" \;

# 3. pcre2-8 (threads, -fPIC -fwasm-exceptions -pthread)
emcmake cmake -S "${WORK_DIR}/src/pcre2" -B "${WORK_DIR}/build/pcre2-threads" \
  -DCMAKE_BUILD_TYPE=Release \
  -DBUILD_SHARED_LIBS=OFF \
  -DPCRE2_BUILD_PCRE2_8=ON \
  -DPCRE2_BUILD_PCRE2_16=OFF \
  -DPCRE2_BUILD_PCRE2_32=OFF \
  -DPCRE2_BUILD_PCRE2GREP=OFF \
  -DPCRE2_BUILD_TESTS=OFF \
  -DPCRE2_SUPPORT_JIT=OFF \
  -DCMAKE_POSITION_INDEPENDENT_CODE=ON \
  -DCMAKE_C_FLAGS="-fPIC -fwasm-exceptions -pthread"
cmake --build "${WORK_DIR}/build/pcre2-threads" --target pcre2-8-static -j "$(nproc 2>/dev/null || echo 4)"
find "${WORK_DIR}/build/pcre2-threads" -name "libpcre2-8.a" -exec cp {} "${OUT_THREADS}/libpcre2-8.a" \;

# 4. zlib (-fPIC via embuilder)
embuilder build zlib --pic
EM_CACHE_DIR="$(em-config CACHE)"
cp "${EM_CACHE_DIR}/sysroot/lib/wasm32-emscripten/pic/libz.a" "${OUT_NOTHREADS}/libz.a"
cp "${EM_CACHE_DIR}/sysroot/lib/wasm32-emscripten/pic/libz.a" "${OUT_THREADS}/libz.a"

# 5. Precompiled static GDExtension bridge (crystal_bridge.o) & pthread TLS crtbegin-mt.o
if [ -f "${REPO_ROOT}/src/bridge/crystal_bridge.cpp" ]; then
  em++ -c "${REPO_ROOT}/src/bridge/crystal_bridge.cpp" -std=c++17 -O3 -fPIC -fvisibility=hidden -fvisibility-inlines-hidden -fwasm-exceptions -DLAPIS_STATIC_BRIDGE=1 -I"${REPO_ROOT}/rsrc" -I"${REPO_ROOT}/src/bridge" -o "${OUT_NOTHREADS}/crystal_bridge.o"
  em++ -c "${REPO_ROOT}/src/bridge/crystal_bridge.cpp" -std=c++17 -O3 -fPIC -pthread -fvisibility=hidden -fvisibility-inlines-hidden -fwasm-exceptions -DLAPIS_STATIC_BRIDGE=1 -I"${REPO_ROOT}/rsrc" -I"${REPO_ROOT}/src/bridge" -o "${OUT_THREADS}/crystal_bridge.o"
fi
if [ -f "${EM_CACHE_DIR}/sysroot/lib/wasm32-emscripten/pic/crtbegin-mt.o" ]; then
  cp "${EM_CACHE_DIR}/sysroot/lib/wasm32-emscripten/pic/crtbegin-mt.o" "${OUT_THREADS}/crtbegin-mt.o"
fi

ls -lh "${OUT_NOTHREADS}" "${OUT_THREADS}"
echo "=== WebAssembly Static Runtime Libraries Staged Successfully ==="
