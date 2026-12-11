#!/usr/bin/env bash
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
GODOT_VER="${GODOT_VERSION:-}"
THREADS_MODE="${LAPIS_WEB_EDITOR_THREADS:-no}"
JOBS="${JOBS:-$(nproc 2>/dev/null || sysctl -n hw.ncpu 2>/dev/null || echo 4)}"
CACHE_ROOT="${LAPIS_BUILD_CACHE:-${HOME}/.cache/lapis/build-cache}"
REPACK_ONLY=0
FORCE=0
OUT_ZIP=""

while [ $# -gt 0 ]; do
  case "$1" in
    --godot-version) GODOT_VER="$2"; shift 2 ;;
    --threads) THREADS_MODE="$2"; shift 2 ;;
    --out) OUT_ZIP="$2"; shift 2 ;;
    --repack-only) REPACK_ONLY=1; shift ;;
    --force) FORCE=1; shift ;;
    *) shift ;;
  esac
done

# Resolve Godot version strictly from SSOT (`godot-version.yml`) when not overridden
if [ -z "$GODOT_VER" ]; then
  VER_FILE="$REPO_ROOT/godot-version.yml"
  if [ ! -f "$VER_FILE" ]; then
    echo "ERROR: Missing SSOT version file $VER_FILE" >&2
    exit 1
  fi
  GODOT_VER="$(sed -n 's/.*version:[[:space:]]*["'"'"']\?\([^"'"'"']*\)["'"'"']\?.*/\1/p' "$VER_FILE" | tr -d '\r\n[:space:]')"
fi

if [ -z "$OUT_ZIP" ]; then
  OUT_ZIP="$REPO_ROOT/dist/godot-crystal-web-editor-${GODOT_VER}.zip"
fi

mkdir -p "$CACHE_ROOT" "$(dirname "$OUT_ZIP")"
STAGE_DIR="$REPO_ROOT/.godot/web_editor_stage_${GODOT_VER}"
RAW_ZIP_CACHE="$CACHE_ROOT/godot-web-editor-dlink-raw-${GODOT_VER}-threads-${THREADS_MODE}.zip"

