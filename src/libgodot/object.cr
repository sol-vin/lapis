# =============================================================================
# LibGodot Core Engine Classes Manifest
# =============================================================================
# Modular architecture organizing all handcrafted Godot engine base classes,
# exceptions, and signal primitives into dedicated files.

require "./types"
require "./macros/annotations"

module Godot
  # Returns true when the native Godot C++ bridge is initialized and live.
  @[AlwaysInline]
  def self.engine_ready? : Bool
    Bridge.ready?
  end

  # Returns true if the code is currently executing inside the Godot Editor
  def self.editor_hint? : Bool
    engine = Bridge.get_singleton("Engine")
    return false if engine.null?
    mb = Bridge.get_method_bind("Engine", "is_editor_hint", 36873697_i64)
    return false if mb.null?
    ret = 0_u8
    Bridge.ptrcall(mb, engine, Pointer(Pointer(Void)).null, pointerof(ret).as(Void*))
    ret != 0_u8
  end

  # Returns true if running inside the Godot Editor and a text input control
  # (`LineEdit`, `TextEdit`, or `CodeEdit`, such as an active `EditorSpinSlider`
  # numeric input or Inspector string field) currently holds GUI keyboard focus.
  # Useful for `@[Tool]` scripts to avoid rebuilding heavy geometry or resources
  # mid-keystroke while the user is typing a value in the Inspector.
  def self.editor_text_input_focused? : Bool
    return false unless editor_hint?
    ei_ptr = Bridge.get_singleton("EditorInterface")
    return false if ei_ptr.null?
    base_ptr = Bridge.object_call_ret_object(ei_ptr, "get_base_control") rescue Pointer(Void).null
    return false if base_ptr.null?
    vp_ptr = Bridge.object_call_ret_object(base_ptr, "get_viewport") rescue Pointer(Void).null
    return false if vp_ptr.null?
    focus_ptr = Bridge.object_call_ret_object(vp_ptr, "gui_get_focus_owner") rescue Pointer(Void).null
    return false if focus_ptr.null?
    return true if (Bridge.object_is_class(focus_ptr, "LineEdit") rescue false)
    return true if (Bridge.object_is_class(focus_ptr, "TextEdit") rescue false)
    false
  end

  # Converts any filesystem or relative path to a normalized Godot res:// path
  def self.to_godot_res_path(path : String) : String
    return "" if path.empty?
    p = path.gsub('\\', '/')
    return p if p.starts_with?("res://")

    if !Godot::ProjectSettings.singleton_ptr.null?
      ps = Godot::ProjectSettings.new(Godot::ProjectSettings.singleton_ptr)
      localized = ps.call_str("localize_path", p)
      return localized if localized.starts_with?("res://") && localized != "res://" && localized != "res:///"
    end

    if lib_idx = p.index("/lib/")
      return "res:/" + p[lib_idx..-1]
    elsif idx = p.rindex("/src/")
      return "res:/" + p[idx..-1]
    elsif idx = p.rindex("/addons/")
      return "res:/" + p[idx..-1]
    elsif idx = p.rindex("/scripts/")
      return "res:/" + p[idx..-1]
    elsif p.starts_with?("src/") || p.starts_with?("addons/") || p.starts_with?("scripts/") || p.starts_with?("lib/")
      return "res://#{p}"
    end

    bname = File.basename(p)
    bname.empty? ? "" : "res://#{bname}"
  end

  # Preloads/loads a resource from the given path (convenience alias to Godot.load)
  def self.preload(path : String) : Resource
    self.load(path)
  end

  # Constructs a new native Godot engine object of the given class name (e.g. "Node2D", "MeshInstance3D", "BoxMesh")
  def self.create(class_name : String) : Node?
    ptr = Bridge.construct_object(class_name)
    return nil if ptr.null?
    if inst = Bridge.find_alive_instance(ptr)
      if inst.is_a?(RefCounted)
        inst._acquire_extension_self_ref!
      end
      return inst.as?(Node) || Node.new(ptr)
    end
    res = Node.new(ptr)
    if Bridge.api.null? || !Bridge.object_is_class(ptr, "RefCounted")
      Bridge.register_alive_instance_by_ptr(ptr, res)
    end
    res
  end

  # Constructs a new native Godot engine object and wraps it in the given Crystal class
  def self.create(type : T.class) : T forall T
    {% if T <= ::Godot::Object %}
      type._godot_construct
    {% else %}
      class_name = {{ T.name.stringify.split("::").last }}
      ptr = Bridge.construct_object(class_name)
      if !ptr.null? && (inst = Bridge.find_alive_instance(ptr))
        if casted = inst.as?(T)
          if casted.is_a?(RefCounted)
            casted._acquire_extension_self_ref!
          end
          return casted
        end
      end
      res = T.new(ptr)
      if !ptr.null? && !res.is_a?(RefCounted) && (Bridge.api.null? || !Bridge.object_is_class(ptr, "RefCounted"))
        Bridge.register_alive_instance_by_ptr(ptr, res)
      end
      res
    {% end %}
  end

  # Constructs a new native Godot engine object, wraps it in T, and configures it in a block
  def self.create(type : T.class, &block : T ->) : T forall T
    inst = create(type)
    with inst yield inst
    inst
  end

  # Context-aware factory matching `context`'s backing mode (`create` when engine-backed, pure-Crystal detached `new` otherwise).
  def self.create(type : T.class, *, for context : Godot::Object?) : T forall T
    {% if T <= ::Godot::Object %}
      if ctx = context
        ctx.engine_backed? ? type._godot_construct : type._godot_new_detached
      else
        engine_ready? ? type._godot_construct : type._godot_new_detached
      end
    {% else %}
      if ctx = context
        ctx.engine_backed? ? create(type) : type.new
      else
        engine_ready? ? create(type) : type.new
      end
    {% end %}
  end

  # Context-aware factory matching `context`'s backing mode and configuring the instance in a block.
  def self.create(type : T.class, *, for context : Godot::Object?, &block : T ->) : T forall T
    inst = create(type, for: context)
    with inst yield inst
    inst
  end
end

# 1. Exceptions, Dead-Pointer Armor & Signal Infrastructure
require "./errors"
require "./dead_pointer_armor"
require "./signals"

# 2. Handcrafted Godot Classes in Inheritance Order
require "./classes/node_path"
require "./classes/object"
require "./classes/ref_counted"
require "./classes/resource"
require "./classes/texture"
require "./classes/audio_stream"
require "./classes/packed_scene"
require "./classes/main_loop"
require "./classes/scene_tree"
require "./classes/node"
require "./classes/canvas_item"
require "./classes/node2d"
require "./classes/node3d"
require "./classes/collision_object2d"
require "./classes/physics_body2d"
require "./classes/character_body2d"
require "./classes/collision_object3d"
require "./classes/physics_body3d"
require "./classes/character_body3d"
require "./classes/camera3d"
require "./classes/ray_cast3d"
require "./classes/collision_shape3d"
require "./classes/control"
require "./classes/range"
require "./classes/progress_bar"
require "./classes/slider"
require "./classes/spin_box"
require "./classes/input"
require "./classes/input_event"

# Global convenience helper to load resources from Godot VFS
def load(path : String, type_hint : String = "", cache_mode : Int64 = 0_i64) : Godot::Resource
  Godot.load(path, type_hint, cache_mode)
end

# Global convenience helper to preload resources from Godot VFS
def preload(path : String) : Godot::Resource
  Godot.preload(path)
end

alias Any = Godot::Any
