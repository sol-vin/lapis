#!/usr/bin/env bash
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
CRYSTAL_REPO="${LAPIS_CRYSTAL_SRC_REPO:-$REPO_ROOT/../crystal}"
BUILD_DIR="$REPO_ROOT/.godot/lapis_compiler_build"

UNAME_S="$(uname -s)"
if [ "$UNAME_S" = "Darwin" ]; then
  EXT=".dylib"
  if [ -z "${LLVM_CONFIG:-}" ] && command -v brew >/dev/null 2>&1; then
    BREW_LLVM="$(brew --prefix llvm 2>/dev/null || true)"
    if [ -n "$BREW_LLVM" ] && [ -x "$BREW_LLVM/bin/llvm-config" ]; then
      LLVM_CONFIG="$BREW_LLVM/bin/llvm-config"
    fi
  fi
else
  EXT=".so"
fi

LLVM_CONFIG_BIN="${LLVM_CONFIG:-llvm-config-24}"
if ! command -v "$LLVM_CONFIG_BIN" >/dev/null 2>&1 && [ ! -x "$LLVM_CONFIG_BIN" ]; then
  for cand in llvm-config-24 llvm-config-23 llvm-config-22 llvm-config-21 llvm-config-20 llvm-config; do
    if command -v "$cand" >/dev/null 2>&1; then
      LLVM_CONFIG_BIN="$cand"
      break
    fi
  done
fi

CRYSTAL_BIN="${CRYSTAL_COMPILER_BIN:-}"
if [ -z "$CRYSTAL_BIN" ]; then
  if [ -x "$CRYSTAL_REPO/.build/crystal" ]; then
    CRYSTAL_BIN="$CRYSTAL_REPO/.build/crystal"
  elif command -v crystal >/dev/null 2>&1; then
    CRYSTAL_BIN="$(command -v crystal)"
  else
    echo "ERROR: No bootstrap crystal compiler found" >&2
    exit 1
  fi
fi

OUT_LIB="$REPO_ROOT/addons/crystal_integration/bin/liblapis_compiler${EXT}"
mkdir -p "$BUILD_DIR" "$(dirname "$OUT_LIB")" "$REPO_ROOT/bin"

if [ ! -f "$REPO_ROOT/src/compiler/stdlib_vfs_blob.c" ] || [ "${LAPIS_FORCE_VFS:-0}" = "1" ] || [ "$REPO_ROOT/rsrc/compiler/stdlib_vfs.zip" -nt "$REPO_ROOT/src/compiler/stdlib_vfs_blob.c" ]; then
  "$CRYSTAL_BIN" run "$REPO_ROOT/scripts/pack_stdlib_vfs.cr" -- "$CRYSTAL_REPO/src" "$REPO_ROOT/rsrc/compiler/stdlib_vfs.zip" "$REPO_ROOT/src/compiler/stdlib_vfs_blob.c"
fi

LLVM_CXXFLAGS="$("$LLVM_CONFIG_BIN" --cxxflags)"
LLVM_LIBDIR="$("$LLVM_CONFIG_BIN" --libdir)"
LLVM_INCDIR="$("$LLVM_CONFIG_BIN" --includedir)"

EXTRA_CXX_INC="-I$LLVM_INCDIR"
EXTRA_LIB_DIRS="-L$LLVM_LIBDIR"
if [ "$UNAME_S" = "Darwin" ] && command -v brew >/dev/null 2>&1; then
  BREW_LLD="$(brew --prefix lld 2>/dev/null || true)"
  if [ -n "$BREW_LLD" ] && [ -d "$BREW_LLD/include" ]; then
    EXTRA_CXX_INC="$EXTRA_CXX_INC -I$BREW_LLD/include"
    EXTRA_LIB_DIRS="$EXTRA_LIB_DIRS -L$BREW_LLD/lib"
  fi
  for pkg in bdw-gc pcre2 zstd; do
    PFX="$(brew --prefix "$pkg" 2>/dev/null || true)"
    if [ -n "$PFX" ] && [ -d "$PFX/lib" ]; then
      EXTRA_LIB_DIRS="$EXTRA_LIB_DIRS -L$PFX/lib"
    fi
  done
