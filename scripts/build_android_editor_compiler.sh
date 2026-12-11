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
    -Dwithout_openssl \
    "$REPO_ROOT/src/editor/plugin.cr" -o "$WORK_DIR/plugin"

  "$LD_LLD" -m "$ELF_EMUL" -shared -Bsymbolic \
    --eh-frame-hdr --build-id=sha1 \
    -z max-page-size=16384 -z common-page-size=16384 \
    -z relro -z now -z noexecstack \
    "$SYSROOT/crtbegin_so.o" "$WORK_DIR/plugin.o" \
    "$DEPS_DIR/libgc.a" "$DEPS_DIR/libpcre2-8.a" \
    "$SYSROOT/libunwind.a" "$SYSROOT/libclang_rt.builtins.a" \
    -L"$SYSROOT" -lz -llog -ldl -lm -lc \
    "$SYSROOT/crtend_so.o" -o "$OUT_DIR/libplugin.so"

  if [ "$BUILD_COMPILER_SO" = "1" ]; then
    LLVM_ANDROID_BUILD="${LAPIS_LLVM_ANDROID_BUILD_ROOT:-$REPO_ROOT/.godot/llvm-24-android}-$ABI"
    HOST_TBLGEN_DIR="${LAPIS_HOST_TBLGEN_DIR:-$LLVM_SRC/build/bin}"
    if [ ! -f "$LLVM_ANDROID_BUILD/lib/libLLVMCore.a" ] || [ ! -f "$LLVM_ANDROID_BUILD/lib/liblldELF.a" ]; then
      mkdir -p "$LLVM_ANDROID_BUILD"
      cmake -G Ninja -S "$LLVM_SRC/llvm" -B "$LLVM_ANDROID_BUILD" \
        -DCMAKE_TOOLCHAIN_FILE="$NDK_DIR/build/cmake/android.toolchain.cmake" \
        -DANDROID_ABI="$ABI" \
        -DANDROID_PLATFORM=android-29 \
        -DCMAKE_BUILD_TYPE=Release \
        -DLLVM_ENABLE_PROJECTS=lld \
        -DLLVM_TARGETS_TO_BUILD="AArch64;X86;WebAssembly" \
        -DLLVM_DEFAULT_TARGET_TRIPLE="$API_TRIPLE" \
        -DLLVM_HOST_TRIPLE="$API_TRIPLE" \
        -DLLVM_NATIVE_TOOL_DIR="$HOST_TBLGEN_DIR" \
        -DLLVM_TABLEGEN="$HOST_TBLGEN_DIR/llvm-tblgen" \
        -DLLVM_BUILD_TOOLS=OFF \
        -DLLD_BUILD_TOOLS=OFF \
        -DLLVM_ENABLE_BACKTRACES=OFF \
        -DLLVM_ENABLE_TERMINFO=OFF \
        -DLLVM_ENABLE_ZSTD=OFF \
        -DLLVM_ENABLE_ZLIB=ON \
        -DLLVM_ENABLE_LIBXML2=OFF \
        -DLLVM_ENABLE_EH=OFF \
        -DLLVM_ENABLE_RTTI=OFF \
        -DLLVM_INCLUDE_BENCHMARKS=OFF \
        -DLLVM_INCLUDE_EXAMPLES=OFF \
        -DLLVM_INCLUDE_TESTS=OFF \
        -DLLVM_INCLUDE_DOCS=OFF \
        -DCMAKE_POSITION_INDEPENDENT_CODE=ON \
        -DCMAKE_C_FLAGS="-fPIC -ffunction-sections -fdata-sections -Os" \
        -DCMAKE_CXX_FLAGS="-fPIC -ffunction-sections -fdata-sections -Os"
      cmake --build "$LLVM_ANDROID_BUILD" --config Release -j "$(nproc 2>/dev/null || echo 8)"
    fi

    if [ ! -f "$REPO_ROOT/src/compiler/stdlib_vfs_blob.c" ]; then
      "$CRYSTAL_BIN" run "$REPO_ROOT/scripts/pack_stdlib_vfs.cr" -- "$CRYSTAL_REPO/src" "$REPO_ROOT/rsrc/compiler/stdlib_vfs.zip" "$REPO_ROOT/src/compiler/stdlib_vfs_blob.c"
    fi

    "$CLANG" --target="$API_TRIPLE" -Os -fPIC -ffunction-sections -fdata-sections -c "$REPO_ROOT/src/compiler/stdlib_vfs_blob.c" -o "$WORK_DIR/stdlib_vfs_blob.o"
    "$CLANGXX" --target="$API_TRIPLE" -Os -fPIC -ffunction-sections -fdata-sections -std=c++17 -fno-exceptions -fno-rtti \
      -D__STDC_CONSTANT_MACROS -D__STDC_FORMAT_MACROS -D__STDC_LIMIT_MACROS \
      -I"$LLVM_SRC/llvm/include" -I"$LLVM_SRC/lld/include" \
      -I"$LLVM_ANDROID_BUILD/include" -I"$LLVM_ANDROID_BUILD/tools/lld/include" \
      -c "$REPO_ROOT/src/compiler/lld_bridge.cpp" -o "$WORK_DIR/lld_bridge.o"

    CRYSTAL_HAS_WRAPPER=true \
    CRYSTAL_PATH="$CRYSTAL_REPO/lib:$CRYSTAL_REPO/src" \
    CRYSTAL_CONFIG_TARGET="$API_TRIPLE" \
    LLVM_VERSION="24.0.0git" \
    LLVM_TARGETS="X86 AArch64 WebAssembly" \
    "$CRYSTAL_BIN" build --cross-compile --target="$API_TRIPLE" --single-module --release --no-debug \
      -Dandroid -Dandroid_gdextension -Dwithout_mt \
      -Dstrict_multi_assign -Dpreview_overload_order -Di_know_what_im_doing \
      -Dwithout_interpreter -Dwithout_libxml2 -Dwithout_openssl \
      "$REPO_ROOT/src/compiler/lapis_compiler_lib.cr" -o "$WORK_DIR/lapis_compiler_lib"

    cat > "$WORK_DIR/exports.map" <<'EOF'
{
  global:
    lapis_compiler_version;
    lapis_compiler_init;
    lapis_compiler_build;
    lapis_compiler_cancel;
    lapis_compiler_start_build;
    lapis_compiler_poll;
    lapis_compiler_lld;
  local:
    *;
};
EOF

    mapfile -t LLVM_ARCHIVES < <(find "$LLVM_ANDROID_BUILD/lib" -maxdepth 1 \( -name 'libLLVM*.a' -o -name 'liblld*.a' \) ! -name '*Windows*' ! -name '*LibDriver*' ! -name '*Dlltool*' | sort)
    "$CLANGXX" --target="$API_TRIPLE" -shared -fPIC -fuse-ld=lld \
      -Wl,-Bsymbolic -Wl,--version-script="$WORK_DIR/exports.map" -Wl,--exclude-libs,ALL \
      -Wl,--gc-sections -Wl,--icf=all -Wl,-s -Wl,--no-undefined \
      -Wl,-z,max-page-size=16384 -Wl,-z,common-page-size=16384 \
      -Wl,-z,relro -Wl,-z,now -Wl,-z,noexecstack -static-libstdc++ \
      "$WORK_DIR/lapis_compiler_lib.o" "$WORK_DIR/lld_bridge.o" "$WORK_DIR/stdlib_vfs_blob.o" \
      -Wl,--start-group "${LLVM_ARCHIVES[@]}" -Wl,--end-group \
      "$DEPS_DIR/libgc.a" "$DEPS_DIR/libpcre2-8.a" \
      -lz -llog -ldl -lm -lc -o "$OUT_DIR/liblapis_compiler.so"
  fi

  echo "[AndroidEditor] Built $OUT_DIR/libcrystal_bridge.so & libplugin.so"
done

"$CRYSTAL_BIN" run "$REPO_ROOT/scripts/pack_lapis_sdk.cr" -- "$REPO_ROOT" "$REPO_ROOT/addons/crystal_integration/rsrc/sdk/lapis_sdk.zip"
mkdir -p "$REPO_ROOT/addons/crystal_integration/rsrc/android"
cp -Rf "$REPO_ROOT/rsrc/android/"* "$REPO_ROOT/addons/crystal_integration/rsrc/android/"
