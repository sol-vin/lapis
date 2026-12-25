{% unless @top_level.has_constant?(:LAPIS_CORE_LOADED) %}
LAPIS_CORE_LOADED = true
require "./libgodot/platform"
{% unless flag?(:wasm) || flag?(:web) %}
  require "file_utils"
  require "./libgodot/crash_handler"
{% end %}
require "./libgodot/gc_safety"
require "./libgodot/types"
require "./libgodot/variant"
require "./libgodot/system_io"
require "./libgodot/logging"
require "./libgodot/diagnostics"
require "./libgodot/object"
require "./libgodot/node_context"
require "./libgodot/doc_macro"
require "./libgodot/macros"
require "./libgodot/binding_macros"
require "./libgodot/bridge"
require "./libgodot/channel"
require "./libgodot/collections"
require "./libgodot/gdextension_interface"
{% unless flag?(:wasm) || flag?(:web) || flag?(:android) %}
  require "./libgodot/c_api"
  require "./libgodot/instance"
{% end %}
require "./libgodot/generated/global_enums"
require "./libgodot/generated/classes/all_classes"
require "./libgodot/generated/singletons"
require "./libgodot/autoload"
require "./libgodot/thread_safety"
require "./libgodot/extensions"
require "./libgodot/timer"
require "./libgodot/coroutine"
{% unless flag?(:release) || flag?(:no_doc) || flag?(:wasm) || flag?(:web) %}
  require "./libgodot/docs"
{% end %}
require "./libgodot/multiplayer/harness"
require "./lapis/color"
require "./lapis/math"
require "./lapis/extras"
require "./lapis/gd_extras"
require "./lapis/cs_extras"
{% if flag?(:testing) || (!flag?(:wasm) && !flag?(:web) && (flag?(:editor) || (!flag?(:release) && !flag?(:no_testing)))) %}
  require "./libgodot/testing"
{% end %}
{% if flag?(:benchmarks) || (!flag?(:wasm) && !flag?(:web) && (flag?(:editor) || (!flag?(:release) && !flag?(:no_benchmarks)))) %}
  require "./libgodot/benchmarks"
{% end %}
{% if flag?(:profiler) || (!flag?(:wasm) && !flag?(:web) && (flag?(:testing) || flag?(:benchmarks) || flag?(:editor) || (!flag?(:release) && !flag?(:no_profiler)))) %}
  require "./libgodot/profiler"
{% end %}
{% unless flag?(:release) || flag?(:wasm) || flag?(:web) || flag?(:android_export) || flag?(:no_debugger) %}
  require "./libgodot/debugger/agent"
{% end %}
{% unless flag?(:release) || flag?(:libgodot_addon) || flag?(:no_editor) || flag?(:wasm) || flag?(:web) || flag?(:android_export) %}
  require "./libgodot/script"
  {% unless flag?(:android) %}
    require "./libgodot/debugger/radare_driver"
  {% end %}
  require "./libgodot/editor"
{% end %}

module Lapis
  include Godot
end

