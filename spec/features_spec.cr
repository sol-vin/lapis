require "./spec_helper"

# Node exercising doc comments and XML generation
node SpecDocPlayer < CharacterBody3D do
  @[Doc("Represents a test player entity in spec")]

  # Movement speed in units per second
  @[Export(range: 10.0_f32..500.0_f32)]
  property speed : Float32 = 250.0_f32

  # Emitted when player dies
  signal player_died

  # Inflicts damage to the entity
  def take_damage(dmg : Int32) : Void
  end
end

node SpecLifecycleDocNode < Godot::Node do
  def _ready : Void
  end

  def _enter_tree : Void
  end

  def _exit_tree : Void
  end
end

enum SpecCharacterRole
  Warrior = 0
  Mage    = 1
  Rogue   = 5
end

@[Flags]
enum SpecCombatSkills
  Slash
  Shoot
  Cast
end

@[Icon("res://icons/player.svg")]
@[Abstract]
node SpecAnnotationsSuite < CharacterBody3D do
  @[ExportEnum(SpecCharacterRole)]
  property role : SpecCharacterRole = SpecCharacterRole::Warrior

  @[ExportFlags(SpecCombatSkills)]
  property skills : SpecCombatSkills = SpecCombatSkills::Slash

  export_category "Profile"
  export_group "Movement", prefix: "move_"
  @[ExportRange(0.0_f32, 500.0_f32, 5.0_f32)]
  property move_speed : Float32 = 250.0_f32

  export_subgroup "Dash", prefix: "dash_"
  @[Export]
  property dash_enabled : Bool = true

  @[ExportFile("*.png")]
  property avatar : String = "avatar.png"

  @[ExportDir]
  property save_folder : String = "saves/"

  @[ExportToolButton("Reset")]
  property btn_reset = -> { }

  @[Export]
  property custom_badge : SpecCustomBadgeResource? = nil

  @[RPC(mode: :any_peer, sync: :call_local, transfer_mode: :reliable, channel: 1)]
  def attack_target(target_id : Int32)
  end
end

node SpecCustomBadgeResource < Resource do
  property badge_id : Int32 = 1
end

node SpecCustomLoaderNode < ResourceFormatLoader do
  def _get_recognized_extensions : PackedStringArray
    PackedStringArray.new
  end
end

@[Tool]
node SpecToolPrefixNode do
  def _ready; end
end

node SpecToolAnnotationNode do
  @[Tool]
  def _ready; end
end

