require "../lapis"
require "../libgodot/testing"
require "../libgodot/benchmarks"
require "../libgodot/editor"
require "../libgodot/editor/toolchain"
require "../libgodot/editor/async_command_runner"
require "./compile_progress_dialog"
require "../libgodot/editor/compile_progress_controller"
require "./benchmark_graph_control"
require "./crystal_console_dock"
require "./crystal_panel"
require "../libgodot/editor/apk_signer"
{% unless flag?(:android) || flag?(:wasm) || flag?(:no_debugger) %}
  require "./debugger/debugger_session_tab"
  require "./debugger/session_controller"
  require "./debugger/crystal_debugger_plugin"
{% end %}
require "./script_create_dialog"

# Entry point for the Crystal Integration GDExtension editor plugin module.
# Compiles into addons/crystal_integration/bin/plugin.dll.
# Classes registered here (CrystalIntegrationPlugin, CrystalPanel, CrystalDebuggerPlugin, CrystalRadareSessionTab)
# are automatically registered into Godot's ClassDB via crystal_godot_init.
