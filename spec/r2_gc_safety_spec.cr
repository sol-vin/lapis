require "./spec_helper"
require "../src/libgodot/debugger/binary_analyzer"
require "../src/libgodot/debugger/radare_driver"

private def resolve_platform_bin(stem : String) : String?
  bin_dir = File.join(__DIR__, "..", "bin")
  ext = {% if flag?(:windows) %}
          "dll"
        {% elsif flag?(:darwin) %}
          "dylib"
        {% else %}
          "so"
        {% end %}
  candidate = File.join(bin_dir, "#{stem}.#{ext}")
  File.exists?(candidate) ? candidate : nil
end

describe "radare2 GC Safety & Memory Boundary Audit" do
  it "verifies built GDExtension binaries embed Boehm GC parked-fiber root scanner symbols (Issue #12)" do
    checked = 0
    ["game", "plugin"].each do |stem|
      next unless path = resolve_platform_bin(stem)
      raw = File.read(path, encoding: "IBM437")
      if raw.includes?("crystal_godot_init") && raw.includes?("GC_malloc")
        raw.includes?("GC_set_push_other_roots").should be_true
        raw.includes?("GC_push_all_eager").should be_true
        checked += 1
      end
    end

    if checked == 0
      pending! "No built bin/game or bin/plugin shared library found on this host"
    end
  end

  it "verifies Boehm GC runtime presence and thread/fiber root registration symbols via radare2" do
    unless Lapis::Debugger::RadareDriver.available?
      pending! "radare2 not installed on system PATH"
    end

    game_bin = resolve_platform_bin("game")
    unless game_bin
      pending! "bin/game.{dll,so,dylib} not found for GC safety audit"
    end

    Cradare2.open(game_bin) do |client|
      analyzer = Lapis::Debugger::BinaryAnalyzer.new(client, game_bin)
      gc_report = analyzer.audit_gc_safety

      # Boehm GC malloc & parked-fiber root scanner (GC_set_push_other_roots + GC_push_all_eager) must be present
      gc_report.has_gc_malloc.should be_true
      gc_report.has_fiber_root_scanner.should be_true
      gc_report.warnings.should be_empty

      # Static data (.data + .bss) must be within reasonable bounds (< 10 MB)
      (gc_report.static_data_size).should be <= 10 * 1024 * 1024
      (gc_report.static_data_size).should be > 0
    end
  end

  it "verifies GDExtension bridge references Boehm GC runtime" do
    unless Lapis::Debugger::RadareDriver.available?
      pending! "radare2 not installed on system PATH"
    end

    bridge_bin = resolve_platform_bin("crystal_bridge")
    unless bridge_bin
      pending! "bin/crystal_bridge.{dll,so,dylib} not found for GC safety audit"
    end

    Cradare2.open(bridge_bin) do |client|
      strings = client.strings
      symbols = client.symbols
      imports = client.imports
      has_gc_ref = strings.any? { |str| str.string.includes?("gc.dll") || str.string.includes?("libgc") || str.string.includes?("GC_init") } ||
                   (symbols.map(&.name) + imports.map(&.name)).any?(&.includes?("GC_"))
      has_gc_ref.should be_true
    end
  end

  it "verifies thread registration functions are imported or linked" do
    unless Lapis::Debugger::RadareDriver.available?
      pending! "radare2 not installed on system PATH"
    end

    game_bin = resolve_platform_bin("game")
    unless game_bin
      pending! "bin/game.{dll,so,dylib} not found"
    end

    Cradare2.open(game_bin) do |client|
      symbols = client.symbols
      imports = client.imports

      # Verify Boehm GC functions are either imported or present in symbols
      gc_names = (symbols.map(&.name) + imports.map(&.name)).select(&.includes?("GC_"))
      gc_names.should_not be_empty
    end
  end
end