describe "LibGodot Features & Reflection" do
  describe "Compile-time Doc Harvesting & XML Generation" do
    it "extracts doc comments for classes, members, signals, and methods" do
      docs = Godot::EditorDocRegistry.xml_documents
      docs.should_not be_empty

      player_doc = docs.find { |d| d.includes?("SpecDocPlayer") }
      player_doc.should_not be_nil
      doc_text = player_doc.not_nil!

      doc_text.should contain("Represents a test player entity in spec")
      doc_text.should contain("<member name=\"speed\"")
      doc_text.should contain("Movement speed in units per second")
      doc_text.should contain("<signal name=\"player_died\"")
      doc_text.should contain("<method name=\"take_damage\"")
      doc_text.should contain("<return type=\"void\" />")
      doc_text.should contain("<param index=\"0\" name=\"dmg\" type=\"int\" />")
      doc_text.should contain("Inflicts damage to the entity")
    end

    it "omits undocumented lifecycle callbacks from xml methods" do
      docs = Godot::EditorDocRegistry.xml_documents
      lc_doc = docs.find { |d| d.includes?("SpecLifecycleDocNode") }
      lc_doc.should_not be_nil
      lc_doc.not_nil!.should_not contain("<method ")
    end
  end

  describe "Enums and Singletons" do
    it "binds global enums correctly" do
      Godot::Key::Space.value.should eq(32_i64)
      Godot::Key::Escape.value.should eq(4194305_i64)
      Godot::Key::Enter.value.should eq(4194309_i64)
    end

    it "exposes core singletons" do
      Godot::Input.should_not be_nil
      Godot::Engine.should_not be_nil
    end
  end

  describe "Annotations and Grouping" do
    it "registers @[Tool] classes in ClassRegistry" do
      prefix_entry = Godot::ClassRegistry.find("SpecToolPrefixNode")
      prefix_entry.should_not be_nil
      prefix_entry.not_nil!.is_tool.should be_true

      annot_entry = Godot::ClassRegistry.find("SpecToolAnnotationNode")
      annot_entry.should_not be_nil
      annot_entry.not_nil!.is_tool.should be_true
    end

    it "registers class attributes like icon and abstract" do
      entry = Godot::ClassRegistry.find("SpecAnnotationsSuite")
      entry.should_not be_nil
      suite = entry.not_nil!

      suite.icon_path.should eq("res://icons/player.svg")
      suite.is_abstract.should be_true
    end

    it "registers export group and category usage flags" do
      entry = Godot::ClassRegistry.find("SpecAnnotationsSuite").not_nil!

      cat = entry.properties.find { |p| p.name == "Profile" }
      cat.should_not be_nil
      cat.not_nil!.usage.should eq(128_u32)

      grp = entry.properties.find { |p| p.name == "Movement" }
      grp.should_not be_nil
      grp.not_nil!.usage.should eq(64_u32)
      grp.not_nil!.hint_string.should eq("move_")

      sub = entry.properties.find { |p| p.name == "Dash" }
      sub.should_not be_nil
      sub.not_nil!.usage.should eq(256_u32)
      sub.not_nil!.hint_string.should eq("dash_")
    end

    it "registers export types with proper hints" do
      entry = Godot::ClassRegistry.find("SpecAnnotationsSuite").not_nil!

      role_p = entry.properties.find { |p| p.name == "role" }.not_nil!
      role_p.hint_string.should contain("Warrior:0,Mage:1,Rogue:5")

      avatar_p = entry.properties.find { |p| p.name == "avatar" }.not_nil!
      avatar_p.hint_string.should eq("*.png")

      dash_p = entry.properties.find { |p| p.name == "dash_enabled" }.not_nil!
      dash_p.type_name.should eq("Bool")

      badge_p = entry.properties.find { |p| p.name == "custom_badge" }.not_nil!
      badge_p.hint.should eq(17_u32)
      badge_p.hint_string.should eq("SpecCustomBadgeResource")
    end

    it "attaches auto-initialization proc to ResourceFormatLoader subclasses" do
      loader_entry = Godot::ClassRegistry.find("SpecCustomLoaderNode").not_nil!
      loader_entry.init_proc.should_not be_nil
    end

    it "registers RPC multiplayer network annotations" do
      entry = Godot::ClassRegistry.find("SpecAnnotationsSuite").not_nil!
      rpc_method = entry.rpc_methods.find { |m| m[:name] == "attack_target" }.not_nil!
      rpc_method[:rpc_mode].should eq(1) # any_peer
      rpc_method[:channel].should eq(1)
      rpc_method[:call_local].should be_true
    end

    it "extracts file, line, and error summary from compiler output" do
      sample_error = <<-ERR
      Showing last frame. Use --error-trace for full trace.

      In src\\main.cr:16:5

       16 | butt_soup
             ^--------
      Error: undefined local variable or method 'butt_soup' for MainNode
      ERR

      file_path = ""
      line_num = -1
      error_summary = ""

      sample_error.each_line do |line|
        line_strip = line.strip
        if m = line_strip.match(/(?:In|Syntax error in)\s+([^:\r\n]+):(\d+)(?::(\d+))?/)
          file_path = m[1]
          line_num = m[2].to_i? || -1
        elsif line_strip.starts_with?("Error:")
          error_summary = line_strip.sub("Error:", "").strip
        end
      end

      file_path.should eq("src\\main.cr")
      line_num.should eq(16)
      error_summary.should eq("undefined local variable or method 'butt_soup' for MainNode")
    end
  end

  describe "Class-Level Scene Instantiation & Hierarchy Ergonomics" do
    it "responds to self.instantiate on Godot::Node and subclasses" do
      Godot::Node.responds_to?(:instantiate).should be_true
      Godot::Marker2D.responds_to?(:instantiate).should be_true
      Godot::Node2D.responds_to?(:instantiate).should be_true
      Godot::CharacterBody3D.responds_to?(:instantiate).should be_true
      SpecDocPlayer.responds_to?(:instantiate).should be_true
    end

    it "responds to self.instantiate? on Godot::Node and subclasses" do
      Godot::Node.responds_to?(:instantiate?).should be_true
      Godot::Marker2D.responds_to?(:instantiate?).should be_true
      Godot::Node2D.responds_to?(:instantiate?).should be_true
      SpecDocPlayer.responds_to?(:instantiate?).should be_true
    end

    it "returns nil safely with instantiate? on non-existent scene paths" do
      res = Godot::Marker2D.instantiate?("res://non_existent_marker_123.tscn")
      res.should be_nil
    end

    it "supports add_child and add_sibling with positional (path, Type) arguments on Node" do
      parent = Godot::Node.new
      parent.responds_to?(:add_child).should be_true
      parent.responds_to?(:add_sibling).should be_true
    end
  end

  describe "ResourceFormatLoaderCrystal & ExportToolButton Hot-Reload Invariants" do
    it "returns ResourceUID::INVALID_ID (-1) for _get_resource_uid to prevent uid://a collisions" do
      Lapis::ResourceFormatLoaderCrystal._godot_has_virtual_method("_get_resource_uid").should be_true
      Lapis::ResourceFormatLoaderCrystal._godot_has_virtual_method("get_resource_uid").should be_true

      loader = Lapis::ResourceFormatLoaderCrystal.new
      loader._get_resource_uid("res://src/main.cr").should eq(-1_i64)

      ret_val = 0_i64
      loader._godot_call_virtual_with_data("_get_resource_uid", Pointer(Void*).null, pointerof(ret_val).as(Void*))
      ret_val.should eq(-1_i64)
    end

    it "marks @[ExportToolButton] properties with PROPERTY_HINT_TOOL_BUTTON (39) and Callable variant type (25)" do
      entry = Godot::ClassRegistry.find("SpecAnnotationsSuite").not_nil!
      btn_prop = entry.properties.find { |p| p.name == "btn_reset" }
      btn_prop.should_not be_nil
      btn_prop.not_nil!.hint.should eq(39_u32)
      btn_prop.not_nil!.variant_type.should eq(25)
      btn_prop.not_nil!.hint_string.should eq("Reset")
    end
  end

  describe "Object/Resource/Node Export Marshalling, Enum Signals, and Export Suffixes" do
    it "marshals nilable and non-nilable Object, Resource, and Node properties in _godot_set_property and _godot_get_property" do
      holder = SpecSuccExportAndSignalNode.new
      holder.config.should be_nil
      holder.yaw_target.should be_nil

      # Verify _godot_get_property returns null pointer when nil
      out_ptr = Pointer(Void).new(0xDEADBEEF_u64)
      holder._godot_get_property("config", pointerof(out_ptr).as(Void*))
      out_ptr.null?.should be_true

      # Create a live badge resource and register it in Bridge's instance map
      fake_badge_ptr = Pointer(Void).new(0x12345678_u64)
      badge = SpecCustomBadgeResource.new(fake_badge_ptr)
      badge.badge_id = 42
      Godot::Bridge.register_alive_instance(fake_badge_ptr, badge)

      begin
        # Set property via _godot_set_property (simulating Godot Inspector / scene loader)
        in_ptr = fake_badge_ptr
        holder._godot_set_property("config", pointerof(in_ptr).as(Void*))
        holder.config.should be(badge)
        holder.config.not_nil!.badge_id.should eq(42)

        # Get property via _godot_get_property
        got_ptr = Pointer(Void).null
        holder._godot_get_property("config", pointerof(got_ptr).as(Void*))
        got_ptr.should eq(fake_badge_ptr)

        # Set unmapped Node3D pointer and verify wrapper instantiation
        raw_node3d_ptr = Pointer(Void).new(0x87654321_u64)
        holder._godot_set_property("yaw_target", pointerof(raw_node3d_ptr).as(Void*))
        holder.yaw_target.should_not be_nil
        holder.yaw_target.not_nil!.pointer.should eq(raw_node3d_ptr)

        # Clear nilable property with null pointer
        null_ptr = Pointer(Void).null
        holder._godot_set_property("config", pointerof(null_ptr).as(Void*))
        holder.config.should be_nil
        holder._godot_set_property("yaw_target", pointerof(null_ptr).as(Void*))
        holder.yaw_target.should be_nil

        # Also test gmodule property marshalling via included mixin
        holder._godot_set_property("mixin_badge", pointerof(in_ptr).as(Void*))
        holder.mixin_badge.should be(badge)
        holder._godot_set_property("mixin_badge", pointerof(null_ptr).as(Void*))
        holder.mixin_badge.should be_nil
      ensure
        Godot::Bridge.unregister_alive_instance(fake_badge_ptr)
      end
    end

    it "registers Enum, Vector2, Vector3, Color, and Object signal argument types in SignalArgInfo" do
      entry = Godot::ClassRegistry.find("SpecSuccExportAndSignalNode").not_nil!

      sig_state = entry.signals.find { |s| s.name == "movement_state_changed" }.not_nil!
      sig_state.args.size.should eq(2)
      sig_state.args[0].name.should eq("old_state")
      sig_state.args[0].variant_type.should eq(2) # INT (Enum)
      sig_state.args[1].name.should eq("new_state")
      sig_state.args[1].variant_type.should eq(2) # INT (Inner Enum)

      sig_rich = entry.signals.find { |s| s.name == "telemetry_recorded" }.not_nil!
      sig_rich.args.size.should eq(4)
      sig_rich.args[0].variant_type.should eq(5)  # Vector2
      sig_rich.args[1].variant_type.should eq(9)  # Vector3
      sig_rich.args[2].variant_type.should eq(20) # Color
      sig_rich.args[3].variant_type.should eq(24) # Object (Node3D)

      mod_sigs = SpecSuccMixinModule._godot_module_signals
      mod_sig = mod_sigs.find { |s| s.name == "mixin_role_changed" }.not_nil!
      mod_sig.args[0].variant_type.should eq(2)
      mod_sig.args[1].variant_type.should eq(24)
    end

    it "boxes and unboxes Enum values in Variant and TypedSignal" do
      v = Godot::Variant.new(SpecCharacterRole::Rogue)
      v.int?.should be_true
      v.as_i64.should eq(5_i64)
      v.as_t(SpecCharacterRole).should eq(SpecCharacterRole::Rogue)

      Godot::Variant.default_for(SpecCharacterRole).should eq(SpecCharacterRole::Warrior)

      holder = SpecSuccExportAndSignalNode.new
      received = nil
      holder.movement_state_changed.connect do |old_role, new_state|
        received = {old_role, new_state}
      end
      holder.movement_state_changed.emit(SpecCharacterRole::Mage, SpecSuccExportAndSignalNode::InnerMoveState::Sprinting)
      received.should eq({SpecCharacterRole::Mage, SpecSuccExportAndSignalNode::InnerMoveState::Sprinting})
    end

    it "supports suffix: on @[Export] and @[ExportRange] in node and gmodule" do
      entry = Godot::ClassRegistry.find("SpecSuccExportAndSignalNode").not_nil!

      vel_prop = entry.properties.find { |p| p.name == "walk_speed" }.not_nil!
      vel_prop.hint.should eq(0_u32)
      vel_prop.hint_string.should eq("suffix:m/s")

      accel_prop = entry.properties.find { |p| p.name == "acceleration" }.not_nil!
      accel_prop.hint.should eq(1_u32)
      accel_prop.hint_string.should eq("0.0,100.0,0.5,suffix:m/s²")

      mult_prop = entry.properties.find { |p| p.name == "sprint_multiplier" }.not_nil!
      mult_prop.hint.should eq(1_u32)
      mult_prop.hint_string.should eq("1.0,3.0,0.05,suffix:×")

      mod_props = SpecSuccMixinModule._godot_module_properties
      mod_fov = mod_props.find { |p| p.name == "mixin_fov" }.not_nil!
      mod_fov.hint.should eq(1_u32)
      mod_fov.hint_string.should eq("40.0,120.0,1.0,suffix:°")
    end

    it "provides EditorPlugin viewport/selection helpers and StandardMaterial3D.unshaded_overlay" do
      Godot::StandardMaterial3D.responds_to?(:unshaded_overlay).should be_true
      ep = Godot::EditorPlugin.new
      ep.responds_to?(:editor_interface?).should be_true
      ep.responds_to?(:editor_viewport_3d).should be_true
      ep.responds_to?(:editor_camera_3d).should be_true
      ep.responds_to?(:editor_viewport_control).should be_true
      ep.responds_to?(:editor_freelook_active?).should be_true
      ep.responds_to?(:over_floating_control?).should be_true
      ep.responds_to?(:clear_editor_selection).should be_true
      ep.responds_to?(:select_editor_node).should be_true
      ep.over_floating_control?([] of Godot::Control?).should be_false
    end

    it "supports define_custom_export with empty hint_string (PROPERTY_HINT_NONE), export_config_hash, tool_rebuild, and 1-arg/2-arg call dispatch" do
      entry = Godot::ClassRegistry.find("SpecProceduralRebuildNode").not_nil!
      free_tag_prop = entry.properties.find { |p| p.name == "free_tag" }.not_nil!
      free_tag_prop.hint.should eq(0_u32)
      free_tag_prop.hint_string.should eq("")

      enum_tag_prop = entry.properties.find { |p| p.name == "preset_tag" }.not_nil!
      enum_tag_prop.hint.should eq(2_u32)
      enum_tag_prop.hint_string.should eq("stone,metal")

      n = SpecProceduralRebuildNode.new
      h1 = n.export_config_hash
      n.span_width = 8.5_f32
      h2 = n.export_config_hash
      h2.should_not eq(h1)

      # Verify tool_rebuild debounce lifecycle
      n._ready
      n.rebuild_count.should eq(1)
      n._process(0.05)
      n.rebuild_count.should eq(1)
      n.span_width = 12.0_f32
      n._process(0.02) # starts debounce timer (0.05s)
      n.rebuild_count.should eq(1)
      n._process(0.03)
      n.rebuild_count.should eq(1)
      n._process(0.04) # exceeds 0.05s debounce -> triggers rebuild!
      n.rebuild_count.should eq(2)

      # Verify 0-arg, 1-arg, and 2-arg custom method discovery and call dispatch
      n.has_method("_func_godot_build_complete").should be_true
      n.has_method("apply_damage").should be_true
      n.has_method("combine_coords").should be_true
      n.has_method("non_existent_method_xyz").should be_false

      n.call("_func_godot_build_complete")
      n.build_completed.should be_true

      n.call("apply_damage", 25_i32)
      n.last_damage.should eq(25_i32)

      n.call("combine_coords", 3_i32, 7_i32)
      n.last_damage.should eq(10_i32)

      props = Godot::Dictionary.new
      props["damage"] = 42_i32
      v_dict = Godot::Variant.new(props)
      v_dict.as_dict["damage"].as_i32.should eq(42_i32)
      n.has_method("_func_godot_apply_properties").should be_true
      n.call("_func_godot_apply_properties", props)
      n.last_damage.should eq(42_i32)
    end

    it "supports out-of-tree Node3D#to_global, to_local, global_rotation, PhysicsBody3D#test_move, and Lapis::Test float/vector assertions" do
      n3 = Godot::Node3D.new
      n3.to_global(Vector3.new(1.0_f32, 2.0_f32, 3.0_f32)).should eq(Vector3.new(1.0_f32, 2.0_f32, 3.0_f32))
      n3.to_local(Vector3.new(1.0_f32, 2.0_f32, 3.0_f32)).should eq(Vector3.new(1.0_f32, 2.0_f32, 3.0_f32))
      n3.global_rotation.should eq(Vector3::ZERO)
      n3.global_rotation_degrees.should eq(Vector3::ZERO)

      cb = Godot::CharacterBody3D.new
      cb.test_move(Transform3D.new, Vector3.new(0.0_f32, -1.0_f32, 0.0_f32)).should be_false

      Godot::Engine.responds_to?(:singleton).should be_true
      Godot::RenderingServer.responds_to?(:singleton).should be_true

      Lapis::Test.assert_in_delta(1.0001_f32, 1.0_f32)
      Lapis::Test.assert_close(2.0002_f32, 2.0_f32)
      Lapis::Test.assert_approx(3.0003_f32, 3.0_f32)
      Lapis::Test.assert_vec_approx(Vector3.new(1.0_f32, 2.0_f32, 3.0_f32), Vector3.new(1.0001_f32, 2.0001_f32, 3.0001_f32))
      Lapis::Test.assert_vec_approx(Color.new(0.5_f32, 0.5_f32, 0.5_f32, 1.0_f32), Color.new(0.5001_f32, 0.5_f32, 0.5_f32, 1.0_f32))
    end

    it "dispatches Mesh/ArrayMesh#surface_set_material and EditorNode3DGizmo#add_mesh overloads without subclass self-recursion" do
      arr_mesh = Godot::ArrayMesh.new
      mat = Godot::StandardMaterial3D.new

      arr_mesh.surface_set_material(0, mat)
      arr_mesh.surface_set_material(0, nil)
      arr_mesh.surface_set_material(0_i64, mat)
      arr_mesh.surface_set_material(0_i64, nil)
      arr_mesh.surface_get_material(0).pointer.null?.should be_true
      arr_mesh.surface_get_material(0_i64).pointer.null?.should be_true

      gizmo = Godot::EditorNode3DGizmo.new
      gizmo.add_mesh(arr_mesh)
      gizmo.add_mesh(arr_mesh, mat)
      gizmo.add_mesh(arr_mesh, mat, Transform3D.identity)
      gizmo.add_mesh(arr_mesh, mat, Transform3D.identity, nil)
      gizmo.add_mesh(arr_mesh, nil, Transform3D.identity, nil)
    end
  end
