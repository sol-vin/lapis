#!/usr/bin/env bash
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
CRYSTAL_REPO="${LAPIS_CRYSTAL_SRC_REPO:-$REPO_ROOT/../crystal}"
LLVM_SRC="${LAPIS_LLVM24_SRC:-$REPO_ROOT/../llvm-project}"
NDK_DIR="${ANDROID_NDK_HOME:-${ANDROID_NDK_ROOT:-}}"
ABIS="${LAPIS_ANDROID_ABIS:-arm64-v8a,x86_64}"
BUILD_COMPILER_SO="${LAPIS_BUILD_ANDROID_COMPILER_SO:-0}"

if [ -z "$NDK_DIR" ] || [ ! -d "$NDK_DIR" ]; then
  echo "Error: ANDROID_NDK_HOME is not set" >&2
  exit 1
fi

HOST_TAG="$(uname -s | tr '[:upper:]' '[:lower:]')-x86_64"
LLVM_PREBUILT="$NDK_DIR/toolchains/llvm/prebuilt/$HOST_TAG"
CLANG="$LLVM_PREBUILT/bin/clang"
CLANGXX="$LLVM_PREBUILT/bin/clang++"
LD_LLD="$LLVM_PREBUILT/bin/ld.lld"
CRYSTAL_BIN="$CRYSTAL_REPO/.build/crystal"

IFS=',' read -ra ABI_LIST <<< "$ABIS"
for ABI in "${ABI_LIST[@]}"; do
  case "$ABI" in
    arm64-v8a)
      API_TRIPLE="aarch64-linux-android29"
      ELF_EMUL="aarch64linux"
      ;;
    x86_64)
      API_TRIPLE="x86_64-linux-android29"
      ELF_EMUL="elf_x86_64"
      ;;
    *)
      echo "Unsupported ABI: $ABI" >&2
      exit 1
      ;;
  esac

  OUT_DIR="$REPO_ROOT/addons/crystal_integration/bin/android/$ABI"
  DEPS_DIR="$REPO_ROOT/rsrc/android/$ABI"
  SYSROOT="$DEPS_DIR/sysroot"
  WORK_DIR="$REPO_ROOT/.godot/android_editor_build/$ABI"
  mkdir -p "$OUT_DIR" "$WORK_DIR"

  "$CLANGXX" --target="$API_TRIPLE" -shared -fPIC -O3 -std=c++17 \
    -fvisibility=hidden -fvisibility-inlines-hidden -DNDEBUG \
    -I"$REPO_ROOT/rsrc" -I"$REPO_ROOT/src/bridge" \
    -Wl,-z,max-page-size=16384 -Wl,-z,common-page-size=16384 \
    -Wl,-z,relro -Wl,-z,now -Wl,-z,noexecstack -static-libstdc++ \
    "$REPO_ROOT/src/bridge/crystal_bridge.cpp" \
    -llog -ldl -lm -lc -o "$OUT_DIR/libcrystal_bridge.so"

  CRYSTAL_PATH="$REPO_ROOT/lib:$REPO_ROOT/src:$CRYSTAL_REPO/src" \
  "$CRYSTAL_BIN" build --cross-compile --target="$API_TRIPLE" --single-module --release \
    -Dandroid -Dandroid_gdextension -Deditor -Dno_debugger -Dno_crash_handler \
    -Dwithout_iconv -Dwithout_openssl -Dwithout_zlib \
    "$REPO_ROOT/src/editor/plugin.cr" -o "$WORK_DIR/plugin"

  "$LD_LLD" -m "$ELF_EMUL" -shared -Bsymbolic \
    -z max-page-size=16384 -z common-page-size=16384 \
    -z relro -z now -z noexecstack \
    "$SYSROOT/crtbegin_so.o" "$WORK_DIR/plugin.o" \
    "$DEPS_DIR/libgc.a" "$DEPS_DIR/libpcre2-8.a" \
    "$SYSROOT/libunwind.a" "$SYSROOT/libclang_rt.builtins.a" \
    -L"$SYSROOT" -llog -ldl -lm -lc \
    "$SYSROOT/crtend_so.o" -o "$OUT_DIR/libplugin.so"

  echo "[AndroidEditor] Built $OUT_DIR/libcrystal_bridge.so & libplugin.so"
done
