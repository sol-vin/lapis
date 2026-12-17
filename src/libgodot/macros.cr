require "./macros/annotations"
require "./macros/node_refs"
require "./macros/signals"
require "./macros/match"

module Godot
  CUSTOM_EXPORT_MACROS = {} of StringLiteral => ASTNode
  CUSTOM_MATERIAL_SLOT_MACROS = {} of StringLiteral => ASTNode
  GODOT_INIT_BODIES = {} of StringLiteral => ArrayLiteral(ASTNode)

  struct PropertyInfo
    getter name : String
    getter type_name : String
    getter variant_type : Int32
    property hint : UInt32
    property hint_string : String
    getter usage : UInt32

    def initialize(@name : String, @type_name : String, @variant_type : Int32, @hint : UInt32 = 0_u32, @hint_string : String = "", @usage : UInt32 = 6_u32)
    end
  end

  struct SignalArgInfo
    getter name : String
    getter variant_type : Int32

    def initialize(@name : String, @variant_type : Int32 = 0)
    end
  end

  struct SignalInfo
    getter name : String
    getter args : ::Array(SignalArgInfo)

    def initialize(@name : String, @args : ::Array(SignalArgInfo) = [] of SignalArgInfo)
    end
  end

  class ConstantInfo
    getter enum_name : String
    getter name : String
    getter value : Int64
    getter? is_bitfield : Bool

    def initialize(@enum_name : String, @name : String, @value : Int64, @is_bitfield : Bool = false)
    end
  end

  # Mixin module providing debounced config-hash change detection for `@[Tool]` procedural nodes.
  module ToolRebuildable
    @last_export_config_hash : UInt64 = 0_u64
    @pending_export_config_hash : UInt64 = 0_u64
    @tool_rebuild_elapsed : Float32 = -1.0_f32

    def tool_rebuild_debounce : Float32
      0.08_f32
    end

    def current_config_hash : UInt64
      export_config_hash
    end

    def request_rebuild : Void
      @last_export_config_hash = 0_u64
      @pending_export_config_hash = 0_u64
      @tool_rebuild_elapsed = -1.0_f32
    end

    def seed_tool_rebuild_hash!(only_if_zero : Bool = false) : Void
      return if only_if_zero && @last_export_config_hash != 0_u64
      h = current_config_hash
      @last_export_config_hash = h
      @pending_export_config_hash = h
    end

    def check_tool_rebuild(delta : Float64) : Bool
      h = current_config_hash
      if @last_export_config_hash == 0_u64 && @pending_export_config_hash == 0_u64
        @last_export_config_hash = h
        @pending_export_config_hash = h
        return true
      end
      if h != @pending_export_config_hash
        @pending_export_config_hash = h
        @tool_rebuild_elapsed = 0.0_f32
        if tool_rebuild_debounce <= 0.0_f32
          @last_export_config_hash = h
          @tool_rebuild_elapsed = -1.0_f32
          return true
        end
        return false
      end
      if @tool_rebuild_elapsed >= 0.0_f32
        @tool_rebuild_elapsed += delta.to_f32
        if @tool_rebuild_elapsed >= tool_rebuild_debounce
          @tool_rebuild_elapsed = -1.0_f32
          if @pending_export_config_hash != @last_export_config_hash
            @last_export_config_hash = @pending_export_config_hash
            return true
          end
        end
      end
      false
    end
  end

  # Registry to keep track of all user-defined nodes and classes
  class ClassRegistry
    class Entry
      getter class_name : String
      getter parent_name : String
      getter create_proc : (Void* -> Object)
      property is_tool : Bool
      property has_ready : Bool
      property has_process : Bool
      property has_physics_process : Bool
      property has_enter_tree : Bool
      property has_exit_tree : Bool
      property has_input : Bool
      property has_unhandled_input : Bool
      property has_unhandled_key_input : Bool
      property has_shortcut_input : Bool
      property has_gui_input : Bool
      property properties : ::Array(PropertyInfo)
      property signals : ::Array(SignalInfo)
      property constants : ::Array(ConstantInfo)
      property methods : ::Array(String) = [] of String
      property icon_path : String
      property is_abstract : Bool
      property rpc_methods : ::Array(NamedTuple(name: String, rpc_mode: Int32, transfer_mode: Int32, call_local: Bool, channel: Int32))
      property has_virtual_proc : (String -> Bool)? = nil
      property script_path : String = ""
      property is_autoload : Bool = false
      property autoload_name : String = ""
      property autoload_singleton : Bool = true
      property autoload_mount_tree : Bool = true
      property set_autoload_proc : (Object? -> Void)? = nil
      property init_proc : (-> Void)? = nil
      property deinit_proc : (-> Void)? = nil

      def has_virtual_method?(name : String) : Bool
        if proc = @has_virtual_proc
          return true if proc.call(name)
        end
        false
      end

      def initialize(
        @class_name : String,
        @parent_name : String,
        @create_proc : (Void* -> Object),
        @is_tool : Bool = false,
        @has_ready : Bool = false,
        @has_process : Bool = false,
        @has_physics_process : Bool = false,
        @has_enter_tree : Bool = false,
        @has_exit_tree : Bool = false,
        @has_input : Bool = false,
        @has_unhandled_input : Bool = false,
        @has_unhandled_key_input : Bool = false,
        @has_shortcut_input : Bool = false,
        @has_gui_input : Bool = false,
        @properties : ::Array(PropertyInfo) = [] of PropertyInfo,
        @signals : ::Array(SignalInfo) = [] of SignalInfo,
        @icon_path : String = "",
        @is_abstract : Bool = false,
        @rpc_methods : ::Array(NamedTuple(name: String, rpc_mode: Int32, transfer_mode: Int32, call_local: Bool, channel: Int32)) = [] of NamedTuple(name: String, rpc_mode: Int32, transfer_mode: Int32, call_local: Bool, channel: Int32),
        @has_virtual_proc : (String -> Bool)? = nil,
        @constants : ::Array(ConstantInfo) = [] of ConstantInfo,
        @methods : ::Array(String) = [] of String,
        @script_path : String = "",
        @is_autoload : Bool = false,
        @autoload_name : String = "",
        @autoload_singleton : Bool = true,
        @autoload_mount_tree : Bool = true,
        @set_autoload_proc : (Object? -> Void)? = nil,
        @init_proc : (-> Void)? = nil,
        @deinit_proc : (-> Void)? = nil,
      )
      end
    end

    class_getter entries = ::Array(Entry).new
    {% unless flag?(:release) || flag?(:libgodot_addon) || flag?(:no_editor) %}
      @@script_cache = Hash(String, CrystalScript).new

      def self.get_or_load_script(path : String, class_name : String, base_type : String = "Node", is_tool : Bool = false) : CrystalScript?
        return nil if path.empty? || path == "res://" || path == "res:///"
        if script = @@script_cache[path]?
          return script
        end
        # Prefer canonical cached script from Godot's ResourceLoader / ResourceCache
        begin
          res = Godot.load(path)
          if res && !res.pointer.null?
            cs = if alive = Bridge.find_alive_instance(res.pointer)
                   alive.as?(CrystalScript) || CrystalScript.new(res.pointer)
                 else
                   CrystalScript.new(res.pointer)
                 end
            if cs && !cs.pointer.null?
              cs.script_class_name = class_name if cs.script_class_name.empty?
              cs.script_base_type = base_type if cs.script_base_type.empty?
              cs.is_tool_script = is_tool if is_tool
              cs.sync_class_metadata
              @@script_cache[path] = cs
              return cs
            end
          end
        rescue
        end
        source = ""
        fs_path = path.starts_with?("res://") ? path.sub("res://", "") : path
        if !Godot::ProjectSettings.singleton_ptr.null?
          ps = Godot::ProjectSettings.new(Godot::ProjectSettings.singleton_ptr)
          glob_p = ps.call_str("globalize_path", path).gsub('\\', '/')
          fs_path = glob_p if !glob_p.empty? && File.exists?(glob_p)
        end
        if File.exists?(fs_path)
          source = File.read(fs_path) rescue ""
        end
        script = Godot.create(Godot::CrystalScript)
        return nil unless script
        script.script_path = path
        script.script_class_name = class_name
        script.script_base_type = base_type
        script.is_tool_script = is_tool
        script.source_code = source
        script.sync_class_metadata
        script.take_over_path(path) rescue script.call("take_over_path", path) rescue script.set_path_cache(path) rescue nil
        @@script_cache[path] = script
        script
      end
    {% else %}
      def self.get_or_load_script(path : String, class_name : String, base_type : String = "Node", is_tool : Bool = false) : Nil
        nil
      end
    {% end %}

    KNOWN_NODE_ROOTS = [
      "Node", "Node2D", "Node3D", "Control", "CanvasItem", "Viewport", "SubViewport", "Window",
      "CharacterBody2D", "CharacterBody3D", "RigidBody2D", "RigidBody3D", "StaticBody2D", "StaticBody3D",
      "AnimatableBody2D", "AnimatableBody3D", "Area2D", "Area3D", "CollisionObject2D", "CollisionObject3D",
      "CollisionShape2D", "CollisionShape3D", "CollisionPolygon2D", "CollisionPolygon3D",
      "Camera2D", "Camera3D", "VisualInstance3D", "GeometryInstance3D", "MeshInstance2D", "MeshInstance3D",
      "MultiMeshInstance2D", "MultiMeshInstance3D", "Sprite2D", "Sprite3D", "AnimatedSprite2D", "AnimatedSprite3D",
      "Light2D", "Light3D", "DirectionalLight2D", "DirectionalLight3D", "OmniLight3D", "SpotLight3D",
      "AudioStreamPlayer", "AudioStreamPlayer2D", "AudioStreamPlayer3D",
      "AnimationPlayer", "AnimationTree", "Timer", "HTTPRequest", "WorldEnvironment",
      "RayCast2D", "RayCast3D", "ShapeCast2D", "ShapeCast3D", "SpringArm3D",
      "Path2D", "Path3D", "PathFollow2D", "PathFollow3D", "Marker2D", "Marker3D",
      "Bone2D", "BoneAttachment3D", "Skeleton2D", "Skeleton3D",
      "GPUParticles2D", "GPUParticles3D", "CPUParticles2D", "CPUParticles3D",
      "NavigationAgent2D", "NavigationAgent3D", "NavigationRegion2D", "NavigationRegion3D",
      "CanvasLayer", "ParallaxBackground", "ParallaxLayer", "TileMap", "TileMapLayer", "GridMap",
      "CSGShape3D", "CSGBox3D", "CSGCylinder3D", "CSGSphere3D", "CSGMesh3D", "CSGPolygon3D", "CSGCombiner3D",
      "Label", "Label3D", "RichTextLabel", "Button", "BaseButton", "TextureButton", "CheckBox", "CheckButton",
      "LineEdit", "TextEdit", "CodeEdit", "Panel", "PanelContainer", "Container", "BoxContainer",
      "VBoxContainer", "HBoxContainer", "GridContainer", "MarginContainer", "ScrollContainer",
      "CenterContainer", "SplitContainer", "HSplitContainer", "VSplitContainer", "TabContainer", "TabBar",
      "TextureRect", "ColorRect", "NinePatchRect", "ProgressBar", "Slider", "HSlider", "VSlider", "SpinBox",
      "OptionButton", "MenuButton", "Popup", "PopupMenu", "PopupPanel", "AcceptDialog", "ConfirmationDialog",
      "FileDialog", "Tree", "ItemList", "GraphEdit", "GraphNode", "SubViewportContainer",
      "RemoteTransform2D", "RemoteTransform3D", "VisibleOnScreenNotifier2D", "VisibleOnScreenNotifier3D",
      "Joint2D", "Joint3D", "PinJoint2D", "PinJoint3D", "HingeJoint3D", "SliderJoint3D", "ConeTwistJoint3D", "Generic6DOFJoint3D",
    ]

    def self.is_node_type?(type_name : String) : Bool
      clean = type_name.gsub(/^(::)?Godot::/, "").gsub(/\?$/, "").strip
      return false if clean.empty? || clean == "Object" || clean == "Variant" || clean == "RefCounted" || clean == "Resource"
      return true if KNOWN_NODE_ROOTS.includes?(clean)
      cur = clean
      depth = 0
      while (entry = find(cur)) && depth < 32
        depth += 1
        p_clean = entry.parent_name.gsub(/^(::)?Godot::/, "").strip
        return true if KNOWN_NODE_ROOTS.includes?(p_clean)
        return false if p_clean == "Resource" || p_clean == "RefCounted" || p_clean == "Object"
        cur = p_clean
      end
      false
    end

    def self.normalize_entry_properties(entry : Entry) : Void
      entry.properties.each_with_index do |p, idx|
        if p.variant_type == 24 && (p.hint == 0_u32 || p.hint == 17_u32)
          if is_node_type?(p.type_name)
            p.hint = 34_u32
            p.hint_string = p.type_name.gsub(/^(::)?Godot::/, "").gsub(/\?$/, "").strip
            entry.properties[idx] = p
          end
        end
      end
    end

    def self.has_ancestor_property?(entry : Entry, prop_name : String) : Bool
      cur = entry.parent_name
      while parent = find(cur)
        return true if parent.properties.any? { |p| p.name == prop_name }
        cur = parent.parent_name
      end
      false
    end

    def self.register(entry : Entry)
      if existing = find(entry.class_name)
        entry.properties.each do |p|
          next if has_ancestor_property?(existing, p.name)
          existing.properties << p unless existing.properties.any? { |ep| ep.name == p.name }
        end
        entry.signals.each do |s|
          existing.signals << s unless existing.signals.any? { |es| es.name == s.name }
        end
        entry.constants.each do |c|
          existing.constants << c unless existing.constants.any? { |ec| ec.name == c.name }
        end
        entry.rpc_methods.each do |r|
          existing.rpc_methods << r unless existing.rpc_methods.any? { |er| er[:name] == r[:name] }
        end
        existing.is_tool ||= entry.is_tool
        existing.has_ready ||= entry.has_ready
        existing.has_process ||= entry.has_process
        existing.has_physics_process ||= entry.has_physics_process
        existing.has_enter_tree ||= entry.has_enter_tree
        existing.has_exit_tree ||= entry.has_exit_tree
        existing.has_input ||= entry.has_input
        existing.has_unhandled_input ||= entry.has_unhandled_input
        existing.has_unhandled_key_input ||= entry.has_unhandled_key_input
        existing.has_shortcut_input ||= entry.has_shortcut_input
        existing.has_gui_input ||= entry.has_gui_input
        if existing.script_path.empty? && !entry.script_path.empty?
          existing.script_path = entry.script_path
        end
        if entry.is_autoload
          existing.is_autoload = true
          existing.autoload_singleton = entry.autoload_singleton
          existing.autoload_mount_tree = entry.autoload_mount_tree
          if !entry.autoload_name.empty?
            existing.autoload_name = entry.autoload_name
          end
          if !entry.set_autoload_proc.nil?
            existing.set_autoload_proc = entry.set_autoload_proc
          end
        end
        if !entry.init_proc.nil?
          existing.init_proc = entry.init_proc
        end
        if !entry.deinit_proc.nil?
          existing.deinit_proc = entry.deinit_proc
        end
        @@entries.each { |e| normalize_entry_properties(e) }
        return
      end
      if parent = find(entry.parent_name)
        entry.is_tool ||= parent.is_tool
        entry.has_ready ||= parent.has_ready
        entry.has_process ||= parent.has_process
        entry.has_physics_process ||= parent.has_physics_process
        entry.has_enter_tree ||= parent.has_enter_tree
        entry.has_exit_tree ||= parent.has_exit_tree
        entry.has_input ||= parent.has_input
        entry.has_unhandled_input ||= parent.has_unhandled_input
        entry.has_unhandled_key_input ||= parent.has_unhandled_key_input
        entry.has_shortcut_input ||= parent.has_shortcut_input
        entry.has_gui_input ||= parent.has_gui_input
      end
      @@entries << entry
      @@entries.each { |e| normalize_entry_properties(e) }
    end

    def self.find(name : String) : Entry?
      @@entries.find { |e| e.class_name == name }
    end

    def self.cleanup : Void
      {% unless flag?(:release) || flag?(:libgodot_addon) || flag?(:no_editor) %}
        @@script_cache.each_value do |sc|
          sc.destroy rescue nil
        end
        @@script_cache.clear
      {% end %}
    end
  end
end

# The primary `node` macro:
# Usage:
#   node MyNode
#   node MyNode do
#     # defaults to Godot::Node
#   end
#
#   node Player < CharacterBody3D
#   node Player < CharacterBody3D do
#     # inherits Godot::CharacterBody3D
#   end
# Expressive loader macro to ensure Lapis engine bindings are loaded
# without duplicate require cycles or missing dependency errors
macro ensure_lapis
  {% unless @top_level.has_constant?(:Godot) %}
    require "lapis"
  {% end %}
end

# Instantiates a Godot object or custom node and configures its properties and methods in a block or kwargs.
#
# Supports:
# 1. Keyword properties: `create Sprite2D, position: Vector2.new(10, 20), centered: true`
# 2. Block property setters: `create Sprite2D do position = Vector2.new(10, 20); centered = true end`
# 3. Method dispatches: `create Sprite2D do add_to_group("sprites"); rotate(0.5) end`
# 4. Mixed kwargs and block: `create Sprite2D, centered: true do position = Vector2.new(10, 20) end`
macro create(type, **kwargs, &block)
  %inst = ::Godot.create({{type}})
  {% for k, v in kwargs %}
    %inst.{{k}} = {{v}}
  {% end %}
  {% if block && !block.body.is_a?(Nop) %}
    {% stmts = block.body.is_a?(Expressions) ? block.body.expressions : [block.body] %}
    {% for s in stmts %}
      {% if s.is_a?(Assign) %}
        %inst.{{s.target}} = {{s.value}}
      {% elsif s.is_a?(Call) %}
        %inst.{{s.name}}({{s.args.splat}})
      {% end %}
    {% end %}
  {% end %}
  %inst
end

# Idiomatic alias for `create`
macro build(type, **kwargs, &block)
  create({{type}}, {{kwargs.double_splat}}) {{block}}
end

# Instantiates a node, configures it, and attaches it as a child to the specified parent
# (defaults to `self` if inside a Node method, or current scene / root).
macro spawn_node(type, under = nil, **kwargs, &block)
  %parent = {% if under %}{{under}}{% else %}self{% end %}
  %inst = create({{type}}, {{kwargs.double_splat}}) {{block}}
  %parent.add_child(%inst)
  %inst
end

# Contextual alias for `spawn_node`
macro spawn_child(type, under = nil, **kwargs, &block)
  spawn_node({{type}}, under: {{under}}, {{kwargs.double_splat}}) {{block}}
end

# Declarative alias for `spawn_node`
macro create_child(type, under = nil, **kwargs, &block)
  spawn_node({{type}}, under: {{under}}, {{kwargs.double_splat}}) {{block}}
end

# Loads a PackedScene (.tscn) and instantiates it as wrapper type T with configuration
macro instantiate(path, as type = Godot::Node, **kwargs, &block)
  %scene = ::Godot.load({{path}}).as(::Godot::PackedScene)
  %inst = %scene.instantiate_as({{type}})
  {% for k, v in kwargs %}
    %inst.{{k}} = {{v}}
  {% end %}
  {% if block && !block.body.is_a?(Nop) %}
    {% stmts = block.body.is_a?(Expressions) ? block.body.expressions : [block.body] %}
    {% for s in stmts %}
      {% if s.is_a?(Assign) %}
        %inst.{{s.target}} = {{s.value}}
      {% elsif s.is_a?(Call) %}
        %inst.{{s.name}}({{s.args.splat}})
      {% end %}
    {% end %}
  {% end %}
  %inst
end

# Loads a PackedScene (.tscn), instantiates it as wrapper type T, and attaches it as a child to the parent
macro instantiate_child(path, under = nil, as type = Godot::Node, **kwargs, &block)
  %parent = {% if under %}{{under}}{% else %}self{% end %}
  %inst = instantiate({{path}}, as: {{type}}, {{kwargs.double_splat}}) {{block}}
  %parent.add_child(%inst)
  %inst
end

# Context-aware one-shot audio playback macro:
# - Inspects `@type` at compile-time:
#   * `@type <= Godot::Node2D` -> emits AudioStreamPlayer2D with global_position
#   * `@type <= Godot::Node3D` -> emits AudioStreamPlayer3D with global_position
#   * Otherwise -> emits non-spatial AudioStreamPlayer
# - If explicit `at:` coordinate is passed (Vector2 or Vector3), spatializes appropriately
# - Automatically preloads or loads the AudioStream
# - Sets kwargs properties (e.g. pitch_scale: 1.2, volume_db: -5.0, bus: "SFX")
# - Executes inline configuration block (e.g. do pitch_scale = 1.2 end)
# - Attaches to active scene root (`current_scene || root`) so audio survives caller deletion!
# - Connects finished.once { queue_free } for automatic memory cleanup
# - Returns the strongly-typed audio player
macro play_sound(stream, at = nil, under = nil, **kwargs, &block)
  %s_val = {{stream}}
  %stream = %s_val.is_a?(String) ? (::Godot::PreloadCache.get_or_load(%s_val, ::Godot::AudioStream)) : %s_val.as(::Godot::AudioStream)

  {% if at %}
    %at_pos = {{at}}
    %player = if %at_pos.is_a?(::Godot::Vector3)
                %p3d = ::Godot.create(::Godot::AudioStreamPlayer3D)
                %p3d.global_position = %at_pos
                %p3d
              elsif %at_pos.is_a?(::Godot::Vector2)
                %p2d = ::Godot.create(::Godot::AudioStreamPlayer2D)
                %p2d.global_position = %at_pos
                %p2d
              else
                ::Godot.create(::Godot::AudioStreamPlayer)
              end
  {% elsif @type <= Godot::Node2D %}
    %player = ::Godot.create(::Godot::AudioStreamPlayer2D)
    %player.global_position = self.global_position
  {% elsif @type <= Godot::Node3D %}
    %player = ::Godot.create(::Godot::AudioStreamPlayer3D)
    %player.global_position = self.global_position
  {% else %}
    %player = ::Godot.create(::Godot::AudioStreamPlayer)
  {% end %}

  %player.stream = %stream
  {% for k, v in kwargs %}
    %player.{{k}} = {{v}}
  {% end %}

  {% if block && !block.body.is_a?(Nop) %}
    {% stmts = block.body.is_a?(Expressions) ? block.body.expressions : [block.body] %}
    {% for s in stmts %}
      {% if s.is_a?(Assign) %}
        %player.{{s.target}} = {{s.value}}
      {% elsif s.is_a?(Call) %}
        %player.{{s.name}}({{s.args.splat}})
      {% end %}
    {% end %}
  {% end %}

  %host = {% if under %}
            {{under}}
          {% else %}
            (if %tree = ::Godot.get_tree?
               %tree.current_scene || %tree.root
             else
               self.topmost_parent
             end)
          {% end %}
  %host.add_child(%player)

  %player.finished.once do
    %player.queue_free
  end

  %player.play
  %player
end

# Declarative constructor hook for Godot classes (`resource`, `resource_card`, `node`,
# `node2d`, `node3d`, `gdclass`, `gmodule`, and `Godot::Object` subclasses).
#
# Abstracts away the low-level `def initialize(pointer : Void* = Pointer(Void).null)`
# and `super(pointer)` boilerplate while automatically preserving engine pointer
# adoption, parent constructor chaining (`super` / `previous_def`), and Crystal's
# definite-assignment checks for non-nilable instance variables.
#
# ### Examples:
# ```crystal
# resource PotionDef < IngredientDef do
#   godot_initialize do
#     @is_potion = true
#     @flask_id = "test_tube" if @flask_id.empty?
#   end
# end
#
# # Parameterized constructor overload (automatically preserves the zero-arg / Void* engine constructor):
# resource CustomScript < Script do
#   godot_initialize(path : String, source : String = "") do
#     set_script_path(path) unless path.empty?
#     set_source_code(source) unless source.empty?
#   end
# end
# ```
macro godot_initialize(*args, &block)
  {% type_key = @type.name.stringify %}
  {% unless ::Godot::GODOT_INIT_BODIES[type_key] %}
    {% ::Godot::GODOT_INIT_BODIES[type_key] = [] of ASTNode %}
  {% end %}
  {% has_own_ptr_init = @type.methods.any? { |m| m.name.stringify == "initialize" && m.args.size == 1 && (m.args[0].restriction.stringify.includes?("Void*") || m.args[0].restriction.stringify.includes?("Pointer(Void)")) } %}
  {% prior_body_count = ::Godot::GODOT_INIT_BODIES[type_key].size %}
  {% if args.empty? %}
    {% if block && !block.is_a?(Nop) && !block.body.is_a?(Nop) %}
      {% ::Godot::GODOT_INIT_BODIES[type_key] << block.body %}
      def initialize(__godot_ptr : Void* = Pointer(Void).null)
        {% if has_own_ptr_init && prior_body_count == 0 %}
          previous_def(__godot_ptr)
          {{ block.body }}
        {% else %}
          super(__godot_ptr)
          {% for body_item in ::Godot::GODOT_INIT_BODIES[type_key] %}
            {{ body_item }}
          {% end %}
        {% end %}
      end
    {% elsif !has_own_ptr_init %}
      def initialize(__godot_ptr : Void* = Pointer(Void).null)
        super(__godot_ptr)
      end
    {% end %}
  {% else %}
    {%
      clean_args = [] of ASTNode
      ivar_assigns = [] of ASTNode
      default_local_binds = [] of ASTNode
      all_have_defaults = true
      args.each do |arg|
        if arg.is_a?(TypeDeclaration)
          has_def = arg.value && !arg.value.is_a?(Nop)
          all_have_defaults = false unless has_def
          v_str = arg.var.stringify
          plain = v_str.starts_with?("@") ? v_str[1..-1].id : arg.var.id
          if v_str.starts_with?("@")
            ivar_assigns << {v_str.id, plain}
          end
          if has_def
            clean_args << "#{plain} : #{arg.type} = #{arg.value}".id
            default_local_binds << {plain, arg.type, arg.value}
          else
            clean_args << "#{plain} : #{arg.type}".id
          end
        elsif arg.is_a?(Assign)
          t_str = arg.target.stringify
          plain = t_str.starts_with?("@") ? t_str[1..-1].id : arg.target.id
          if t_str.starts_with?("@")
            ivar_assigns << {t_str.id, plain}
          end
          clean_args << "#{plain} = #{arg.value}".id
          default_local_binds << {plain, nil, arg.value}
        else
          all_have_defaults = false
          v_str = arg.stringify
          plain = v_str.starts_with?("@") ? v_str[1..-1].id : arg.id
          if v_str.starts_with?("@")
            ivar_assigns << {v_str.id, plain}
          end
          clean_args << plain
        end
      end
    %}
    {% if all_have_defaults && !has_own_ptr_init %}
      def initialize(__godot_ptr : Void*)
        super(__godot_ptr)
        {% for prior_body in ::Godot::GODOT_INIT_BODIES[type_key] %}
          {{ prior_body }}
        {% end %}
        {% for bind in default_local_binds %}
          {% if bind[1] %}
            {{ bind[0] }} : {{ bind[1] }} = {{ bind[2] }}
          {% else %}
            {{ bind[0] }} = {{ bind[2] }}
          {% end %}
        {% end %}
        {% for pair in ivar_assigns %}
          {{ pair[0] }} = {{ pair[1] }}
        {% end %}
        {% if block && !block.body.is_a?(Nop) %}
          {{ block.body }}
        {% end %}
      end

      def initialize({{ clean_args.splat }}, *, __godot_ptr : Void* = Pointer(Void).null)
        super(__godot_ptr)
        {% for prior_body in ::Godot::GODOT_INIT_BODIES[type_key] %}
          {{ prior_body }}
        {% end %}
        {% for pair in ivar_assigns %}
          {{ pair[0] }} = {{ pair[1] }}
        {% end %}
        {% if block && !block.body.is_a?(Nop) %}
          {{ block.body }}
        {% end %}
      end
    {% else %}
      {% unless has_own_ptr_init %}
        def initialize(__godot_ptr : Void* = Pointer(Void).null)
          super(__godot_ptr)
        end
      {% end %}

      def initialize({{ clean_args.splat }}, *, __godot_ptr : Void* = Pointer(Void).null)
        super(__godot_ptr)
        {% for prior_body in ::Godot::GODOT_INIT_BODIES[type_key] %}
          {{ prior_body }}
        {% end %}
        {% for pair in ivar_assigns %}
          {{ pair[0] }} = {{ pair[1] }}
        {% end %}
        {% if block && !block.body.is_a?(Nop) %}
          {{ block.body }}
        {% end %}
      end
    {% end %}
  {% end %}
end

# Expressive convenience macro for 2D scene nodes defaulting to Godot::Node2D
macro node2d(decl)
  node2d {{decl}} do
  end
end

macro node2d(decl, &block)
  {% if decl.is_a?(Call) && decl.name == "<" %}
    node {{decl}} do
      {{block.body}}
    end
  {% else %}
    {% if decl.resolve? %}
      node {{decl}} do
        {{block.body}}
      end
    {% else %}
      node {{decl}} < Godot::Node2D do
        {{block.body}}
      end
    {% end %}
  {% end %}
end

# Expressive convenience macro for 3D spatial nodes defaulting to Godot::Node3D
macro node3d(decl)
  node3d {{decl}} do
  end
end

macro node3d(decl, &block)
  {% if decl.is_a?(Call) && decl.name == "<" %}
    node {{decl}} do
      {{block.body}}
    end
  {% else %}
    {% if decl.resolve? %}
      node {{decl}} do
        {{block.body}}
      end
    {% else %}
      node {{decl}} < Godot::Node3D do
        {{block.body}}
      end
    {% end %}
  {% end %}
end

# Enables automatic debounced config-hash change detection and `rebuild_geometry` invocation
# on a `@[Tool]` node.
macro tool_rebuild(debounce = 0.08_f32)
  include ::Godot::ToolRebuildable

  def tool_rebuild_debounce : Float32
    ({{debounce}}).to_f32
  end
end

macro node(decl)
  node {{decl}} do
  end
end