end

define_custom_export :spec_free_string_export, "", "default_tag"
define_custom_export :spec_preset_enum_export, "stone,metal", "stone"

@[Tool]
node SpecProceduralRebuildNode < Node3D do
  tool_rebuild(debounce: 0.05_f32)

  @[Export(range: 1.0_f32..50.0_f32, aliases: ["width", "size_x"])]
  property span_width : Float32 = 4.0_f32

  spec_free_string_export free_tag = "alpha"
  spec_preset_enum_export preset_tag = "stone"

  property rebuild_count : Int32 = 0
  property build_completed : Bool = false
  property last_damage : Int32 = 0

  def rebuild_geometry : Void
    @rebuild_count += 1
  end

  def _func_godot_build_complete : Void
    @build_completed = true
  end

  def _func_godot_apply_properties(props : Godot::Dictionary) : Void
    if props.has_key?("damage")
      @last_damage = props["damage"].as_i32
    end
  end

  def apply_damage(amount : Int32) : Void
    @last_damage = amount
  end

  def combine_coords(x : Int32, y : Int32) : Void
    @last_damage = x + y
  end
end

gmodule SpecSuccMixinModule do
  @[Export]
  property mixin_badge : SpecCustomBadgeResource? = nil

  @[ExportRange(40.0_f32, 120.0_f32, 1.0_f32, suffix: "°")]
  property mixin_fov : Float32 = 75.0_f32

  signal mixin_role_changed(role : SpecCharacterRole, badge : SpecCustomBadgeResource)