if [ "$REPACK_ONLY" -eq 0 ] && { [ ! -f "$RAW_ZIP_CACHE" ] || [ "$FORCE" -eq 1 ]; }; then
  UPSTREAM_ZIP="$CACHE_ROOT/Godot_v${GODOT_VER}_web_editor_upstream.zip"
  UPSTREAM_HAS_DLINK=0
  UPSTREAM_URL="https://github.com/godotengine/godot-builds/releases/download/${GODOT_VER}/Godot_v${GODOT_VER}_web_editor.zip"
  if [ ! -f "$UPSTREAM_ZIP" ]; then
    curl -fSL --retry 2 -o "$UPSTREAM_ZIP" "$UPSTREAM_URL" 2>/dev/null || true
  fi
  if [ -f "$UPSTREAM_ZIP" ] && unzip -l "$UPSTREAM_ZIP" 2>/dev/null | grep -q '\.side\.wasm'; then
    echo "[WebEditor] Upstream Godot_v${GODOT_VER}_web_editor.zip already includes dlink! Adopting upstream archive."
    cp -f "$UPSTREAM_ZIP" "$RAW_ZIP_CACHE"
    UPSTREAM_HAS_DLINK=1
  fi

  if [ "$UPSTREAM_HAS_DLINK" -eq 0 ] && [ "$FORCE" -eq 0 ]; then
    LAPIS_REL_ZIP="$CACHE_ROOT/godot-crystal-web-editor-${GODOT_VER}-release.zip"
    LAPIS_REL_URL="https://github.com/sol-vin/lapis/releases/download/${GODOT_VER}/godot-crystal-web-editor-${GODOT_VER}.zip"
    if curl -fSL --retry 2 -o "$LAPIS_REL_ZIP" "$LAPIS_REL_URL" 2>/dev/null && \
       unzip -l "$LAPIS_REL_ZIP" 2>/dev/null | grep -q '\.side\.wasm'; then
      echo "[WebEditor] Found existing dlink Godot ${GODOT_VER} Web Editor base in Lapis release; reusing engine base for repack."
      cp -f "$LAPIS_REL_ZIP" "$RAW_ZIP_CACHE"
      UPSTREAM_HAS_DLINK=1
    fi
  fi

  if [ "$UPSTREAM_HAS_DLINK" -eq 0 ]; then
    SRC_TAR="$CACHE_ROOT/godot-${GODOT_VER}.tar.xz"
    SRC_DIR="$CACHE_ROOT/godot-src-${GODOT_VER}"
    if [ ! -f "$SRC_TAR" ]; then
      TAR_URL="https://github.com/godotengine/godot-builds/releases/download/${GODOT_VER}/godot-${GODOT_VER}.tar.xz"
      echo "[WebEditor] Downloading Godot ${GODOT_VER} source archive from $TAR_URL..."
      curl -fSL --retry 3 -o "$SRC_TAR" "$TAR_URL"
    fi
    if [ ! -f "$SRC_DIR/SConstruct" ]; then
      echo "[WebEditor] Extracting godot-${GODOT_VER}.tar.xz -> $SRC_DIR..."
      mkdir -p "$SRC_DIR"
      tar -xf "$SRC_TAR" --strip-components=1 -C "$SRC_DIR"
    fi

    SCONS_CMD=(python3 -m SCons)
    if ! python3 -c "import SCons, zstandard" >/dev/null 2>&1; then
      if command -v scons >/dev/null 2>&1 && /usr/bin/python3 -c "import SCons, zstandard" >/dev/null 2>&1; then
        SCONS_CMD=(/usr/bin/python3 -m SCons)
      else
        python3 -m pip install --break-system-packages --quiet scons zstandard 2>/dev/null || \
          python3 -m pip install --user --quiet scons zstandard || \
          pip install --quiet scons zstandard
        export PATH="$HOME/.local/bin:$PATH"
      fi
    fi

    python3 "$REPO_ROOT/scripts/patch_godot_web_editor_source.py" "$SRC_DIR"

    echo "[WebEditor] Building Godot ${GODOT_VER} Web Editor (dlink_enabled=yes, threads=${THREADS_MODE}, -j ${JOBS})..."
    (
      cd "$SRC_DIR"
      "${SCONS_CMD[@]}" \
        platform=web \
        target=editor \
        dlink_enabled=yes \
        "threads=${THREADS_MODE}" \
        optimize=size \
        use_assertions=no \
        lto=none \
        use_closure_compiler=no \
        debug_symbols=no \
        initial_memory=64 \
        warnings=no \
        progress=no \
        -j "$JOBS"
    )

    BUILT_ZIP="$(ls -t "$SRC_DIR"/bin/*editor*dlink*.zip 2>/dev/null | head -n 1 || true)"
    if [ -z "$BUILT_ZIP" ] || [ ! -f "$BUILT_ZIP" ]; then
      echo "ERROR: Could not find built *editor*dlink*.zip in $SRC_DIR/bin" >&2
      exit 1
    fi
    cp -f "$BUILT_ZIP" "$RAW_ZIP_CACHE"
  fi
fi

rm -rf "$STAGE_DIR"
mkdir -p "$STAGE_DIR"
unzip -q -o "$RAW_ZIP_CACHE" -d "$STAGE_DIR"

cp -f "$REPO_ROOT/rsrc/web/lapis_web_editor_bridge.js" "$STAGE_DIR/lapis_web_editor_bridge.js"
cp -f "$REPO_ROOT/rsrc/web/lapis_compiler.worker.js" "$STAGE_DIR/lapis_compiler.worker.js"

for pair in \
  "addons/crystal_integration/bin/web/libplugin.wasm:libplugin.wasm" \
  "addons/crystal_integration/bin/web/lapis_compiler.js:lapis_compiler.js" \
  "addons/crystal_integration/bin/web/lapis_compiler.wasm:lapis_compiler.wasm" \
  "addons/crystal_integration/rsrc/web/web_link_kit.zip:web_link_kit.zip" \
  "addons/crystal_integration/rsrc/sdk/lapis_sdk.zip:lapis_sdk.zip"; do
  SRC_REL="${pair%%:*}"
  DST_NAME="${pair##*:}"
  if [ -f "$REPO_ROOT/$SRC_REL" ]; then
    cp -f "$REPO_ROOT/$SRC_REL" "$STAGE_DIR/$DST_NAME"
  fi
done

python3 "$REPO_ROOT/scripts/patch_godot_web_editor_html.py" "$STAGE_DIR"

rm -f "$OUT_ZIP"
(cd "$STAGE_DIR" && zip -q -r "$OUT_ZIP" .)
echo "[WebEditor] Packaged $OUT_ZIP for Godot ${GODOT_VER}!"