macro node(decl, &block)
  {% if decl.is_a?(Call) && decl.name == "<" %}
    {% class_name = decl.receiver %}
    {% raw_parent = decl.args[0] %}
    {% if raw_parent.stringify.includes?("::") %}
      {% parent_name = raw_parent %}
      {% base_godot_name = raw_parent.stringify.split("::").last %}
    {% elsif Godot.has_constant?(raw_parent.stringify) %}
      {% parent_name = "Godot::#{raw_parent}".id %}
      {% base_godot_name = raw_parent.stringify %}
    {% else %}
      {% parent_name = raw_parent %}
      {% base_godot_name = raw_parent.stringify %}
    {% end %}
  {% else %}
    {% class_name = decl %}
    {% parent_name = "Godot::Node".id %}
    {% base_godot_name = "Node" %}
  {% end %}
  {% is_reopen = class_name.resolve? != nil %}
  {% has_prev_node_reg = is_reopen && class_name.resolve.class.methods.map(&.name.stringify).includes?("_godot_register_node_class") %}

  {%
    has_ready = false
    has_ready_def = false
    has_process = false
    has_process_def = false
    has_tool_rebuild = false
    has_physics_process = false
    has_enter_tree = false
    has_exit_tree = false
    has_build = false
    has_draw = false
    has_input = false
    has_unhandled_input = false
    has_unhandled_key_input = false
    has_shortcut_input = false
    has_gui_input = false
    has_custom_virtual_with_data = false
    is_tool_class = (base_godot_name == "EditorPlugin" || parent_name.stringify.includes?("EditorPlugin"))
    is_abstract_class = false
    is_static_unload = false
    is_autoload_class = false
    autoload_name = ""
    autoload_singleton = true
    autoload_mount_tree = true
    class_icon_path = ""
    script_path_override = ""
    src_file = if !decl.is_a?(Nop) && decl.filename && !decl.filename.ends_with?("macros.cr")
                 decl.filename
               elsif !block.is_a?(Nop) && !block.body.is_a?(Nop) && block.body.filename && !block.body.filename.ends_with?("macros.cr")
                 block.body.filename
               elsif !block.is_a?(Nop) && block.filename
                 block.filename
               elsif !decl.is_a?(Nop) && decl.filename
                 decl.filename
               else
                 __FILE__
               end
    props = [] of Nil
    sigs = [] of Nil
    sig_param_types = {} of StringLiteral => ArrayLiteral(ASTNode)
    def_param_types = {} of StringLiteral => ArrayLiteral(ASTNode)
    pending_on_signal_annos = [] of ASTNode
    self_static_signals = [] of Nil
    ready_static_signals = [] of Nil
    methods_doc = [] of Nil
    onready_props = [] of Nil
    rpc_methods = [] of Nil
    node_groups = [] of Nil
    user_methods = [] of Nil
    callable_method_names = [] of StringLiteral
    callable_methods_0 = [] of StringLiteral
    callable_methods_1 = [] of TupleLiteral
    callable_methods_1_names = [] of StringLiteral
    callable_methods_2 = [] of TupleLiteral
    callable_methods_2_names = [] of StringLiteral
    shader_uniforms = [] of Nil
    tool_buttons = [] of Nil
    class_constants = [] of Nil
    included_modules = [] of Nil
    local_enums = {} of StringLiteral => BoolLiteral
    class_doc = ""
    raw_stmts = if block.is_a?(Nop)
                  [] of Nil
                elsif block.body.is_a?(Expressions)
                  block.body.expressions
                elsif block.body.is_a?(Nop)
                  [] of Nil
                else
                  [block.body]
                end

    stmts_items = [] of Nil
    raw_stmts.each do |s|
      if s.is_a?(Call) && s.name.stringify == "export_category" && s.block && !s.block.is_a?(Nop)
        cat_name = s.args[0].is_a?(StringLiteral) ? s.args[0] : s.args[0].id.stringify
        stmts_items << {:category_start, cat_name}
        inner_cat = s.block.body.is_a?(Expressions) ? s.block.body.expressions : (s.block.body.is_a?(Nop) ? [] of Nil : [s.block.body])
        inner_cat.each do |s2|
          if s2.is_a?(Call) && s2.name.stringify == "export_group" && s2.block && !s2.block.is_a?(Nop)
            grp_name = s2.args[0].is_a?(StringLiteral) ? s2.args[0] : s2.args[0].id.stringify
            pfx = ""
            if s2.named_args
              s2.named_args.each do |na|
                if na.name.stringify == "prefix"
                  pfx = na.value.is_a?(StringLiteral) ? na.value : na.value.id.stringify
                end
              end
            end
            if pfx.empty? && s2.args.size > 1
              pfx = s2.args[1].is_a?(StringLiteral) ? s2.args[1] : s2.args[1].id.stringify
            end
            stmts_items << {:group_start, grp_name, pfx}
            inner_grp = s2.block.body.is_a?(Expressions) ? s2.block.body.expressions : (s2.block.body.is_a?(Nop) ? [] of Nil : [s2.block.body])
            inner_grp.each do |s3|
              if s3.is_a?(Call) && s3.name.stringify == "export_subgroup" && s3.block && !s3.block.is_a?(Nop)
                sub_name = s3.args[0].is_a?(StringLiteral) ? s3.args[0] : s3.args[0].id.stringify
                sub_pfx = ""
                if s3.named_args
                  s3.named_args.each do |sna|
                    if sna.name.stringify == "prefix"
                      sub_pfx = sna.value.is_a?(StringLiteral) ? sna.value : sna.value.id.stringify
                    end
                  end
                end
                if sub_pfx.empty? && s3.args.size > 1
                  sub_pfx = s3.args[1].is_a?(StringLiteral) ? s3.args[1] : s3.args[1].id.stringify
                end
                stmts_items << {:subgroup_start, sub_name, sub_pfx}
                inner_sub = s3.block.body.is_a?(Expressions) ? s3.block.body.expressions : (s3.block.body.is_a?(Nop) ? [] of Nil : [s3.block.body])
                inner_sub.each do |s4|
                  stmts_items << {:stmt, s4}
                end
                stmts_items << {:subgroup_end}
              else
                stmts_items << {:stmt, s3}
              end
            end
            stmts_items << {:group_end}
          else
            stmts_items << {:stmt, s2}
          end
        end
      elsif s.is_a?(Call) && s.name.stringify == "export_group" && s.block && !s.block.is_a?(Nop)
        grp_name = s.args[0].is_a?(StringLiteral) ? s.args[0] : s.args[0].id.stringify
        pfx = ""
        if s.named_args
          s.named_args.each do |na|
            if na.name.stringify == "prefix"
              pfx = na.value.is_a?(StringLiteral) ? na.value : na.value.id.stringify
            end
          end
        end
        if pfx.empty? && s.args.size > 1
          pfx = s.args[1].is_a?(StringLiteral) ? s.args[1] : s.args[1].id.stringify
        end
        stmts_items << {:group_start, grp_name, pfx}
        inner_grp = s.block.body.is_a?(Expressions) ? s.block.body.expressions : (s.block.body.is_a?(Nop) ? [] of Nil : [s.block.body])
        inner_grp.each do |s3|
          if s3.is_a?(Call) && s3.name.stringify == "export_subgroup" && s3.block && !s3.block.is_a?(Nop)
            sub_name = s3.args[0].is_a?(StringLiteral) ? s3.args[0] : s3.args[0].id.stringify
            sub_pfx = ""
            if s3.named_args
              s3.named_args.each do |sna|
                if sna.name.stringify == "prefix"
                  sub_pfx = sna.value.is_a?(StringLiteral) ? sna.value : sna.value.id.stringify
                end
              end
            end
            if sub_pfx.empty? && s3.args.size > 1
              sub_pfx = s3.args[1].is_a?(StringLiteral) ? s3.args[1] : s3.args[1].id.stringify
            end
            stmts_items << {:subgroup_start, sub_name, sub_pfx}
            inner_sub = s3.block.body.is_a?(Expressions) ? s3.block.body.expressions : (s3.block.body.is_a?(Nop) ? [] of Nil : [s3.block.body])
            inner_sub.each do |s4|
              stmts_items << {:stmt, s4}
            end
            stmts_items << {:subgroup_end}
          else
            stmts_items << {:stmt, s3}
          end
        end
        stmts_items << {:group_end}
      elsif s.is_a?(Call) && s.name.stringify == "export_subgroup" && s.block && !s.block.is_a?(Nop)
        sub_name = s.args[0].is_a?(StringLiteral) ? s.args[0] : s.args[0].id.stringify
        sub_pfx = ""
        if s.named_args
          s.named_args.each do |sna|
            if sna.name.stringify == "prefix"
              sub_pfx = sna.value.is_a?(StringLiteral) ? sna.value : sna.value.id.stringify
            end
          end
        end
        if sub_pfx.empty? && s.args.size > 1
          sub_pfx = s.args[1].is_a?(StringLiteral) ? s.args[1] : s.args[1].id.stringify
        end
        stmts_items << {:subgroup_start, sub_name, sub_pfx}
        inner_sub = s.block.body.is_a?(Expressions) ? s.block.body.expressions : (s.block.body.is_a?(Nop) ? [] of Nil : [s.block.body])
        inner_sub.each do |s4|
          stmts_items << {:stmt, s4}
        end
        stmts_items << {:subgroup_end}
      else
        stmts_items << {:stmt, s}
      end
    end
    last_anno = nil

    # Extract source file text to harvest doc comments
    src_content = read_file(src_file)
    src_lines = src_content.split("\n")
    comment_accum = ""
    in_target_node = false
    node_processed = false
    node_depth = 0
    extracted_prop_docs = {} of StringLiteral => StringLiteral
    extracted_sig_docs = {} of StringLiteral => StringLiteral
    extracted_method_docs = {} of StringLiteral => StringLiteral
    extracted_aliases = {} of StringLiteral => ArrayLiteral(StringLiteral)
    src_lines.each do |al_line|
      al_s = al_line.strip
      if al_s.starts_with?("alias ") && al_s.includes?("=")
        al_parts = al_s.gsub(/^alias\s+/, "").split("=")
        al_name = al_parts[0].strip
        al_rhs = al_parts[1].strip
        if al_rhs.includes?("|")
          al_types = [] of StringLiteral
          al_rhs.split("|").each do |al_tp|
            al_types << al_tp.strip
          end
          extracted_aliases[al_name] = al_types
        end
      end
    end
  %}

  {% for s_line in src_lines %}
    {% if !node_processed %}
      {% s_stripped = s_line.strip %}
      {% if s_stripped.starts_with?("#") %}
        {% s_text = s_stripped.gsub(/^#+\s*/, "") %}
        {% if !s_text.starts_with?("=") && !s_text.starts_with?("-") && !s_text.empty? %}
          {% comment_accum = comment_accum.empty? ? s_text : comment_accum + " " + s_text %}
        {% end %}
      {% elsif s_stripped.empty? %}
        {% comment_accum = "" %}
      {% elsif !in_target_node && (s_stripped.starts_with?("node " + class_name.stringify) || s_stripped.includes?("node " + class_name.stringify + " ") || s_stripped.includes?("node " + class_name.stringify + "<") || s_stripped.starts_with?("resource " + class_name.stringify) || s_stripped.includes?("resource " + class_name.stringify + " ") || s_stripped.includes?("resource " + class_name.stringify + "<") || s_stripped.starts_with?("gdclass " + class_name.stringify) || s_stripped.includes?("gdclass " + class_name.stringify + " ") || s_stripped.includes?("gdclass " + class_name.stringify + "<")) %}
        {% if class_doc.empty? %}
          {% class_doc = comment_accum %}
        {% end %}
        {% comment_accum = "" %}
        {% if flag?(:release) || flag?(:no_doc) || flag?(:no_editor_docs) %}
          {% node_processed = true %}
        {% else %}
          {% in_target_node = true %}
          {% node_depth = 1 %}
        {% end %}
      {% elsif !in_target_node %}
        {% if s_stripped.starts_with?("@[Icon(") %}
          {% class_icon_path = s_stripped.gsub(/^@\[Icon\(\"/, "").gsub(/\"\)\].*/, "") %}
        {% elsif s_stripped.starts_with?("@[Abstract]") %}
          {% is_abstract_class = true %}
        {% elsif s_stripped.starts_with?("@[Tool]") %}
          {% is_tool_class = true %}
        {% elsif s_stripped.starts_with?("@[StaticUnload]") %}
          {% is_static_unload = true %}
        {% elsif s_stripped.starts_with?("@[ScriptPath(") %}
          {% script_path_override = s_stripped.gsub(/^@\[ScriptPath\(\"/, "").gsub(/\"\)\].*/, "") %}
        {% elsif s_stripped.starts_with?("@[Autoload") %}
          {% is_autoload_class = true %}
          {% if s_stripped.includes?("name:") %}
            {% autoload_name = s_stripped.gsub(/.*name:\s*\"/, "").gsub(/\".*/, "") %}
          {% elsif s_stripped.includes?("(\"") %}
            {% autoload_name = s_stripped.gsub(/^@\[Autoload\(\"/, "").gsub(/\"\).*/, "") %}
          {% end %}
          {% if s_stripped.includes?("singleton: false") %}
            {% autoload_singleton = false %}
          {% end %}
          {% if s_stripped.includes?("mount_tree: false") || s_stripped.includes?("scene_tree: false") %}
            {% autoload_mount_tree = false %}
          {% end %}
        {% elsif !s_stripped.starts_with?("@") && !s_stripped.empty? %}
          {% comment_accum = "" %}
          {% class_icon_path = "" %}
          {% script_path_override = "" %}
          {% is_abstract_class = false %}
          {% is_tool_class = false %}
          {% is_static_unload = false %}
          {% is_autoload_class = false %}
          {% autoload_name = "" %}
          {% autoload_singleton = true %}
          {% autoload_mount_tree = true %}
        {% end %}
      {% elsif in_target_node %}
        {% if s_stripped.starts_with?("property ") %}
          {% p_var = s_stripped.gsub(/^property\s+/, "").gsub(/\s*[:=].*/, "") %}
          {% extracted_prop_docs[p_var] = comment_accum %}
          {% comment_accum = "" %}
        {% elsif s_stripped.starts_with?("signal ") %}
          {% s_var = s_stripped.gsub(/^signal\s+/, "").gsub(/\s*[(:].*/, "") %}
          {% extracted_sig_docs[s_var] = comment_accum %}
          {% comment_accum = "" %}
        {% elsif s_stripped.starts_with?("def ") || s_stripped.starts_with?("def self.") %}
          {% m_var = s_stripped.gsub(/^def\s+(self\.)?/, "").gsub(/\s*[(:].*/, "") %}
          {% extracted_method_docs[m_var] = comment_accum %}
          {% comment_accum = "" %}
          {% node_depth = node_depth + 1 %}
        {% elsif s_stripped.starts_with?("if ") || s_stripped.starts_with?("unless ") || s_stripped.starts_with?("while ") || s_stripped.starts_with?("until ") || s_stripped.starts_with?("case ") || s_stripped.starts_with?("begin") || s_stripped.gsub(/\s*#.*$/, "").ends_with?(" do") || s_stripped.includes?(" do |") %}
          {% node_depth = node_depth + 1 %}
          {% comment_accum = "" %}
        {% elsif s_stripped == "end" %}
          {% node_depth = node_depth - 1 %}
          {% if node_depth <= 0 %}
            {% in_target_node = false %}
            {% node_processed = true %}
          {% end %}
          {% comment_accum = "" %}
        {% elsif !s_stripped.starts_with?("@") && !s_stripped.empty? %}
          {% comment_accum = "" %}
        {% end %}
      {% else %}
        {% comment_accum = "" %}
      {% end %}
    {% end %}
  {% end %}

  {% if base_godot_name == "EditorPlugin" || parent_name.stringify.includes?("EditorPlugin") %}
    {% is_tool_class = true %}
  {% end %}
  {% has_custom_self_create = false %}
  {% has_custom_self_build = false %}
  {% has_godot_init_macro = false %}
  {% has_ptr_init_def = false %}
  {% has_bare_init_def = false %}

  {% for item_entry in stmts_items %}
    {% if item_entry[0] == :category_start %}
      {% props << {:category, item_entry[1], ""} %}
    {% elsif item_entry[0] == :group_start %}
      {% props << {:group, item_entry[1], item_entry[2]} %}
    {% elsif item_entry[0] == :group_end %}
      {% props << {:group, "", ""} %}
    {% elsif item_entry[0] == :subgroup_start %}
      {% props << {:subgroup, item_entry[1], item_entry[2]} %}
    {% elsif item_entry[0] == :subgroup_end %}
      {% props << {:subgroup, "", ""} %}
    {% elsif item_entry[0] == :stmt %}
      {% stmt = item_entry[1] %}
      {% if stmt.class_name.id == "Annotation" %}
        {% anno_name = stmt.name.names.last.stringify %}
        {% if anno_name == "Doc" %}
          {% class_doc = stmt.args[0].stringify %}
        {% elsif anno_name == "Tool" %}
          {% is_tool_class = true %}
        {% elsif anno_name == "Icon" %}
          {% class_icon_path = stmt.args[0].stringify %}
        {% elsif anno_name == "Abstract" %}
          {% is_abstract_class = true %}
        {% elsif anno_name == "StaticUnload" %}
          {% is_static_unload = true %}
        {% elsif anno_name == "Autoload" %}
          {% is_autoload_class = true %}
          {% if stmt.named_args %}
            {% for na in stmt.named_args %}
              {% if na.name.stringify == "name" %}
                {% autoload_name = na.value.is_a?(StringLiteral) ? na.value : na.value.id.stringify %}
              {% elsif na.name.stringify == "singleton" %}
                {% autoload_singleton = na.value %}
              {% elsif na.name.stringify == "mount_tree" || na.name.stringify == "scene_tree" %}
                {% autoload_mount_tree = na.value %}
              {% end %}
            {% end %}
          {% end %}
          {% if stmt.args.size > 0 %}
            {% autoload_name = stmt.args[0].is_a?(StringLiteral) ? stmt.args[0] : stmt.args[0].id.stringify %}
          {% end %}
        {% elsif anno_name == "ScriptPath" %}
          {% script_path_override = stmt.args[0].stringify %}
        {% elsif anno_name == "ExportCategory" %}
          {% cat_name = stmt.args[0].is_a?(StringLiteral) ? stmt.args[0] : stmt.args[0].id.stringify %}
          {% props << {:category, cat_name, ""} %}
        {% elsif anno_name == "Group" %}
          {% for g in stmt.args %}
            {% node_groups << (g.is_a?(StringLiteral) ? g : g.id.stringify) %}
          {% end %}
        {% elsif anno_name == "ExportGroup" %}
          {% grp_name = stmt.args[0].is_a?(StringLiteral) ? stmt.args[0] : stmt.args[0].id.stringify %}
          {% pfx = "" %}
          {% if stmt.named_args %}
            {% for k, v in stmt.named_args %}
              {% if k.stringify == "prefix" %}
                {% pfx = v.is_a?(StringLiteral) ? v : v.id.stringify %}
              {% end %}
            {% end %}
          {% end %}
          {% if pfx.empty? && stmt.args.size > 1 %}
            {% pfx = stmt.args[1].is_a?(StringLiteral) ? stmt.args[1] : stmt.args[1].id.stringify %}
          {% end %}
          {% props << {:group, grp_name, pfx} %}
          {% last_anno = stmt %}
        {% elsif anno_name == "ExportSubgroup" %}
          {% sub_name = stmt.args[0].is_a?(StringLiteral) ? stmt.args[0] : stmt.args[0].id.stringify %}
          {% pfx = "" %}
          {% if stmt.named_args %}
            {% for k, v in stmt.named_args %}
              {% if k.stringify == "prefix" %}
                {% pfx = v.is_a?(StringLiteral) ? v : v.id.stringify %}
              {% end %}
            {% end %}
          {% end %}
          {% if pfx.empty? && stmt.args.size > 1 %}
            {% pfx = stmt.args[1].is_a?(StringLiteral) ? stmt.args[1] : stmt.args[1].id.stringify %}
          {% end %}
          {% props << {:subgroup, sub_name, pfx} %}
          {% last_anno = stmt %}
        {% elsif anno_name == "OnSignal" %}
          {% pending_on_signal_annos << stmt %}
          {% last_anno = stmt %}
        {% elsif anno_name == "WarningIgnore" || anno_name == "WarningIgnoreStart" || anno_name == "WarningIgnoreRestore" %}
          # suppressed warning, no-op
        {% else %}
          {% last_anno = stmt %}
        {% end %}
    {% elsif stmt.is_a?(Call) && stmt.name.stringify == "icon" %}
      {% class_icon_path = stmt.args[0].is_a?(StringLiteral) ? stmt.args[0] : stmt.args[0].id.stringify %}
    {% elsif stmt.is_a?(Call) && stmt.name.stringify == "abstract_class" %}
      {% is_abstract_class = true %}
    {% elsif stmt.is_a?(Call) && stmt.name.stringify == "static_unload" %}
      {% is_static_unload = true %}
    {% elsif stmt.is_a?(Call) && (stmt.name.stringify == "autoload" || stmt.name.stringify == "autoload_node") %}
      {% is_autoload_class = true %}
      {% if stmt.args.size > 0 %}
        {% if stmt.args[0].is_a?(StringLiteral) %}
          {% autoload_name = stmt.args[0] %}
        {% end %}
      {% end %}
      {% if stmt.named_args %}
        {% for na in stmt.named_args %}
          {% if na.name.stringify == "name" %}
            {% autoload_name = na.value.is_a?(StringLiteral) ? na.value : na.value.id.stringify %}
          {% elsif na.name.stringify == "singleton" %}
            {% autoload_singleton = na.value %}
          {% elsif na.name.stringify == "mount_tree" || na.name.stringify == "scene_tree" %}
            {% autoload_mount_tree = na.value %}
          {% end %}
        {% end %}
      {% end %}
    {% elsif stmt.is_a?(Call) && stmt.name.stringify == "export_category" %}
      {% cat_name = stmt.args[0].is_a?(StringLiteral) ? stmt.args[0] : stmt.args[0].id.stringify %}
      {% props << {:category, cat_name, ""} %}
    {% elsif stmt.is_a?(Call) && stmt.name.stringify == "export_group" %}
      {% grp_name = stmt.args[0].is_a?(StringLiteral) ? stmt.args[0] : stmt.args[0].id.stringify %}
      {% pfx = "" %}
      {% if stmt.named_args %}
        {% for na in stmt.named_args %}
          {% if na.name.stringify == "prefix" %}
            {% pfx = na.value.is_a?(StringLiteral) ? na.value : na.value.id.stringify %}
          {% end %}
        {% end %}
      {% end %}
      {% if pfx.empty? && stmt.args.size > 1 %}
        {% pfx = stmt.args[1].is_a?(StringLiteral) ? stmt.args[1] : stmt.args[1].id.stringify %}
      {% end %}
      {% props << {:group, grp_name, pfx} %}
    {% elsif stmt.is_a?(Call) && stmt.name.stringify == "export_subgroup" %}
      {% sub_name = stmt.args[0].is_a?(StringLiteral) ? stmt.args[0] : stmt.args[0].id.stringify %}
      {% pfx = "" %}
      {% if stmt.named_args %}
        {% for na in stmt.named_args %}
          {% if na.name.stringify == "prefix" %}
            {% pfx = na.value.is_a?(StringLiteral) ? na.value : na.value.id.stringify %}
          {% end %}
        {% end %}
      {% end %}
      {% if pfx.empty? && stmt.args.size > 1 %}
        {% pfx = stmt.args[1].is_a?(StringLiteral) ? stmt.args[1] : stmt.args[1].id.stringify %}
      {% end %}
      {% props << {:subgroup, sub_name, pfx} %}
    {% elsif stmt.is_a?(Call) && stmt.name.stringify == "group" %}
      {% for g in stmt.args %}
        {% node_groups << (g.is_a?(StringLiteral) ? g : g.id.stringify) %}
      {% end %}
    {% elsif stmt.is_a?(Call) && stmt.name.stringify == "tool_rebuild" %}
      {% has_tool_rebuild = true %}
      {% has_ready = true %}
      {% has_process = true %}
    {% elsif stmt.is_a?(Call) && stmt.name.stringify == "godot_initialize" %}
      {% has_godot_init_macro = true %}
      {% pending_on_signal_annos = [] of ASTNode %}
      {% last_anno = nil %}
    {% elsif stmt.is_a?(Include) %}
      {% included_modules << stmt.name %}
      {% if (stmt.name.stringify == "Godot::ToolRebuildable" || stmt.name.stringify == "::Godot::ToolRebuildable") || (stmt.name.stringify == "ToolRebuildable" && !(::ToolRebuildable.resolve? && ::ToolRebuildable.resolve != ::Godot::ToolRebuildable)) %}
        {% has_tool_rebuild = true %}
        {% has_ready = true %}
        {% has_process = true %}
      {% end %}
    {% elsif stmt.is_a?(Call) && (stmt.name.stringify == "onready" || stmt.name.stringify == "node_ref" || stmt.name.stringify == "unique_node_ref" || stmt.name.stringify == "unique_node") %}
      {% is_unique_call = (stmt.name.stringify == "unique_node_ref" || stmt.name.stringify == "unique_node") %}
      {% if stmt.args.size == 1 %}
        {% o_decl = stmt.args[0] %}
        {%
          o_var = nil
          o_type = nil
          raw_val = nil

          if o_decl.is_a?(TypeDeclaration)
            o_var = o_decl.var
            o_type = o_decl.type
            raw_val = o_decl.value
          elsif o_decl.is_a?(Assign)
            o_var = o_decl.target
            raw_val = o_decl.value
            if raw_val.is_a?(Cast)
              o_type = raw_val.to
            elsif raw_val.is_a?(Call) && raw_val.name.stringify == "~"
              operand = raw_val.receiver.is_a?(Nop) || !raw_val.receiver ? raw_val.args[0] : raw_val.receiver
              if operand.is_a?(Cast)
                o_type = operand.to
              end
            end
          end

          extracted_path = nil
          curr = raw_val
          if curr.is_a?(Cast)
            curr = curr.obj
            if curr.is_a?(Expressions) && curr.expressions.size == 1
              curr = curr.expressions[0]
            end
          end
          if curr.is_a?(Call) && curr.name.stringify == "~"
            operand = curr.receiver.is_a?(Nop) || !curr.receiver ? curr.args[0] : curr.receiver
            if operand.is_a?(Cast)
              extracted_path = operand.obj
            elsif operand.is_a?(Expressions) && operand.expressions.size == 1
              extracted_path = operand.expressions[0]
            else
              extracted_path = operand
            end
          elsif curr.is_a?(Call) && curr.name.stringify == "as"
            extracted_path = curr.receiver
          else
            extracted_path = curr
          end

          actual_o_t = nil
          if o_type
            if o_type.is_a?(Union)
              actual_o_t = o_type.types.reject { |sub_t| sub_t.stringify == "Nil" || sub_t.stringify == "::Nil" }[0]
            else
              actual_o_t = o_type
            end
          else
            actual_o_t = "Godot::Node".id
          end
          if actual_o_t.stringify.ends_with?("?")
            actual_o_t = actual_o_t.stringify[0...-1].id
          end
          if !actual_o_t.stringify.includes?("::") && Godot.has_constant?(actual_o_t.stringify)
            actual_o_t = "::Godot::#{actual_o_t}".id
          end

          if o_var
            o_name = o_var.stringify
            actual_class_name = actual_o_t.stringify.split("::").last
            fallback_target = (actual_class_name != "Node" && !actual_class_name.empty?) ? actual_class_name : o_name.camelcase
            o_path = extracted_path ? (extracted_path.is_a?(StringLiteral) ? extracted_path : extracted_path.id.stringify) : (is_unique_call ? "%#{fallback_target}" : fallback_target)
            if is_unique_call && !o_path.starts_with?('%')
              o_path = "%" + o_path
            end
            onready_props << {o_var, actual_o_t, o_path}
          end
        %}
      {% elsif stmt.args.size >= 2 %}
        {% if stmt.args[0].is_a?(TypeDeclaration) %}
          {% t_decl = stmt.args[0] %}
          {% o_var = t_decl.var %}
          {% raw_t = t_decl.type %}
          {% if raw_t && raw_t.is_a?(Union) %}
            {% o_type = raw_t.types.reject { |sub_t| sub_t.stringify == "Nil" || sub_t.stringify == "::Nil" }[0] %}
          {% elsif raw_t %}
            {% o_type = raw_t %}
          {% else %}
            {% o_type = "Godot::Node".id %}
          {% end %}
          {% raw_p = stmt.args[1] %}
          {% o_path = raw_p.is_a?(StringLiteral) ? raw_p : raw_p.id.stringify %}
        {% else %}
          {% o_var = stmt.args[0] %}
          {% o_type = stmt.args[1] %}
          {% if stmt.args.size >= 3 %}
            {% raw_p = stmt.args[2] %}
            {% o_path = raw_p.is_a?(StringLiteral) ? raw_p : raw_p.id.stringify %}
          {% else %}
            {%
              type_class_name = o_type.stringify.split("::").last
              fallback_target = (type_class_name != "Node" && !type_class_name.empty?) ? type_class_name : o_var.id.stringify.camelcase
              o_path = is_unique_call ? "%#{fallback_target}" : fallback_target
            %}
          {% end %}
        {% end %}
        {% if is_unique_call && !o_path.starts_with?('%') %}
          {% o_path = "%" + o_path %}
        {% end %}
        {%
          if o_type.is_a?(Union)
            o_type = o_type.types.reject { |sub_t| sub_t.stringify == "Nil" || sub_t.stringify == "::Nil" }[0]
          elsif o_type.stringify.ends_with?("?")
            o_type = o_type.stringify[0...-1].id
          end
          if !o_type.stringify.includes?("::") && Godot.has_constant?(o_type.stringify)
            o_type = "::Godot::#{o_type}".id
          end
        %}
        {% onready_props << {o_var, o_type, o_path} %}
      {% end %}
    {% elsif stmt.is_a?(StringLiteral) && class_doc.empty? %}
      {% class_doc = stmt.value %}
    {% elsif stmt.is_a?(Def) && (stmt.receiver.is_a?(Nop) || !stmt.receiver) %}
      {% if stmt.name.stringify == "initialize" %}
        {%
          init_accepts_ptr = stmt.args.any? do |ia|
            !ia.restriction || ia.restriction.is_a?(Nop) || ia.restriction.stringify.includes?("Void*") || ia.restriction.stringify.includes?("Pointer(Void)")
          end
        %}
        {% if init_accepts_ptr %}
          {% has_ptr_init_def = true %}
        {% else %}
          {% has_bare_init_def = true %}
        {% end %}
      {% elsif stmt.name.stringify == "_ready" %}
        {% has_ready = true %}
        {% has_ready_def = true %}
      {% elsif stmt.name.stringify == "_process" %}
        {% has_process = true %}
        {% has_process_def = true %}
      {% elsif stmt.name.stringify == "_physics_process" %}
        {% has_physics_process = true %}
      {% elsif stmt.name.stringify == "_enter_tree" %}
        {% has_enter_tree = true %}
      {% elsif stmt.name.stringify == "_exit_tree" %}
        {% has_exit_tree = true %}
      {% elsif stmt.name.stringify == "_build" %}
        {% has_build = true %}
      {% elsif stmt.name.stringify == "_draw" %}
        {% has_draw = true %}
      {% elsif stmt.name.stringify == "_input" %}
        {% has_input = true %}
      {% elsif stmt.name.stringify == "_unhandled_input" %}
        {% has_unhandled_input = true %}
      {% elsif stmt.name.stringify == "_unhandled_key_input" %}
        {% has_unhandled_key_input = true %}
      {% elsif stmt.name.stringify == "_shortcut_input" %}
        {% has_shortcut_input = true %}
      {% elsif stmt.name.stringify == "_gui_input" %}
        {% has_gui_input = true %}
      {% elsif stmt.name.stringify == "_godot_call_virtual_with_data" %}
        {% has_custom_virtual_with_data = true %}
      {% elsif (!stmt.name.stringify.starts_with?("_") || (last_anno && last_anno.name.stringify == "BindMethod") || stmt.name.stringify.starts_with?("_func_godot_")) && stmt.args.size == 0 && (stmt.block_arg.is_a?(Nop) || !stmt.block_arg) && !stmt.accepts_block? %}
        {% user_methods << stmt.name %}
      {% end %}
      {%
        m_name_s = stmt.name.stringify
        is_std_virtual = ["initialize", "finalize", "_ready", "_process", "_physics_process", "_enter_tree", "_exit_tree", "_build", "_draw", "_input", "_unhandled_input", "_unhandled_key_input", "_shortcut_input", "_gui_input", "_godot_call_virtual", "_godot_call_virtual_with_data", "_godot_set_property", "_godot_get_property", "_godot_call_tool_button", "_godot_has_crystal_method?", "_godot_dispatch_crystal_0", "_godot_dispatch_crystal_1", "_godot_dispatch_crystal_2", "export_config_hash", "apply_dictionary_properties!"].includes?(m_name_s)
        supported_arg_types = ["Int32", "Int64", "Float32", "Float64", "Bool", "String", "Vector2", "Vector2i", "Vector3", "Vector3i", "Color", "Dictionary", "GodotDictionary", "Variant"]
        if !is_std_virtual && !m_name_s.ends_with?("=") && (!m_name_s.starts_with?("_") || (last_anno && last_anno.name.stringify == "BindMethod") || m_name_s.starts_with?("_func_godot_") || m_name_s.starts_with?("_on_")) && (stmt.block_arg.is_a?(Nop) || !stmt.block_arg) && !stmt.accepts_block? && (stmt.splat_index.is_a?(Nop) || !stmt.splat_index) && (stmt.double_splat.is_a?(Nop) || !stmt.double_splat)
          if stmt.args.size == 0
            callable_method_names << m_name_s unless callable_method_names.includes?(m_name_s)
            callable_methods_0 << m_name_s unless callable_methods_0.includes?(m_name_s)
          elsif stmt.args.size == 1
            a0 = stmt.args[0]
            if a0.restriction && !a0.restriction.is_a?(Nop)
              t0_s = a0.restriction.stringify.gsub(/^(::)?Godot::/, "")
              if supported_arg_types.includes?(t0_s) && !callable_methods_1_names.includes?(m_name_s)
                callable_method_names << m_name_s unless callable_method_names.includes?(m_name_s)
                callable_methods_1_names << m_name_s
                callable_methods_1 << {m_name_s, t0_s}
              end
            end
          elsif stmt.args.size == 2
            a0 = stmt.args[0]
            a1 = stmt.args[1]
            if a0.restriction && !a0.restriction.is_a?(Nop) && a1.restriction && !a1.restriction.is_a?(Nop)
              t0_s = a0.restriction.stringify.gsub(/^(::)?Godot::/, "")
              t1_s = a1.restriction.stringify.gsub(/^(::)?Godot::/, "")
              if supported_arg_types.includes?(t0_s) && supported_arg_types.includes?(t1_s) && !callable_methods_2_names.includes?(m_name_s)
                callable_method_names << m_name_s unless callable_method_names.includes?(m_name_s)
                callable_methods_2_names << m_name_s
                callable_methods_2 << {m_name_s, t0_s, t1_s}
              end
            end
          end
        end
      %}
      {% if last_anno && last_anno.name.stringify == "RPC" %}
        {%
          r_mode = 2
          r_trans = 2
          r_local = false
          r_chan = 0
        %}
        {% if last_anno.named_args %}
          {% for k, v in last_anno.named_args %}
            {% if k.stringify == "mode" %}
              {% if v.stringify == "any_peer" || v.id == "any_peer" %}
                {% r_mode = 1 %}
              {% else %}
                {% r_mode = 2 %}
              {% end %}
            {% elsif k.stringify == "sync" %}
              {% if v.stringify == "call_local" || v.id == "call_local" %}
                {% r_local = true %}
              {% end %}
            {% elsif k.stringify == "call_local" %}
              {% r_local = v %}
            {% elsif k.stringify == "transfer_mode" %}
              {% if v.stringify == "unreliable" || v.id == "unreliable" %}
                {% r_trans = 0 %}
              {% elsif v.stringify == "unreliable_ordered" || v.id == "unreliable_ordered" %}
                {% r_trans = 1 %}
              {% else %}
                {% r_trans = 2 %}
              {% end %}
            {% elsif k.stringify == "channel" %}
              {% r_chan = v %}
            {% end %}
          {% end %}
        {% elsif last_anno.args.size > 0 %}
          {% if last_anno.args[0].stringify == "any_peer" || last_anno.args[0].id == "any_peer" %}
            {% r_mode = 1 %}
          {% end %}
          {% if last_anno.args.size > 1 %}
            {% if last_anno.args[1].stringify == "call_local" || last_anno.args[1].id == "call_local" %}
              {% r_local = true %}
            {% end %}
          {% end %}
          {% if last_anno.args.size > 2 %}
            {% if last_anno.args[2].stringify == "unreliable" || last_anno.args[2].id == "unreliable" %}
              {% r_trans = 0 %}
            {% elsif last_anno.args[2].stringify == "unreliable_ordered" || last_anno.args[2].id == "unreliable_ordered" %}
              {% r_trans = 1 %}
            {% else %}
              {% r_trans = 2 %}
            {% end %}
          {% end %}
          {% if last_anno.args.size > 3 %}
            {% r_chan = last_anno.args[3] %}
          {% end %}
        {% end %}
        {% rpc_methods << {stmt.name.stringify, r_mode, r_trans, r_local, r_chan} %}
      {% elsif last_anno && last_anno.name.stringify == "ExportToolButton" %}
        {% if stmt.args.size > 0 %}
          {% raise "ExportToolButton method '#{stmt.name}' cannot have arguments" %}
        {% end %}
        {%
          tb_label = ""
          tb_icon = ""
          if last_anno.args.size > 0
            tb_label = (last_anno.args[0].is_a?(StringLiteral) ? last_anno.args[0] : last_anno.args[0].id.stringify).gsub(/^\"|\"$/, "")
          end
          if last_anno.args.size > 1
            tb_icon = (last_anno.args[1].is_a?(StringLiteral) ? last_anno.args[1] : last_anno.args[1].id.stringify).gsub(/^\"|\"$/, "")
          end
        %}
        {% if last_anno.named_args %}
          {% for key, val in last_anno.named_args %}
            {% if key.stringify == "icon" %}
              {% tb_icon = (val.is_a?(StringLiteral) ? val : val.id.stringify).gsub(/^\"|\"$/, "") %}
            {% elsif key.stringify == "text" || key.stringify == "label" %}
              {% tb_label = (val.is_a?(StringLiteral) ? val : val.id.stringify).gsub(/^\"|\"$/, "") %}
            {% end %}
          {% end %}
        {% end %}
        {%
          if tb_label.empty?
            tb_label = stmt.name.stringify.split("_").map(&.capitalize).join(" ")
          end
          tb_hint_str = tb_icon.empty? ? tb_label : "#{tb_label.id},#{tb_icon.id}"
        %}
        {% tool_buttons << {stmt.name, tb_hint_str, :method} %}
        {% props << {:tool_button, stmt.name, tb_hint_str} %}
      {% end %}
      {%
        m_name_str = stmt.name.stringify
        d_types = [] of ASTNode
        stmt.args.each do |d_arg|
          if d_arg.restriction && !d_arg.restriction.is_a?(Nop)
            d_types << d_arg.restriction
          end
        end
        def_param_types[m_name_str] = d_types
        pending_on_signal_annos.each do |os_anno|
          if os_anno.args.size > 0
            os_sig_arg = os_anno.args[0]
            os_sig_name = if os_sig_arg.is_a?(SymbolLiteral) || os_sig_arg.is_a?(StringLiteral)
                            os_sig_arg.id.stringify
                          elsif os_sig_arg.is_a?(Call)
                            os_sig_arg.name.stringify.gsub(/_slot$/, "")
                          else
                            os_sig_arg.id.stringify.gsub(/^:/, "").gsub(/_slot$/, "")
                          end
            os_once = false
            if os_anno.named_args
              os_anno.named_args.each do |na|
                if na.name.stringify == "once"
                  os_once = na.value
                end
              end
            end
            self_static_signals << {:anno_method, os_sig_name, stmt.name, d_types, os_once}
          end
        end
        pending_on_signal_annos = [] of ASTNode
        is_lifecycle_cb = (m_name_str == "_ready" || m_name_str == "_process" || m_name_str == "_physics_process" || m_name_str == "_enter_tree" || m_name_str == "_exit_tree" || m_name_str == "_build")
        m_doc = extracted_method_docs[m_name_str] || (stmt.doc_comment ? stmt.doc_comment.stringify : "") || ""
      %}
      {% if !is_lifecycle_cb || (!m_doc.empty?) %}
        {% methods_doc << {stmt.name, stmt.args, stmt.return_type, m_doc.stringify} %}
      {% end %}
      {% last_anno = nil %}
    {% elsif stmt.is_a?(Def) && stmt.receiver && stmt.receiver.stringify == "self" %}
      {% if stmt.name.stringify == "create" %}
        {% has_custom_self_create = true %}
      {% elsif stmt.name.stringify == "build" %}
        {% has_custom_self_build = true %}
      {% end %}
      {% pending_on_signal_annos = [] of ASTNode %}
      {% last_anno = nil %}
    {% elsif stmt.is_a?(Call) && stmt.name.id == "property" %}
      {%
        p_arg = stmt.args[0]
        if p_arg.is_a?(Assign)
          p_var_name = p_arg.target
          p_val = p_arg.value
          p_type = nil
        else
          p_var_name = p_arg.var
          p_val = p_arg.value
          p_type = p_arg.type
        end
        p_name_str = p_var_name.stringify
        p_doc = extracted_prop_docs[p_name_str] || ""
        p_decl = p_arg
        enum_target = nil
        if p_type && p_type.is_a?(Path) && p_type.resolve? && (p_type.resolve < Enum)
          enum_target = p_type.resolve
        elsif last_anno && (last_anno.name.stringify == "ExportEnum" || last_anno.name.stringify == "ExportFlags") && last_anno.args.size > 0 && last_anno.args[0].is_a?(Path) && last_anno.args[0].resolve? && (last_anno.args[0].resolve < Enum)
          enum_target = last_anno.args[0].resolve
        end

        if enum_target
          is_flags = (last_anno && last_anno.name.stringify == "ExportFlags") || enum_target.annotation(Flags) || enum_target.annotation(::Flags)
          enum_target.constants.each do |c_item|
            if !is_flags || (c_item.stringify != "None" && c_item.stringify != "All")
              already_present = false
              class_constants.each do |existing|
                if existing[0] == enum_target.name.stringify && existing[1] == c_item.stringify
                  already_present = true
                end
              end
              if !already_present
                class_constants << {enum_target.name.stringify, c_item.stringify, enum_target, c_item, is_flags ? true : false}
              end
            end
          end
        end
      %}
      {% if last_anno && (last_anno.name.stringify == "OnReady" || last_anno.name.stringify == "NodeRef" || last_anno.name.stringify == "ChildNode" || last_anno.name.stringify == "UniqueNode" || last_anno.name.stringify == "UniqueNodeRef") %}
        {% is_unique = (last_anno.name.stringify == "UniqueNode" || last_anno.name.stringify == "UniqueNodeRef") %}
        {% onready_path = last_anno.args.size > 0 ? (last_anno.args[0].is_a?(StringLiteral) ? last_anno.args[0] : last_anno.args[0].id.stringify) : (is_unique ? "%#{p_name_str.camelcase}" : p_name_str) %}
        {% if is_unique && !onready_path.starts_with?('%') %}
          {% onready_path = "%" + onready_path %}
        {% end %}
        {% o_t = p_type %}
        {% if o_t.is_a?(Union) %}
          {% actual_o_t = o_t.types.reject { |sub_t| sub_t.stringify == "Nil" || sub_t.stringify == "::Nil" }[0] %}
        {% else %}
          {% actual_o_t = o_t %}
        {% end %}
        {% onready_props << {p_var_name, actual_o_t, onready_path} %}
      {% else %}
        {% if last_anno %}
          {% a_name = last_anno.name.is_a?(Path) ? last_anno.name.names.last.stringify : last_anno.name.stringify %}
          {% if a_name == "ExportToolButton" %}
            {%
              p_t_str = p_type ? p_type.stringify.gsub(/^(::)?/, "") : ""
              is_proc = false
              if p_val && (p_val.is_a?(ProcPointer) || p_val.is_a?(ProcLiteral))
                is_proc = true
              elsif p_t_str.starts_with?("Proc(")
                is_proc = true
              elsif p_val && p_val.is_a?(Call)
                raise "ExportToolButton property '#{p_var_name}' must be assigned a Proc (e.g. 'property #{p_var_name} = ->some_method' or 'property #{p_var_name} = ->{ ... }'), not a method call '#{p_val.name}'. Tool buttons take only a no-args proc: Proc(Void)."
              else
                raise "ExportToolButton property '#{p_var_name}' must be a no-args proc: Proc(Void) (e.g. 'property #{p_var_name} = ->some_method' or 'property #{p_var_name} = ->{ ... }'), got '#{p_type || p_val}'"
              end

              norm_t = p_t_str.gsub(/^(::)?/, "").gsub(/\s*\|\s*(::)?Nil/, "").gsub(/\?/, "").strip
              if !norm_t.empty? && norm_t != "Proc(Void)" && norm_t != "Proc(Nil)"
                raise "ExportToolButton property '#{p_var_name}' must take only a no-args proc: Proc(Void), got '#{p_type}'"
              end
              if p_val && p_val.is_a?(ProcPointer) && p_val.args.size > 0
                raise "ExportToolButton proc pointer '#{p_var_name}' takes #{p_val.args.size} argument(s). Tool buttons must take only a no-args proc."
              elsif p_val && p_val.is_a?(ProcLiteral) && p_val.stringify.starts_with?("->(")
                raise "ExportToolButton proc literal '#{p_var_name}' takes argument(s). Tool buttons must take only a no-args proc."
              end
              tb_kind = :proc_property
            %}
            {% tool_buttons << {p_var_name, "", tb_kind} %}
          {% elsif a_name == "ShaderUniform" %}
            {%
              u_name = p_name_str
              if last_anno.args.size > 0
                u_name = (last_anno.args[0].is_a?(StringLiteral) ? last_anno.args[0] : last_anno.args[0].id.stringify).gsub(/^\"|\"$/, "")
              end
            %}
            {% if last_anno.named_args %}
              {% for k, v in last_anno.named_args %}
                {% if k.stringify == "name" || k.stringify == "uniform" %}
                  {% u_name = (v.is_a?(StringLiteral) ? v : v.id.stringify).gsub(/^\"|\"$/, "") %}
                {% end %}
              {% end %}
            {% end %}
            {% shader_uniforms << {p_var_name, u_name} %}
          {% end %}
          {% for key, val in last_anno.named_args %}
            {% if key.stringify == "doc" %}
              {% p_doc = val.stringify %}
            {% end %}
          {% end %}
        {% end %}
        {% props << {:prop, stmt.args[0], last_anno, p_doc} %}
      {% end %}
      {% pending_on_signal_annos = [] of ASTNode %}
      {% last_anno = nil %}
    {% elsif stmt.is_a?(Call) && ::Godot::CUSTOM_EXPORT_MACROS[stmt.name.stringify] %}
      {%
        ce_arg = stmt.args[0]
        ce_var = ce_arg.is_a?(Assign) ? ce_arg.target : (ce_arg.is_a?(TypeDeclaration) ? ce_arg.var : ce_arg)
        ce_name_str = ce_var.stringify
        ce_doc = extracted_prop_docs[ce_name_str] || ""
        ce_hint_str = ::Godot::CUSTOM_EXPORT_MACROS[stmt.name.stringify]
      %}
      {% props << {:custom_string_enum, ce_var, ce_hint_str, ce_doc} %}
      {% pending_on_signal_annos = [] of ASTNode %}
      {% last_anno = nil %}
    {% elsif stmt.is_a?(Call) && ::Godot::CUSTOM_MATERIAL_SLOT_MACROS[stmt.name.stringify] %}
      {%
        ms_arg = stmt.args[0]
        ms_slot = ms_arg.id
        ms_mat_var = "#{ms_slot}_material".id
        ms_col_var = "#{ms_slot}_color".id
        ms_hint_str = ::Godot::CUSTOM_MATERIAL_SLOT_MACROS[stmt.name.stringify]
      %}
      {% props << {:custom_material_prop, ms_mat_var, ""} %}
      {% props << {:custom_string_enum, ms_col_var, ms_hint_str, ""} %}
      {% pending_on_signal_annos = [] of ASTNode %}
      {% last_anno = nil %}
    {% elsif stmt.is_a?(Call) && stmt.name.id == "signal" %}
      {%
        s_item = stmt.args[0]
        s_name_str = (s_item.is_a?(Call) ? s_item.name : s_item).stringify
        s_doc = extracted_sig_docs[s_name_str] || ""
        s_types = [] of ASTNode
        if s_item.is_a?(Call)
          s_item.args.each do |s_arg|
            if s_arg.is_a?(TypeDeclaration)
              s_types << s_arg.type
            else
              s_types << s_arg
            end
          end
        end
        sig_param_types[s_name_str] = s_types
        pending_on_signal_annos = [] of ASTNode
      %}
      {% sigs << {stmt.args[0], s_doc} %}
      {% last_anno = nil %}
    {% elsif stmt.is_a?(Call) && stmt.name.stringify == "on_signal" %}
      {%
        os_once = false
        if stmt.named_args
          stmt.named_args.each do |na|
            if na.name.stringify == "once"
              os_once = na.value
            end
          end
        end
        has_blk = (stmt.block && !stmt.block.is_a?(Nop))
        first_arg = stmt.args.size > 0 ? stmt.args[0] : nil
        is_self_sig = false
        if first_arg
          if first_arg.stringify == "self"
            is_self_sig = true
          elsif first_arg.is_a?(Call) && first_arg.receiver && !first_arg.receiver.is_a?(Nop) && first_arg.receiver.stringify != "self"
            is_self_sig = false
          elsif (stmt.args.size == 1 && has_blk) || (stmt.args.size == 2 && !has_blk)
            is_self_sig = true
          end
        end

        if is_self_sig
          sig_arg = (first_arg.stringify == "self" && stmt.args.size > 1) ? stmt.args[1] : first_arg
          sig_name_str = if sig_arg.is_a?(SymbolLiteral) || sig_arg.is_a?(StringLiteral)
                           sig_arg.id.stringify
                         elsif sig_arg.is_a?(Call)
                           sig_arg.name.stringify.gsub(/_slot$/, "")
                         else
                           sig_arg.id.stringify.gsub(/^:/, "").gsub(/_slot$/, "")
                         end
          if has_blk
            self_static_signals << {:self_block, sig_name_str, stmt.block, os_once}
          else
            cb_arg = (first_arg.stringify == "self") ? stmt.args[2] : stmt.args[1]
            self_static_signals << {:self_cb, sig_name_str, cb_arg, os_once}
          end
        else
          ready_static_signals << stmt
        end
        pending_on_signal_annos = [] of ASTNode
        last_anno = nil
      %}
    {% elsif stmt.class_name.id == "EnumDef" %}
      {% local_enums[stmt.name.stringify.gsub(/^(::)?Godot::/, "")] = true %}
      {% pending_on_signal_annos = [] of ASTNode %}
      {% last_anno = nil %}
    {% else %}
      {% pending_on_signal_annos = [] of ASTNode %}
      {% last_anno = nil %}
    {% end %}
    {% end %}
  {% end %}

  {% if has_bare_init_def && !has_ptr_init_def && !has_godot_init_macro && !(is_reopen && class_name.resolve.methods.any? { |m| m.name.stringify == "initialize" && m.args.any? { |a| a.restriction.stringify.includes?("Void*") || a.restriction.stringify.includes?("Pointer(Void)") } }) %}
    {% raise "In '#{class_name}': use 'godot_initialize do ... end' (or 'godot_initialize(args...) do ... end') instead of bare 'def initialize' without 'Void*' so Godot's native pointer lifecycle and parent constructors chain safely." %}
  {% end %}

  {% if onready_props.size > 0 || rpc_methods.size > 0 || ready_static_signals.size > 0 %}
    {% has_ready = true %}
  {% end %}

  {%
    proc_tb_names = [] of StringLiteral
    tool_buttons.each do |tb|
      if tb[2] == :proc_property
        proc_tb_names << tb[0].stringify
      end
    end
    if autoload_name.empty?
      autoload_name = class_name.stringify.split("::").last
    end
  %}

  @[GodotClass(from_node_macro: true)]
  class {{class_name}} {% unless is_reopen %} < {{parent_name}} {% end %}
    def self.godot_class_name : String
      "{{class_name}}"
    end

    def self.godot_parent_class_name : String
      {{base_godot_name}}
    end

    {% unless has_custom_self_create %}
      macro create(**kwargs, &block)
        ::create(\{{@type}}, \{{kwargs.double_splat}}) \{{block}}
      end
    {% end %}

    {% unless has_custom_self_build %}
      macro build(**kwargs, &block)
        ::create(\{{@type}}, \{{kwargs.double_splat}}) \{{block}}
      end
    {% end %}

    def self.new(&block : self ->) : self
      inst = ::Godot.create(self)
      with inst yield inst
      inst
    end

    {% if is_autoload_class %}
      @@autoload_instance : {{class_name}}? = nil

      # Returns the active Autoload singleton instance of this node.
      # Raises if the node has not been instantiated or initialized yet.
      def self.instance : {{class_name}}
        @@autoload_instance || raise "Autoload {{class_name}} has not been instantiated or initialized yet."
      end

      # Returns the active Autoload singleton instance of this node, or nil if not initialized.
      def self.instance? : {{class_name}}?
        @@autoload_instance
      end

      # Internal hook used by AutoloadManager to bind or unbind the instance.
      def self._godot_set_autoload_instance(inst : ::Godot::Object?) : Void
        @@autoload_instance = inst.as?({{class_name}})
      end

      {% for m in user_methods %}
      def self.{{m.id}}(*args, **kwargs)
        instance.{{m.id}}(*args, **kwargs)
      end
      {% end %}
    {% end %}

    {% if parent_name.stringify == "ResourceFormatLoader" || parent_name.stringify.ends_with?("::ResourceFormatLoader") %}
      @@_auto_loader_instance : {{class_name}}? = nil

      def self.ensure_registered : Void
        return if @@_auto_loader_instance
        if loader = ::Godot.create({{class_name}})
          @@_auto_loader_instance = loader
          rl_ptr = ::Godot::Bridge.get_singleton("ResourceLoader")
          unless rl_ptr.null?
            r_loader = ::Godot::ResourceLoader.new(rl_ptr)
            begin
              r_loader.add_resource_format_loader(loader, false)
            rescue
              r_loader.call("add_resource_format_loader", loader, false) rescue nil
            end
          end
        end
      end

      def self.unregister : Void
        loader = @@_auto_loader_instance
        @@_auto_loader_instance = nil
        return unless loader && !loader.pointer.null?

        rl_ptr = ::Godot::Bridge.get_singleton("ResourceLoader")
        unless rl_ptr.null?
          r_loader = ::Godot::ResourceLoader.new(rl_ptr)
          begin
            r_loader.remove_resource_format_loader(loader)
          rescue
            r_loader.call("remove_resource_format_loader", loader) rescue nil
          end
        end

        if loader.alive?
          if loader.is_a?(::Godot::RefCounted)
            loader.unreference rescue nil
          else
            loader.destroy rescue nil
          end
        end
      end
    {% end %}

    {% if parent_name.stringify == "ResourceFormatSaver" || parent_name.stringify.ends_with?("::ResourceFormatSaver") %}
      @@_auto_saver_instance : {{class_name}}? = nil

      def self.ensure_registered : Void
        return if @@_auto_saver_instance
        if saver = ::Godot.create({{class_name}})
          @@_auto_saver_instance = saver
          rs_ptr = ::Godot::Bridge.get_singleton("ResourceSaver")
          unless rs_ptr.null?
            r_saver = ::Godot::ResourceSaver.new(rs_ptr)
            begin
              r_saver.add_resource_format_saver(saver, false)
            rescue
              r_saver.call("add_resource_format_saver", saver, false) rescue nil
            end
          end
        end
      end

      def self.unregister : Void
        saver = @@_auto_saver_instance
        @@_auto_saver_instance = nil
        return unless saver && !saver.pointer.null?

        rs_ptr = ::Godot::Bridge.get_singleton("ResourceSaver")
        unless rs_ptr.null?
          r_saver = ::Godot::ResourceSaver.new(rs_ptr)
          begin
            r_saver.remove_resource_format_saver(saver)
          rescue
            r_saver.call("remove_resource_format_saver", saver) rescue nil
          end
        end

        if saver.alive?
          if saver.is_a?(::Godot::RefCounted)
            saver.unreference rescue nil
          else
            saver.destroy rescue nil
          end
        end
      end
    {% end %}

    def self._godot_has_virtual_method(method_name : String) : Bool
      norm = method_name.starts_with?('_') ? method_name : "_#{method_name}"
      case norm
      when "_enter_tree"
        return true
      {% for item_entry in stmts_items %}
        {% if item_entry[0] == :stmt %}
          {% stmt = item_entry[1] %}
          {% if stmt.is_a?(Def) && (stmt.receiver.is_a?(Nop) || !stmt.receiver) && stmt.name.stringify.starts_with?("_") && !stmt.name.stringify.starts_with?("_godot_") && stmt.name.stringify != "_enter_tree" %}
          when {{stmt.name.stringify}}
            return true
          {% end %}
        {% end %}
      {% end %}
      else
        {% if is_reopen %}
          previous_def
        {% else %}
          super
        {% end %}
      end
    end

    # Intercept property and getter definitions inside `node` / `resource` / `gdclass` to support:
    # 1. Proc-based ExportToolButtons (`property my_button = ->some_method`)
    # 2. Automatic dead-pointer eviction on nilable `Godot::Object?` properties and getters
    macro property(*names, &block)
      \{% for name in names %}
        \{%
          p_name = nil
          p_val = nil
          is_nilable_td = false
          if name.is_a?(Assign)
            p_name = name.target.stringify
            p_val = name.value
          elsif name.is_a?(TypeDeclaration)
            p_name = name.var.stringify
            p_val = name.value
            if name.type && name.type.is_a?(Union) && name.type.types.size == 2 && name.type.types.any? { |ut| ut.stringify == "Nil" || ut.stringify == "::Nil" }
              is_nilable_td = true
            end
          end
        %}
        {% if proc_tb_names.size > 0 %}
          \{% if p_name && {{proc_tb_names}}.includes?(p_name) && p_val && p_val.is_a?(ProcPointer) %}
            \{% m_name = p_val.name %}
            @\{{p_name.id}} : Proc(Void)? = nil
            def \{{p_name.id}} : Proc(Void)
              if val = @\{{p_name.id}}
                val
              else
                fn = ->{ self.\{{m_name.id}}; nil }
                @\{{p_name.id}} = fn
                fn
              end
            end
            def \{{p_name.id}}=(val : Proc(Void))
              @\{{p_name.id}} = val
            end
          \{% elsif p_name && {{proc_tb_names}}.includes?(p_name) && p_val && p_val.is_a?(ProcLiteral) %}
            @\{{p_name.id}} : Proc(Void)? = nil
            def \{{p_name.id}} : Proc(Void)
              if val = @\{{p_name.id}}
                val
              else
                raw_proc = (\{{p_val}})
                fn = ->{ raw_proc.call; nil }
                @\{{p_name.id}} = fn
                fn
              end
            end
            def \{{p_name.id}}=(val : Proc(Void))
              @\{{p_name.id}} = val
            end
          \{% elsif is_nilable_td && !block %}
            \{% if p_val && !p_val.is_a?(Nop) %}
              @\{{p_name.id}} : \{{name.type}} = \{{p_val}}
            \{% else %}
              @\{{p_name.id}} : \{{name.type}}
            \{% end %}
            def \{{p_name.id}} : \{{name.type}}
              if __val = @\{{p_name.id}}
                if __val.is_a?(::Godot::Object)
                  __val.active? ? __val : (@\{{p_name.id}} = nil)
                else
                  __val
                end
              end
            end
            def \{{p_name.id}}=(__val : \{{name.type}})
              if __val.is_a?(::Godot::Object) && !__val.active?
                @\{{p_name.id}} = nil
              else
                @\{{p_name.id}} = __val
              end
            end
          \{% elsif block %}
            ::property \{{name}} \{{block}}
          \{% else %}
            ::property \{{name}}
          \{% end %}
        {% else %}
          \{% if is_nilable_td && !block %}
            \{% if p_val && !p_val.is_a?(Nop) %}
              @\{{p_name.id}} : \{{name.type}} = \{{p_val}}
            \{% else %}
              @\{{p_name.id}} : \{{name.type}}
            \{% end %}
            def \{{p_name.id}} : \{{name.type}}
              if __val = @\{{p_name.id}}
                if __val.is_a?(::Godot::Object)
                  __val.active? ? __val : (@\{{p_name.id}} = nil)
                else
                  __val
                end
              end
            end
            def \{{p_name.id}}=(__val : \{{name.type}})
              if __val.is_a?(::Godot::Object) && !__val.active?
                @\{{p_name.id}} = nil
              else
                @\{{p_name.id}} = __val
              end
            end
          \{% elsif block %}
            ::property \{{name}} \{{block}}
          \{% else %}
            ::property \{{name}}
          \{% end %}
        {% end %}
      \{% end %}
    end

    macro getter(*names, &block)
      \{% for name in names %}
        \{%
          g_name = nil
          g_val = nil
          is_nilable_td = false
          if name.is_a?(TypeDeclaration)
            g_name = name.var.stringify
            g_val = name.value
            if name.type && name.type.is_a?(Union) && name.type.types.size == 2 && name.type.types.any? { |ut| ut.stringify == "Nil" || ut.stringify == "::Nil" }
              is_nilable_td = true
            end
          end
        %}
        \{% if is_nilable_td && !block %}
          \{% if g_val && !g_val.is_a?(Nop) %}
            @\{{g_name.id}} : \{{name.type}} = \{{g_val}}
          \{% else %}
            @\{{g_name.id}} : \{{name.type}}
          \{% end %}
          def \{{g_name.id}} : \{{name.type}}
            if __val = @\{{g_name.id}}
              if __val.is_a?(::Godot::Object)
                __val.active? ? __val : (@\{{g_name.id}} = nil)
              else
                __val
              end
            end
          end
        \{% elsif block %}
          ::getter \{{name}} \{{block}}
        \{% else %}
          ::getter \{{name}}
        \{% end %}
      \{% end %}
    end

    # DSL directives for in-body autoload configuration
    macro autoload(*args, **kwargs)
    end

    macro autoload_node(*args, **kwargs)
    end

    # Macro block containing fields, signals, and methods
    {% if raw_stmts.any? { |s| s.is_a?(VisibilityModifier) && s.exp.doc } %}
      {% for _nd_s in raw_stmts %}
        {% if _nd_s.is_a?(VisibilityModifier) && _nd_s.exp.doc %}
          {% for _nd_dl in _nd_s.exp.doc.split("\n") %}
            # {{ _nd_dl.id }}
          {% end %}
          {{ _nd_s.visibility.id }} {{ _nd_s.exp.stringify.gsub(/^(\s*#[^\n]*\n)+/, "").id }}
        {% else %}
          {{ _nd_s }}
        {% end %}
      {% end %}
    {% else %}
      {{ yield }}
    {% end %}

    {% if shader_uniforms.size > 0 %}
      {% for u in shader_uniforms %}
        def {{u[0].id}}=(val)
          @{{u[0].id}} = val
          if engine_backed? && responds_to?(:set_shader_parameter)
            set_shader_parameter({{u[1]}}, val)
          end
          val
        end
      {% end %}

      def sync_shader_uniforms : Void
        return unless engine_backed?
        if responds_to?(:set_shader_parameter)
          {% for u in shader_uniforms %}
            set_shader_parameter({{u[1]}}, @{{u[0].id}})
          {% end %}
        end
      end
    {% end %}

    {% if has_tool_rebuild %}
      {% if !has_ready_def %}
        def _ready : Void
          seed_tool_rebuild_hash! if responds_to?(:seed_tool_rebuild_hash!)
          rebuild_geometry if responds_to?(:rebuild_geometry)
        end
      {% end %}
      {% if !has_process_def %}
        def _process(delta : Float64) : Void
          if responds_to?(:check_tool_rebuild) && check_tool_rebuild(delta)
            rebuild_geometry if responds_to?(:rebuild_geometry)
          end
        end
      {% end %}
    {% end %}

    {% if self_static_signals.size > 0 %}
      @[ZeroAllocation]
      def _godot_bind_static_signals_impl(tid : UInt64) : Void
        {% if is_reopen %}
          previous_def(tid)
        {% else %}
          super(tid)
        {% end %}
        {% for entry in self_static_signals %}
          {% kind = entry[0] %}
          {% if kind == :anno_method %}
            {%
              os_sig_name = entry[1]
              m_name = entry[2]
              d_types = entry[3]
              os_once = entry[4]
              p_types = d_types.size > 0 ? d_types : (sig_param_types[os_sig_name] || ([] of ASTNode))
            %}
            {% if p_types.size > 0 %}
              ::Lapis::Core::StaticSignalTable.global.bind_by_hash(
                tid,
                ::Lapis::Core::StaticSignalTable.hash_signal_name({{os_sig_name}}),
                ->self.{{m_name.id}}({{p_types.splat}}),
                once: {{os_once}}
              )
            {% else %}
              ::Lapis::Core::StaticSignalTable.global.bind_by_hash(
                tid,
                ::Lapis::Core::StaticSignalTable.hash_signal_name({{os_sig_name}}),
                ->self.{{m_name.id}},
                once: {{os_once}}
              )
            {% end %}
          {% elsif kind == :self_cb %}
            {%
              os_sig_name = entry[1]
              cb_arg = entry[2]
              os_once = entry[3]
            %}
            {% if cb_arg.is_a?(ProcPointer) %}
              {%
                m_name = cb_arg.name
                m_obj = (cb_arg.obj.is_a?(Nop) || !cb_arg.obj) ? "self".id : cb_arg.obj
                p_types = if cb_arg.args.size > 0
                            cb_arg.args
                          elsif def_param_types[m_name.stringify] && def_param_types[m_name.stringify].size > 0
                            def_param_types[m_name.stringify]
                          elsif sig_param_types[os_sig_name]
                            sig_param_types[os_sig_name]
                          else
                            [] of ASTNode
                          end
              %}
              {% if p_types.size > 0 %}
                ::Lapis::Core::StaticSignalTable.global.bind_by_hash(
                  tid,
                  ::Lapis::Core::StaticSignalTable.hash_signal_name({{os_sig_name}}),
                  ->{{m_obj}}.{{m_name.id}}({{p_types.splat}}),
                  once: {{os_once}}
                )
              {% else %}
                ::Lapis::Core::StaticSignalTable.global.bind_by_hash(
                  tid,
                  ::Lapis::Core::StaticSignalTable.hash_signal_name({{os_sig_name}}),
                  ->{{m_obj}}.{{m_name.id}},
                  once: {{os_once}}
                )
              {% end %}
            {% elsif cb_arg.is_a?(SymbolLiteral) %}
              {%
                m_name_str = cb_arg.id.stringify
                p_types = if def_param_types[m_name_str] && def_param_types[m_name_str].size > 0
                            def_param_types[m_name_str]
                          elsif sig_param_types[os_sig_name]
                            sig_param_types[os_sig_name]
                          else
                            [] of ASTNode
                          end
              %}
              {% if p_types.size > 0 %}
                ::Lapis::Core::StaticSignalTable.global.bind_by_hash(
                  tid,
                  ::Lapis::Core::StaticSignalTable.hash_signal_name({{os_sig_name}}),
                  ->self.{{m_name_str.id}}({{p_types.splat}}),
                  once: {{os_once}}
                )
              {% else %}
                ::Lapis::Core::StaticSignalTable.global.bind_by_hash(
                  tid,
                  ::Lapis::Core::StaticSignalTable.hash_signal_name({{os_sig_name}}),
                  ->self.{{m_name_str.id}},
                  once: {{os_once}}
                )
              {% end %}
            {% else %}
              ::Lapis::Core::StaticSignalTable.global.bind_by_hash(
                tid,
                ::Lapis::Core::StaticSignalTable.hash_signal_name({{os_sig_name}}),
                {{cb_arg}},
                once: {{os_once}}
              )
            {% end %}
          {% elsif kind == :self_block %}
            {%
              os_sig_name = entry[1]
              blk = entry[2]
              os_once = entry[3]
              s_types = sig_param_types[os_sig_name]
            %}
            {% if s_types %}
              bind_{{os_sig_name.id}}(once: {{os_once}}) {{blk}}
            {% else %}
              if responds_to?(:bind_{{os_sig_name.id}})
                bind_{{os_sig_name.id}}(once: {{os_once}}) {{blk}}
              else
                ::Lapis::Core::StaticSignalTable.global.connect(tid, {{os_sig_name}}, once: {{os_once}}) {{blk}}
              end
            {% end %}
          {% end %}
        {% end %}
      end
    {% end %}

    {% if ready_static_signals.size > 0 %}
      def _godot_bind_ready_signals : Void
        {% for r_stmt in ready_static_signals %}
          {{r_stmt}}
        {% end %}
      end
    {% end %}

    {% if onready_props.size > 0 %}
      def _godot_init_onready_properties : Void
        {% for item in onready_props %}
          {% v_name = item[0] %}
          {% v_type = item[1] %}
          {% v_path = item[2] %}
          if n = get_node_as?({{v_path}}, {{v_type}})
            self.{{v_name.id}} = n
          end
        {% end %}
      end
    {% end %}

    {% if rpc_methods.size > 0 %}
      private def _godot_setup_rpc_configs : Void
        {% for r in rpc_methods %}
          ::Godot::Bridge.node_rpc_config(@pointer, {{r[0]}}, {{r[1]}}, {{r[2]}}, {{r[3]}}, {{r[4]}})
        {% end %}
      end
    {% end %}

    def _godot_call_virtual(method_name : String, delta : Float64) : Void
      ::Godot::NodeContext.scope(self) do
        case method_name
        when "_enter_tree"
          {% unless base_godot_name.stringify.includes?("Script") || base_godot_name.stringify.includes?("Plugin") || class_name.stringify.includes?("Script") || class_name.stringify.includes?("Plugin") %}
          link_class_script if ::Godot.editor_hint?
          {% end %}
          if !::Godot.editor_hint? || {{is_tool_class}}
            _enter_tree if responds_to?(:_enter_tree)
          end
        when "_exit_tree"
          _exit_tree if responds_to?(:_exit_tree)
        {% if has_build %}
        when "_build"
          _build if responds_to?(:_build)
        {% end %}
        {% if has_draw %}
        when "_draw", "draw"
          _draw if responds_to?(:_draw)
        {% end %}
        when "_ready"
          {% if node_groups.size > 0 %}
            {% for grp in node_groups %}
              add_to_group({{grp}})
            {% end %}
          {% end %}
          {% if onready_props.size > 0 %}
            _godot_init_onready_properties
          {% end %}
          {% if self_static_signals.size > 0 %}
            _godot_bind_static_signals
          {% end %}
          {% if ready_static_signals.size > 0 %}
            _godot_bind_ready_signals
          {% end %}
          {% if rpc_methods.size > 0 %}
            _godot_setup_rpc_configs
          {% end %}
          _ready if responds_to?(:_ready)
          {% if has_tool_rebuild && has_ready_def %}
            seed_tool_rebuild_hash!(true) if responds_to?(:seed_tool_rebuild_hash!)
          {% end %}
        when "_process"
          ::Godot::ThreadSafety.flush_main_thread_queue!
          ::Godot.pump_awaiting_fibers_once_per_frame!
          {% if has_tool_rebuild && has_process_def %}
            if responds_to?(:check_tool_rebuild) && check_tool_rebuild(delta)
              rebuild_geometry if responds_to?(:rebuild_geometry)
            end
          {% end %}
          _process(delta) if responds_to?(:_process)
        when "_physics_process"
          ::Godot::ThreadSafety.flush_main_thread_queue!
          ::Godot.pump_awaiting_fibers_once_per_frame!
          _physics_process(delta) if responds_to?(:_physics_process)
        else
          {% if is_reopen %}
            previous_def
          {% else %}
            super
          {% end %}
        end
      end
    end

    {% if !has_custom_virtual_with_data && (has_draw || has_input || has_unhandled_input || has_unhandled_key_input || has_shortcut_input || has_gui_input || user_methods.size > 0) %}
    def _godot_call_virtual_with_data(method_name : String, args : Void**, ret : Void*) : Void
      ::Godot::NodeContext.scope(self) do
        case method_name
        {% for m in user_methods %}
        when {{m.stringify}}
          {{m.id}}
        {% end %}
        {% if has_draw %}
        when "_draw", "draw"
          _draw if responds_to?(:_draw)
        {% end %}
        {% if has_input %}
        when "_input", "input"
          if !args.null? && !args[0].null?
            _input(::Godot::InputEvent.wrap_virtual_arg(args[0]))
          end
        {% end %}
        {% if has_unhandled_input %}
        when "_unhandled_input", "unhandled_input"
          if !args.null? && !args[0].null?
            _unhandled_input(::Godot::InputEvent.wrap_virtual_arg(args[0]))
          end
        {% end %}
        {% if has_unhandled_key_input %}
        when "_unhandled_key_input", "unhandled_key_input"
          if !args.null? && !args[0].null?
            _unhandled_key_input(::Godot::InputEvent.wrap_virtual_arg(args[0]))
          end
        {% end %}
        {% if has_shortcut_input %}
        when "_shortcut_input", "shortcut_input"
          if !args.null? && !args[0].null?
            _shortcut_input(::Godot::InputEvent.wrap_virtual_arg(args[0]))
          end
        {% end %}
        {% if has_gui_input %}
        when "_gui_input", "gui_input"
          if !args.null? && !args[0].null?
            _gui_input(::Godot::InputEvent.wrap_virtual_arg(args[0]))
          end
        {% end %}
        else
          {% if is_reopen %}
            previous_def
          {% else %}
            super
          {% end %}
        end
      end
    end
    {% end %}

    {% if callable_method_names.size > 0 %}
    def _godot_has_crystal_method?(method : String) : Bool
      case method
      {% for m_name in callable_method_names %}
      when {{m_name}}
        true
      {% end %}
      else
        {% if is_reopen %}
          previous_def(method)
        {% else %}
          super(method)
        {% end %}
      end
    end
    {% end %}

    {% if callable_methods_0.size > 0 %}
    def _godot_dispatch_crystal_0(method : String) : Bool
      ::Godot::NodeContext.scope(self) do
        case method
        {% for m_name in callable_methods_0 %}
        when {{m_name}}
          {{m_name.id}}
          true
        {% end %}
        else
          {% if is_reopen %}
            previous_def(method)
          {% else %}
            super(method)
          {% end %}
        end
      end
    end
    {% end %}

    {% if callable_methods_1.size > 0 %}
    def _godot_dispatch_crystal_1(method : String, a0 : ::Godot::Variant) : Bool
      ::Godot::NodeContext.scope(self) do
        case method
        {% for item in callable_methods_1 %}
        {% m_name = item[0] %}
        {% t0 = item[1] %}
        {%
          unbox0 = if t0 == "Int32"
                     "a0.as_i32"
                   elsif t0 == "Int64"
                     "a0.as_i64"
                   elsif t0 == "Float32"
                     "a0.as_f32"
                   elsif t0 == "Float64"
                     "a0.as_f64"
                   elsif t0 == "Bool"
                     "a0.as_bool"
                   elsif t0 == "String"
                     "a0.as_s"
                   elsif t0 == "Vector2"
                     "a0.as_v2"
                   elsif t0 == "Vector2i"
                     "a0.as_v2i"
                   elsif t0 == "Vector3"
                     "a0.as_v3"
                   elsif t0 == "Vector3i"
                     "a0.as_v3i"
                   elsif t0 == "Color"
                     "a0.as_color"
                   elsif t0 == "Dictionary" || t0 == "GodotDictionary"
                     "a0.as_dict"
                   else
                     "a0"
                   end
        %}
        when {{m_name}}
          {{m_name.id}}({{unbox0.id}})
          true
        {% end %}
        else
          {% if is_reopen %}
            previous_def(method, a0)
          {% else %}
            super(method, a0)
          {% end %}
        end
      end
    end
    {% end %}

    {% if callable_methods_2.size > 0 %}
    def _godot_dispatch_crystal_2(method : String, a0 : ::Godot::Variant, a1 : ::Godot::Variant) : Bool
      ::Godot::NodeContext.scope(self) do
        case method
        {% for item in callable_methods_2 %}
        {% m_name = item[0] %}
        {% t0 = item[1] %}
        {% t1 = item[2] %}
        {%
          unbox0 = if t0 == "Int32"
                     "a0.as_i32"
                   elsif t0 == "Int64"
                     "a0.as_i64"
                   elsif t0 == "Float32"
                     "a0.as_f32"
                   elsif t0 == "Float64"
                     "a0.as_f64"
                   elsif t0 == "Bool"
                     "a0.as_bool"
                   elsif t0 == "String"
                     "a0.as_s"
                   elsif t0 == "Vector2"
                     "a0.as_v2"
                   elsif t0 == "Vector2i"
                     "a0.as_v2i"
                   elsif t0 == "Vector3"
                     "a0.as_v3"
                   elsif t0 == "Vector3i"
                     "a0.as_v3i"
                   elsif t0 == "Color"
                     "a0.as_color"
                   elsif t0 == "Dictionary" || t0 == "GodotDictionary"
                     "a0.as_dict"
                   else
                     "a0"
                   end
          unbox1 = if t1 == "Int32"
                     "a1.as_i32"
                   elsif t1 == "Int64"
                     "a1.as_i64"
                   elsif t1 == "Float32"
                     "a1.as_f32"
                   elsif t1 == "Float64"
                     "a1.as_f64"
                   elsif t1 == "Bool"
                     "a1.as_bool"
                   elsif t1 == "String"
                     "a1.as_s"
                   elsif t1 == "Vector2"
                     "a1.as_v2"
                   elsif t1 == "Vector2i"
                     "a1.as_v2i"
                   elsif t1 == "Vector3"
                     "a1.as_v3"
                   elsif t1 == "Vector3i"
                     "a1.as_v3i"
                   elsif t1 == "Color"
                     "a1.as_color"
                   elsif t1 == "Dictionary" || t1 == "GodotDictionary"
                     "a1.as_dict"
                   else
                     "a1"
                   end
        %}
        when {{m_name}}
          {{m_name.id}}({{unbox0.id}}, {{unbox1.id}})
          true
        {% end %}
        else
          {% if is_reopen %}
            previous_def(method, a0, a1)
          {% else %}
            super(method, a0, a1)
          {% end %}
        end
      end
    end
    {% end %}

    def export_config_hash : UInt64
      hasher = Crystal::Hasher.new
      {% if is_reopen %}
        hasher = previous_def.hash(hasher)
      {% else %}
        hasher = super.hash(hasher)
      {% end %}
      {% for item in props %}
        {% if item[0] == :prop %}
          {% arg = item[1] %}
          {% anno = item[2] %}
          {% var_name = arg.is_a?(Assign) ? arg.target : arg.var %}
          {% if anno && anno.name.stringify != "ExportToolButton" %}
            {%
              non_nil_type = nil
              base_type_str = ""
              raw_nn = ""
              if arg.is_a?(Assign)
                val = arg.value
                if val.is_a?(NumberLiteral)
                  var_type = "Float64"
                elsif val.is_a?(StringLiteral)
                  var_type = "String"
                elsif val.is_a?(BoolLiteral)
                  var_type = "Bool"
                elsif val.is_a?(Call)
                  rec = val.receiver ? val.receiver.stringify.gsub(/^(::)?Godot::/, "") : val.name.stringify.gsub(/^(::)?Godot::/, "")
                  var_type = rec
                elsif val.is_a?(Path)
                  var_type = val.stringify.gsub(/^(::)?Godot::/, "")
                else
                  var_type = "Variant"
                end
              elsif arg.type
                var_type = arg.type.stringify.gsub(/^(::)?Godot::/, "")
                non_nil_type = arg.type.is_a?(Union) ? arg.type.types.reject { |sub_t| sub_t.stringify == "Nil" || sub_t.stringify == "::Nil" }[0] : arg.type
                if non_nil_type
                  raw_nn = non_nil_type.stringify.gsub(/\?$/, "").strip
                  base_type_str = raw_nn.gsub(/^(::)?Godot::/, "")
                end
              else
                var_type = "Variant"
              end
              is_enum_prop = non_nil_type && non_nil_type.is_a?(Path) && ((non_nil_type.resolve? && (non_nil_type.resolve < Enum)) || local_enums[base_type_str])
              is_obj_prop = false
              if !is_enum_prop && non_nil_type && non_nil_type.is_a?(Path) && !["Float32", "Float64", "Int32", "Int64", "Int8", "Int16", "UInt8", "UInt16", "UInt32", "UInt64", "Bool", "String", "Symbol", "Vector2", "Vector2i", "Vector3", "Vector3i", "Vector4", "Vector4i", "Color", "Rect2", "Rect2i", "Transform2D", "Transform3D", "Plane", "Quaternion", "AABB", "Basis", "Projection", "Variant", "Callable", "Signal", "Dictionary", "GodotDictionary", "Array", "PackedByteArray", "PackedInt32Array", "PackedInt64Array", "PackedFloat32Array", "PackedFloat64Array", "PackedStringArray", "PackedVector2Array", "PackedVector3Array", "PackedColorArray", "PackedVector4Array", "RID", "NodePath", "StringName", "Nil"].includes?(base_type_str) && !base_type_str.starts_with?("Array(") && !base_type_str.starts_with?("::Array(") && !base_type_str.starts_with?("GodotArray(") && !base_type_str.starts_with?("GArray(") && !base_type_str.starts_with?("Dictionary(") && !base_type_str.starts_with?("Packed") && !base_type_str.starts_with?("Proc(")
                if non_nil_type.resolve?
                  if non_nil_type.resolve <= ::Godot::Object
                    is_obj_prop = true
                  end
                elsif !raw_nn.includes?("::") && ::Godot.has_constant?(base_type_str)
                  godot_t_path = parse_type("::Godot::#{base_type_str.id}")
                  if godot_t_path.resolve? && (godot_t_path.resolve <= ::Godot::Object)
                    is_obj_prop = true
                  end
                elsif anno
                  is_obj_prop = true
                end
              end
            %}
            {% if is_obj_prop %}
              hasher = (self.{{var_name.id}}.try(&.instance_id) || 0_u64).hash(hasher)
            {% else %}
              hasher = self.{{var_name.id}}.hash(hasher)
            {% end %}
          {% end %}
        {% elsif item[0] == :custom_string_enum %}
          hasher = self.{{item[1].id}}.hash(hasher)
        {% elsif item[0] == :custom_material_prop %}
          hasher = (self.{{item[1].id}}.try(&.instance_id) || 0_u64).hash(hasher)
        {% end %}
      {% end %}
      hasher.result
    end

    def apply_dictionary_properties!(dict : ::Godot::Dictionary) : Void
      {% if is_reopen %}
        previous_def(dict)
      {% else %}
        super(dict)
      {% end %}
      {% for item in props %}
        {% if item[0] == :prop %}
          {% arg = item[1] %}
          {% anno = item[2] %}
          {% var_name = arg.is_a?(Assign) ? arg.target : arg.var %}
          {% if anno && anno.name.stringify != "ExportToolButton" %}
            {%
              non_nil_type = nil
              base_type_str = ""
              if arg.is_a?(Assign)
                val = arg.value
                if val.is_a?(NumberLiteral)
                  k = val.kind.stringify
                  if k == ":f32" || k == "f32"
                    var_type = "Float32"
                  elsif k.includes?("f") || val.stringify.includes?(".")
                    var_type = "Float64"
                  elsif k.includes?("i64") || k.includes?("u64")
                    var_type = "Int64"
                  else
                    var_type = "Int32"
                  end
                elsif val.is_a?(StringLiteral)
                  var_type = "String"
                elsif val.is_a?(BoolLiteral)
                  var_type = "Bool"
                elsif val.is_a?(Call)
                  rec = val.receiver ? val.receiver.stringify.gsub(/^(::)?Godot::/, "") : val.name.stringify.gsub(/^(::)?Godot::/, "")
                  var_type = rec
                elsif val.is_a?(Path)
                  var_type = val.stringify.gsub(/^(::)?Godot::/, "")
                else
                  var_type = "Variant"
                end
              elsif arg.type
                var_type = arg.type.stringify.gsub(/^(::)?Godot::/, "")
                non_nil_type = arg.type.is_a?(Union) ? arg.type.types.reject { |sub_t| sub_t.stringify == "Nil" || sub_t.stringify == "::Nil" }[0] : arg.type
                if non_nil_type
                  raw_nn = non_nil_type.stringify.gsub(/\?$/, "").strip
                  base_type_str = raw_nn.gsub(/^(::)?Godot::/, "")
                  var_type = base_type_str
                end
              else
                var_type = "Variant"
              end
              is_enum_prop = non_nil_type && non_nil_type.is_a?(Path) && ((non_nil_type.resolve? && (non_nil_type.resolve < Enum)) || local_enums[base_type_str])

              prop_keys = [var_name.stringify]
              min_bound = nil
              max_bound = nil
              a_name = anno.name.is_a?(Path) ? anno.name.names.last.stringify : anno.name.stringify
              if a_name == "ExportRange" && anno.args.size > 0
                if anno.args[0].is_a?(RangeLiteral)
                  min_bound = anno.args[0].begin
                  max_bound = anno.args[0].end
                elsif anno.args.size >= 2
                  min_bound = anno.args[0]
                  max_bound = anno.args[1]
                end
              end
            %}
            {% if anno.named_args %}
              {% for k, v in anno.named_args %}
                {% k_s = k.stringify %}
                {% if k_s == "aliases" && v.is_a?(ArrayLiteral) %}
                  {% for al_item in v %}
                    {% al_str = (al_item.is_a?(StringLiteral) ? al_item : al_item.id.stringify).gsub(/^\"|\"$/, "") %}
                    {% prop_keys << al_str unless prop_keys.includes?(al_str) %}
                  {% end %}
                {% elsif k_s == "alias" %}
                  {% al_str = (v.is_a?(StringLiteral) ? v : v.id.stringify).gsub(/^\"|\"$/, "") %}
                  {% prop_keys << al_str unless prop_keys.includes?(al_str) %}
                {% elsif k_s == "range" && v.is_a?(RangeLiteral) %}
                  {% min_bound = v.begin %}
                  {% max_bound = v.end %}
                {% end %}
              {% end %}
            {% end %}
            raw_v_{{var_name.id}} : ::Godot::Variant? = nil
            {% for pk in prop_keys %}
              if raw_v_{{var_name.id}}.nil? && dict.has_key?({{pk}})
                raw_v_{{var_name.id}} = dict[{{pk}}]
              end
            {% end %}
            if v_{{var_name.id}} = raw_v_{{var_name.id}}
              {% if var_type == "Float32" %}
                val_{{var_name.id}} = v_{{var_name.id}}.as_f32(self.{{var_name.id}})
                {% if min_bound && max_bound %}
                  val_{{var_name.id}} = val_{{var_name.id}}.clamp(({{min_bound}}).to_f32, ({{max_bound}}).to_f32)
                {% end %}
                self.{{var_name.id}} = val_{{var_name.id}}
              {% elsif var_type == "Float64" %}
                val_{{var_name.id}} = v_{{var_name.id}}.as_f64(self.{{var_name.id}})
                {% if min_bound && max_bound %}
                  val_{{var_name.id}} = val_{{var_name.id}}.clamp(({{min_bound}}).to_f64, ({{max_bound}}).to_f64)
                {% end %}
                self.{{var_name.id}} = val_{{var_name.id}}
              {% elsif var_type == "Int32" %}
                val_{{var_name.id}} = v_{{var_name.id}}.as_i32(self.{{var_name.id}})
                {% if min_bound && max_bound %}
                  val_{{var_name.id}} = val_{{var_name.id}}.clamp(({{min_bound}}).to_i32, ({{max_bound}}).to_i32)
                {% end %}
                self.{{var_name.id}} = val_{{var_name.id}}
              {% elsif var_type == "Int64" %}
                val_{{var_name.id}} = v_{{var_name.id}}.as_i64(self.{{var_name.id}})
                {% if min_bound && max_bound %}
                  val_{{var_name.id}} = val_{{var_name.id}}.clamp(({{min_bound}}).to_i64, ({{max_bound}}).to_i64)
                {% end %}
                self.{{var_name.id}} = val_{{var_name.id}}
              {% elsif var_type == "Bool" %}
                self.{{var_name.id}} = v_{{var_name.id}}.as_bool(self.{{var_name.id}})
              {% elsif var_type == "String" %}
                self.{{var_name.id}} = v_{{var_name.id}}.as_s(self.{{var_name.id}})
              {% elsif var_type == "Vector2" %}
                self.{{var_name.id}} = v_{{var_name.id}}.as_v2(self.{{var_name.id}})
              {% elsif var_type == "Vector3" %}
                self.{{var_name.id}} = v_{{var_name.id}}.as_v3(self.{{var_name.id}})
              {% elsif var_type == "Color" %}
                self.{{var_name.id}} = v_{{var_name.id}}.as_color(self.{{var_name.id}})
              {% elsif is_enum_prop %}
                if v_{{var_name.id}}.variant_type == ::Godot::Variant::Type::STRING
                  s_enum_{{var_name.id}} = v_{{var_name.id}}.as_s.downcase
                  {{non_nil_type.id}}.each do |e_val, _|
                    if e_val.to_s.downcase == s_enum_{{var_name.id}} || e_val.to_s.underscore == s_enum_{{var_name.id}}
                      self.{{var_name.id}} = e_val
                    end
                  end
                else
                  self.{{var_name.id}} = {{non_nil_type.id}}.from_value?(v_{{var_name.id}}.as_i64(self.{{var_name.id}}.to_i64)) || self.{{var_name.id}}
                end
              {% end %}
            end
          {% end %}
        {% elsif item[0] == :custom_string_enum %}
          if dict.has_key?("{{item[1].id}}")
            self.{{item[1].id}} = dict["{{item[1].id}}"].as_s(self.{{item[1].id}})
          end
        {% end %}
      {% end %}
    end

    def _godot_set_property(prop_name : String, val_ptr : Void*) : Void
      case prop_name
      {% for item in props %}
        {% if item[0] == :prop %}
          {% arg = item[1] %}
          {% anno = item[2] %}
          {% var_name = arg.is_a?(Assign) ? arg.target : arg.var %}
          {%
            non_nil_type = nil
            is_nilable = false
            base_type_str = ""
            resolved_obj_type = nil
            if arg.is_a?(Assign)
              val = arg.value
              if val.is_a?(NumberLiteral)
                k = val.kind.stringify
                if k == ":f32" || k == "f32"
                  var_type = "Float32"
                elsif k.includes?("f") || val.stringify.includes?(".")
                  var_type = "Float64"
                elsif k.includes?("i64") || k.includes?("u64")
                  var_type = "Int64"
                else
                  var_type = "Int32"
                end
              elsif val.is_a?(StringLiteral)
                var_type = "String"
              elsif val.is_a?(BoolLiteral)
                var_type = "Bool"
              elsif val.is_a?(Call)
                rec = val.receiver ? val.receiver.stringify.gsub(/^(::)?Godot::/, "") : val.name.stringify.gsub(/^(::)?Godot::/, "")
                if ["Vector2", "Vector2i", "Vector3", "Vector3i", "Color", "Rect2", "Rect2i", "Transform2D", "Transform3D", "Plane", "Quaternion", "AABB", "Basis", "Dictionary", "GodotDictionary", "PackedByteArray", "PackedInt32Array", "PackedInt64Array", "PackedFloat32Array", "PackedFloat64Array", "PackedStringArray", "PackedVector2Array", "PackedVector3Array", "PackedColorArray", "PackedVector4Array"].includes?(rec)
                  var_type = rec
                elsif ["Proc", "proc", "lambda", "Callable"].includes?(rec)
                  var_type = "Callable"
                else
                  var_type = "Variant"
                end
              elsif val.is_a?(Path)
                var_type = val.stringify.gsub(/^(::)?Godot::/, "")
              elsif val.is_a?(ProcPointer) || val.is_a?(ProcLiteral)
                var_type = "Callable"
              else
                var_type = "Variant"
              end
            elsif arg.type
              var_type = arg.type.stringify.gsub(/^(::)?Godot::/, "")
              is_nilable = arg.type.is_a?(Union) || arg.type.stringify.ends_with?("?")
              non_nil_type = arg.type.is_a?(Union) ? arg.type.types.reject { |sub_t| sub_t.stringify == "Nil" || sub_t.stringify == "::Nil" }[0] : arg.type
              if non_nil_type
                raw_nn = non_nil_type.stringify.gsub(/\?$/, "").strip
                base_type_str = raw_nn.gsub(/^(::)?Godot::/, "")
                resolved_obj_type = raw_nn.id
              end
            else
              var_type = "Variant"
            end
            is_std_array = non_nil_type && non_nil_type.is_a?(Generic) && (non_nil_type.name.stringify == "Array" || non_nil_type.name.stringify == "::Array")
            is_godot_array = non_nil_type && non_nil_type.is_a?(Generic) && (non_nil_type.name.stringify.ends_with?("GodotArray") || non_nil_type.name.stringify.ends_with?("GArray"))
            array_elem_type = (is_std_array || is_godot_array) ? non_nil_type.type_vars[0] : nil
            is_enum_prop = non_nil_type && non_nil_type.is_a?(Path) && ((non_nil_type.resolve? && (non_nil_type.resolve < Enum)) || local_enums[base_type_str])
            is_obj_prop = false
            if !is_enum_prop && non_nil_type && non_nil_type.is_a?(Path) && !["Float32", "Float64", "Int32", "Int64", "Int8", "Int16", "UInt8", "UInt16", "UInt32", "UInt64", "Bool", "String", "Symbol", "Vector2", "Vector2i", "Vector3", "Vector3i", "Vector4", "Vector4i", "Color", "Rect2", "Rect2i", "Transform2D", "Transform3D", "Plane", "Quaternion", "AABB", "Basis", "Projection", "Variant", "Callable", "Signal", "Dictionary", "GodotDictionary", "Array", "PackedByteArray", "PackedInt32Array", "PackedInt64Array", "PackedFloat32Array", "PackedFloat64Array", "PackedStringArray", "PackedVector2Array", "PackedVector3Array", "PackedColorArray", "PackedVector4Array", "RID", "NodePath", "StringName", "Nil"].includes?(base_type_str) && !base_type_str.starts_with?("Array(") && !base_type_str.starts_with?("::Array(") && !base_type_str.starts_with?("GodotArray(") && !base_type_str.starts_with?("GArray(") && !base_type_str.starts_with?("Dictionary(") && !base_type_str.starts_with?("Packed") && !base_type_str.starts_with?("Proc(")
              if non_nil_type.resolve?
                if non_nil_type.resolve <= ::Godot::Object
                  is_obj_prop = true
                end
              elsif !raw_nn.includes?("::") && ::Godot.has_constant?(base_type_str)
                godot_t_path = parse_type("::Godot::#{base_type_str.id}")
                if godot_t_path.resolve? && (godot_t_path.resolve <= ::Godot::Object)
                  is_obj_prop = true
                  resolved_obj_type = "::Godot::#{base_type_str.id}".id
                end
              elsif anno
                is_obj_prop = true
              end
            end
          %}
          when "{{var_name.id}}"
            {% if var_type == "Float32" %}
              self.{{var_name.id}} = val_ptr.as(Float64*).value.to_f32
            {% elsif var_type == "Float64" %}
              self.{{var_name.id}} = val_ptr.as(Float64*).value
            {% elsif var_type == "Int32" %}
              self.{{var_name.id}} = val_ptr.as(Int64*).value.to_i32
            {% elsif var_type == "Int64" %}
              self.{{var_name.id}} = val_ptr.as(Int64*).value
            {% elsif var_type == "Bool" %}
              self.{{var_name.id}} = val_ptr.as(UInt8*).value != 0_u8
            {% elsif var_type == "Vector2" %}
              self.{{var_name.id}} = val_ptr.as(::Godot::Vector2*).value
            {% elsif var_type == "Vector2i" %}
              self.{{var_name.id}} = val_ptr.as(::Godot::Vector2i*).value
            {% elsif var_type == "Vector3" %}
              self.{{var_name.id}} = val_ptr.as(::Godot::Vector3*).value
            {% elsif var_type == "Vector3i" %}
              self.{{var_name.id}} = val_ptr.as(::Godot::Vector3i*).value
            {% elsif var_type == "Color" %}
              self.{{var_name.id}} = val_ptr.as(::Godot::Color*).value
            {% elsif var_type == "Rect2" %}
              self.{{var_name.id}} = val_ptr.as(::Godot::Rect2*).value
            {% elsif var_type == "Transform3D" %}
              self.{{var_name.id}} = val_ptr.as(::Godot::Transform3D*).value
            {% elsif var_type == "String" %}
              c_str = val_ptr.as(Pointer(UInt8)*).value
              self.{{var_name.id}} = c_str.null? ? "" : String.new(c_str)
            {% elsif ["PackedByteArray", "PackedInt32Array", "PackedInt64Array", "PackedFloat32Array", "PackedFloat64Array", "PackedStringArray", "PackedVector2Array", "PackedVector3Array", "PackedColorArray", "PackedVector4Array"].includes?(var_type) %}
              self.{{var_name.id}} = ::Godot::{{var_type.id}}.from_bridge_payload(val_ptr)
            {% elsif var_type == "Dictionary" || var_type == "GodotDictionary" %}
              self.{{var_name.id}} = ::Godot::Dictionary.from_bridge_payload(val_ptr)
            {% elsif is_std_array %}
              self.{{var_name.id}} = ::Godot::Bridge.array_from_bridge_payload(val_ptr, {{array_elem_type}})
            {% elsif is_godot_array %}
              self.{{var_name.id}} = ::Godot::GodotArray({{array_elem_type}}).from_bridge_payload(val_ptr)
            {% elsif is_enum_prop %}
              self.{{var_name.id}} = {{non_nil_type.id}}.from_value?(val_ptr.as(Int64*).value) || self.{{var_name.id}}
            {% elsif is_obj_prop %}
              obj_ptr = val_ptr.null? ? Pointer(Void).null : val_ptr.as(Void**).value
              if obj_ptr.null?
                {% if is_nilable %}
                  self.{{var_name.id}} = nil
                {% else %}
                  self.{{var_name.id}} = {{resolved_obj_type}}._null_return
                {% end %}
              else
                self.{{var_name.id}} = ::Godot::RefCounted._resolve_property_instance({{resolved_obj_type}}, obj_ptr)
              end
            {% end %}
        {% elsif item[0] == :custom_string_enum %}
          when "{{item[1].id}}"
            c_str = val_ptr.as(Pointer(UInt8)*).value
            self.{{item[1].id}} = c_str.null? ? "" : String.new(c_str)
        {% elsif item[0] == :custom_material_prop %}
          when "{{item[1].id}}"
            obj_ptr = val_ptr.null? ? Pointer(Void).null : val_ptr.as(Void**).value
            if obj_ptr.null?
              self.{{item[1].id}} = nil
            else
              self.{{item[1].id}} = ::Godot::RefCounted._resolve_property_instance(::Godot::Material, obj_ptr)
            end
        {% end %}
      {% end %}
      else
        {% if is_reopen %}
          previous_def
        {% else %}
          super
        {% end %}
      end
    end

    def _godot_get_property(prop_name : String, ret_ptr : Void*) : Void
      case prop_name
      {% for item in props %}
        {% if item[0] == :prop %}
          {% arg = item[1] %}
          {% anno = item[2] %}
          {% var_name = arg.is_a?(Assign) ? arg.target : arg.var %}
          {%
            non_nil_type = nil
            is_nilable = false
            base_type_str = ""
            resolved_obj_type = nil
            if arg.is_a?(Assign)
              val = arg.value
              if val.is_a?(NumberLiteral)
                k = val.kind.stringify
                if k == ":f32" || k == "f32"
                  var_type = "Float32"
                elsif k.includes?("f") || val.stringify.includes?(".")
                  var_type = "Float64"
                elsif k.includes?("i64") || k.includes?("u64")
                  var_type = "Int64"
                else
                  var_type = "Int32"
                end
              elsif val.is_a?(StringLiteral)
                var_type = "String"
              elsif val.is_a?(BoolLiteral)
                var_type = "Bool"
              elsif val.is_a?(Call)
                rec = val.receiver ? val.receiver.stringify.gsub(/^(::)?Godot::/, "") : val.name.stringify.gsub(/^(::)?Godot::/, "")
                if ["Vector2", "Vector2i", "Vector3", "Vector3i", "Color", "Rect2", "Rect2i", "Transform2D", "Transform3D", "Plane", "Quaternion", "AABB", "Basis", "Dictionary", "GodotDictionary", "PackedByteArray", "PackedInt32Array", "PackedInt64Array", "PackedFloat32Array", "PackedFloat64Array", "PackedStringArray", "PackedVector2Array", "PackedVector3Array", "PackedColorArray", "PackedVector4Array"].includes?(rec)
                  var_type = rec
                elsif ["Proc", "proc", "lambda", "Callable"].includes?(rec)
                  var_type = "Callable"
                else
                  var_type = "Variant"
                end
              elsif val.is_a?(Path)
                var_type = val.stringify.gsub(/^(::)?Godot::/, "")
              elsif val.is_a?(ProcPointer) || val.is_a?(ProcLiteral)
                var_type = "Callable"
              else
                var_type = "Variant"
              end
            elsif arg.type
              var_type = arg.type.stringify.gsub(/^(::)?Godot::/, "")
              is_nilable = arg.type.is_a?(Union) || arg.type.stringify.ends_with?("?")
              non_nil_type = arg.type.is_a?(Union) ? arg.type.types.reject { |sub_t| sub_t.stringify == "Nil" || sub_t.stringify == "::Nil" }[0] : arg.type
              if non_nil_type
                raw_nn = non_nil_type.stringify.gsub(/\?$/, "").strip
                base_type_str = raw_nn.gsub(/^(::)?Godot::/, "")
                resolved_obj_type = raw_nn.id
              end
            else
              var_type = "Variant"
            end
            is_std_array = non_nil_type && non_nil_type.is_a?(Generic) && (non_nil_type.name.stringify == "Array" || non_nil_type.name.stringify == "::Array")
            is_godot_array = non_nil_type && non_nil_type.is_a?(Generic) && (non_nil_type.name.stringify.ends_with?("GodotArray") || non_nil_type.name.stringify.ends_with?("GArray"))
            is_enum_prop = non_nil_type && non_nil_type.is_a?(Path) && ((non_nil_type.resolve? && (non_nil_type.resolve < Enum)) || local_enums[base_type_str])
            is_obj_prop = false
            if !is_enum_prop && non_nil_type && non_nil_type.is_a?(Path) && !["Float32", "Float64", "Int32", "Int64", "Int8", "Int16", "UInt8", "UInt16", "UInt32", "UInt64", "Bool", "String", "Symbol", "Vector2", "Vector2i", "Vector3", "Vector3i", "Vector4", "Vector4i", "Color", "Rect2", "Rect2i", "Transform2D", "Transform3D", "Plane", "Quaternion", "AABB", "Basis", "Projection", "Variant", "Callable", "Signal", "Dictionary", "GodotDictionary", "Array", "PackedByteArray", "PackedInt32Array", "PackedInt64Array", "PackedFloat32Array", "PackedFloat64Array", "PackedStringArray", "PackedVector2Array", "PackedVector3Array", "PackedColorArray", "PackedVector4Array", "RID", "NodePath", "StringName", "Nil"].includes?(base_type_str) && !base_type_str.starts_with?("Array(") && !base_type_str.starts_with?("::Array(") && !base_type_str.starts_with?("GodotArray(") && !base_type_str.starts_with?("GArray(") && !base_type_str.starts_with?("Dictionary(") && !base_type_str.starts_with?("Packed") && !base_type_str.starts_with?("Proc(")
              if non_nil_type.resolve?
                if non_nil_type.resolve <= ::Godot::Object
                  is_obj_prop = true
                end
              elsif !raw_nn.includes?("::") && ::Godot.has_constant?(base_type_str)
                godot_t_path = parse_type("::Godot::#{base_type_str.id}")
                if godot_t_path.resolve? && (godot_t_path.resolve <= ::Godot::Object)
                  is_obj_prop = true
                  resolved_obj_type = "::Godot::#{base_type_str.id}".id
                end
              elsif anno
                is_obj_prop = true
              end
            end
          %}
          when "{{var_name.id}}"
            {% if var_type == "Float32" || var_type == "Float64" %}
              ret_ptr.as(Float64*).value = self.{{var_name.id}}.to_f64
            {% elsif var_type == "Int32" || var_type == "Int64" %}
              ret_ptr.as(Int64*).value = self.{{var_name.id}}.to_i64
            {% elsif var_type == "Bool" %}
              ret_ptr.as(UInt8*).value = self.{{var_name.id}} ? 1_u8 : 0_u8
            {% elsif var_type == "Vector2" %}
              ret_ptr.as(::Godot::Vector2*).value = self.{{var_name.id}}
            {% elsif var_type == "Vector2i" %}
              ret_ptr.as(::Godot::Vector2i*).value = self.{{var_name.id}}
            {% elsif var_type == "Vector3" %}
              ret_ptr.as(::Godot::Vector3*).value = self.{{var_name.id}}
            {% elsif var_type == "Vector3i" %}
              ret_ptr.as(::Godot::Vector3i*).value = self.{{var_name.id}}
            {% elsif var_type == "Color" %}
              ret_ptr.as(::Godot::Color*).value = self.{{var_name.id}}
            {% elsif var_type == "Rect2" %}
              ret_ptr.as(::Godot::Rect2*).value = self.{{var_name.id}}
            {% elsif var_type == "Transform3D" %}
              ret_ptr.as(::Godot::Transform3D*).value = self.{{var_name.id}}
            {% elsif var_type == "String" %}
              ret_ptr.as(Pointer(UInt8)*).value = self.{{var_name.id}}.to_unsafe
            {% elsif ["PackedByteArray", "PackedInt32Array", "PackedInt64Array", "PackedFloat32Array", "PackedFloat64Array", "PackedStringArray", "PackedVector2Array", "PackedVector3Array", "PackedColorArray", "PackedVector4Array", "Dictionary", "GodotDictionary"].includes?(var_type) || is_godot_array %}
              self.{{var_name.id}}.write_bridge_payload(ret_ptr)
            {% elsif is_std_array %}
              ::Godot::Bridge.write_array_bridge_payload(self.{{var_name.id}}, ret_ptr)
            {% elsif is_enum_prop %}
              ret_ptr.as(Int64*).value = self.{{var_name.id}}.try(&.to_i64) || 0_i64
            {% elsif is_obj_prop %}
              ret_ptr.as(Void**).value = self.{{var_name.id}}.try(&.live_pointer) || Pointer(Void).null
            {% end %}
        {% elsif item[0] == :custom_string_enum %}
          when "{{item[1].id}}"
            ret_ptr.as(Pointer(UInt8)*).value = self.{{item[1].id}}.to_unsafe
        {% elsif item[0] == :custom_material_prop %}
          when "{{item[1].id}}"
            ret_ptr.as(Void**).value = self.{{item[1].id}}.try(&.live_pointer) || Pointer(Void).null
        {% end %}
      {% end %}
      else
        {% if is_reopen %}
          previous_def
        {% else %}
          super
        {% end %}
      end
    end

    def _godot_call_tool_button(button_name : String) : Void
      case button_name
      {% for tb in tool_buttons %}
      when "{{tb[0].id}}"
        {% if tb[2] == :proc_property %}
          if btn = self.{{tb[0].id}}
            btn.call
          end
        {% else %}
          self.{{tb[0].id}}
        {% end %}
      {% end %}
      else
        {% if is_reopen %}
          previous_def
        {% else %}
          super
        {% end %}
      end
    end

    def self._godot_register_node_class : Void
      {% if has_prev_node_reg %}
        previous_def
      {% end %}

  properties_{{class_name}} = Array(::Godot::PropertyInfo).new
  constants_{{class_name}} = Array(::Godot::ConstantInfo).new
  methods_{{class_name}} = Array(String).new
  {% if user_methods.size > 0 %}
    {% inherited_method_names = [] of String %}
    {% p_type = parse_type(parent_name.stringify).resolve? %}
    {% if p_type %}
      {% for pm in p_type.methods %}
        {% inherited_method_names << pm.name.stringify %}
      {% end %}
      {% for anc in p_type.ancestors %}
        {% for am in anc.methods %}
          {% inherited_method_names << am.name.stringify %}
        {% end %}
      {% end %}
    {% end %}
    {% for m in user_methods %}
      {% unless inherited_method_names.includes?(m.stringify) %}
        methods_{{class_name}} << {{m.stringify}}
      {% end %}
    {% end %}
  {% end %}
  {% for c in class_constants %}
    constants_{{class_name}} << ::Godot::ConstantInfo.new(
      {{c[0]}},
      {{c[1]}},
      {{c[2]}}::{{c[3].id}}.to_i64,
      {{c[4]}}
    )
  {% end %}
  {% for item in props %}
    {% if item[0] == :category %}
      properties_{{class_name}} << ::Godot::PropertyInfo.new(
        {{item[1]}},
        "",
        0,
        0_u32,
        "",
        128_u32
      )
    {% elsif item[0] == :group %}
      properties_{{class_name}} << ::Godot::PropertyInfo.new(
        {{item[1]}},
        "",
        0,
        0_u32,
        {{item[2]}},
        64_u32
      )
    {% elsif item[0] == :subgroup %}
      properties_{{class_name}} << ::Godot::PropertyInfo.new(
        {{item[1]}},
        "",
        0,
        0_u32,
        {{item[2]}},
        256_u32
      )
    {% elsif item[0] == :tool_button %}
      properties_{{class_name}} << ::Godot::PropertyInfo.new(
        "{{item[1].id}}",
        "Callable",
        25,
        39_u32,
        "{{item[2].id}}",
        4_u32
      )
    {% elsif item[0] == :custom_string_enum %}
      properties_{{class_name}} << ::Godot::PropertyInfo.new(
        "{{item[1].id}}",
        "String",
        4,
        ({{item[2]}}.empty? ? 0_u32 : 2_u32),
        {{item[2]}},
        6_u32
      )
    {% elsif item[0] == :custom_material_prop %}
      properties_{{class_name}} << ::Godot::PropertyInfo.new(
        "{{item[1].id}}",
        "Material",
        24,
        17_u32,
        "Material",
        6_u32
      )
    {% elsif item[0] == :prop %}
      {% arg = item[1] %}
      {% anno = item[2] %}
      {% var_name = arg.is_a?(Assign) ? arg.target : arg.var %}
      {%
        non_nil_type = nil
        raw_nn = ""
        base_type_str = ""
        if arg.is_a?(Assign)
          val = arg.value
          if val.is_a?(NumberLiteral)
            k = val.kind.stringify
            if k == ":f32" || k == "f32"
              var_type = "Float32"
            elsif k.includes?("f") || val.stringify.includes?(".")
              var_type = "Float64"
            elsif k.includes?("i64") || k.includes?("u64")
              var_type = "Int64"
            else
              var_type = "Int32"
            end
          elsif val.is_a?(StringLiteral)
            var_type = "String"
          elsif val.is_a?(BoolLiteral)
            var_type = "Bool"
          elsif val.is_a?(Call)
            rec = val.receiver ? val.receiver.stringify.gsub(/^(::)?Godot::/, "") : val.name.stringify.gsub(/^(::)?Godot::/, "")
            if ["Vector2", "Vector2i", "Vector3", "Vector3i", "Color", "Rect2", "Rect2i", "Transform2D", "Transform3D", "Plane", "Quaternion", "AABB", "Basis", "Dictionary", "GodotDictionary", "PackedByteArray", "PackedInt32Array", "PackedInt64Array", "PackedFloat32Array", "PackedFloat64Array", "PackedStringArray", "PackedVector2Array", "PackedVector3Array", "PackedColorArray", "PackedVector4Array"].includes?(rec)
              var_type = rec
            elsif ["Proc", "proc", "lambda", "Callable"].includes?(rec)
              var_type = "Callable"
            else
              var_type = "Variant"
            end
          elsif val.is_a?(Path)
            var_type = val.stringify.gsub(/^(::)?Godot::/, "")
          elsif val.is_a?(ProcPointer) || val.is_a?(ProcLiteral)
            var_type = "Callable"
          else
            var_type = "Variant"
          end
        elsif arg.type
          var_type = arg.type.stringify.gsub(/^(::)?Godot::/, "")
          non_nil_type = arg.type.is_a?(Union) ? arg.type.types.reject { |sub_t| sub_t.stringify == "Nil" || sub_t.stringify == "::Nil" }[0] : arg.type
          if non_nil_type
            raw_nn = non_nil_type.stringify.gsub(/\?$/, "").strip
            base_type_str = raw_nn.gsub(/^(::)?Godot::/, "")
            var_type = base_type_str
          end
        else
          var_type = "Variant"
        end
      %}
      {%
        vtype = 0
        hint = 0
        hint_str = ""
        is_enum = false
        if non_nil_type && non_nil_type.is_a?(Path) && ((non_nil_type.resolve? && (non_nil_type.resolve < Enum)) || local_enums[base_type_str])
          is_enum = true
          vtype = 2
          hint = 2
          enum_res = non_nil_type.resolve? || parse_type("#{class_name.id}::#{base_type_str.id}").resolve?
          if enum_res && (enum_res < Enum)
            hint_str = enum_res.constants.map { |c| "#{c.id}:#{enum_res.constant(c).id}" }.join(",")
          end
        elsif var_type == "Bool"
          vtype = 1
        elsif var_type == "Int32" || var_type == "Int64"
          vtype = 2
        elsif var_type == "Float32" || var_type == "Float64"
          vtype = 3
        elsif var_type == "String"
          vtype = 4
        elsif var_type == "Vector2"
          vtype = 5
        elsif var_type == "Vector2i"
          vtype = 6
        elsif var_type == "Rect2"
          vtype = 7
        elsif var_type == "Rect2i"
          vtype = 8
        elsif var_type == "Vector3"
          vtype = 9
        elsif var_type == "Vector3i"
          vtype = 10
        elsif var_type == "Transform2D"
          vtype = 11
        elsif var_type == "Vector4"
          vtype = 12
        elsif var_type == "Vector4i"
          vtype = 13
        elsif var_type == "Plane"
          vtype = 14
        elsif var_type == "Quaternion"
          vtype = 15
        elsif var_type == "AABB"
          vtype = 16
        elsif var_type == "Basis"
          vtype = 17
        elsif var_type == "Transform3D"
          vtype = 18
        elsif var_type == "Projection"
          vtype = 19
        elsif var_type == "Color"
          vtype = 20
        elsif var_type == "StringName"
          vtype = 21
        elsif var_type == "NodePath"
          vtype = 22
        elsif var_type == "RID"
          vtype = 23
        elsif var_type == "Callable"
          vtype = 25
        elsif var_type == "Signal"
          vtype = 26
        elsif var_type == "Dictionary" || var_type == "GodotDictionary"
          vtype = 27
        elsif var_type == "Array" || var_type.starts_with?("Array(") || var_type.starts_with?("::Array(") || var_type.starts_with?("GodotArray(") || var_type.starts_with?("GArray(")
          vtype = 28
          if arg.is_a?(TypeDeclaration) && arg.type && arg.type.is_a?(Generic) && arg.type.type_vars.size == 1
            elem_clean = arg.type.type_vars[0].stringify.split("|")[0].gsub(/\?/, "").gsub(/[\(\)]/, "").strip.gsub(/^(::)?Godot::/, "").gsub(/^::/, "")
            if !["Bool", "Int", "Int8", "Int16", "Int32", "Int64", "UInt8", "UInt16", "UInt32", "UInt64", "Float", "Float32", "Float64", "String", "Vector2", "Vector2i", "Rect2", "Rect2i", "Vector3", "Vector3i", "Transform2D", "Vector4", "Vector4i", "Plane", "Quaternion", "AABB", "Basis", "Transform3D", "Projection", "Color", "StringName", "NodePath", "RID", "Callable", "Signal", "Dictionary", "Array", "Variant", "Object", "Node", "RefCounted", "Nil"].includes?(elem_clean)
              hint = 23
              hint_str = "24/17:#{elem_clean.id}"
            end
          end
        elsif var_type == "PackedByteArray"
          vtype = 29
        elsif var_type == "PackedInt32Array"
          vtype = 30
        elsif var_type == "PackedInt64Array"
          vtype = 31
        elsif var_type == "PackedFloat32Array"
          vtype = 32
        elsif var_type == "PackedFloat64Array"
          vtype = 33
        elsif var_type == "PackedStringArray"
          vtype = 34
        elsif var_type == "PackedVector2Array"
          vtype = 35
        elsif var_type == "PackedVector3Array"
          vtype = 36
        elsif var_type == "PackedColorArray"
          vtype = 37
        elsif var_type == "PackedVector4Array"
          vtype = 38
        else
          vtype = 24
        end

        prop_usage = anno ? 6 : 2
      %}
      {% if anno %}
        {% a_name = anno.name.stringify %}
        {% if a_name == "Export" %}
          {% export_suffix = "" %}
          {% export_step = "" %}
          {% if anno.named_args %}
            {% for key, val in anno.named_args %}
              {% k_str = key.stringify %}
              {% if k_str == "type" || k_str == "resource_type" %}
                {% hint = 17 %}
                {% hint_str = val.id.stringify %}
              {% elsif k_str == "range" %}
                {% hint = 1 %}
                {% b_id = val.begin.id.gsub(/_[a-z0-9]+/, "") %}
                {% e_id = val.end.id.gsub(/_[a-z0-9]+/, "") %}
                {% hint_str = "#{b_id},#{e_id}" %}
              {% elsif k_str == "step" %}
                {% export_step = val.id.gsub(/_[a-z0-9]+/, "") %}
              {% elsif k_str == "suffix" %}
                {% raw_sfx = (val.is_a?(StringLiteral) ? val : val.id.stringify).gsub(/^\"|\"$/, "") %}
                {% export_suffix = raw_sfx.starts_with?("suffix:") ? raw_sfx : "suffix:#{raw_sfx.id}" %}
              {% elsif k_str == "enum" %}
                {% hint = 2 %}
                {% if val.is_a?(ArrayLiteral) %}
                  {% hint_str = val.map(&.id.stringify).join(",") %}
                {% elsif val.is_a?(Path) && val.resolve? && (val.resolve < Enum) %}
                  {% enum_res = val.resolve %}
                  {% hint_str = enum_res.constants.map { |c| "#{c.id}:#{enum_res.constant(c).id}" }.join(",") %}
                  {% if var_type != "String" %}
                    {% vtype = 2 %}
                  {% end %}
                {% else %}
                  {% hint_str = val.id.stringify %}
                {% end %}
              {% elsif k_str == "file" %}
                {% hint = 13 %}
                {% hint_str = val.id.stringify %}
              {% elsif k_str == "file_path" %}
                {% hint = 44 %}
                {% hint_str = val.id.stringify %}
              {% elsif k_str == "dir" %}
                {% hint = 14 %}
              {% elsif k_str == "global_file" %}
                {% hint = 15 %}
                {% hint_str = val.id.stringify %}
              {% elsif k_str == "global_dir" %}
                {% hint = 16 %}
              {% elsif k_str == "multiline" %}
                {% hint = 18 %}
              {% elsif k_str == "placeholder" %}
                {% hint = 20 %}
                {% hint_str = val.id.stringify %}
              {% elsif k_str == "flags" %}
                {% hint = 6 %}
                {% if val.is_a?(ArrayLiteral) %}
                  {% hint_str = val.map(&.id.stringify).join(",") %}
                {% elsif val.is_a?(Path) && val.resolve? && (val.resolve < Enum) %}
                  {% enum_res = val.resolve %}
                  {% valid_consts = enum_res.constants.reject { |c| c.stringify == "None" || c.stringify == "All" } %}
                  {% hint_str = valid_consts.map(&.id.stringify).join(",") %}
                  {% if var_type != "String" %}
                    {% vtype = 2 %}
                  {% end %}
                {% else %}
                  {% hint_str = val.id.stringify %}
                {% end %}
              {% elsif k_str == "flags_2d_render" %}
                {% hint = 7 %}
              {% elsif k_str == "flags_2d_physics" %}
                {% hint = 8 %}
              {% elsif k_str == "flags_2d_navigation" %}
                {% hint = 9 %}
              {% elsif k_str == "flags_3d_render" %}
                {% hint = 10 %}
              {% elsif k_str == "flags_3d_physics" %}
                {% hint = 11 %}
              {% elsif k_str == "flags_3d_navigation" %}
                {% hint = 12 %}
              {% elsif k_str == "flags_avoidance" %}
                {% hint = 37 %}
              {% elsif k_str == "exp_easing" %}
                {% hint = 4 %}
                {% hint_str = val.is_a?(BoolLiteral) ? "" : val.id.stringify %}
              {% elsif k_str == "color_no_alpha" %}
                {% hint = 21 %}
              {% elsif k_str == "node_path" %}
                {% hint = 26 %}
                {%
                  node_path_queue = [] of ASTNode
                  node_path_queue << val
                  extracted_types = [] of StringLiteral
                %}
                {% for step in [1, 2, 3, 4, 5, 6, 7, 8] %}
                  {%
                    if node_path_queue.size > 0
                      next_queue = [] of ASTNode
                      node_path_queue.each do |item|
                        if item.is_a?(Call) && item.name.stringify == "|"
                          next_queue << item.receiver
                          item.args.each { |ca| next_queue << ca }
                        elsif item.is_a?(ArrayLiteral)
                          item.each { |elem| next_queue << elem }
                        elsif item.is_a?(StringLiteral)
                          extracted_types << item.id.stringify
                        elsif item.is_a?(Path)
                          item_name_str = item.stringify.gsub(/^::/, "")
                          if extracted_aliases[item_name_str]
                            extracted_aliases[item_name_str].each do |sub_alias_type|
                              extracted_types << sub_alias_type.gsub(/^(::)?Godot::/, "")
                            end
                          elsif item.resolve? == nil
                            raise "ExportNodePath type '#{item}' does not exist or cannot be resolved"
                          elsif item.resolve.type_vars.size > 0
                            item.resolve.type_vars.each do |tv|
                              extracted_types << tv.stringify.gsub(/^(::)?Godot::/, "")
                            end
                          else
                            resolved_str = item.resolve.stringify
                            resolved_str.gsub(/[()]/, "").split("|").each do |part|
                              extracted_types << part.strip.gsub(/^(::)?Godot::/, "")
                            end
                          end
                        else
                          extracted_types << item.stringify.gsub(/^(::)?Godot::/, "")
                        end
                      end
                      node_path_queue = next_queue
                    end
                  %}
                {% end %}
                {% hint_str = extracted_types.uniq.join(",") %}
              {% elsif k_str == "storage" %}
                {% prop_usage = 2 %}
              {% elsif k_str == "tool_button" %}
                {% hint = 39 %}
                {% vtype = 25 %}
                {% prop_usage = 4 %}
                {% hint_str = val.id.stringify %}
              {% elsif k_str == "hint" %}
                {% hint = val.id.gsub(/_[a-z0-9]+/, "") %}
              {% elsif k_str == "hint_string" %}
                {% hint_str = val.id.stringify %}
              {% elsif k_str == "usage" %}
                {% prop_usage = val.id.gsub(/_[a-z0-9]+/, "") %}
              {% end %}
            {% end %}
          {% end %}
          {% if !export_step.empty? %}
            {% hint_str = hint_str.empty? ? export_step : "#{hint_str.id},#{export_step.id}" %}
          {% end %}
          {% if !export_suffix.empty? %}
            {% hint_str = hint_str.empty? ? export_suffix : "#{hint_str.id},#{export_suffix.id}" %}
          {% end %}
        {% elsif a_name == "ExportRange" %}
          {% hint = 1 %}
          {% step_val = "" %}
          {% range_suffix = "" %}
          {% range_extra_flags = [] of StringLiteral %}
          {% if anno.named_args %}
            {% for k, v in anno.named_args %}
              {% k_s = k.stringify %}
              {% if k_s == "range" %}
                {% b_id = v.begin.id.gsub(/_[a-z0-9]+/, "") %}
                {% e_id = v.end.id.gsub(/_[a-z0-9]+/, "") %}
                {% hint_str = "#{b_id},#{e_id}" %}
              {% elsif k_s == "step" %}
                {% step_val = v.id.gsub(/_[a-z0-9]+/, "") %}
              {% elsif k_s == "suffix" %}
                {% raw_sfx = (v.is_a?(StringLiteral) ? v : v.id.stringify).gsub(/^\"|\"$/, "") %}
                {% range_suffix = raw_sfx.starts_with?("suffix:") ? raw_sfx : "suffix:#{raw_sfx.id}" %}
              {% elsif (k_s == "or_greater" || k_s == "or_less" || k_s == "exp" || k_s == "hide_slider" || k_s == "radians_as_degrees" || k_s == "degrees") && v == true %}
                {% range_extra_flags << k_s %}
              {% end %}
            {% end %}
          {% end %}
          {% if anno.args.size > 0 %}
            {% if anno.args[0].is_a?(RangeLiteral) %}
              {% b_id = anno.args[0].begin.id.gsub(/_[a-z0-9]+/, "") %}
              {% e_id = anno.args[0].end.id.gsub(/_[a-z0-9]+/, "") %}
              {% hint_str = "#{b_id},#{e_id}" %}
              {% if !step_val.empty? %}
                {% hint_str = "#{hint_str.id},#{step_val.id}" %}
              {% elsif anno.args.size > 1 && !anno.args[1].is_a?(StringLiteral) %}
                {% s_id = anno.args[1].id.gsub(/_[a-z0-9]+/, "") %}
                {% hint_str = "#{hint_str.id},#{s_id}" %}
              {% end %}
              {% for extra_arg in anno.args[1..-1] %}
                {% if extra_arg.is_a?(StringLiteral) %}
                  {% range_extra_flags << extra_arg %}
                {% end %}
              {% end %}
            {% elsif anno.args.size > 1 %}
              {% b_id = anno.args[0].id.gsub(/_[a-z0-9]+/, "") %}
              {% e_id = anno.args[1].id.gsub(/_[a-z0-9]+/, "") %}
              {% hint_str = "#{b_id},#{e_id}" %}
              {% if !step_val.empty? %}
                {% hint_str = "#{hint_str.id},#{step_val.id}" %}
              {% elsif anno.args.size > 2 && !anno.args[2].is_a?(StringLiteral) %}
                {% s_id = anno.args[2].id.gsub(/_[a-z0-9]+/, "") %}
                {% hint_str = "#{hint_str.id},#{s_id}" %}
              {% end %}
              {% for extra_arg in anno.args[2..-1] %}
                {% if extra_arg.is_a?(StringLiteral) %}
                  {% range_extra_flags << extra_arg %}
                {% end %}
              {% end %}
            {% end %}
          {% elsif !step_val.empty? && !hint_str.empty? %}
            {% hint_str = "#{hint_str.id},#{step_val.id}" %}
          {% end %}
          {% for ef in range_extra_flags %}
            {% hint_str = hint_str.empty? ? ef : "#{hint_str.id},#{ef.id}" %}
          {% end %}
          {% if !range_suffix.empty? %}
            {% hint_str = hint_str.empty? ? range_suffix : "#{hint_str.id},#{range_suffix.id}" %}
          {% end %}
        {% elsif a_name == "ExportEnum" %}
          {% hint = 2 %}
          {% if anno.args.size > 0 && anno.args[0].is_a?(Path) && anno.args[0].resolve? && (anno.args[0].resolve < Enum) %}
            {% enum_res = anno.args[0].resolve %}
            {% hint_str = enum_res.constants.map { |c| "#{c.id}:#{enum_res.constant(c).id}" }.join(",") %}
            {% if var_type != "String" %}
              {% vtype = 2 %}
            {% end %}
          {% elsif anno.args.size > 0 %}
            {% hint_str = anno.args.map(&.id.stringify).join(",") %}
          {% end %}
        {% elsif a_name == "ExportFile" %}
          {% hint = 13 %}
          {% hint_str = anno.args.size > 0 ? anno.args[0].id.stringify : "" %}
        {% elsif a_name == "ExportFilePath" %}
          {% hint = 44 %}
          {% hint_str = anno.args.size > 0 ? anno.args[0].id.stringify : "" %}
        {% elsif a_name == "ExportDir" %}
          {% hint = 14 %}
        {% elsif a_name == "ExportGlobalFile" %}
          {% hint = 15 %}
          {% hint_str = anno.args.size > 0 ? anno.args[0].id.stringify : "" %}
        {% elsif a_name == "ExportGlobalDir" %}
          {% hint = 16 %}
        {% elsif a_name == "ExportMultiline" %}
          {% hint = 18 %}
        {% elsif a_name == "ExportPlaceholder" %}
          {% hint = 20 %}
          {% hint_str = anno.args[0].id.stringify %}
        {% elsif a_name == "ExportFlags" %}
          {% hint = 6 %}
          {% if anno.args.size > 0 && anno.args[0].is_a?(Path) && anno.args[0].resolve? && (anno.args[0].resolve < Enum) %}
            {% enum_res = anno.args[0].resolve %}
            {% valid_consts = enum_res.constants.reject { |c| c.stringify == "None" || c.stringify == "All" } %}
            {% hint_str = valid_consts.map(&.id.stringify).join(",") %}
            {% if var_type != "String" %}
              {% vtype = 2 %}
            {% end %}
          {% elsif anno.args.size > 0 %}
            {% hint_str = anno.args.map(&.id.stringify).join(",") %}
          {% end %}
        {% elsif a_name == "ExportFlags2DRender" %}
          {% hint = 7 %}
        {% elsif a_name == "ExportFlags2DPhysics" %}
          {% hint = 8 %}
        {% elsif a_name == "ExportFlags2DNavigation" %}
          {% hint = 9 %}
        {% elsif a_name == "ExportFlags3DRender" %}
          {% hint = 10 %}
        {% elsif a_name == "ExportFlags3DPhysics" %}
          {% hint = 11 %}
        {% elsif a_name == "ExportFlags3DNavigation" %}
          {% hint = 12 %}
        {% elsif a_name == "ExportFlagsAvoidance" %}
          {% hint = 37 %}
        {% elsif a_name == "ExportExpEasing" %}
          {% hint = 4 %}
          {% hint_str = anno.args.size > 0 ? anno.args[0].id.stringify : "" %}
        {% elsif a_name == "ExportColorNoAlpha" %}
          {% hint = 21 %}
        {% elsif a_name == "ExportNodePath" %}
          {% hint = 26 %}
          {%
            node_path_queue = [] of ASTNode
            anno.args.each { |a| node_path_queue << a }
            extracted_types = [] of StringLiteral
          %}
          {% for step in [1, 2, 3, 4, 5, 6, 7, 8] %}
            {%
              if node_path_queue.size > 0
                next_queue = [] of ASTNode
                node_path_queue.each do |item|
                  if item.is_a?(Call) && item.name.stringify == "|"
                    next_queue << item.receiver
                    item.args.each { |ca| next_queue << ca }
                  elsif item.is_a?(ArrayLiteral)
                    item.each { |elem| next_queue << elem }
                  elsif item.is_a?(StringLiteral)
                    extracted_types << item.id.stringify
                  elsif item.is_a?(Path)
                    item_name_str = item.stringify.gsub(/^::/, "")
                    if extracted_aliases[item_name_str]
                      extracted_aliases[item_name_str].each do |sub_alias_type|
                        extracted_types << sub_alias_type.gsub(/^(::)?Godot::/, "")
                      end
                    elsif item.resolve? == nil
                      raise "ExportNodePath type '#{item}' does not exist or cannot be resolved"
                    elsif item.resolve.type_vars.size > 0
                      item.resolve.type_vars.each do |tv|
                        extracted_types << tv.stringify.gsub(/^(::)?Godot::/, "")
                      end
                    else
                      resolved_str = item.resolve.stringify
                      resolved_str.gsub(/[()]/, "").split("|").each do |part|
                        extracted_types << part.strip.gsub(/^(::)?Godot::/, "")
                      end
                    end
                  else
                    extracted_types << item.stringify.gsub(/^(::)?Godot::/, "")
                  end
                end
                node_path_queue = next_queue
              end
            %}
          {% end %}
          {% hint_str = extracted_types.uniq.join(",") %}
        {% elsif a_name == "ExportStorage" %}
          {% prop_usage = 2 %}
        {% elsif a_name == "ExportToolButton" %}
          {% hint = 39 %}
          {% vtype = 25 %}
          {% prop_usage = 4 %}
          {%
            tb_label = ""
            tb_icon = ""
            if anno.args.size > 0
              tb_label = (anno.args[0].is_a?(StringLiteral) ? anno.args[0] : anno.args[0].id.stringify).gsub(/^\"|\"$/, "")
            end
            if anno.args.size > 1
              tb_icon = (anno.args[1].is_a?(StringLiteral) ? anno.args[1] : anno.args[1].id.stringify).gsub(/^\"|\"$/, "")
            end
          %}
          {% if anno.named_args %}
            {% for key, val in anno.named_args %}
              {% if key.stringify == "icon" %}
                {% tb_icon = (val.is_a?(StringLiteral) ? val : val.id.stringify).gsub(/^\"|\"$/, "") %}
              {% elsif key.stringify == "text" || key.stringify == "label" %}
                {% tb_label = (val.is_a?(StringLiteral) ? val : val.id.stringify).gsub(/^\"|\"$/, "") %}
              {% end %}
            {% end %}
          {% end %}
          {%
            if tb_label.empty?
              tb_label = var_name.stringify.split("_").map(&.capitalize).join(" ")
            end
            hint_str = tb_icon.empty? ? tb_label : "#{tb_label.id},#{tb_icon.id}"
          %}
        {% elsif a_name == "ExportCustom" %}
          {% if anno.args.size > 0 %}
            {% hint = anno.args[0].id.gsub(/_[a-z0-9]+/, "") %}
            {% hint_str = anno.args.size > 1 ? anno.args[1].id.stringify : "" %}
            {% if anno.args.size > 2 %}
              {% prop_usage = anno.args[2].id.gsub(/_[a-z0-9]+/, "") %}
            {% end %}
          {% elsif anno.named_args %}
            {% for k, v in anno.named_args %}
              {% if k.stringify == "hint" %}
                {% hint = v.id.gsub(/_[a-z0-9]+/, "") %}
              {% elsif k.stringify == "hint_string" %}
                {% hint_str = v.id.stringify %}
              {% elsif k.stringify == "usage" %}
                {% prop_usage = v.id.gsub(/_[a-z0-9]+/, "") %}
              {% end %}
            {% end %}
          {% end %}
        {% end %}
      {% end %}
      {%
        type_str = var_type.id.stringify
        parts = type_str.split("|")
        clean_t = parts[0].gsub(/\?/, "").gsub(/[\(\)]/, "").strip.gsub(/^(::)?Godot::/, "")
        final_hint = hint || 0
        final_hint_str = hint_str || ""
        is_obj_prop = false
        is_node_prop = false
        if vtype == 24
          if !is_enum && non_nil_type && non_nil_type.is_a?(Path)
            if non_nil_type.resolve?
              if non_nil_type.resolve <= ::Godot::Object
                is_obj_prop = true
                if non_nil_type.resolve <= ::Godot::Node
                  is_node_prop = true
                end
              end
            elsif !raw_nn.includes?("::") && ::Godot.has_constant?(base_type_str)
              godot_t_path = parse_type("::Godot::#{base_type_str.id}")
              if godot_t_path.resolve? && (godot_t_path.resolve <= ::Godot::Object)
                is_obj_prop = true
                if godot_t_path.resolve <= ::Godot::Node
                  is_node_prop = true
                end
              end
            elsif anno
              is_obj_prop = true
              if clean_t == class_name.stringify.split("::").last
                p_res = parse_type(parent_name.stringify).resolve? || (::Godot.has_constant?(base_godot_name) ? parse_type("::Godot::#{base_godot_name.id}").resolve? : nil)
                if p_res && (p_res <= ::Godot::Node)
                  is_node_prop = true
                end
              end
            end
          elsif clean_t == "Object" || clean_t == "Variant" || anno != nil
            is_obj_prop = true
            if clean_t == "Node"
              is_node_prop = true
            end
          end
        end
        if vtype == 24 && final_hint == 0 && !clean_t.empty? && clean_t != "Object" && clean_t != "Variant" && clean_t != "RefCounted"
          if is_node_prop || clean_t == "Node"
            final_hint = 34
            final_hint_str = clean_t
          else
            final_hint = 17
            final_hint_str = clean_t
          end
        end
      %}
      {% if vtype != 24 || is_obj_prop %}
      properties_{{class_name}} << ::Godot::PropertyInfo.new(
        "{{var_name.id}}",
        "{{hint == 39 ? "Callable".id : clean_t.id}}",
        {{vtype}},
        {{final_hint}}_u32,
        "{{final_hint_str.id}}",
        {{prop_usage || 6}}_u32
      )
      {% end %}
    {% end %}
  {% end %}

  signals_{{class_name}} = Array(::Godot::SignalInfo).new
  {% for sig_entry in sigs %}
    {% sig = sig_entry[0] %}
    {% sig_doc = sig_entry[1] %}
    {% if sig.is_a?(Call) %}
      {% sig_name = sig.name %}
      {% sig_args = sig.args %}
    {% else %}
      {% sig_name = sig %}
      {% sig_args = [] of Nil %}
    {% end %}

    args_{{sig_name.id}} = Array(::Godot::SignalArgInfo).new
    {% for a in sig_args %}
      {% if a.is_a?(TypeDeclaration) %}
        {%
          non_nil_a = a.type.is_a?(Union) ? a.type.types.reject { |sub_t| sub_t.stringify == "Nil" || sub_t.stringify == "::Nil" }[0] : a.type
          atype = non_nil_a.stringify.gsub(/\?$/, "").strip.gsub(/^(::)?Godot::/, "")
          avtype = 0
          if atype == "Bool"
            avtype = 1
          elsif atype == "Int32" || atype == "Int64" || atype == "UInt32" || atype == "UInt64" || (non_nil_a.is_a?(Path) && ((non_nil_a.resolve? && (non_nil_a.resolve < Enum)) || local_enums[atype]))
            avtype = 2
          elsif atype == "Float32" || atype == "Float64"
            avtype = 3
          elsif atype == "String"
            avtype = 4
          elsif atype == "Vector2"
            avtype = 5
          elsif atype == "Vector2i"
            avtype = 6
          elsif atype == "Rect2"
            avtype = 7
          elsif atype == "Rect2i"
            avtype = 8
          elsif atype == "Vector3"
            avtype = 9
          elsif atype == "Vector3i"
            avtype = 10
          elsif atype == "Transform2D"
            avtype = 11
          elsif atype == "Vector4"
            avtype = 12
          elsif atype == "Vector4i"
            avtype = 13
          elsif atype == "Plane"
            avtype = 14
          elsif atype == "Quaternion"
            avtype = 15
          elsif atype == "AABB"
            avtype = 16
          elsif atype == "Basis"
            avtype = 17
          elsif atype == "Transform3D"
            avtype = 18
          elsif atype == "Projection"
            avtype = 19
          elsif atype == "Color"
            avtype = 20
          elsif atype == "StringName"
            avtype = 21
          elsif atype == "NodePath"
            avtype = 22
          elsif atype == "RID"
            avtype = 23
          elsif atype == "Callable"
            avtype = 25
          elsif atype == "Signal"
            avtype = 26
          elsif atype == "Dictionary"
            avtype = 27
          elsif atype == "Array"
            avtype = 28
          elsif atype != "Variant" && !atype.empty?
            avtype = 24
          end
        %}
        args_{{sig_name.id}} << ::Godot::SignalArgInfo.new("{{a.var.id}}", {{avtype}})
      {% else %}
        args_{{sig_name.id}} << ::Godot::SignalArgInfo.new("{{a.id}}", 0)
      {% end %}
    {% end %}
    signals_{{class_name}} << ::Godot::SignalInfo.new("{{sig_name.id}}", args_{{sig_name.id}})
  {% end %}

  {% for inc in included_modules %}
    {% if inc.resolve.methods.map(&.name.stringify).includes?("_godot_module_properties") %}
      {{inc}}._godot_module_properties.each do |mp|
        properties_{{class_name}} << mp unless !mp.name.empty? && properties_{{class_name}}.any? { |ep| ep.name == mp.name }
      end
    {% end %}
    {% if inc.resolve.methods.map(&.name.stringify).includes?("_godot_module_constants") %}
      {{inc}}._godot_module_constants.each do |mc|
        constants_{{class_name}} << mc unless constants_{{class_name}}.any? { |ec| ec.name == mc.name }
      end
    {% end %}
    {% if inc.resolve.methods.map(&.name.stringify).includes?("_godot_module_signals") %}
      {{inc}}._godot_module_signals.each do |ms|
        signals_{{class_name}} << ms unless signals_{{class_name}}.any? { |es| es.name == ms.name }
      end
    {% end %}
  {% end %}

  {% if parent_name.is_a?(Path) && parent_name.resolve? && !parent_name.resolve.annotation(::GodotClass) %}
    {% for anc in parent_name.resolve.ancestors %}
      {% if anc.annotation(::GodotModule) %}
        {{anc}}._godot_module_properties.each do |mp|
          properties_{{class_name}} << mp unless !mp.name.empty? && properties_{{class_name}}.any? { |ep| ep.name == mp.name }
        end
        {{anc}}._godot_module_constants.each do |mc|
          constants_{{class_name}} << mc unless constants_{{class_name}}.any? { |ec| ec.name == mc.name }
        end
        {{anc}}._godot_module_signals.each do |ms|
          signals_{{class_name}} << ms unless signals_{{class_name}}.any? { |es| es.name == ms.name }
        end
      {% end %}
    {% end %}
  {% end %}

  {% if script_path_override && !script_path_override.empty? %}
    script_path_{{class_name}} = {{script_path_override}}
  {% else %}
    script_path_{{class_name}} = ::Godot.to_godot_res_path({{src_file}})
  {% end %}

  ::Godot::ClassRegistry.register(
    ::Godot::ClassRegistry::Entry.new(
      "{{class_name}}",
      {{base_godot_name}},
      ->(godot_ptr : Void*) {
        _inst_{{class_name.id}} = {{class_name}}.new(godot_ptr)
        _inst_{{class_name.id}}.as(::Godot::Object)
      },
      {{is_tool_class}},
      {{has_ready}} || {{class_name}}._godot_has_virtual_method("_ready"),
      {{has_process}} || {{class_name}}._godot_has_virtual_method("_process"),
      {{has_physics_process}} || {{class_name}}._godot_has_virtual_method("_physics_process"),
      {{has_enter_tree}} || {{class_name}}._godot_has_virtual_method("_enter_tree"),
      {{has_exit_tree}} || {{class_name}}._godot_has_virtual_method("_exit_tree"),
      {{has_input}},
      {{has_unhandled_input}},
      {{has_unhandled_key_input}},
      {{has_shortcut_input}},
      {{has_gui_input}},
      properties_{{class_name}},
      signals_{{class_name}},
      {{class_icon_path}},
      {{is_abstract_class}},
      {% if rpc_methods.size > 0 %}
      [
        {% for r in rpc_methods %}
          {name: {{r[0]}}, rpc_mode: {{r[1]}}, transfer_mode: {{r[2]}}, call_local: {{r[3]}}, channel: {{r[4]}}},
        {% end %}
      ],
      {% else %}
        ([] of NamedTuple(name: String, rpc_mode: Int32, transfer_mode: Int32, call_local: Bool, channel: Int32)),
      {% end %}
      has_virtual_proc: ->(m : String) { {{class_name}}._godot_has_virtual_method(m) },
      constants: constants_{{class_name}},
      methods: methods_{{class_name}},
      script_path: script_path_{{class_name}},
      is_autoload: {{is_autoload_class}},
      autoload_name: {{autoload_name}},
      autoload_singleton: {{autoload_singleton}},
      autoload_mount_tree: {{autoload_mount_tree}},
      set_autoload_proc: {% if is_autoload_class %} ->(obj : ::Godot::Object?) { {{class_name}}._godot_set_autoload_instance(obj) } {% else %} nil {% end %},
      init_proc: {% if parent_name.stringify == "ResourceFormatLoader" || parent_name.stringify.ends_with?("::ResourceFormatLoader") || parent_name.stringify == "ResourceFormatSaver" || parent_name.stringify.ends_with?("::ResourceFormatSaver") %} ->{ {{class_name}}.ensure_registered rescue nil } {% else %} nil {% end %},
      deinit_proc: {% if parent_name.stringify == "ResourceFormatLoader" || parent_name.stringify.ends_with?("::ResourceFormatLoader") || parent_name.stringify == "ResourceFormatSaver" || parent_name.stringify.ends_with?("::ResourceFormatSaver") %} ->{ {{class_name}}.unregister rescue nil } {% else %} nil {% end %}
    )
  )

  # Auto-register Godot Editor documentation XML
  {% unless flag?(:release) || flag?(:no_doc) || flag?(:no_editor_docs) %}
  xml_{{class_name}} = String.build do |io|
    io << "<?xml version=\"1.0\" encoding=\"UTF-8\" ?>\n"
    io << "<class name=\"{{class_name.id}}\" inherits=\"" << {{base_godot_name}} << "\">\n"
    io << "  <brief_description>\n"
    {% if class_doc != "" %}
      io << "    " << ::Godot::XML.escape({{class_doc}}) << "\n"
    {% end %}
    io << "  </brief_description>\n"
    io << "  <description>\n"
    {% if class_doc != "" %}
      io << "    " << ::Godot::XML.escape({{class_doc}}) << "\n"
    {% end %}
    io << "  </description>\n"
    io << "  <tutorials>\n  </tutorials>\n"
    io << "  <members>\n"
    {% for item in props %}
      {% if item[0] == :prop %}
        {% arg = item[1] %}
        {% p_doc = item[3] %}
        {% var_name = arg.is_a?(Assign) ? arg.target : arg.var %}
        {%
          if arg.is_a?(Assign)
            val = arg.value
            if val.is_a?(NumberLiteral)
              k = val.kind.stringify
              if k == ":f32" || k == "f32"
                var_type = "Float32"
              elsif k.includes?("f") || val.stringify.includes?(".")
                var_type = "Float64"
              elsif k.includes?("i64") || k.includes?("u64")
                var_type = "Int64"
              else
                var_type = "Int32"
              end
            elsif val.is_a?(StringLiteral)
              var_type = "String"
            elsif val.is_a?(BoolLiteral)
              var_type = "Bool"
            elsif val.is_a?(Call)
              rec = val.receiver ? val.receiver.stringify.gsub(/^(::)?Godot::/, "") : val.name.stringify.gsub(/^(::)?Godot::/, "")
              if ["Vector2", "Vector2i", "Vector3", "Vector3i", "Color", "Rect2", "Rect2i", "Transform2D", "Transform3D", "Plane", "Quaternion", "AABB", "Basis"].includes?(rec)
                var_type = rec
              elsif ["Proc", "proc", "lambda", "Callable"].includes?(rec)
                var_type = "Callable"
              else
                var_type = "Variant"
              end
            elsif val.is_a?(Path)
              var_type = val.stringify.gsub(/^(::)?Godot::/, "")
            elsif val.is_a?(ProcPointer) || val.is_a?(ProcLiteral)
              var_type = "Callable"
            else
              var_type = "Variant"
            end
          elsif arg.type
            var_type = arg.type.stringify.gsub(/^(::)?Godot::/, "")
          else
            var_type = "Variant"
          end
        %}
        {%
          gtype = "Variant"
          if var_type == "Float32" || var_type == "Float64"
            gtype = "float"
          elsif var_type == "Int32" || var_type == "Int64"
            gtype = "int"
          elsif var_type == "Bool"
            gtype = "bool"
          elsif var_type == "String"
            gtype = "String"
          elsif var_type == "Vector2"
            gtype = "Vector2"
          elsif var_type == "Vector3"
            gtype = "Vector3"
          elsif var_type == "Color"
            gtype = "Color"
          elsif var_type == "NodePath"
            gtype = "NodePath"
          elsif var_type == "Callable"
            gtype = "Callable"
          end
        %}
        io << "    <member name=\"{{var_name.id}}\" type=\"{{gtype.id}}\" setter=\"\" getter=\"\">"
        {% if p_doc && p_doc != "" %}
          io << ::Godot::XML.escape({{p_doc}})
        {% end %}
        io << "</member>\n"
      {% elsif item[0] == :custom_string_enum %}
        io << "    <member name=\"{{item[1].id}}\" type=\"String\" setter=\"\" getter=\"\">"
        {% if item[3] && item[3] != "" %}
          io << ::Godot::XML.escape({{item[3]}})
        {% end %}
        io << "</member>\n"
      {% elsif item[0] == :custom_material_prop %}
        io << "    <member name=\"{{item[1].id}}\" type=\"Material\" setter=\"\" getter=\"\"></member>\n"
      {% end %}
    {% end %}
    io << "  </members>\n"
    io << "  <signals>\n"
    {% for sig_entry in sigs %}
      {% sig = sig_entry[0] %}
      {% sig_doc = sig_entry[1] %}
      {% if sig.is_a?(Call) %}
        {% sig_name = sig.name %}
        {% sig_args = sig.args %}
      {% else %}
        {% sig_name = sig %}
        {% sig_args = [] of Nil %}
      {% end %}
      io << "    <signal name=\"{{sig_name.id}}\">\n"
      io << "      <description>"
      {% if sig_doc && sig_doc != "" %}
        io << ::Godot::XML.escape({{sig_doc}})
      {% end %}
      io << "</description>\n"
      {% for a, a_idx in sig_args %}
        {% if a.is_a?(TypeDeclaration) %}
          io << "      <param index=\"" << {{a_idx}} << "\" name=\"{{a.var.id}}\" type=\"{{a.type.id}}\" />\n"
        {% end %}
      {% end %}
      io << "    </signal>\n"
      {% end %}
    io << "  </signals>\n"
    {% if methods_doc.size > 0 %}
    io << "  <methods>\n"
    {% for m_entry in methods_doc %}
      {% m_name = m_entry[0] %}
      {% m_args = m_entry[1] %}
      {% m_ret = m_entry[2] %}
      {% m_doc = m_entry[3] %}
      {%
        ret_type_str = m_ret ? m_ret.stringify : "void"
        g_ret = "void"
        if ret_type_str == "Void" || ret_type_str == "Nil" || ret_type_str == "void"
          g_ret = "void"
        elsif ret_type_str == "Float32" || ret_type_str == "Float64"
          g_ret = "float"
        elsif ret_type_str.starts_with?("Int") || ret_type_str.starts_with?("UInt")
          g_ret = "int"
        elsif ret_type_str == "Bool"
          g_ret = "bool"
        elsif ret_type_str == "String"
          g_ret = "String"
        elsif ret_type_str == "Vector2"
          g_ret = "Vector2"
        elsif ret_type_str == "Vector3"
          g_ret = "Vector3"
        elsif ret_type_str == "Color"
          g_ret = "Color"
        elsif ret_type_str == "NodePath"
          g_ret = "NodePath"
        elsif !ret_type_str.empty?
          g_ret = ret_type_str
        end
      %}
      io << "    <method name=\"{{m_name.id}}\">\n"
      io << "      <return type=\"" << {{g_ret}} << "\" />\n"
      {% for a, a_idx in m_args %}
        {%
          a_type_str = a.restriction ? a.restriction.stringify : "Variant"
          a_gtype = "Variant"
          if a_type_str == "Float32" || a_type_str == "Float64"
            a_gtype = "float"
          elsif a_type_str.starts_with?("Int") || a_type_str.starts_with?("UInt")
            a_gtype = "int"
          elsif a_type_str == "Bool"
            a_gtype = "bool"
          elsif a_type_str == "String"
            a_gtype = "String"
          elsif a_type_str == "Vector2"
            a_gtype = "Vector2"
          elsif a_type_str == "Vector3"
            a_gtype = "Vector3"
          elsif a_type_str == "Color"
            a_gtype = "Color"
          elsif a_type_str == "NodePath"
            a_gtype = "NodePath"
          elsif !a_type_str.empty?
            a_gtype = a_type_str
          end
        %}
        {% if a.default_value %}
          io << "      <param index=\"" << {{a_idx}} << "\" name=\"{{a.name.id}}\" type=\"" << {{a_gtype}} << "\" default=\"" << ::Godot::XML.escape({{a.default_value.id.stringify}}) << "\" />\n"
        {% else %}
          io << "      <param index=\"" << {{a_idx}} << "\" name=\"{{a.name.id}}\" type=\"" << {{a_gtype}} << "\" />\n"
        {% end %}
      {% end %}
      io << "      <description>"
      {% if m_doc && m_doc != "" %}
        io << ::Godot::XML.escape({{m_doc}})
      {% end %}
      io << "</description>\n"
      io << "    </method>\n"
    {% end %}
    io << "  </methods>\n"
    {% end %}
    io << "</class>"
  end
    ::Godot::EditorDocRegistry.register(xml_{{class_name}})
  {% end %}
    end
  end
  {% unless has_prev_node_reg %}
    {{class_name}}._godot_register_node_class
  {% end %}
end

# Declares a custom Godot Resource class registered with ClassDB and EditorHelp.
# Supports @[Export] properties, custom signals, and serialization to `.tres`.
#
# ```
# resource ItemData < Resource do
#   @[Export]
#   property item_name : String = "Health Potion"
#
# Declares a custom Resource subclass registered with ClassDB.
# Defaults to inheriting `Resource` when no parent is specified.
# Can be called with or without a block (e.g. `resource MyItem`).
#
# ```
# resource CustomPotion do
#   @[Export]
#   property item_name : String = "Health Potion"
#
#   @[Export]
#   property value : Int32 = 50
# end
#
# resource ShortItem
# ```
macro resource(decl)
  resource {{decl}} do
  end
end

macro resource(decl, &block)
  {%
    _res_stmts = if block.is_a?(Nop)
                   [] of Nil
                 elsif block.body.is_a?(Expressions)
                   block.body.expressions
                 elsif block.body.is_a?(Nop)
                   [] of Nil
                 else
                   [block.body]
                 end
    _res_has_vis_doc = _res_stmts.any? { |s| s.is_a?(VisibilityModifier) && s.exp.doc }
  %}
  {% if decl.is_a?(Call) && decl.name == "<" %}
    node {{decl}} do
      {% if _res_has_vis_doc %}
        {% for _rs in _res_stmts %}
          {% if _rs.is_a?(VisibilityModifier) && _rs.exp.doc %}
            {% for _rdl in _rs.exp.doc.split("\n") %}
              # {{ _rdl.id }}
            {% end %}
            {{ _rs.visibility.id }} {{ _rs.exp.stringify.gsub(/^(\s*#[^\n]*\n)+/, "").id }}
          {% else %}
            {{ _rs }}
          {% end %}
        {% end %}
      {% else %}
        {{block.body}}
      {% end %}
    end
  {% else %}
    {% if decl.resolve? %}
      node {{decl}} do
        {% if _res_has_vis_doc %}
          {% for _rs in _res_stmts %}
            {% if _rs.is_a?(VisibilityModifier) && _rs.exp.doc %}
              {% for _rdl in _rs.exp.doc.split("\n") %}
                # {{ _rdl.id }}
              {% end %}
              {{ _rs.visibility.id }} {{ _rs.exp.stringify.gsub(/^(\s*#[^\n]*\n)+/, "").id }}
            {% else %}
              {{ _rs }}
            {% end %}
          {% end %}
        {% else %}
          {{block.body}}
        {% end %}
      end
    {% else %}
      node {{decl}} < Resource do
        {% if _res_has_vis_doc %}
          {% for _rs in _res_stmts %}
            {% if _rs.is_a?(VisibilityModifier) && _rs.exp.doc %}
              {% for _rdl in _rs.exp.doc.split("\n") %}
                # {{ _rdl.id }}
              {% end %}
              {{ _rs.visibility.id }} {{ _rs.exp.stringify.gsub(/^(\s*#[^\n]*\n)+/, "").id }}
            {% else %}
              {{ _rs }}
            {% end %}
          {% end %}
        {% else %}
          {{block.body}}
        {% end %}
      end
    {% end %}
  {% end %}
end

# Declares a custom Resource strategy card.
#
# Custom Resources inheriting from Godot::Resource act as pluggable strategy objects
# and data containers (e.g. inventory items, ability cards, weapon stats).
#
# ### Example:
# ```crystal
# resource_card WeaponCard < Resource do
#   @[Export]
#   property damage : Int32 = 50
#   @[Export]
#   property cooldown : Float32 = 1.0_f32
#
#   def use(target : CharacterBody2D) : Void
#     # strategy implementation
#   end
# end
# ```
macro resource_card(decl)
  resource_card {{decl}} do
  end
end

macro resource_card(decl, &block)
  {%
    _rc_stmts = if block.is_a?(Nop)
                  [] of Nil
                elsif block.body.is_a?(Expressions)
                  block.body.expressions
                elsif block.body.is_a?(Nop)
                  [] of Nil
                else
                  [block.body]
                end
    _rc_has_vis_doc = _rc_stmts.any? { |s| s.is_a?(VisibilityModifier) && s.exp.doc }
  %}
  {% if decl.is_a?(Call) && decl.name == "<" %}
    node {{decl}} do
      {% if _rc_has_vis_doc %}
        {% for _rcs in _rc_stmts %}
          {% if _rcs.is_a?(VisibilityModifier) && _rcs.exp.doc %}
            {% for _rcdl in _rcs.exp.doc.split("\n") %}
              # {{ _rcdl.id }}
            {% end %}
            {{ _rcs.visibility.id }} {{ _rcs.exp.stringify.gsub(/^(\s*#[^\n]*\n)+/, "").id }}
          {% else %}
            {{ _rcs }}
          {% end %}
        {% end %}
      {% else %}
        {{block.body}}
      {% end %}

      # Creates an independent deep clone of this resource card
      def clone_card : self
        dup_res = self.duplicate(true)
        ptr = dup_res.live_pointer
        return self.class._null_return if ptr.null?
        if alive = ::Godot::Bridge.find_alive_instance(ptr)
          if typed = alive.as?(self)
            return typed
          end
        end
        self.class.new(ptr)
      end
    end
  {% else %}
    {% if decl.resolve? %}
      node {{decl}} do
        {% if _rc_has_vis_doc %}
          {% for _rcs in _rc_stmts %}
            {% if _rcs.is_a?(VisibilityModifier) && _rcs.exp.doc %}
              {% for _rcdl in _rcs.exp.doc.split("\n") %}
                # {{ _rcdl.id }}
              {% end %}
              {{ _rcs.visibility.id }} {{ _rcs.exp.stringify.gsub(/^(\s*#[^\n]*\n)+/, "").id }}
            {% else %}
              {{ _rcs }}
            {% end %}
          {% end %}
        {% else %}
          {{block.body}}
        {% end %}

        # Creates an independent deep clone of this resource card
        def clone_card : self
          dup_res = self.duplicate(true)
          if alive = ::Godot::Bridge.find_alive_instance(dup_res.pointer)
            if typed = alive.as?(self)
              return typed
            end
          end
          self.class.new(dup_res.pointer)
        end
      end
    {% else %}
      node {{decl}} < Godot::Resource do
        {% if _rc_has_vis_doc %}
          {% for _rcs in _rc_stmts %}
            {% if _rcs.is_a?(VisibilityModifier) && _rcs.exp.doc %}
              {% for _rcdl in _rcs.exp.doc.split("\n") %}
                # {{ _rcdl.id }}
              {% end %}
              {{ _rcs.visibility.id }} {{ _rcs.exp.stringify.gsub(/^(\s*#[^\n]*\n)+/, "").id }}
            {% else %}
              {{ _rcs }}
            {% end %}
          {% end %}
        {% else %}
          {{block.body}}
        {% end %}

        # Creates an independent deep clone of this resource card
        def clone_card : self
          dup_res = self.duplicate(true)
          if alive = ::Godot::Bridge.find_alive_instance(dup_res.pointer)
            if typed = alive.as?(self)
              return typed
            end
          end
          self.class.new(dup_res.pointer)
        end
      end
    {% end %}
  {% end %}
end

# Declares a custom RefCounted or generic Godot engine class registered with ClassDB.
# Defaults to inheriting `RefCounted` when no parent is specified.
# Can be called with or without a block (e.g. `gdclass MyState`).
#
# ```
# gdclass StateMachine < RefCounted do
#   @[Export]
#   property current_state : String = "idle"
# end
#
# gdclass SimpleState
# ```
macro gdclass(decl)
  gdclass {{decl}} do
  end
end

macro gdclass(decl, &block)
  {%
    _gdc_stmts = if block.is_a?(Nop)
                   [] of Nil
                 elsif block.body.is_a?(Expressions)
                   block.body.expressions
                 elsif block.body.is_a?(Nop)
                   [] of Nil
                 else
                   [block.body]
                 end
    _gdc_has_vis_doc = _gdc_stmts.any? { |s| s.is_a?(VisibilityModifier) && s.exp.doc }
  %}
  {% if decl.is_a?(Call) && decl.name == "<" %}
    node {{decl}} do
      {% if _gdc_has_vis_doc %}
        {% for _gs in _gdc_stmts %}
          {% if _gs.is_a?(VisibilityModifier) && _gs.exp.doc %}
            {% for _gdl in _gs.exp.doc.split("\n") %}
              # {{ _gdl.id }}
            {% end %}
            {{ _gs.visibility.id }} {{ _gs.exp.stringify.gsub(/^(\s*#[^\n]*\n)+/, "").id }}
          {% else %}
            {{ _gs }}
          {% end %}
        {% end %}
      {% else %}
        {{yield}}
      {% end %}
    end
  {% else %}
    {% if decl.resolve? %}
      node {{decl}} do
        {% if _gdc_has_vis_doc %}
          {% for _gs in _gdc_stmts %}
            {% if _gs.is_a?(VisibilityModifier) && _gs.exp.doc %}
              {% for _gdl in _gs.exp.doc.split("\n") %}
                # {{ _gdl.id }}
              {% end %}
              {{ _gs.visibility.id }} {{ _gs.exp.stringify.gsub(/^(\s*#[^\n]*\n)+/, "").id }}
            {% else %}
              {{ _gs }}
            {% end %}
          {% end %}
        {% else %}
          {{yield}}
        {% end %}
      end
    {% else %}
      node {{decl}} < RefCounted do
        {% if _gdc_has_vis_doc %}
          {% for _gs in _gdc_stmts %}
            {% if _gs.is_a?(VisibilityModifier) && _gs.exp.doc %}
              {% for _gdl in _gs.exp.doc.split("\n") %}
                # {{ _gdl.id }}
              {% end %}
              {{ _gs.visibility.id }} {{ _gs.exp.stringify.gsub(/^(\s*#[^\n]*\n)+/, "").id }}
            {% else %}
              {{ _gs }}
            {% end %}
          {% end %}
        {% else %}
          {{yield}}
        {% end %}
      end
    {% end %}
  {% end %}
end

# Declares a reusable Godot module or mixin registered with ClassDB metadata.
# Can declare properties (with @[Export]), signals, lifecycle hooks, and interface methods.
# When included into a `node`, `gdclass`, or `resource` via `include`, its properties
# and signals are automatically registered with ClassDB and dispatched via the GDExtension bridge.
#
# ### Examples:
# ```crystal
# gmodule Damageable do
#   signal health_changed(current : Int32, max : Int32)
#   signal died
#
#   @[Export(range: 0..100)]
#   property health : Int32 = 100
#
#   @[Export]
#   property max_health : Int32 = 100
#
#   def take_damage(amount : Int32) : Void
#     self.health = Math.max(0, self.health - amount)
#     emit(health_changed, self.health, self.max_health)
#     emit(died) if self.health == 0
#   end
# end
#
# node Player < CharacterBody2D do
#   include Damageable
# end
# ```
macro gmodule(decl)
  gmodule {{decl}} do
  end
end

macro gmodule(decl, &block)
  {% if decl.is_a?(Call) && decl.name == "<" %}
    {% module_name = decl.receiver %}
    {% parent_module = decl.args[0] %}
  {% else %}
    {% module_name = decl %}
    {% parent_module = nil %}
  {% end %}

  {%
    props = [] of Nil
    sigs = [] of Nil
    sig_param_types = {} of StringLiteral => ArrayLiteral(ASTNode)
    def_param_types = {} of StringLiteral => ArrayLiteral(ASTNode)
    pending_on_signal_annos = [] of ASTNode
    self_static_signals = [] of Nil
    tool_buttons = [] of Nil
    rpc_methods = [] of Nil
    class_constants = [] of Nil
    virtual_methods = [] of Nil
    user_methods = [] of Nil
    local_enums = [] of StringLiteral
    included_modules = [] of ASTNode

    raw_stmts = if block.is_a?(Nop)
                  [] of Nil
                elsif block.body.is_a?(Expressions)
                  block.body.expressions
                elsif block.body.is_a?(Nop)
                  [] of Nil
                else
                  [block.body]
                end

    stmts_items = [] of Nil
    raw_stmts.each do |s|
      if s.is_a?(Call) && s.name.stringify == "export_category" && s.block && !s.block.is_a?(Nop)
        cat_name = s.args[0].is_a?(StringLiteral) ? s.args[0] : s.args[0].id.stringify
        stmts_items << {:category_start, cat_name}
        inner_cat = s.block.body.is_a?(Expressions) ? s.block.body.expressions : (s.block.body.is_a?(Nop) ? [] of Nil : [s.block.body])
        inner_cat.each do |s2|
          stmts_items << {:stmt, s2}
        end
      elsif s.is_a?(Call) && s.name.stringify == "export_group" && s.block && !s.block.is_a?(Nop)
        grp_name = s.args[0].is_a?(StringLiteral) ? s.args[0] : s.args[0].id.stringify
        pfx = s.args.size > 1 ? (s.args[1].is_a?(StringLiteral) ? s.args[1] : s.args[1].id.stringify) : ""
        stmts_items << {:group_start, grp_name, pfx}
        inner_grp = s.block.body.is_a?(Expressions) ? s.block.body.expressions : (s.block.body.is_a?(Nop) ? [] of Nil : [s.block.body])
        inner_grp.each do |s2|
          stmts_items << {:stmt, s2}
        end
        stmts_items << {:group_end}
      else
        stmts_items << {:stmt, s}
      end
    end

    last_anno = nil
    stmts_items.each do |item_entry|
      if item_entry[0] == :category_start
        props << {:category, item_entry[1], ""}
      elsif item_entry[0] == :group_start
        props << {:group, item_entry[1], item_entry[2]}
      elsif item_entry[0] == :group_end
        props << {:group, "", ""}
      elsif item_entry[0] == :stmt
        stmt = item_entry[1]
        if stmt.class_name.id == "Annotation"
          anno_name = stmt.name.names.last.stringify
          if anno_name == "ExportCategory"
            cat_name = stmt.args[0].is_a?(StringLiteral) ? stmt.args[0] : stmt.args[0].id.stringify
            props << {:category, cat_name, ""}
          elsif anno_name == "ExportGroup"
            grp_name = stmt.args[0].is_a?(StringLiteral) ? stmt.args[0] : stmt.args[0].id.stringify
            pfx = stmt.args.size > 1 ? (stmt.args[1].is_a?(StringLiteral) ? stmt.args[1] : stmt.args[1].id.stringify) : ""
            props << {:group, grp_name, pfx}
            last_anno = stmt
          elsif anno_name == "OnSignal"
            pending_on_signal_annos << stmt
            last_anno = stmt
          elsif anno_name == "WarningIgnore" || anno_name == "WarningIgnoreStart" || anno_name == "WarningIgnoreRestore"
            # no-op
          else
            last_anno = stmt
          end
        elsif stmt.is_a?(Def) && (stmt.receiver.is_a?(Nop) || !stmt.receiver)
          m_name_str = stmt.name.stringify
          d_types = [] of ASTNode
          stmt.args.each do |d_arg|
            if d_arg.restriction && !d_arg.restriction.is_a?(Nop)
              d_types << d_arg.restriction
            end
          end
          def_param_types[m_name_str] = d_types
          pending_on_signal_annos.each do |os_anno|
            if os_anno.args.size > 0
              os_sig_arg = os_anno.args[0]
              os_sig_name = if os_sig_arg.is_a?(SymbolLiteral) || os_sig_arg.is_a?(StringLiteral)
                              os_sig_arg.id.stringify
                            elsif os_sig_arg.is_a?(Call)
                              os_sig_arg.name.stringify.gsub(/_slot$/, "")
                            else
                              os_sig_arg.id.stringify.gsub(/^:/, "").gsub(/_slot$/, "")
                            end
              os_once = false
              if os_anno.named_args
                os_anno.named_args.each do |na|
                  if na.name.stringify == "once"
                    os_once = na.value
                  end
                end
              end
              self_static_signals << {:anno_method, os_sig_name, stmt.name, d_types, os_once}
            end
          end
          pending_on_signal_annos = [] of ASTNode
          if m_name_str.starts_with?("_")
            virtual_methods << m_name_str
          else
            user_methods << stmt.name
          end
          if last_anno && last_anno.name.stringify == "ExportToolButton"
            tb_label = last_anno.args.size > 0 ? (last_anno.args[0].is_a?(StringLiteral) ? last_anno.args[0] : last_anno.args[0].id.stringify).gsub(/^\"|\"$/, "") : ""
            tb_icon = last_anno.args.size > 1 ? (last_anno.args[1].is_a?(StringLiteral) ? last_anno.args[1] : last_anno.args[1].id.stringify).gsub(/^\"|\"$/, "") : ""
            if tb_label.empty?
              tb_label = stmt.name.stringify.split("_").map(&.capitalize).join(" ")
            end
            tb_hint_str = tb_icon.empty? ? tb_label : "#{tb_label.id},#{tb_icon.id}"
            tool_buttons << {stmt.name, tb_hint_str, :method}
            props << {:tool_button, stmt.name, tb_hint_str}
          end
          last_anno = nil
        elsif stmt.is_a?(Call) && stmt.name.id == "property"
          p_arg = stmt.args[0]
          p_type = p_arg.is_a?(Assign) ? nil : p_arg.type
          enum_target = nil
          if p_type && p_type.is_a?(Path) && p_type.resolve? && (p_type.resolve < Enum)
            enum_target = p_type.resolve
          elsif last_anno && (last_anno.name.stringify == "ExportEnum" || last_anno.name.stringify == "ExportFlags") && last_anno.args.size > 0 && last_anno.args[0].is_a?(Path) && last_anno.args[0].resolve? && (last_anno.args[0].resolve < Enum)
            enum_target = last_anno.args[0].resolve
          end
          if enum_target
            is_flags = (last_anno && last_anno.name.stringify == "ExportFlags") || enum_target.annotation(Flags) || enum_target.annotation(::Flags)
            enum_target.constants.each do |c_item|
              if !is_flags || (c_item.stringify != "None" && c_item.stringify != "All")
                class_constants << {enum_target.name.stringify, c_item.stringify, enum_target.name, c_item, is_flags ? true : false}
              end
            end
          end
          props << {:prop, stmt.args[0], last_anno, ""}
          pending_on_signal_annos = [] of ASTNode
          last_anno = nil
        elsif stmt.is_a?(Call) && ::Godot::CUSTOM_EXPORT_MACROS[stmt.name.stringify]
          ce_arg = stmt.args[0]
          ce_var = ce_arg.is_a?(Assign) ? ce_arg.target : (ce_arg.is_a?(TypeDeclaration) ? ce_arg.var : ce_arg)
          ce_hint_str = ::Godot::CUSTOM_EXPORT_MACROS[stmt.name.stringify]
          props << {:custom_string_enum, ce_var, ce_hint_str, ""}
          pending_on_signal_annos = [] of ASTNode
          last_anno = nil
        elsif stmt.is_a?(Call) && ::Godot::CUSTOM_MATERIAL_SLOT_MACROS[stmt.name.stringify]
          ms_arg = stmt.args[0]
          ms_slot = ms_arg.id
          ms_mat_var = "#{ms_slot}_material".id
          ms_col_var = "#{ms_slot}_color".id
          ms_hint_str = ::Godot::CUSTOM_MATERIAL_SLOT_MACROS[stmt.name.stringify]
          props << {:custom_material_prop, ms_mat_var, ""}
          props << {:custom_string_enum, ms_col_var, ms_hint_str, ""}
          pending_on_signal_annos = [] of ASTNode
          last_anno = nil
        elsif stmt.is_a?(Include)
          included_modules << stmt.name
          pending_on_signal_annos = [] of ASTNode
          last_anno = nil
        elsif stmt.is_a?(Call) && stmt.name.id == "signal"
          s_item = stmt.args[0]
          s_name_str = (s_item.is_a?(Call) ? s_item.name : s_item).stringify
          s_types = [] of ASTNode
          if s_item.is_a?(Call)
            s_item.args.each do |s_arg|
              if s_arg.is_a?(TypeDeclaration)
                s_types << s_arg.type
              else
                s_types << s_arg
              end
            end
          end
          sig_param_types[s_name_str] = s_types
          sigs << {stmt.args[0], ""}
          pending_on_signal_annos = [] of ASTNode
          last_anno = nil
        elsif stmt.is_a?(Call) && stmt.name.stringify == "on_signal"
          os_once = false
          if stmt.named_args
            stmt.named_args.each do |na|
              if na.name.stringify == "once"
                os_once = na.value
              end
            end
          end
          has_blk = (stmt.block && !stmt.block.is_a?(Nop))
          first_arg = stmt.args.size > 0 ? stmt.args[0] : nil
          if first_arg
            sig_arg = (first_arg.stringify == "self" && stmt.args.size > 1) ? stmt.args[1] : first_arg
            sig_name_str = if sig_arg.is_a?(SymbolLiteral) || sig_arg.is_a?(StringLiteral)
                             sig_arg.id.stringify
                           elsif sig_arg.is_a?(Call)
                             sig_arg.name.stringify.gsub(/_slot$/, "")
                           else
                             sig_arg.id.stringify.gsub(/^:/, "").gsub(/_slot$/, "")
                           end
            if has_blk
              self_static_signals << {:self_block, sig_name_str, stmt.block, os_once}
            elsif stmt.args.size >= 2
              cb_arg = (first_arg.stringify == "self") ? stmt.args[2] : stmt.args[1]
              self_static_signals << {:self_cb, sig_name_str, cb_arg, os_once}
            end
          end
          pending_on_signal_annos = [] of ASTNode
          last_anno = nil
        elsif stmt.class_name.id == "EnumDef"
          local_enums << stmt.name.stringify
          pending_on_signal_annos = [] of ASTNode
          last_anno = nil
        else
          pending_on_signal_annos = [] of ASTNode
          last_anno = nil
        end
      end
    end
  %}

  @[GodotModule]
  module {{module_name}}
    {% if parent_module %}
      include {{parent_module}}
    {% end %}

    def self._godot_module_properties : ::Array(::Godot::PropertyInfo)
      properties_{{module_name.id}} = ::Array(::Godot::PropertyInfo).new
      {% for item in props %}
        {% if item[0] == :category %}
          properties_{{module_name.id}} << ::Godot::PropertyInfo.new(
            {{item[1]}}, "", 0, 0_u32, "", 128_u32
          )
        {% elsif item[0] == :group %}
          properties_{{module_name.id}} << ::Godot::PropertyInfo.new(
            {{item[1]}}, "", 0, 0_u32, {{item[2]}}, 64_u32
          )
        {% elsif item[0] == :subgroup %}
          properties_{{module_name.id}} << ::Godot::PropertyInfo.new(
            {{item[1]}}, "", 0, 0_u32, {{item[2]}}, 256_u32
          )
        {% elsif item[0] == :tool_button %}
          properties_{{module_name.id}} << ::Godot::PropertyInfo.new(
            "{{item[1].id}}", "Callable", 25, 39_u32, "{{item[2].id}}", 4_u32
          )
        {% elsif item[0] == :custom_string_enum %}
          properties_{{module_name.id}} << ::Godot::PropertyInfo.new(
            "{{item[1].id}}",
            "String",
            4,
            ({{item[2]}}.empty? ? 0_u32 : 2_u32),
            {{item[2]}},
            6_u32
          )
        {% elsif item[0] == :custom_material_prop %}
          properties_{{module_name.id}} << ::Godot::PropertyInfo.new(
            "{{item[1].id}}",
            "Material",
            24,
            17_u32,
            "Material",
            6_u32
          )
        {% elsif item[0] == :prop %}
          {% arg = item[1] %}
          {% anno = item[2] %}
          {% var_name = arg.is_a?(Assign) ? arg.target : arg.var %}
          {%
            non_nil_type = nil
            raw_nn = ""
            base_type_str = ""
            if arg.is_a?(Assign)
              val = arg.value
              if val.is_a?(NumberLiteral)
                k = val.kind.stringify
                if k == ":f32" || k == "f32"
                  var_type = "Float32"
                elsif k.includes?("f") || val.stringify.includes?(".")
                  var_type = "Float64"
                elsif k.includes?("i64") || k.includes?("u64")
                  var_type = "Int64"
                else
                  var_type = "Int32"
                end
              elsif val.is_a?(StringLiteral)
                var_type = "String"
              elsif val.is_a?(BoolLiteral)
                var_type = "Bool"
              elsif val.is_a?(Call)
                rec = val.receiver ? val.receiver.stringify.gsub(/^(::)?Godot::/, "") : val.name.stringify.gsub(/^(::)?Godot::/, "")
                if ["Vector2", "Vector2i", "Vector3", "Vector3i", "Color", "Rect2", "Rect2i", "Transform2D", "Transform3D", "Plane", "Quaternion", "AABB", "Basis"].includes?(rec)
                  var_type = rec
                elsif ["Proc", "proc", "lambda", "Callable"].includes?(rec)
                  var_type = "Callable"
                else
                  var_type = "Variant"
                end
              elsif val.is_a?(Path)
                var_type = val.stringify.gsub(/^(::)?Godot::/, "")
              elsif val.is_a?(ProcPointer) || val.is_a?(ProcLiteral)
                var_type = "Callable"
              else
                var_type = "Variant"
              end
            elsif arg.type
              var_type = arg.type.stringify.gsub(/^(::)?Godot::/, "")
              non_nil_type = arg.type.is_a?(Union) ? arg.type.types.reject { |sub_t| sub_t.stringify == "Nil" || sub_t.stringify == "::Nil" }[0] : arg.type
              if non_nil_type
                raw_nn = non_nil_type.stringify.gsub(/\?$/, "").strip
                base_type_str = raw_nn.gsub(/^(::)?Godot::/, "")
                var_type = base_type_str
              end
            else
              var_type = "Variant"
            end
          %}
          {%
            vtype = 0
            hint = 0
            hint_str = ""
            is_enum = false
            if non_nil_type && non_nil_type.is_a?(Path) && ((non_nil_type.resolve? && (non_nil_type.resolve < Enum)) || local_enums.includes?(base_type_str))
              is_enum = true
              vtype = 2
              hint = 2
              enum_res = non_nil_type.resolve? || parse_type("#{module_name.id}::#{base_type_str.id}").resolve?
              if enum_res && (enum_res < Enum)
                hint_str = enum_res.constants.map { |c| "#{c.id}:#{enum_res.constant(c).id}" }.join(",")
              end
            elsif var_type == "Bool"
              vtype = 1
            elsif var_type == "Int32" || var_type == "Int64"
              vtype = 2
            elsif var_type == "Float32" || var_type == "Float64"
              vtype = 3
            elsif var_type == "String"
              vtype = 4
            elsif var_type == "Vector2"
              vtype = 5
            elsif var_type == "Vector2i"
              vtype = 6
            elsif var_type == "Rect2"
              vtype = 7
            elsif var_type == "Rect2i"
              vtype = 8
            elsif var_type == "Vector3"
              vtype = 9
            elsif var_type == "Vector3i"
              vtype = 10
            elsif var_type == "Transform2D"
              vtype = 11
            elsif var_type == "Vector4"
              vtype = 12
            elsif var_type == "Vector4i"
              vtype = 13
            elsif var_type == "Plane"
              vtype = 14
            elsif var_type == "Quaternion"
              vtype = 15
            elsif var_type == "AABB"
              vtype = 16
            elsif var_type == "Basis"
              vtype = 17
            elsif var_type == "Transform3D"
              vtype = 18
            elsif var_type == "Projection"
              vtype = 19
            elsif var_type == "Color"
              vtype = 20
            elsif var_type == "StringName"
              vtype = 21
            elsif var_type == "NodePath"
              vtype = 22
            elsif var_type == "RID"
              vtype = 23
            elsif var_type == "Callable"
              vtype = 25
            elsif var_type == "Signal"
              vtype = 26
            elsif var_type == "Dictionary" || var_type == "GodotDictionary"
              vtype = 27
            elsif var_type == "Array" || var_type.starts_with?("Array(") || var_type.starts_with?("::Array(") || var_type.starts_with?("GodotArray(") || var_type.starts_with?("GArray(")
              vtype = 28
            elsif var_type == "PackedByteArray"
              vtype = 29
            elsif var_type == "PackedInt32Array"
              vtype = 30
            elsif var_type == "PackedInt64Array"
              vtype = 31
            elsif var_type == "PackedFloat32Array"
              vtype = 32
            elsif var_type == "PackedFloat64Array"
              vtype = 33
            elsif var_type == "PackedStringArray"
              vtype = 34
            elsif var_type == "PackedVector2Array"
              vtype = 35
            elsif var_type == "PackedVector3Array"
              vtype = 36
            elsif var_type == "PackedColorArray"
              vtype = 37
            elsif var_type == "PackedVector4Array"
              vtype = 38
            else
              vtype = 24
            end

            prop_usage = anno ? 6 : 2
          %}
          {% if anno %}
            {% a_name = anno.name.stringify %}
            {% if a_name == "Export" %}
              {% export_suffix = "" %}
              {% export_step = "" %}
              {% if anno.named_args %}
                {% for key, val in anno.named_args %}
                  {% k_str = key.stringify %}
                  {% if k_str == "type" || k_str == "resource_type" %}
                    {% hint = 17 %}
                    {% hint_str = val.id.stringify %}
                  {% elsif k_str == "range" %}
                    {% hint = 1 %}
                    {% b_id = val.begin.id.gsub(/_[a-z0-9]+/, "") %}
                    {% e_id = val.end.id.gsub(/_[a-z0-9]+/, "") %}
                    {% hint_str = "#{b_id},#{e_id}" %}
                  {% elsif k_str == "step" %}
                    {% export_step = val.id.gsub(/_[a-z0-9]+/, "") %}
                  {% elsif k_str == "enum" %}
                    {% hint = 2 %}
                    {% if val.is_a?(ArrayLiteral) %}
                      {% hint_str = val.map(&.id.stringify).join(",") %}
                    {% elsif val.is_a?(Path) && val.resolve? && (val.resolve < Enum) %}
                      {% enum_res = val.resolve %}
                      {% hint_str = enum_res.constants.map { |c| "#{c.id}:#{enum_res.constant(c).id}" }.join(",") %}
                      {% if var_type != "String" %}
                        {% vtype = 2 %}
                      {% end %}
                    {% else %}
                      {% hint_str = val.id.stringify %}
                    {% end %}
                  {% elsif k_str == "suffix" %}
                    {% raw_sfx = (val.is_a?(StringLiteral) ? val : val.id.stringify).gsub(/^\"|\"$/, "") %}
                    {% export_suffix = raw_sfx.starts_with?("suffix:") ? raw_sfx : "suffix:#{raw_sfx.id}" %}
                  {% end %}
                {% end %}
              {% end %}
              {% if !export_step.empty? %}
                {% hint_str = hint_str.empty? ? export_step : "#{hint_str.id},#{export_step.id}" %}
              {% end %}
              {% if !export_suffix.empty? %}
                {% hint_str = hint_str.empty? ? export_suffix : "#{hint_str.id},#{export_suffix.id}" %}
              {% end %}
            {% elsif a_name == "ExportRange" %}
              {% hint = 1 %}
              {% step_val = "" %}
              {% range_suffix = "" %}
              {% range_extra_flags = [] of StringLiteral %}
              {% if anno.named_args %}
                {% for k, v in anno.named_args %}
                  {% k_s = k.stringify %}
                  {% if k_s == "range" %}
                    {% b_id = v.begin.id.gsub(/_[a-z0-9]+/, "") %}
                    {% e_id = v.end.id.gsub(/_[a-z0-9]+/, "") %}
                    {% hint_str = "#{b_id},#{e_id}" %}
                  {% elsif k_s == "step" %}
                    {% step_val = v.id.gsub(/_[a-z0-9]+/, "") %}
                  {% elsif k_s == "suffix" %}
                    {% raw_sfx = (v.is_a?(StringLiteral) ? v : v.id.stringify).gsub(/^\"|\"$/, "") %}
                    {% range_suffix = raw_sfx.starts_with?("suffix:") ? raw_sfx : "suffix:#{raw_sfx.id}" %}
                  {% elsif (k_s == "or_greater" || k_s == "or_less" || k_s == "exp" || k_s == "hide_slider" || k_s == "radians_as_degrees" || k_s == "degrees") && v == true %}
                    {% range_extra_flags << k_s %}
                  {% end %}
                {% end %}
              {% end %}
              {% if anno.args.size > 0 %}
                {% if anno.args[0].is_a?(RangeLiteral) %}
                  {% b_id = anno.args[0].begin.id.gsub(/_[a-z0-9]+/, "") %}
                  {% e_id = anno.args[0].end.id.gsub(/_[a-z0-9]+/, "") %}
                  {% hint_str = "#{b_id},#{e_id}" %}
                  {% if !step_val.empty? %}
                    {% hint_str = "#{hint_str.id},#{step_val.id}" %}
                  {% elsif anno.args.size > 1 && !anno.args[1].is_a?(StringLiteral) %}
                    {% s_id = anno.args[1].id.gsub(/_[a-z0-9]+/, "") %}
                    {% hint_str = "#{hint_str.id},#{s_id}" %}
                  {% end %}
                  {% for extra_arg in anno.args[1..-1] %}
                    {% if extra_arg.is_a?(StringLiteral) %}
                      {% range_extra_flags << extra_arg %}
                    {% end %}
                  {% end %}
                {% elsif anno.args.size > 1 %}
                  {% b_id = anno.args[0].id.gsub(/_[a-z0-9]+/, "") %}
                  {% e_id = anno.args[1].id.gsub(/_[a-z0-9]+/, "") %}
                  {% hint_str = "#{b_id},#{e_id}" %}
                  {% if !step_val.empty? %}
                    {% hint_str = "#{hint_str.id},#{step_val.id}" %}
                  {% elsif anno.args.size > 2 && !anno.args[2].is_a?(StringLiteral) %}
                    {% s_id = anno.args[2].id.gsub(/_[a-z0-9]+/, "") %}
                    {% hint_str = "#{hint_str.id},#{s_id}" %}
                  {% end %}
                  {% for extra_arg in anno.args[2..-1] %}
                    {% if extra_arg.is_a?(StringLiteral) %}
                      {% range_extra_flags << extra_arg %}
                    {% end %}
                  {% end %}
                {% end %}
              {% elsif !step_val.empty? && !hint_str.empty? %}
                {% hint_str = "#{hint_str.id},#{step_val.id}" %}
              {% end %}
              {% for ef in range_extra_flags %}
                {% hint_str = hint_str.empty? ? ef : "#{hint_str.id},#{ef.id}" %}
              {% end %}
              {% if !range_suffix.empty? %}
                {% hint_str = hint_str.empty? ? range_suffix : "#{hint_str.id},#{range_suffix.id}" %}
              {% end %}
            {% elsif a_name == "ExportEnum" %}
              {% hint = 2 %}
              {% if anno.args.size > 0 && anno.args[0].is_a?(Path) && anno.args[0].resolve? && (anno.args[0].resolve < Enum) %}
                {% enum_res = anno.args[0].resolve %}
                {% hint_str = enum_res.constants.map { |c| "#{c.id}:#{enum_res.constant(c).id}" }.join(",") %}
                {% if var_type != "String" %}
                  {% vtype = 2 %}
                {% end %}
              {% elsif anno.args.size > 0 %}
                {% hint_str = anno.args.map(&.id.stringify).join(",") %}
              {% end %}
            {% end %}
          {% end %}
          {%
            type_str = var_type.id.stringify
            parts = type_str.split("|")
            clean_t = parts[0].gsub(/\?/, "").gsub(/[\(\)]/, "").strip.gsub(/^(::)?Godot::/, "")
            final_hint = hint || 0
            final_hint_str = hint_str || ""
            is_obj_prop = false
            is_node_prop = false
            if vtype == 24
              if !is_enum && non_nil_type && non_nil_type.is_a?(Path)
                if non_nil_type.resolve?
                  if non_nil_type.resolve <= ::Godot::Object
                    is_obj_prop = true
                    if non_nil_type.resolve <= ::Godot::Node
                      is_node_prop = true
                    end
                  end
                elsif !raw_nn.includes?("::") && ::Godot.has_constant?(base_type_str)
                  godot_t_path = parse_type("::Godot::#{base_type_str.id}")
                  if godot_t_path.resolve? && (godot_t_path.resolve <= ::Godot::Object)
                    is_obj_prop = true
                    if godot_t_path.resolve <= ::Godot::Node
                      is_node_prop = true
                    end
                  end
                elsif anno
                  is_obj_prop = true
                end
              elsif clean_t == "Object" || clean_t == "Variant" || anno != nil
                is_obj_prop = true
                if clean_t == "Node"
                  is_node_prop = true
                end
              end
            end
            if vtype == 24 && final_hint == 0 && !clean_t.empty? && clean_t != "Object" && clean_t != "Variant" && clean_t != "RefCounted"
              if is_node_prop || clean_t == "Node"
                final_hint = 34
                final_hint_str = clean_t
              else
                final_hint = 17
                final_hint_str = clean_t
              end
            end
          %}
          {% if vtype != 24 || is_obj_prop %}
          properties_{{module_name.id}} << ::Godot::PropertyInfo.new(
            "{{var_name.id}}",
            "{{hint == 39 ? "Callable".id : clean_t.id}}",
            {{vtype}},
            {{final_hint}}_u32,
            "{{final_hint_str.id}}",
            {{prop_usage || 6}}_u32
          )
          {% end %}
        {% end %}
      {% end %}
      {% if parent_module %}
        {{parent_module}}._godot_module_properties.each do |mp|
          properties_{{module_name.id}} << mp unless !mp.name.empty? && properties_{{module_name.id}}.any? { |ep| ep.name == mp.name }
        end
      {% end %}
      {% for inc in included_modules %}
        {% if inc.resolve.methods.map(&.name.stringify).includes?("_godot_module_properties") %}
          {{inc}}._godot_module_properties.each do |mp|
            properties_{{module_name.id}} << mp unless !mp.name.empty? && properties_{{module_name.id}}.any? { |ep| ep.name == mp.name }
          end
        {% end %}
      {% end %}
      properties_{{module_name.id}}
    end

    def _godot_module_properties : ::Array(::Godot::PropertyInfo)
      {{module_name}}._godot_module_properties
    end

    def self._godot_module_signals : ::Array(::Godot::SignalInfo)
      signals_{{module_name.id}} = ::Array(::Godot::SignalInfo).new
      {% for sig_entry in sigs %}
        {% sig = sig_entry[0] %}
        {% if sig.is_a?(Call) %}
          {% sig_name = sig.name %}
          {% sig_args = sig.args %}
        {% else %}
          {% sig_name = sig %}
          {% sig_args = [] of Nil %}
        {% end %}
        args_{{sig_name.id}} = ::Array(::Godot::SignalArgInfo).new
        {% for a in sig_args %}
          {% if a.is_a?(TypeDeclaration) %}
            {% atype = a.type.stringify.gsub(/^(::)?Godot::/, "").gsub(/\?$/, "").split("|")[0].strip %}
            {%
              avtype = 0
              if atype == "Bool"
                avtype = 1
              elsif atype == "Int" || atype == "Int8" || atype == "Int16" || atype == "Int32" || atype == "Int64" || atype == "UInt8" || atype == "UInt16" || atype == "UInt32" || atype == "UInt64" || (a.type.is_a?(Path) && a.type.resolve? && (a.type.resolve < Enum)) || local_enums.includes?(atype)
                avtype = 2
              elsif atype == "Float" || atype == "Float32" || atype == "Float64"
                avtype = 3
              elsif atype == "String"
                avtype = 4
              elsif atype == "Vector2"
                avtype = 5
              elsif atype == "Vector2i"
                avtype = 6
              elsif atype == "Rect2"
                avtype = 7
              elsif atype == "Rect2i"
                avtype = 8
              elsif atype == "Vector3"
                avtype = 9
              elsif atype == "Vector3i"
                avtype = 10
              elsif atype == "Transform2D"
                avtype = 11
              elsif atype == "Vector4"
                avtype = 12
              elsif atype == "Vector4i"
                avtype = 13
              elsif atype == "Plane"
                avtype = 14
              elsif atype == "Quaternion"
                avtype = 15
              elsif atype == "AABB"
                avtype = 16
              elsif atype == "Basis"
                avtype = 17
              elsif atype == "Transform3D"
                avtype = 18
              elsif atype == "Projection"
                avtype = 19
              elsif atype == "Color"
                avtype = 20
              elsif atype == "StringName"
                avtype = 21
              elsif atype == "NodePath"
                avtype = 22
              elsif atype == "RID"
                avtype = 23
              elsif atype == "Callable"
                avtype = 25
              elsif atype == "Signal"
                avtype = 26
              elsif atype == "Dictionary"
                avtype = 27
              elsif atype == "Array"
                avtype = 28
              elsif atype != "Variant"
                avtype = 24
              end
            %}
            args_{{sig_name.id}} << ::Godot::SignalArgInfo.new("{{a.var.id}}", {{avtype}})
          {% else %}
            args_{{sig_name.id}} << ::Godot::SignalArgInfo.new("{{a.id}}", 0)
          {% end %}
        {% end %}
        signals_{{module_name.id}} << ::Godot::SignalInfo.new("{{sig_name.id}}", args_{{sig_name.id}})
      {% end %}
      {% if parent_module %}
        signals_{{module_name.id}}.concat({{parent_module}}._godot_module_signals)
      {% end %}
      signals_{{module_name.id}}
    end

    def _godot_module_signals : ::Array(::Godot::SignalInfo)
      {{module_name}}._godot_module_signals
    end

    def self._godot_module_constants : ::Array(::Godot::ConstantInfo)
      constants_{{module_name.id}} = ::Array(::Godot::ConstantInfo).new
      {% for c in class_constants %}
        constants_{{module_name.id}} << ::Godot::ConstantInfo.new(
          {{c[0]}},
          {{c[1]}},
          {{c[2]}}::{{c[3].id}}.to_i64,
          {{c[4]}}
        )
      {% end %}
      {% if parent_module %}
        constants_{{module_name.id}}.concat({{parent_module}}._godot_module_constants)
      {% end %}
      constants_{{module_name.id}}
    end

    def _godot_module_constants : ::Array(::Godot::ConstantInfo)
      {{module_name}}._godot_module_constants
    end

    def self._godot_has_virtual_method(method_name : String) : Bool
      norm = method_name.starts_with?('_') ? method_name : "_#{method_name}"
      case norm
      {% for vm in virtual_methods %}
      when {{vm.stringify}}
        return true
      {% end %}
      else
        {% if parent_module %}
          {{parent_module}}._godot_has_virtual_method(method_name) rescue false
        {% else %}
          false
        {% end %}
      end
    end

    def _godot_set_property(prop_name : String, val_ptr : Void*) : Void
      case prop_name
      {% for item in props %}
        {% if item[0] == :prop %}
          {% arg = item[1] %}
          {% anno = item[2] %}
          {% var_name = arg.is_a?(Assign) ? arg.target : arg.var %}
          {%
            is_nilable_prop = false
            non_nil_type = nil
            if arg.is_a?(TypeDeclaration) && arg.type
              t_node = arg.type
              if t_node.is_a?(Union)
                non_nil_types = t_node.types.reject { |ut| ut.stringify == "Nil" || ut.stringify == "::Nil" }
                if non_nil_types.size < t_node.types.size
                  is_nilable_prop = true
                end
                if non_nil_types.size == 1
                  non_nil_type = non_nil_types[0]
                end
              else
                non_nil_type = t_node
              end
            end

            if arg.is_a?(Assign)
              val = arg.value
              if val.is_a?(NumberLiteral)
                k = val.kind.stringify
                if k == ":f32" || k == "f32"
                  var_type = "Float32"
                elsif k.includes?("f") || val.stringify.includes?(".")
                  var_type = "Float64"
                elsif k.includes?("i64") || k.includes?("u64")
                  var_type = "Int64"
                else
                  var_type = "Int32"
                end
              elsif val.is_a?(StringLiteral)
                var_type = "String"
              elsif val.is_a?(BoolLiteral)
                var_type = "Bool"
              elsif val.is_a?(Call)
                rec = val.receiver ? val.receiver.stringify.gsub(/^(::)?Godot::/, "") : val.name.stringify.gsub(/^(::)?Godot::/, "")
                if ["Vector2", "Vector2i", "Vector3", "Vector3i", "Color", "Rect2", "Rect2i", "Transform2D", "Transform3D", "Plane", "Quaternion", "AABB", "Basis"].includes?(rec)
                  var_type = rec
                elsif ["Proc", "proc", "lambda", "Callable"].includes?(rec)
                  var_type = "Callable"
                else
                  var_type = "Variant"
                end
              elsif val.is_a?(Path)
                var_type = val.stringify.gsub(/^(::)?Godot::/, "")
              elsif val.is_a?(ProcPointer) || val.is_a?(ProcLiteral)
                var_type = "Callable"
              else
                var_type = "Variant"
              end
            elsif arg.type
              var_type = arg.type.stringify.gsub(/^(::)?Godot::/, "")
            else
              var_type = "Variant"
            end

            raw_nn = non_nil_type ? non_nil_type.stringify.gsub(/\?$/, "").strip : ""
            base_type_str = non_nil_type ? raw_nn.gsub(/^(::)?Godot::/, "") : var_type
            resolved_obj_type = non_nil_type ? raw_nn.id : nil
            is_std_array = non_nil_type && non_nil_type.is_a?(Generic) && (non_nil_type.name.stringify == "Array" || non_nil_type.name.stringify == "::Array")
            is_godot_array = non_nil_type && non_nil_type.is_a?(Generic) && (non_nil_type.name.stringify.ends_with?("GodotArray") || non_nil_type.name.stringify.ends_with?("GArray"))
            array_elem_type = (is_std_array || is_godot_array) ? non_nil_type.type_vars[0] : nil
            is_enum_prop = (non_nil_type && non_nil_type.is_a?(Path) && non_nil_type.resolve? && (non_nil_type.resolve < Enum)) || local_enums.includes?(base_type_str)
            is_obj_prop = false
            if !is_enum_prop && non_nil_type && non_nil_type.is_a?(Path) && !["Bool", "Int", "Int8", "Int16", "Int32", "Int64", "UInt8", "UInt16", "UInt32", "UInt64", "Float", "Float32", "Float64", "String", "Vector2", "Vector2i", "Rect2", "Rect2i", "Vector3", "Vector3i", "Transform2D", "Vector4", "Vector4i", "Plane", "Quaternion", "AABB", "Basis", "Transform3D", "Projection", "Color", "StringName", "NodePath", "RID", "Callable", "Signal", "Dictionary", "GodotDictionary", "Array", "PackedByteArray", "PackedInt32Array", "PackedInt64Array", "PackedFloat32Array", "PackedFloat64Array", "PackedStringArray", "PackedVector2Array", "PackedVector3Array", "PackedColorArray", "PackedVector4Array", "Variant", "Nil"].includes?(base_type_str)
              if non_nil_type.resolve?
                if non_nil_type.resolve <= ::Godot::Object
                  is_obj_prop = true
                end
              elsif !raw_nn.includes?("::") && ::Godot.has_constant?(base_type_str)
                godot_t_path = parse_type("::Godot::#{base_type_str.id}")
                if godot_t_path.resolve? && (godot_t_path.resolve <= ::Godot::Object)
                  is_obj_prop = true
                  resolved_obj_type = "::Godot::#{base_type_str.id}".id
                end
              elsif anno
                is_obj_prop = true
              end
            end
          %}
          when "{{var_name.id}}"
            {% if var_type == "Float32" %}
              self.{{var_name.id}} = val_ptr.as(Float64*).value.to_f32
            {% elsif var_type == "Float64" %}
              self.{{var_name.id}} = val_ptr.as(Float64*).value
            {% elsif var_type == "Int32" %}
              self.{{var_name.id}} = val_ptr.as(Int64*).value.to_i32
            {% elsif var_type == "Int64" %}
              self.{{var_name.id}} = val_ptr.as(Int64*).value
            {% elsif var_type == "Bool" %}
              self.{{var_name.id}} = val_ptr.as(UInt8*).value != 0_u8
            {% elsif var_type == "Vector2" %}
              self.{{var_name.id}} = val_ptr.as(::Godot::Vector2*).value
            {% elsif var_type == "Vector2i" %}
              self.{{var_name.id}} = val_ptr.as(::Godot::Vector2i*).value
            {% elsif var_type == "Vector3" %}
              self.{{var_name.id}} = val_ptr.as(::Godot::Vector3*).value
            {% elsif var_type == "Vector3i" %}
              self.{{var_name.id}} = val_ptr.as(::Godot::Vector3i*).value
            {% elsif var_type == "Color" %}
              self.{{var_name.id}} = val_ptr.as(::Godot::Color*).value
            {% elsif var_type == "Rect2" %}
              self.{{var_name.id}} = val_ptr.as(::Godot::Rect2*).value
            {% elsif var_type == "Transform3D" %}
              self.{{var_name.id}} = val_ptr.as(::Godot::Transform3D*).value
            {% elsif var_type == "String" %}
              c_str = val_ptr.as(Pointer(UInt8)*).value
              self.{{var_name.id}} = c_str.null? ? "" : String.new(c_str)
            {% elsif ["PackedByteArray", "PackedInt32Array", "PackedInt64Array", "PackedFloat32Array", "PackedFloat64Array", "PackedStringArray", "PackedVector2Array", "PackedVector3Array", "PackedColorArray", "PackedVector4Array"].includes?(var_type) %}
              self.{{var_name.id}} = ::Godot::{{var_type.id}}.from_bridge_payload(val_ptr)
            {% elsif var_type == "Dictionary" || var_type == "GodotDictionary" %}
              self.{{var_name.id}} = ::Godot::Dictionary.from_bridge_payload(val_ptr)
            {% elsif is_std_array %}
              self.{{var_name.id}} = ::Godot::Bridge.array_from_bridge_payload(val_ptr, {{array_elem_type}})
            {% elsif is_godot_array %}
              self.{{var_name.id}} = ::Godot::GodotArray({{array_elem_type}}).from_bridge_payload(val_ptr)
            {% elsif is_enum_prop %}
              self.{{var_name.id}} = {{non_nil_type.id}}.from_value?(val_ptr.as(Int64*).value) || self.{{var_name.id}}
            {% elsif is_obj_prop %}
              raw_obj_ptr = val_ptr.null? ? Pointer(Void).null : val_ptr.as(Void**).value
              if raw_obj_ptr.null?
                {% if is_nilable_prop %}
                  self.{{var_name.id}} = nil
                {% else %}
                  self.{{var_name.id}} = {{resolved_obj_type.id}}._null_return
                {% end %}
              else
                self.{{var_name.id}} = ::Godot::RefCounted._resolve_property_instance({{resolved_obj_type.id}}, raw_obj_ptr)
              end
            {% end %}
        {% elsif item[0] == :custom_string_enum %}
          when "{{item[1].id}}"
            c_str = val_ptr.as(Pointer(UInt8)*).value
            self.{{item[1].id}} = c_str.null? ? "" : String.new(c_str)
        {% elsif item[0] == :custom_material_prop %}
          when "{{item[1].id}}"
            obj_ptr = val_ptr.null? ? Pointer(Void).null : val_ptr.as(Void**).value
            if obj_ptr.null?
              self.{{item[1].id}} = nil
            else
              self.{{item[1].id}} = ::Godot::RefCounted._resolve_property_instance(::Godot::Material, obj_ptr)
            end
        {% end %}
      {% end %}
      else
        super
      end
    end

    def _godot_get_property(prop_name : String, ret_ptr : Void*) : Void
      case prop_name
      {% for item in props %}
        {% if item[0] == :prop %}
          {% arg = item[1] %}
          {% anno = item[2] %}
          {% var_name = arg.is_a?(Assign) ? arg.target : arg.var %}
          {%
            is_nilable_prop = false
            non_nil_type = nil
            if arg.is_a?(TypeDeclaration) && arg.type
              t_node = arg.type
              if t_node.is_a?(Union)
                non_nil_types = t_node.types.reject { |ut| ut.stringify == "Nil" || ut.stringify == "::Nil" }
                if non_nil_types.size < t_node.types.size
                  is_nilable_prop = true
                end
                if non_nil_types.size == 1
                  non_nil_type = non_nil_types[0]
                end
              else
                non_nil_type = t_node
              end
            end

            if arg.is_a?(Assign)
              val = arg.value
              if val.is_a?(NumberLiteral)
                k = val.kind.stringify
                if k == ":f32" || k == "f32"
                  var_type = "Float32"
                elsif k.includes?("f") || val.stringify.includes?(".")
                  var_type = "Float64"
                elsif k.includes?("i64") || k.includes?("u64")
                  var_type = "Int64"
                else
                  var_type = "Int32"
                end
              elsif val.is_a?(StringLiteral)
                var_type = "String"
              elsif val.is_a?(BoolLiteral)
                var_type = "Bool"
              elsif val.is_a?(Call)
                rec = val.receiver ? val.receiver.stringify.gsub(/^(::)?Godot::/, "") : val.name.stringify.gsub(/^(::)?Godot::/, "")
                if ["Vector2", "Vector2i", "Vector3", "Vector3i", "Color", "Rect2", "Rect2i", "Transform2D", "Transform3D", "Plane", "Quaternion", "AABB", "Basis"].includes?(rec)
                  var_type = rec
                elsif ["Proc", "proc", "lambda", "Callable"].includes?(rec)
                  var_type = "Callable"
                else
                  var_type = "Variant"
                end
              elsif val.is_a?(Path)
                var_type = val.stringify.gsub(/^(::)?Godot::/, "")
              elsif val.is_a?(ProcPointer) || val.is_a?(ProcLiteral)
                var_type = "Callable"
              else
                var_type = "Variant"
              end
            elsif arg.type
              var_type = arg.type.stringify.gsub(/^(::)?Godot::/, "")
            else
              var_type = "Variant"
            end

            raw_nn = non_nil_type ? non_nil_type.stringify.gsub(/\?$/, "").strip : ""
            base_type_str = non_nil_type ? raw_nn.gsub(/^(::)?Godot::/, "") : var_type
            resolved_obj_type = non_nil_type ? raw_nn.id : nil
            is_std_array = non_nil_type && non_nil_type.is_a?(Generic) && (non_nil_type.name.stringify == "Array" || non_nil_type.name.stringify == "::Array")
            is_godot_array = non_nil_type && non_nil_type.is_a?(Generic) && (non_nil_type.name.stringify.ends_with?("GodotArray") || non_nil_type.name.stringify.ends_with?("GArray"))
            is_enum_prop = (non_nil_type && non_nil_type.is_a?(Path) && non_nil_type.resolve? && (non_nil_type.resolve < Enum)) || local_enums.includes?(base_type_str)
            is_obj_prop = false
            if !is_enum_prop && non_nil_type && non_nil_type.is_a?(Path) && !["Bool", "Int", "Int8", "Int16", "Int32", "Int64", "UInt8", "UInt16", "UInt32", "UInt64", "Float", "Float32", "Float64", "String", "Vector2", "Vector2i", "Rect2", "Rect2i", "Vector3", "Vector3i", "Transform2D", "Vector4", "Vector4i", "Plane", "Quaternion", "AABB", "Basis", "Transform3D", "Projection", "Color", "StringName", "NodePath", "RID", "Callable", "Signal", "Dictionary", "GodotDictionary", "Array", "PackedByteArray", "PackedInt32Array", "PackedInt64Array", "PackedFloat32Array", "PackedFloat64Array", "PackedStringArray", "PackedVector2Array", "PackedVector3Array", "PackedColorArray", "PackedVector4Array", "Variant", "Nil"].includes?(base_type_str)
              if non_nil_type.resolve?
                if non_nil_type.resolve <= ::Godot::Object
                  is_obj_prop = true
                end
              elsif !raw_nn.includes?("::") && ::Godot.has_constant?(base_type_str)
                godot_t_path = parse_type("::Godot::#{base_type_str.id}")
                if godot_t_path.resolve? && (godot_t_path.resolve <= ::Godot::Object)
                  is_obj_prop = true
                  resolved_obj_type = "::Godot::#{base_type_str.id}".id
                end
              elsif anno
                is_obj_prop = true
              end
            end
          %}
          when "{{var_name.id}}"
            {% if var_type == "Float32" || var_type == "Float64" %}
              ret_ptr.as(Float64*).value = self.{{var_name.id}}.to_f64
            {% elsif var_type == "Int32" || var_type == "Int64" %}
              ret_ptr.as(Int64*).value = self.{{var_name.id}}.to_i64
            {% elsif var_type == "Bool" %}
              ret_ptr.as(UInt8*).value = self.{{var_name.id}} ? 1_u8 : 0_u8
            {% elsif var_type == "Vector2" %}
              ret_ptr.as(::Godot::Vector2*).value = self.{{var_name.id}}
            {% elsif var_type == "Vector2i" %}
              ret_ptr.as(::Godot::Vector2i*).value = self.{{var_name.id}}
            {% elsif var_type == "Vector3" %}
              ret_ptr.as(::Godot::Vector3*).value = self.{{var_name.id}}
            {% elsif var_type == "Vector3i" %}
              ret_ptr.as(::Godot::Vector3i*).value = self.{{var_name.id}}
            {% elsif var_type == "Color" %}
              ret_ptr.as(::Godot::Color*).value = self.{{var_name.id}}
            {% elsif var_type == "Rect2" %}
              ret_ptr.as(::Godot::Rect2*).value = self.{{var_name.id}}
            {% elsif var_type == "Transform3D" %}
              ret_ptr.as(::Godot::Transform3D*).value = self.{{var_name.id}}
            {% elsif var_type == "String" %}
              ret_ptr.as(Pointer(UInt8)*).value = self.{{var_name.id}}.to_unsafe
            {% elsif ["PackedByteArray", "PackedInt32Array", "PackedInt64Array", "PackedFloat32Array", "PackedFloat64Array", "PackedStringArray", "PackedVector2Array", "PackedVector3Array", "PackedColorArray", "PackedVector4Array", "Dictionary", "GodotDictionary"].includes?(var_type) || is_godot_array %}
              self.{{var_name.id}}.write_bridge_payload(ret_ptr)
            {% elsif is_std_array %}
              ::Godot::Bridge.write_array_bridge_payload(self.{{var_name.id}}, ret_ptr)
            {% elsif is_enum_prop %}
              {% if is_nilable_prop %}
                ret_ptr.as(Int64*).value = self.{{var_name.id}}.try(&.to_i64) || 0_i64
              {% else %}
                ret_ptr.as(Int64*).value = self.{{var_name.id}}.to_i64
              {% end %}
            {% elsif is_obj_prop %}
              ret_ptr.as(Void**).value = self.{{var_name.id}}.try(&.live_pointer) || Pointer(Void).null
            {% end %}
        {% elsif item[0] == :custom_string_enum %}
          when "{{item[1].id}}"
            ret_ptr.as(Pointer(UInt8)*).value = self.{{item[1].id}}.to_unsafe
        {% elsif item[0] == :custom_material_prop %}
          when "{{item[1].id}}"
            ret_ptr.as(Void**).value = self.{{item[1].id}}.try(&.live_pointer) || Pointer(Void).null
        {% end %}
      {% end %}
      else
        super
      end
    end

    def _godot_call_tool_button(button_name : String) : Void
      case button_name
      {% for tb in tool_buttons %}
      when "{{tb[0].id}}"
        {% if tb[2] == :proc_property %}
          if btn = self.{{tb[0].id}}
            btn.call
          end
        {% else %}
          self.{{tb[0].id}}
        {% end %}
      {% end %}
      else
        super
      end
    end

    macro property(*names, &block)
      \{% for name in names %}
        \{%
          p_name = nil
          p_val = nil
          is_nilable_td = false
          if name.is_a?(TypeDeclaration)
            p_name = name.var.stringify
            p_val = name.value
            if name.type && name.type.is_a?(Union) && name.type.types.size == 2 && name.type.types.any? { |ut| ut.stringify == "Nil" || ut.stringify == "::Nil" }
              is_nilable_td = true
            end
          end
        %}
        \{% if is_nilable_td && !block %}
          \{% if p_val && !p_val.is_a?(Nop) %}
            @\{{p_name.id}} : \{{name.type}} = \{{p_val}}
          \{% else %}
            @\{{p_name.id}} : \{{name.type}}
          \{% end %}
          def \{{p_name.id}} : \{{name.type}}
            if __val = @\{{p_name.id}}
              if __val.is_a?(::Godot::Object)
                __val.active? ? __val : (@\{{p_name.id}} = nil)
              else
                __val
              end
            end
          end
          def \{{p_name.id}}=(__val : \{{name.type}})
            if __val.is_a?(::Godot::Object) && !__val.active?
              @\{{p_name.id}} = nil
            else
              @\{{p_name.id}} = __val
            end
          end
        \{% elsif block %}
          ::property \{{name}} \{{block}}
        \{% else %}
          ::property \{{name}}
        \{% end %}
      \{% end %}
    end

    macro getter(*names, &block)
      \{% for name in names %}
        \{%
          g_name = nil
          g_val = nil
          is_nilable_td = false
          if name.is_a?(TypeDeclaration)
            g_name = name.var.stringify
            g_val = name.value
            if name.type && name.type.is_a?(Union) && name.type.types.size == 2 && name.type.types.any? { |ut| ut.stringify == "Nil" || ut.stringify == "::Nil" }
              is_nilable_td = true
            end
          end
        %}
        \{% if is_nilable_td && !block %}
          \{% if g_val && !g_val.is_a?(Nop) %}
            @\{{g_name.id}} : \{{name.type}} = \{{g_val}}
          \{% else %}
            @\{{g_name.id}} : \{{name.type}}
          \{% end %}
          def \{{g_name.id}} : \{{name.type}}
            if __val = @\{{g_name.id}}
              if __val.is_a?(::Godot::Object)
                __val.active? ? __val : (@\{{g_name.id}} = nil)
              else
                __val
              end
            end
          end
        \{% elsif block %}
          ::getter \{{name}} \{{block}}
        \{% else %}
          ::getter \{{name}}
        \{% end %}
      \{% end %}
    end

    {% if raw_stmts.any? { |s| s.is_a?(VisibilityModifier) && s.exp.doc } %}
      {% for _gm_s in raw_stmts %}
        {% if _gm_s.is_a?(VisibilityModifier) && _gm_s.exp.doc %}
          {% for _gm_dl in _gm_s.exp.doc.split("\n") %}
            # {{ _gm_dl.id }}
          {% end %}
          {{ _gm_s.visibility.id }} {{ _gm_s.exp.stringify.gsub(/^(\s*#[^\n]*\n)+/, "").id }}
        {% else %}
          {{ _gm_s }}
        {% end %}
      {% end %}
    {% else %}
      {{ yield }}
    {% end %}

    {% if self_static_signals.size > 0 %}
      @[ZeroAllocation]
      def _godot_bind_static_signals_impl(tid : UInt64) : Void
        super(tid)
        {% for entry in self_static_signals %}
          {% kind = entry[0] %}
          {% if kind == :anno_method %}
            {%
              os_sig_name = entry[1]
              m_name = entry[2]
              d_types = entry[3]
              os_once = entry[4]
              p_types = d_types.size > 0 ? d_types : (sig_param_types[os_sig_name] || ([] of ASTNode))
            %}
            {% if p_types.size > 0 %}
              ::Lapis::Core::StaticSignalTable.global.bind_by_hash(
                tid,
                ::Lapis::Core::StaticSignalTable.hash_signal_name({{os_sig_name}}),
                ->self.{{m_name.id}}({{p_types.splat}}),
                once: {{os_once}}
              )
            {% else %}
              ::Lapis::Core::StaticSignalTable.global.bind_by_hash(
                tid,
                ::Lapis::Core::StaticSignalTable.hash_signal_name({{os_sig_name}}),
                ->self.{{m_name.id}},
                once: {{os_once}}
              )
            {% end %}
          {% elsif kind == :self_cb %}
            {%
              os_sig_name = entry[1]
              cb_arg = entry[2]
              os_once = entry[3]
            %}
            {% if cb_arg.is_a?(ProcPointer) %}
              {%
                m_name = cb_arg.name
                m_obj = (cb_arg.obj.is_a?(Nop) || !cb_arg.obj) ? "self".id : cb_arg.obj
                p_types = if cb_arg.args.size > 0
                            cb_arg.args
                          elsif def_param_types[m_name.stringify] && def_param_types[m_name.stringify].size > 0
                            def_param_types[m_name.stringify]
                          elsif sig_param_types[os_sig_name]
                            sig_param_types[os_sig_name]
                          else
                            [] of ASTNode
                          end
              %}
              {% if p_types.size > 0 %}
                ::Lapis::Core::StaticSignalTable.global.bind_by_hash(
                  tid,
                  ::Lapis::Core::StaticSignalTable.hash_signal_name({{os_sig_name}}),
                  ->{{m_obj}}.{{m_name.id}}({{p_types.splat}}),
                  once: {{os_once}}
                )
              {% else %}
                ::Lapis::Core::StaticSignalTable.global.bind_by_hash(
                  tid,
                  ::Lapis::Core::StaticSignalTable.hash_signal_name({{os_sig_name}}),
                  ->{{m_obj}}.{{m_name.id}},
                  once: {{os_once}}
                )
              {% end %}
            {% elsif cb_arg.is_a?(SymbolLiteral) %}
              {%
                m_name_str = cb_arg.id.stringify
                p_types = if def_param_types[m_name_str] && def_param_types[m_name_str].size > 0
                            def_param_types[m_name_str]
                          elsif sig_param_types[os_sig_name]
                            sig_param_types[os_sig_name]
                          else
                            [] of ASTNode
                          end
              %}
              {% if p_types.size > 0 %}
                ::Lapis::Core::StaticSignalTable.global.bind_by_hash(
                  tid,
                  ::Lapis::Core::StaticSignalTable.hash_signal_name({{os_sig_name}}),
                  ->self.{{m_name_str.id}}({{p_types.splat}}),
                  once: {{os_once}}
                )
              {% else %}
                ::Lapis::Core::StaticSignalTable.global.bind_by_hash(
                  tid,
                  ::Lapis::Core::StaticSignalTable.hash_signal_name({{os_sig_name}}),
                  ->self.{{m_name_str.id}},
                  once: {{os_once}}
                )
              {% end %}
            {% else %}
              ::Lapis::Core::StaticSignalTable.global.bind_by_hash(
                tid,
                ::Lapis::Core::StaticSignalTable.hash_signal_name({{os_sig_name}}),
                {{cb_arg}},
                once: {{os_once}}
              )
            {% end %}
          {% elsif kind == :self_block %}
            {%
              os_sig_name = entry[1]
              blk = entry[2]
              os_once = entry[3]
              s_types = sig_param_types[os_sig_name]
            %}
            {% if s_types %}
              bind_{{os_sig_name.id}}(once: {{os_once}}) {{blk}}
            {% else %}
              if responds_to?(:bind_{{os_sig_name.id}})
                bind_{{os_sig_name.id}}(once: {{os_once}}) {{blk}}
              else
                ::Lapis::Core::StaticSignalTable.global.connect(tid, {{os_sig_name}}, once: {{os_once}}) {{blk}}
              end
            {% end %}
          {% end %}
        {% end %}
      end
    {% end %}
  end
end

macro godot_module(decl, &block)
  {%
    _gmod_stmts = if block.is_a?(Nop)
                    [] of Nil
                  elsif block.body.is_a?(Expressions)
                    block.body.expressions
                  elsif block.body.is_a?(Nop)
                    [] of Nil
                  else
                    [block.body]
                  end
  %}
  gmodule {{decl}} do
    {% if _gmod_stmts.any? { |s| s.is_a?(VisibilityModifier) && s.exp.doc } %}
      {% for _gms in _gmod_stmts %}
        {% if _gms.is_a?(VisibilityModifier) && _gms.exp.doc %}
          {% for _gmdl in _gms.exp.doc.split("\n") %}
            # {{ _gmdl.id }}
          {% end %}
          {{ _gms.visibility.id }} {{ _gms.exp.stringify.gsub(/^(\s*#[^\n]*\n)+/, "").id }}
        {% else %}
          {{ _gms }}
        {% end %}
      {% end %}
    {% else %}
      {{yield}}
    {% end %}
  end
end

macro godot_module(decl)
  gmodule {{decl}} do
  end
end

# Defines a custom export macro `macro_name` that declares an exported `String` property
# with `PROPERTY_HINT_ENUM` (`2_u32`) when `hint_string` is non-empty, or `PROPERTY_HINT_NONE` (`0_u32`) when empty.
macro define_string_enum_export(macro_name, hint_string = "", default_fallback = "")
  {% ::Godot::CUSTOM_EXPORT_MACROS[macro_name.id.stringify] = hint_string %}
  macro {{macro_name.id}}(decl)
    \{% begin %}
      \{%
        if decl.is_a?(Assign)
          var_name = decl.target
          raw_val = decl.value
        elsif decl.is_a?(TypeDeclaration)
          var_name = decl.var
          raw_val = decl.value
        else
          var_name = decl
          raw_val = nil
        end

        val_str = {{default_fallback}}
        if raw_val
          if raw_val.is_a?(StringLiteral)
            val_str = raw_val
          elsif raw_val.is_a?(SymbolLiteral)
            val_str = raw_val.id.stringify.downcase
          elsif raw_val.is_a?(Call)
            val_str = raw_val.name.stringify.downcase
          elsif raw_val.is_a?(Path)
            val_str = raw_val.names.last.stringify.downcase
          else
            val_str = raw_val.id.stringify.downcase
          end
        end
      %}
      property \{{var_name.id}} : String = \{{val_str}}
    \{% end %}
  end
end

# Defines a custom export macro `macro_name` that declares an exported `String` property
# with `PROPERTY_HINT_NONE` (`0_u32`) when `hint_string` is empty, or `PROPERTY_HINT_ENUM` (`2_u32`) when non-empty.
macro define_custom_export(macro_name, hint_string = "", default_fallback = "")
  define_string_enum_export({{macro_name}}, {{hint_string}}, {{default_fallback}})
end

macro finished
  {% for klass in ::Godot::Object.all_subclasses %}
    {% if klass.annotation(::GodotClass) && !klass.annotation(::GodotClass)[:from_node_macro] %}
      {% if klass.class.methods.map(&.name.stringify).includes?("_godot_auto_register_class") %}
        {{klass}}._godot_auto_register_class
      {% end %}
    {% end %}
  {% end %}
end