end

node SpecSuccExportAndSignalNode < Node3D do
  include SpecSuccMixinModule

  enum InnerMoveState
    Idle      = 0
    Walking   = 1
    Sprinting = 2
  end

  @[Export]
  property config : SpecCustomBadgeResource? = nil

  @[Export]
  property yaw_target : Godot::Node3D? = nil

  @[Export(suffix: "m/s")]
  property walk_speed : Float32 = 5.0_f32

  @[Export(range: 0.0_f32..100.0_f32, step: 0.5_f32, suffix: "m/s²")]
  property acceleration : Float32 = 12.0_f32

  @[ExportRange(1.0_f32, 3.0_f32, 0.05_f32, suffix: "×")]
  property sprint_multiplier : Float32 = 1.5_f32

  signal movement_state_changed(old_state : SpecCharacterRole, new_state : InnerMoveState)
  signal telemetry_recorded(uv : Vector2, pos : Vector3, tint : Color, target : Godot::Node3D)
end

gmodule SpecAlchemyTagMixin do
  property alchemy_tags : Array(String) = [] of String

  godot_initialize do
    @alchemy_tags << "alchemical" if @alchemy_tags.empty?
  end
end

resource SpecItemDef < Godot::Resource do
  @[Export]
  property is_potion : Bool = false

  @[Export]
  property flask_id : String = ""

  @[Export]
  property stack_limit : Int32 = 1

  godot_initialize do
    @stack_limit = 16
  end
