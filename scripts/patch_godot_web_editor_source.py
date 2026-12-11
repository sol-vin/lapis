#!/usr/bin/env python3
"""
Applies WebAssembly-specific source guards to an extracted Godot Engine source
tree (`<godot-src>`) prior to compiling the dlink-enabled Web Editor:
  1. Skips localhost TCP socket listeners (`DebugAdapterServer::start` on port
     6006 and `GDScriptLanguageServer::start` on port 6005) under `WEB_ENABLED`,
     preventing spurious `core/io/tcp_server.cpp:56 - Returning: ERR_CANT_CREATE`
     errors in browser builds where Berkeley listening sockets do not exist.
  2. Guards `ScriptCreateDialog::_notification(NOTIFICATION_THEME_CHANGED)` item
     bounds (`i < language_menu->get_item_count()`) when GDExtension languages
     (`CrystalLanguage`) register after dialog construction.
"""

import os
import sys


def patch_file_idempotent(path: str, marker: str, old: str, new: str) -> bool:
    if not os.path.isfile(path):
        return False
    with open(path, "r", encoding="utf-8") as f:
        txt = f.read()
    if marker in txt:
        return False
    if old not in txt:
        return False
    txt = txt.replace(old, new, 1)
    with open(path, "w", encoding="utf-8", newline="\n") as f:
        f.write(txt)
    return True


def main() -> int:
    if len(sys.argv) < 2:
        print("Usage: patch_godot_web_editor_source.py <godot_src_dir>", file=sys.stderr)
        return 1
    src_dir = sys.argv[1]

    patched = []

    dap_cpp = os.path.join(src_dir, "editor", "debugger", "debug_adapter", "debug_adapter_server.cpp")
    if patch_file_idempotent(
        dap_cpp,
        "LAPIS_WEB_NO_TCP_DAP",
        "void DebugAdapterServer::start() {\n",
        "void DebugAdapterServer::start() {\n#ifdef WEB_ENABLED // LAPIS_WEB_NO_TCP_DAP\n\treturn;\n#endif\n",
    ):
        patched.append("debug_adapter_server.cpp")

    lsp_cpp = os.path.join(src_dir, "modules", "gdscript", "language_server", "gdscript_language_server.cpp")
    if patch_file_idempotent(
        lsp_cpp,
        "LAPIS_WEB_NO_TCP_LSP",
        "void GDScriptLanguageServer::start() {\n",
        "void GDScriptLanguageServer::start() {\n#ifdef WEB_ENABLED // LAPIS_WEB_NO_TCP_LSP\n\treturn;\n#endif\n",
    ):
        patched.append("gdscript_language_server.cpp")

    scd_cpp = os.path.join(src_dir, "editor", "script", "script_create_dialog.cpp")
    if patch_file_idempotent(
        scd_cpp,
        "LAPIS_SCRIPT_DIALOG_BOUNDS",
        "\t\t\tfor (int i = 0; i < ScriptServer::get_language_count(); i++) {\n",
        "\t\t\tfor (int i = 0; i < ScriptServer::get_language_count() && i < language_menu->get_item_count(); i++) { // LAPIS_SCRIPT_DIALOG_BOUNDS\n",
    ):
        patched.append("script_create_dialog.cpp")

    if patched:
        print(f"[PatchGodotWebSrc] Patched {', '.join(patched)} in {src_dir}")
    else:
        print(f"[PatchGodotWebSrc] Source guards already present in {src_dir}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
