#!/usr/bin/env bash
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
WORK_DIR="${WORK_DIR:-$HOME/.cache/lapis/android-deps-build}"
BDWGC_REF="${BDWGC_REF:-v8.2.8}"
PCRE2_REF="${PCRE2_REF:-pcre2-10.44}"

NDK_DIR="${ANDROID_NDK_HOME:-${ANDROID_NDK_ROOT:-}}"
if [ -z "$NDK_DIR" ] || [ ! -d "$NDK_DIR" ]; then
  for cand_root in "${ANDROID_HOME:-}/ndk" "$HOME/Android/Sdk/ndk" "$HOME/Library/Android/sdk/ndk" "/usr/local/lib/android/sdk/ndk"; do
    if [ -d "$cand_root" ]; then
      found="$(ls -1d "$cand_root"/* 2>/dev/null | sort -V | tail -n 1 || true)"
      if [ -n "$found" ] && [ -f "$found/build/cmake/android.toolchain.cmake" ]; then
        NDK_DIR="$found"
        break
      fi
    fi
  done
fi

if [ -z "$NDK_DIR" ] || [ ! -f "$NDK_DIR/build/cmake/android.toolchain.cmake" ]; then
  echo "Error: Android NDK not found. Set ANDROID_NDK_HOME or run 'lapis setup android'." >&2
  exit 1
fi

echo "[AndroidDeps] Using Android NDK: $NDK_DIR"
TOOLCHAIN_FILE="$NDK_DIR/build/cmake/android.toolchain.cmake"
HOST_PREBUILT="$(ls -1d "$NDK_DIR"/toolchains/llvm/prebuilt/* | head -n 1)"
CLANGXX="$HOST_PREBUILT/bin/clang++"
SYSROOT_LIB_ROOT="$HOST_PREBUILT/sysroot/usr/lib"

mkdir -p "$WORK_DIR/src" "$WORK_DIR/build"

if [ ! -d "$WORK_DIR/src/bdwgc" ]; then
  git clone --depth 1 --branch "$BDWGC_REF" https://github.com/ivmai/bdwgc.git "$WORK_DIR/src/bdwgc"
fi
if [ ! -d "$WORK_DIR/src/pcre2" ]; then
  git clone --depth 1 --branch "$PCRE2_REF" https://github.com/PCRE2Project/pcre2.git "$WORK_DIR/src/pcre2"
fi

build_abi() {
  local abi="$1"
  local triple="$2"
  local api_triple="$3"
  local clang_arch="$4"

  echo "=== Building Android ($abi / $api_triple) Runtime Libraries ==="
  local out_dir="$REPO_ROOT/rsrc/android/$abi"
  local out_sysroot="$out_dir/sysroot"
  mkdir -p "$out_dir" "$out_sysroot"

  local gc_build="$WORK_DIR/build/bdwgc-$abi"
  if [ ! -f "$gc_build/libgc.a" ]; then
    cmake -S "$WORK_DIR/src/bdwgc" -B "$gc_build" \
      -DCMAKE_TOOLCHAIN_FILE="$TOOLCHAIN_FILE" \
      -DANDROID_ABI="$abi" \
      -DANDROID_PLATFORM=android-29 \
      -DCMAKE_BUILD_TYPE=Release \
      -DBUILD_SHARED_LIBS=OFF \
      -Denable_threads=ON \
      -Denable_mmap=ON \
      -Denable_munmap=ON \
      -Denable_dynamic_loading=ON \
      -DCMAKE_POSITION_INDEPENDENT_CODE=ON \
      -DCMAKE_C_FLAGS="-fPIC -O3 -DGC_THREADS=1"
    cmake --build "$gc_build" --config Release --target gc -j 4
  fi
  cp -f "$gc_build/libgc.a" "$out_dir/libgc.a"

  local pcre_build="$WORK_DIR/build/pcre2-$abi"
  if ! find "$pcre_build" -name "libpcre2-8.a" 2>/dev/null | grep -q .; then
    cmake -S "$WORK_DIR/src/pcre2" -B "$pcre_build" \
      -DCMAKE_TOOLCHAIN_FILE="$TOOLCHAIN_FILE" \
      -DANDROID_ABI="$abi" \
      -DANDROID_PLATFORM=android-29 \
      -DCMAKE_BUILD_TYPE=Release \
      -DBUILD_SHARED_LIBS=OFF \
      -DPCRE2_BUILD_PCRE2_8=ON \
      -DPCRE2_BUILD_PCRE2_16=OFF \
      -DPCRE2_BUILD_PCRE2_32=OFF \
      -DPCRE2_BUILD_PCRE2GREP=OFF \
      -DPCRE2_BUILD_TESTS=OFF \
      -DPCRE2_SUPPORT_JIT=OFF \
      -DCMAKE_POSITION_INDEPENDENT_CODE=ON \
      -DCMAKE_C_FLAGS="-fPIC -O3"
    cmake --build "$pcre_build" --config Release --target pcre2-8-static -j 4
  fi
  cp -f "$(find "$pcre_build" -name "libpcre2-8.a" | head -n 1)" "$out_dir/libpcre2-8.a"

  "$CLANGXX" \
    --target="$api_triple" \
    -c "$REPO_ROOT/src/bridge/crystal_bridge.cpp" \
    -std=c++17 -O3 -fPIC \
    -fvisibility=hidden -fvisibility-inlines-hidden \
    -DLAPIS_STATIC_BRIDGE=1 -DLIBGODOT_RELEASE=1 -DNDEBUG \
    -I"$REPO_ROOT/rsrc" -I"$REPO_ROOT/src/bridge" \
    -o "$out_dir/crystal_bridge.o"

  local api_lib_dir="$SYSROOT_LIB_ROOT/$triple/29"
  for stub in libc.so libm.so libdl.so liblog.so libz.so crtbegin_so.o crtend_so.o; do
    cp -f "$api_lib_dir/$stub" "$out_sysroot/$stub"
  done

  local unwind_file
  unwind_file="$(find "$HOST_PREBUILT/lib/clang" "$SYSROOT_LIB_ROOT/$triple" -name "libunwind.a" 2>/dev/null | grep -E "/$clang_arch/|/$triple/" | head -n 1 || true)"
  [ -n "$unwind_file" ] && cp -f "$unwind_file" "$out_sysroot/libunwind.a"

  local builtins_file
  builtins_file="$(find "$HOST_PREBUILT/lib/clang" -name "libclang_rt.builtins-$clang_arch-android.a" 2>/dev/null | head -n 1 || true)"
  [ -n "$builtins_file" ] && cp -f "$builtins_file" "$out_sysroot/libclang_rt.builtins.a"

  for cxx_lib in libc++_static.a libc++abi.a; do
    [ -f "$SYSROOT_LIB_ROOT/$triple/$cxx_lib" ] && cp -f "$SYSROOT_LIB_ROOT/$triple/$cxx_lib" "$out_sysroot/$cxx_lib"
  done
}

build_abi "arm64-v8a" "aarch64-linux-android" "aarch64-linux-android29" "aarch64"
build_abi "x86_64"    "x86_64-linux-android"  "x86_64-linux-android29"  "x86_64"

echo "=== Android Static Runtime Libraries & Bionic Link Stubs Staged Successfully ==="