end

resource SpecIngredientDef < SpecItemDef do
  include SpecAlchemyTagMixin

  @[Export]
  property reagent_grade : Int32 = 1

  godot_initialize do
    @reagent_grade = 2
  end
end

resource SpecPotionDef < SpecIngredientDef do
  getter brew_meta : Hash(String, Int32)
  getter init_saw_pointer : Bool = false

  godot_initialize do # inline comment to test doc-harvester depth handling
    @is_potion = true
    @flask_id = "test_tube" if @flask_id.empty?
    @brew_meta = {"tier" => 1}
    @init_saw_pointer = !@pointer.null?
  end

  godot_initialize(@flask_id : String, tier : Int32 = 3) do
    @brew_meta["tier"] = tier
  end

  # Method with doc comment after godot_initialize block
  def potion? : Bool
    true
  end
end

# Reopen SpecPotionDef to verify previous_def chaining across reopened classes
resource SpecPotionDef do
  godot_initialize do
    @brew_meta["reopened"] = 1
  end
end

resource SpecAllDefaultedInitRes < Godot::Resource do
  getter potency : Int32 = 0
  property label : String

  godot_initialize(potency : Int32 = 25, @label : String = "minor") do
    @potency = potency
  end
end

resource SpecChildOfAllDefaultedRes < SpecAllDefaultedInitRes do
  getter amplified : Bool = false

  godot_initialize do
    @amplified = true
  end