# # LibGodot for Crystal
#
# High-performance Crystal bindings and 2-way host language integration for Godot Engine 4.8+.
#
# ## Overview
#
# LibGodot enables Crystal to act as the primary host language for Godot games, combining Crystal's
# LLVM-compiled speed and Ruby-like elegance with Godot's powerful scene tree, rendering, and editor tooling.
#
# ### Key Features
# - **Native LibGodot Host (Option C)**: Crystal owns the executable (`game.exe`), initializing its runtime
#   and Boehm GC cleanly before booting Godot in-memory via `libgodot.dll`.
# - **Clean Macro Syntax**:
#   - `node MyNode do ... end` (defaults to inheriting `Godot::Node`)
#   - `node Player < CharacterBody3D do ... end` (inherits specified Godot node type)
#   - `signal health_changed(new_health : Int32)`
#   - `@[Export]` with full Godot Inspector hints (ranges, sliders, enums, bitflags, resource pickers, files, colors, arrays).
# - **Compile Button Hook**: The Godot Editor's Play (F5) and Build buttons invoke `crystal build` via an `EditorPlugin._build()` hook.
#
# ### Basic Example
#
# ```
# require "libgodot"
#
# node Player < CharacterBody3D do
#   @[Export(range: 50.0_f32..800.0_f32, step: 10.0_f32)]
#   property speed : Float32 = 300.0_f32
#
#   @[Export(range: 100.0_f32..1000.0_f32, step: 25.0_f32)]
#   property jump_velocity : Float32 = 450.0_f32
#
#   signal health_changed(new_health : Int32, max_health : Int32)
#   signal died
#
#   def _ready
#     puts "Player ready!"
#   end
#
#   def _physics_process(delta : Float64) : Void
#     vel = velocity
#     unless is_on_floor
#       vel.y -= 980.0_f32 * delta.to_f32
#     end
#     if Input.is_action_just_pressed("jump") && is_on_floor
#       vel.y = @jump_velocity
#     end
#     self.velocity = vel
#     move_and_slide
#   end
# end
# ```
module Godot
  VERSION = {{
              (read_file?("#{__DIR__}/../shard.yml") || "version: 0.1.0")
                .split("\n")
                .find(&.strip.starts_with?("version:"))
                .split(":")[1]
                .gsub(/["'\r\n]/, "")
                .strip
            }}
  TARGET_GODOT_VERSION = {{
                           (read_file?("#{__DIR__}/../godot-version.yml") || "version: 4.8-stable")
                             .split("\n")
                             .find(&.includes?("version:"))
                             .split(":")[1]
                             .gsub(/["'\r\n]/, "")
                             .strip
                         }}
  {% begin %}
    {%
      shard_content = read_file?("#{__DIR__}/../shard.yml") || "crystal: >= 1.20.0"
      crystal_line = ""
      lines = shard_content.split("\n")
    %}
    {% for line in lines %}
      {% if line.strip.starts_with?("crystal:") %}
        {% crystal_line = line.strip %}
      {% end %}
    {% end %}
    {%
      min_ver = "1.20.0"
      target_ver = "1.21.0"
      if crystal_line.size > 0
        val = crystal_line.split(":")[1].gsub(/["'\r\n]/, "").strip
        if val.includes?(">=")
          parts = val.split(",")
        else
          parts = [val]
        end
      else
        parts = [] of String
      end
    %}
    {% for p in parts %}
      {%
        trimmed = p.strip
        if trimmed.starts_with?(">=")
          min_ver = trimmed.gsub(/>=/, "").strip
        elsif trimmed.starts_with?("<=")
          target_ver = trimmed.gsub(/<=/, "").strip
        elsif trimmed.size > 0 && !trimmed.includes?(">") && !trimmed.includes?("<")
          min_ver = trimmed
          target_ver = trimmed
        end
      %}
    {% end %}
    MIN_CRYSTAL_VERSION = {{ min_ver }}
    TARGET_CRYSTAL_VERSION = {{ target_ver }}
  {% end %}
end

module Lapis
  {% unless @type.has_constant?(:VERSION) %}
    VERSION = Godot::VERSION
  {% end %}
  alias AwaitState = Godot::AwaitState
  alias AwaitStatus = Godot::AwaitStatus
  alias DisposedObjectError = Godot::DisposedObjectError
  alias Coroutine = Godot::Coroutine

  def self.coroutine(name : String? = nil, *, log_errors : Bool = true, &block : -> Nil) : Godot::Coroutine
    Godot.coroutine(name, log_errors: log_errors, &block)
  end
end

# Core math and transform value-type aliases
alias Vector2 = Godot::Vector2
alias Vector2i = Godot::Vector2i
alias Vector3 = Godot::Vector3
alias Vector3i = Godot::Vector3i
alias Vector4 = Godot::Vector4
alias Vector4i = Godot::Vector4i
alias Rect2 = Godot::Rect2
alias Rect2i = Godot::Rect2i
alias Color = Godot::Color
alias Basis = Godot::Basis
alias Transform2D = Godot::Transform2D
alias Transform3D = Godot::Transform3D
alias Quaternion = Godot::Quaternion
alias Plane = Godot::Plane
alias AABB = Godot::AABB
alias Bridge = Godot::Bridge
alias AwaitState = Godot::AwaitState
alias AwaitStatus = Godot::AwaitStatus
alias DisposedObjectError = Godot::DisposedObjectError
alias Coroutine = Godot::Coroutine
alias Dictionary = Godot::Dictionary
alias Variant = Godot::Variant
alias PackedByteArray = Godot::PackedByteArray
alias PackedInt32Array = Godot::PackedInt32Array
alias PackedInt64Array = Godot::PackedInt64Array
alias PackedFloat32Array = Godot::PackedFloat32Array
alias PackedFloat64Array = Godot::PackedFloat64Array
alias PackedStringArray = Godot::PackedStringArray
alias PackedVector2Array = Godot::PackedVector2Array
alias PackedVector3Array = Godot::PackedVector3Array
alias PackedColorArray = Godot::PackedColorArray
alias PackedVector4Array = Godot::PackedVector4Array

# Global fluent group query helper
def group(name : String | Symbol) : Godot::GroupQuery
  Godot::GroupQuery.new(name, Godot::NodeContext.current?)
end

# Dispatches block to execute safely on the Godot Main Thread.
# Executes immediately if already on the main thread; queues if on a worker thread.
def on_main_thread(&block : -> Void) : Void
  Godot.on_main_thread(&block)
end

{% unless flag?(:release) || flag?(:libgodot_addon) || flag?(:no_editor) || flag?(:wasm) || flag?(:web) || flag?(:android_export) %}
  require "./libgodot/editor/toolchain"
  require "./libgodot/editor/async_command_runner"
  require "./editor/compile_progress_dialog"
  require "./libgodot/editor/compile_progress_controller"
  require "./editor/benchmark_graph_control"
  require "./editor/crystal_console_dock"
  require "./editor/crystal_panel"
  {% unless flag?(:android) || flag?(:no_debugger) %}
    require "./editor/debugger/debugger_session_tab"
    require "./editor/debugger/session_controller"
    require "./editor/debugger/crystal_debugger_plugin"
  {% end %}
  require "./editor/script_create_dialog"
{% end %}
{% end %}