fi

echo "[LapisCompiler] Compiling C/C++ stdlib VFS & in-process LLD shims..."
cc -O2 -fPIC -c "$REPO_ROOT/src/compiler/stdlib_vfs_blob.c" -o "$BUILD_DIR/stdlib_vfs_blob.o"
c++ -O2 -fPIC -std=c++17 -fno-exceptions -fno-rtti $LLVM_CXXFLAGS $EXTRA_CXX_INC -c "$REPO_ROOT/src/compiler/lld_bridge.cpp" -o "$BUILD_DIR/lld_bridge.o"

CRYSTAL_PATH_VAL="$CRYSTAL_REPO/src"
if [ -d "$CRYSTAL_REPO/lib" ]; then
  CRYSTAL_PATH_VAL="$CRYSTAL_REPO/lib:$CRYSTAL_REPO/src"
fi

LLVM_VER_STR="$("$LLVM_CONFIG_BIN" --version)"
echo "[LapisCompiler] Compiling Crystal compiler library object (LLVM ${LLVM_VER_STR}: X86, AArch64, WebAssembly)..."
CRYSTAL_HAS_WRAPPER=true \
CRYSTAL_PATH="$CRYSTAL_PATH_VAL" \
LLVM_CONFIG="$LLVM_CONFIG_BIN" \
LLVM_TARGETS="X86 AArch64 WebAssembly" \
"$CRYSTAL_BIN" build --cross-compile --no-debug \
  -Dwithout_mt -D strict_multi_assign -D preview_overload_order -D i_know_what_im_doing \
  -Dwithout_interpreter -Dwithout_libxml2 -Dwithout_openssl -Dwithout_zlib \
  -o "$BUILD_DIR/lapis_compiler_lib.o" "$REPO_ROOT/src/compiler/lapis_compiler_lib.cr"

RAW_LLVM_LIBS="$("$LLVM_CONFIG_BIN" --link-static --libs all 2>/dev/null || "$LLVM_CONFIG_BIN" --libs all)"
LLVM_STATIC_LIBS=()
for tok in $RAW_LLVM_LIBS; do
  case "$tok" in
    -lLLVMWindowsManifest)
      continue
      ;;
    -l*)
      libname="${tok#-l}"
      if [ "$UNAME_S" = "Darwin" ] && [ -f "$LLVM_LIBDIR/lib${libname}.a" ]; then
        LLVM_STATIC_LIBS+=("$LLVM_LIBDIR/lib${libname}.a")
      elif [ -f "$LLVM_LIBDIR/lib${libname}.a" ] || [ -f "$LLVM_LIBDIR/lib${libname}${EXT}" ]; then
        LLVM_STATIC_LIBS+=("$tok")
      fi
      ;;
    *)
      LLVM_STATIC_LIBS+=("$tok")
      ;;
  esac
done
LLVM_SYS_LIBS_RAW="$("$LLVM_CONFIG_BIN" --link-static --system-libs 2>/dev/null || "$LLVM_CONFIG_BIN" --system-libs)"
LLVM_SYS_LIBS=()
for tok in $LLVM_SYS_LIBS_RAW; do
  case "$tok" in
    -lxml2*|-lzstd*)
      continue
      ;;
    -lz3*)
      if [ "$UNAME_S" = "Darwin" ] && command -v brew >/dev/null 2>&1; then
        Z3_PFX="$(brew --prefix z3 2>/dev/null || true)"
        if [ -n "$Z3_PFX" ] && [ -f "$Z3_PFX/lib/libz3.a" ]; then
          LLVM_SYS_LIBS+=("$Z3_PFX/lib/libz3.a")
          continue
        fi
      fi
      LLVM_SYS_LIBS+=("$tok")
      ;;
    *)
      LLVM_SYS_LIBS+=("$tok")
      ;;
  esac
done

echo "[LapisCompiler] Linking self-contained $OUT_LIB..."
if [ "$UNAME_S" = "Darwin" ]; then
  cat > "$BUILD_DIR/exports.sym" <<'EOF'