end

resource SpecLegacyInitParent < Godot::Resource do
  property legacy_count : Int32 = 0

  def initialize(pointer : Void* = Pointer(Void).null)
    super(pointer)
    @legacy_count = 7
  end
end

resource SpecModernInitChild < SpecLegacyInitParent do
  property child_ready : Bool = false

  godot_initialize do
    @child_ready = (@legacy_count == 7)
  end
end

describe "godot_initialize DSL macro" do
  it "chains parent, gmodule mixin, reopened blocks, and non-nilable ivars without Void* boilerplate" do
    p0 = SpecPotionDef.new
    p0.potion?.should be_true
    p0.is_potion.should be_true
    p0.flask_id.should eq("test_tube")
    p0.stack_limit.should eq(16)
    p0.reagent_grade.should eq(2)
    p0.alchemy_tags.should eq(["alchemical"])
    p0.brew_meta.should eq({"tier" => 1, "reopened" => 1})
    p0.init_saw_pointer.should be_false

    fake_ptr = Pointer(Void).new(0xABCD1234_u64)
    p_ptr = SpecPotionDef.new(fake_ptr)
    p_ptr.pointer.should eq(fake_ptr)
    p_ptr.is_potion.should be_true
    p_ptr.flask_id.should eq("test_tube")
    p_ptr.init_saw_pointer.should be_true

    entry = Godot::ClassRegistry.find("SpecPotionDef").not_nil!
    created = entry.create_proc.call(fake_ptr).as(SpecPotionDef)
    created.pointer.should eq(fake_ptr)
    created.init_saw_pointer.should be_true
    created.flask_id.should eq("test_tube")
  end

  it "supports parameterized and all-defaulted godot_initialize overloads without shadowing Void* construction" do
    custom = SpecPotionDef.new("erlenmeyer", 5)
    custom.is_potion.should be_true
    custom.flask_id.should eq("erlenmeyer")
    custom.stack_limit.should eq(16)
    custom.brew_meta["tier"].should eq(5)

    d0 = SpecAllDefaultedInitRes.new
    d0.potency.should eq(25)
    d0.label.should eq("minor")

    d1 = SpecAllDefaultedInitRes.new(80, "grand")
    d1.potency.should eq(80)
    d1.label.should eq("grand")

    dp = SpecAllDefaultedInitRes.new(Pointer(Void).new(0x5555_u64))
    dp.pointer.address.should eq(0x5555_u64)
    dp.potency.should eq(25)
    dp.label.should eq("minor")

    dc = SpecChildOfAllDefaultedRes.new(Pointer(Void).new(0x6666_u64))
    dc.pointer.address.should eq(0x6666_u64)
    dc.potency.should eq(25)
    dc.label.should eq("minor")
    dc.amplified.should be_true
  end

  it "interoperates seamlessly with legacy def initialize(pointer : Void* = Pointer(Void).null) classes and editor keywords" do
    mixed = SpecModernInitChild.new(Pointer(Void).new(0x7777_u64))
    mixed.pointer.address.should eq(0x7777_u64)
    mixed.legacy_count.should eq(7)
    mixed.child_ready.should be_true

    Lapis::CrystalHighlighter::KEYWORDS_DEF.includes?("godot_initialize").should be_true
    lang = Lapis::CrystalLanguage.new
    lang.get_reserved_words.includes?("godot_initialize").should be_true
    completions = lang.complete_code("  godot_init", "res://src/potion.cr", 1, 12)
    completions.any? { |c| c.insert_text.includes?("godot_initialize") }.should be_true
  end
