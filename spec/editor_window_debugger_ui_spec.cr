require "./spec_helper"
require "../src/libgodot/debugger/radare_driver"

describe "Windowed Godot Editor radare2 Debugger UI Operation" do
  {% unless flag?(:wasm) || flag?(:web) || flag?(:android) || flag?(:no_debugger) %}
    it "launches a visible windowed Godot Editor & Game, operates breakpoints, inspects variables/decompiler, and traces @hp mutations via UI" do
      unless Lapis::Test::EditorDriver.windowed_display_available?
        pending! "Windowed display unavailable on this host"
      end

      unless Lapis::Debugger::RadareDriver.can_attach_live_process?
        pending! "radare2 live process attachment unavailable or restricted on this host"
      end

      workspace_root = File.expand_path("..", __DIR__)
      godot_exe = Lapis::Test::EditorDriver.resolve_godot
      ext = {% if flag?(:win32) %} "dll" {% elsif flag?(:darwin) %} "dylib" {% else %} "so" {% end %}
      plugin_bin = File.join(workspace_root, "addons", "crystal_integration", "bin", "plugin.#{ext}")
      bridge_bin = File.join(workspace_root, "addons", "crystal_integration", "bin", "crystal_bridge.#{ext}")

      unless godot_exe && File.exists?(godot_exe) && File.exists?(plugin_bin) && File.exists?(bridge_bin)
        pending! "Godot executable or built addons/crystal_integration/bin/plugin.#{ext} not staged yet"
      end

      report_dir = File.join(workspace_root, "reports", "debugger_ui")
      res = Lapis::Test::EditorDriver.run_windowed_debugger_ui_tests(
        workspace_root: workspace_root,
        godot_path: godot_exe,
        report_dir: report_dir
      )

      res.passed?.should be_true, "Windowed Godot Editor debugger UI test failed (exit #{res.exit_code}):\n#{res.output}"
      res.passed_count.should eq(6)

      [
        "01_editor_breakpoint_set.png",
        "02_paused_at_ready_breakpoint.png",
        "03_stepped_variables_and_registers.png",
        "04_decompiler_pdc_view.png",
        "05_variable_trace_watchpoint_hit.png",
      ].each do |png_name|
        shot_path = File.join(report_dir, png_name)
        File.file?(shot_path).should be_true, "Missing screenshot #{shot_path}"
        File.size(shot_path).should be > 1024, "Screenshot #{shot_path} was empty or corrupt"
      end

      manifest_path = File.join(report_dir, "vision", "ui_manifest.json")
      File.file?(manifest_path).should be_true, "Missing AI Vision manifest #{manifest_path}"
    end
  {% end %}
end