_lapis_compiler_version
_lapis_compiler_init
_lapis_compiler_build
_lapis_compiler_cancel
_lapis_compiler_start_build
_lapis_compiler_poll
_lapis_compiler_lld
EOF
  # On macOS:
  # 1. MUST link static .a archives for BOTH LLVM and LLD (never mixing static libLLVM*.a with
  #    shared liblld*.dylib -> libLLVM.dylib, which causes fatal duplicate LLVM global registries!).
  # 2. MUST link shared libgc.dylib (never static libgc.a) so all Crystal modules in one Mach task
  #    share a single BoehmGC world-stopper without thread_suspend deadlocks.
  LLD_DARWIN_LIBS=()
  BREW_LLD_DIR="$(brew --prefix lld 2>/dev/null || echo /opt/homebrew/opt/lld)"
  if [ -f "$BREW_LLD_DIR/lib/liblldCommon.a" ]; then
    LLD_DARWIN_LIBS=(
      "$BREW_LLD_DIR/lib/liblldELF.a"
      "$BREW_LLD_DIR/lib/liblldMachO.a"
      "$BREW_LLD_DIR/lib/liblldWasm.a"
      "$BREW_LLD_DIR/lib/liblldCommon.a"
    )
    MACOS_LLVM_LIBS=("${LLVM_STATIC_LIBS[@]}")
  else
    # Fallback if Homebrew only provides shared liblld*.dylib: MUST use shared libLLVM.dylib to match!
    LLD_DARWIN_LIBS=(-llldELF -llldMachO -llldWasm -llldCommon)
    MACOS_LLVM_LIBS=("-L$LLVM_LIBDIR" "-Wl,-rpath,$LLVM_LIBDIR" "-lLLVM")
  fi

  GC_BREW_PFX="$(brew --prefix bdw-gc 2>/dev/null || true)"
  GC_RPATH_FLAGS="-Wl,-rpath,@executable_path -Wl,-rpath,@loader_path"
  GC_LIB_ARG="-lgc"
  if [ -n "$GC_BREW_PFX" ] && [ -d "$GC_BREW_PFX/lib" ]; then
    GC_RPATH_FLAGS="$GC_RPATH_FLAGS -L$GC_BREW_PFX/lib -Wl,-rpath,$GC_BREW_PFX/lib"
    if [ -f "$GC_BREW_PFX/lib/libgc.dylib" ]; then
      GC_LIB_ARG="$GC_BREW_PFX/lib/libgc.dylib"
    fi
  fi
  PCRE_DEP="-lpcre2-8"
  PCRE_PFX="$(brew --prefix pcre2 2>/dev/null || true)"
  if [ -n "$PCRE_PFX" ] && [ -f "$PCRE_PFX/lib/libpcre2-8.a" ]; then
    PCRE_DEP="$PCRE_PFX/lib/libpcre2-8.a"
  fi
  ZSTD_DEP="-lzstd"
  ZSTD_PFX="$(brew --prefix zstd 2>/dev/null || true)"
  if [ -n "$ZSTD_PFX" ] && [ -f "$ZSTD_PFX/lib/libzstd.a" ]; then
    ZSTD_DEP="$ZSTD_PFX/lib/libzstd.a"
  fi
  c++ -dynamiclib -Wl,-exported_symbols_list,"$BUILD_DIR/exports.sym" $GC_RPATH_FLAGS -o "$OUT_LIB" \
    "$BUILD_DIR/lapis_compiler_lib.o" \
    "$BUILD_DIR/lld_bridge.o" \
    "$BUILD_DIR/stdlib_vfs_blob.o" \
    $EXTRA_LIB_DIRS \
    "${LLD_DARWIN_LIBS[@]}" \
    "${MACOS_LLVM_LIBS[@]}" "${LLVM_SYS_LIBS[@]}" \
    "$ZSTD_DEP" "$GC_LIB_ARG" "$PCRE_DEP" -liconv -lz -lpthread -ldl -lm

  # Bundle all non-system Homebrew .dylib dependencies alongside liblapis_compiler.dylib
  # and rewrite Mach-O load paths to @loader_path/<name> so downstream runners & clean
  # user Macs run 100% self-contained without Homebrew llvm/lld/bdw-gc installed.
  ADDON_BIN_DIR="$(dirname "$OUT_LIB")"
  cp -f "$OUT_LIB" "$REPO_ROOT/bin/liblapis_compiler${EXT}"

  PASS=0
  while [ "$PASS" -lt 5 ]; do
    PASS=$((PASS + 1))
    NEW_COPIED=0
    for target_dylib in "$ADDON_BIN_DIR"/*.dylib; do
      [ -f "$target_dylib" ] || continue
      install_name_tool -add_rpath "@loader_path" "$target_dylib" 2>/dev/null || true
      while IFS= read -r dep_path; do
        [ -n "$dep_path" ] || continue
        case "$dep_path" in
          /usr/lib/*|/System/*)
            continue
            ;;
          @rpath/*)
            rname="${dep_path#@rpath/}"
            if [ ! -f "$ADDON_BIN_DIR/$rname" ]; then
              for sdir in "$LLVM_LIBDIR" "$BREW_LLD_DIR/lib" "${GC_BREW_PFX:-}/lib" "${PCRE_PFX:-}/lib" "${ZSTD_PFX:-}/lib" "/opt/homebrew/lib" "/usr/local/lib"; do
                if [ -n "$sdir" ] && [ -f "$sdir/$rname" ]; then
                  cp -L "$sdir/$rname" "$ADDON_BIN_DIR/$rname"
                  chmod 755 "$ADDON_BIN_DIR/$rname"
                  install_name_tool -id "@rpath/$rname" "$ADDON_BIN_DIR/$rname" 2>/dev/null || true
                  NEW_COPIED=1
                  break
                fi
              done
            fi
            if [ -f "$ADDON_BIN_DIR/$rname" ]; then
              install_name_tool -change "$dep_path" "@rpath/$rname" "$target_dylib" 2>/dev/null || true
            fi
            ;;
          @*)
            continue
            ;;
          *)
            if [ -f "$dep_path" ]; then
              dep_base="$(basename "$dep_path")"
              if [ ! -f "$ADDON_BIN_DIR/$dep_base" ]; then
                cp -L "$dep_path" "$ADDON_BIN_DIR/$dep_base"
                chmod 755 "$ADDON_BIN_DIR/$dep_base"
                install_name_tool -id "@rpath/$dep_base" "$ADDON_BIN_DIR/$dep_base" 2>/dev/null || true
                NEW_COPIED=1
              fi
              install_name_tool -change "$dep_path" "@rpath/$dep_base" "$target_dylib" 2>/dev/null || true
            fi
            ;;
        esac
      done < <(otool -L "$target_dylib" | tail -n +2 | awk '{print $1}')
    done
    [ "$NEW_COPIED" -eq 0 ] && break
  done

  # Stage unversioned libgc.dylib (matching @rpath/libgc.1.dylib) and static libpcre2-8.a
  # so user GDExtensions & specs share one libgc.1.dylib and statically bake pcre2 with zero extra dylibs.
  if [ -n "$GC_BREW_PFX" ] && [ -f "$GC_BREW_PFX/lib/libgc.dylib" ] && [ ! -f "$ADDON_BIN_DIR/libgc.dylib" ]; then
    cp -L "$GC_BREW_PFX/lib/libgc.dylib" "$ADDON_BIN_DIR/libgc.dylib"
    chmod 755 "$ADDON_BIN_DIR/libgc.dylib"
    install_name_tool -id "@rpath/libgc.1.dylib" "$ADDON_BIN_DIR/libgc.dylib" 2>/dev/null || true
  fi
  if [ -n "$PCRE_PFX" ] && [ -f "$PCRE_PFX/lib/libpcre2-8.a" ]; then
    cp -f "$PCRE_PFX/lib/libpcre2-8.a" "$ADDON_BIN_DIR/libpcre2-8.a"
    cp -f "$PCRE_PFX/lib/libpcre2-8.a" "$REPO_ROOT/bin/libpcre2-8.a"
  fi

  for target_dylib in "$ADDON_BIN_DIR"/*.dylib; do
    [ -f "$target_dylib" ] || continue
    codesign --force --sign - "$target_dylib"
    cp -f "$target_dylib" "$REPO_ROOT/bin/$(basename "$target_dylib")"
  done
  otool -L "$OUT_LIB"
else
  cat > "$BUILD_DIR/exports.map" <<'EOF'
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
  FUSE_LD_FLAG=""
  if command -v ld.lld >/dev/null 2>&1; then
    FUSE_LD_FLAG="-fuse-ld=lld"
  fi

  ZSTD_STATIC_ARG="-lzstd"
  for zdir in /usr/lib/x86_64-linux-gnu /usr/lib/aarch64-linux-gnu /usr/lib64 /usr/lib; do
    if [ -f "$zdir/libzstd.a" ]; then
      ZSTD_STATIC_ARG="$zdir/libzstd.a"
      break
    fi
  done

  c++ -shared $FUSE_LD_FLAG -Wl,--no-undefined -Wl,--version-script="$BUILD_DIR/exports.map" -Wl,-Bsymbolic -Wl,--exclude-libs,ALL -Wl,-rpath,'$ORIGIN' \
    -o "$OUT_LIB" \
    "$BUILD_DIR/lapis_compiler_lib.o" \
    "$BUILD_DIR/lld_bridge.o" \
    "$BUILD_DIR/stdlib_vfs_blob.o" \
    $EXTRA_LIB_DIRS \
    -Wl,--start-group \
    -llldELF -llldMachO -llldWasm -llldCommon \
    "${LLVM_STATIC_LIBS[@]}" \
    -Wl,--end-group \
    "${LLVM_SYS_LIBS[@]}" \
    "$ZSTD_STATIC_ARG" -lgc -lpcre2-8 -lz -lpthread -ldl -lm

  # Stage libgc.so* and libpcre2-8.so* alongside liblapis_compiler.so so clean Linux installs
  # neither require libgc-dev/libpcre2-dev nor external Crystal to run or link user GDExtensions.
  for sys_dir in /usr/lib/x86_64-linux-gnu /lib/x86_64-linux-gnu /usr/lib/aarch64-linux-gnu /lib/aarch64-linux-gnu /usr/lib64 /usr/lib; do
    if [ -e "$sys_dir/libgc.so.1" ] && [ ! -f "$REPO_ROOT/addons/crystal_integration/bin/libgc.so.1" ]; then
      cp -L "$sys_dir/libgc.so.1" "$REPO_ROOT/addons/crystal_integration/bin/libgc.so.1"
      cp -L "$sys_dir/libgc.so.1" "$REPO_ROOT/addons/crystal_integration/bin/libgc.so"
      cp -L "$sys_dir/libgc.so.1" "$REPO_ROOT/bin/libgc.so.1"
      cp -L "$sys_dir/libgc.so.1" "$REPO_ROOT/bin/libgc.so"
    fi
    if [ -e "$sys_dir/libpcre2-8.so.0" ] && [ ! -f "$REPO_ROOT/addons/crystal_integration/bin/libpcre2-8.so.0" ]; then
      cp -L "$sys_dir/libpcre2-8.so.0" "$REPO_ROOT/addons/crystal_integration/bin/libpcre2-8.so.0"
      cp -L "$sys_dir/libpcre2-8.so.0" "$REPO_ROOT/addons/crystal_integration/bin/libpcre2-8.so"
      cp -L "$sys_dir/libpcre2-8.so.0" "$REPO_ROOT/bin/libpcre2-8.so.0"
      cp -L "$sys_dir/libpcre2-8.so.0" "$REPO_ROOT/bin/libpcre2-8.so"
    fi
  done

  ldd "$OUT_LIB"
  if ldd "$OUT_LIB" | grep -q "not found"; then
    echo "ERROR: Unresolved dynamic library in $OUT_LIB!" >&2
    exit 1
  fi
fi

cp "$OUT_LIB" "$REPO_ROOT/bin/liblapis_compiler${EXT}"
ls -lh "$OUT_LIB"
echo "[LapisCompiler] SUCCESS: Built self-contained $OUT_LIB"