end

abstract class SpecAbstractReagent < Godot::Resource
  property potency : Int32 = 1
end

resource SpecHerbReagent < SpecAbstractReagent do
  godot_initialize do
    @potency = 10
  end
end

resource SpecMineralReagent < SpecAbstractReagent do
  godot_initialize do
    @potency = 25
  end
end

node SpecAlchemyCatalog < Godot::Node do
  def build_starter_defs(flags : Array(Bool)) : Array(SpecIngredientDef)
    flags.map do |is_pot|
      create(is_pot ? SpecPotionDef : SpecIngredientDef)
    end
  end
end

describe "Context-aware Godot::Object instantiation & backing predicates" do
  it "reports engine_ready?, engine_backed?, detached?, and headless? accurately in headless specs" do
    Godot.engine_ready?.should be_false
    Godot::Bridge.ready?.should be_false

    catalog = SpecAlchemyCatalog.new
    catalog.engine_backed?.should be_false
    catalog.detached?.should be_true
    catalog.headless?.should be_true

    # Even with a synthetic non-null pointer, engine_backed? stays false when Bridge is not ready
    fake_ptr_obj = SpecPotionDef.new(Pointer(Void).new(0xBEEF_u64))
    fake_ptr_obj.engine_backed?.should be_false
    fake_ptr_obj.detached?.should be_true
  end

  it "dispatches create(Type), instantiate(Type), and Type.create(for: owner) polymorphically across runtime class unions and abstract bases" do
    catalog = SpecAlchemyCatalog.new
    defs = catalog.build_starter_defs([true, false, true])
    defs.size.should eq(3)

    defs[0].should be_a(SpecPotionDef)
    defs[0].is_potion.should be_true
    defs[0].flask_id.should eq("test_tube")
    defs[0].detached?.should be_true

    defs[1].class.should eq(SpecIngredientDef)
    defs[1].is_potion.should be_false
    defs[1].reagent_grade.should eq(2)
    defs[1].detached?.should be_true

    configured = catalog.instantiate([true].first ? SpecPotionDef : SpecIngredientDef) do |r|
      r.flask_id = "alembic"
    end
    configured.should be_a(SpecPotionDef)
    configured.flask_id.should eq("alembic")

    via_class_for = ([true].first ? SpecPotionDef : SpecIngredientDef).create(for: catalog) do |r|
      r.flask_id = "retort"
    end
    via_class_for.should be_a(SpecPotionDef)
    via_class_for.flask_id.should eq("retort")

    via_godot_for = Godot.create([false].first ? SpecPotionDef : SpecIngredientDef, for: catalog)
    via_godot_for.class.should eq(SpecIngredientDef)
    via_godot_for.is_potion.should be_false

    registry = [SpecHerbReagent, SpecMineralReagent]
    reagents = registry.map { |klass| catalog.create(klass) }
    reagents[0].should be_a(SpecHerbReagent)
    reagents[0].potency.should eq(10)
    reagents[1].should be_a(SpecMineralReagent)
    reagents[1].potency.should eq(25)
  end
end



