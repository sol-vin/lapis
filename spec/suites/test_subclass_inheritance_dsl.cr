# =============================================================================
# LibGodot Test Suite: Subclass Property & Signal Inheritance Deduplication
# =============================================================================
# Verifies that multi-level inheritance hierarchies (Grandparent -> Parent -> Child)
# properly partition exported properties and signals across ClassDB without
# colliding or duplicating members, while preserving polymorphic property dispatch,
# signals, lifecycle callbacks, and zero-leak memory invariants.

include Lapis::Test

node SuiteGrandparentEntity < Godot::Node2D do
  @[Export]
  property entity_id : Int32 = 10

  @[Export]
  property speed : Float32 = 5.0_f32

  signal entity_spawned(id : Int32)

  getter gp_ready_called : Bool = false

  def _ready : Void
    @gp_ready_called = true
  end
end

node SuiteParentEntity < SuiteGrandparentEntity do
  @[Export]
  property faction : String = "cyber"

  @[Export]
  property shields : Int32 = 50

  signal faction_changed(new_faction : String)

  getter parent_ready_called : Bool = false

  def _ready : Void
    super
    @parent_ready_called = true
  end
end

node SuiteChildEntity < SuiteParentEntity do
  @[Export]
  property combat_rating : Float32 = 98.7_f32

  @[Export]
  property stealth_mode : Bool = true

  signal combat_engaged

  getter child_ready_called : Bool = false

  def _ready : Void
    super
    @child_ready_called = true
  end
end

resource SuiteIngredientDef < Godot::Resource do
  @[Export]
  property is_potion : Bool = false

  @[Export]
  property flask_id : String = ""

  @[Export]
  property base_tier : Int32 = 0

  godot_initialize do
    @base_tier = 1
  end
end

resource SuitePotionDef < SuiteIngredientDef do
  getter was_alive_during_init : Bool = false

  godot_initialize do
    @is_potion = true
    @flask_id = "test_tube" if @flask_id.empty?
    @was_alive_during_init = self.alive?
  end

  def potion? : Bool
    true
  end
end

resource SuiteElixirDef < SuitePotionDef do
  @[Export]
  property potency_bonus : Int32 = 0

  godot_initialize do
    @flask_id = "crystal_ampoule"
    @potency_bonus = 50
  end
end

test_suite "SubclassInheritance" do
  test "Pillar 1: ClassRegistry partitions properties and signals without ancestor collisions" do
    gp = Godot::ClassRegistry.find("SuiteGrandparentEntity")
    assert_not_nil gp, "SuiteGrandparentEntity must exist in ClassRegistry"
    gp_props = gp.not_nil!.properties.map(&.name)
    assert_true gp_props.includes?("entity_id")
    assert_true gp_props.includes?("speed")
    assert_eq gp_props.size, 2

    parent = Godot::ClassRegistry.find("SuiteParentEntity")
    assert_not_nil parent, "SuiteParentEntity must exist in ClassRegistry"
    parent_props = parent.not_nil!.properties.map(&.name)
    assert_true parent_props.includes?("faction")
    assert_true parent_props.includes?("shields")
    assert_false parent_props.includes?("entity_id"), "Parent must not duplicate entity_id from Grandparent"
    assert_false parent_props.includes?("speed"), "Parent must not duplicate speed from Grandparent"
    assert_eq parent_props.size, 2

    child = Godot::ClassRegistry.find("SuiteChildEntity")
    assert_not_nil child, "SuiteChildEntity must exist in ClassRegistry"
    child_props = child.not_nil!.properties.map(&.name)
    assert_true child_props.includes?("combat_rating")
    assert_true child_props.includes?("stealth_mode")
    assert_false child_props.includes?("entity_id"), "Child must not duplicate entity_id"
    assert_false child_props.includes?("speed"), "Child must not duplicate speed"
    assert_false child_props.includes?("faction"), "Child must not duplicate faction"
    assert_false child_props.includes?("shields"), "Child must not duplicate shields"
    assert_eq child_props.size, 2

    # Verify signals are cleanly partitioned
    assert_eq gp.not_nil!.signals.map(&.name), ["entity_spawned"]
    assert_eq parent.not_nil!.signals.map(&.name), ["faction_changed"]
    assert_eq child.not_nil!.signals.map(&.name), ["combat_engaged"]
  end

  test "Pillar 2: Native Godot creation, direct mutation, and dynamic Variant reflection" do
    node = Godot.create(SuiteChildEntity)
    assert_true node.alive?, "SuiteChildEntity must be alive in ObjectDB"

    # Default values across all 3 tiers
    assert_eq node.entity_id, 10
    assert_in_delta node.speed, 5.0_f32, 0.001_f32
    assert_eq node.faction, "cyber"
    assert_eq node.shields, 50
    assert_in_delta node.combat_rating, 98.7_f32, 0.001_f32
    assert_true node.stealth_mode

    # Direct mutation
    node.entity_id = 99
    node.speed = 12.5_f32
    node.faction = "sol"
    node.shields = 120
    node.combat_rating = 210.0_f32
    node.stealth_mode = false

    assert_eq node.entity_id, 99
    assert_in_delta node.speed, 12.5_f32, 0.001_f32
    assert_eq node.faction, "sol"
    assert_eq node.shields, 120
    assert_in_delta node.combat_rating, 210.0_f32, 0.001_f32
    assert_false node.stealth_mode

    # Dynamic Variant reflection via get/set across all 3 tiers
    node.call("set", "entity_id", 333_i64)
    node.call("set", "faction", "vanguard")
    node.call("set", "combat_rating", 350.5_f64)
    node.call("set", "stealth_mode", true)

    assert_eq node.entity_id, 333
    assert_eq node.faction, "vanguard"
    assert_in_delta node.combat_rating, 350.5_f32, 0.001_f32
    assert_true node.stealth_mode

    v_id = node.call_i64("get", "entity_id")
    assert_eq v_id, 333_i64

    v_fac = node.call_str("get", "faction")
    assert_eq v_fac, "vanguard"

    v_atk = node.call_f64("get", "combat_rating")
    assert_in_delta v_atk, 350.5_f64, 0.001_f64

    v_stealth = node.call_bool("get", "stealth_mode")
    assert_true v_stealth

    node.destroy
    assert_true node.destroyed?
  end

  test "Pillar 3: Polymorphic multi-tier signal connections and emission" do
    node = Godot.create(SuiteChildEntity)

    spawned_id = 0
    received_faction = ""
    combat_fired = false

    node.entity_spawned.connect do |id|
      spawned_id = id
    end

    node.faction_changed.connect do |f|
      received_faction = f
    end

    node.combat_engaged.connect do
      combat_fired = true
    end

    node.entity_spawned.emit(888)
    node.faction_changed.emit("nebula")
    node.combat_engaged.emit

    assert_eq spawned_id, 888
    assert_eq received_faction, "nebula"
    assert_true combat_fired

    node.destroy
  end

  test "Pillar 4: SceneTree mounting and hierarchical lifecycle execution" do
    root = Godot.create(Godot::Node2D)
    child = Godot.create(SuiteChildEntity)

    assert_false child.gp_ready_called
    assert_false child.parent_ready_called
    assert_false child.child_ready_called

    root.add_child(child)

    # In engine, ready is dispatched when entered tree
    child._ready

    assert_true child.gp_ready_called, "Grandparent _ready must execute"
    assert_true child.parent_ready_called, "Parent _ready must execute via super"
    assert_true child.child_ready_called, "Child _ready must execute"

    root.remove_child(child)
    child.destroy
    root.destroy
  end

  test "Pillar 5: Quantitative zero-leak verification under cyclic subclass instantiation" do
    assert_no_leak do
      nodes = Array(SuiteChildEntity).new(25)
      25.times do
        n = Godot.create(SuiteChildEntity)
        n.entity_id = 7
        n.faction = "temp"
        nodes << n
      end
      nodes.each(&.destroy)
      nodes.clear
    end
  end

  test "Pillar 6: Resource multi-tier godot_initialize chaining, live ObjectDB pointer, .tres persistence, and zero leaks" do
    potion = Godot.create(SuitePotionDef)
    assert_true potion.alive?, "SuitePotionDef must be alive in ObjectDB"
    assert_true potion.was_alive_during_init, "godot_initialize must run with live @pointer and ObjectDB instance_id"
    assert_true potion.potion?
    assert_true potion.is_potion, "SuitePotionDef godot_initialize must set @is_potion = true"
    assert_eq potion.flask_id, "test_tube", "SuitePotionDef godot_initialize must default @flask_id"
    assert_eq potion.base_tier, 1, "Parent SuiteIngredientDef godot_initialize must run before child"

    elixir = Godot.create(SuiteElixirDef)
    assert_true elixir.alive?
    assert_true elixir.was_alive_during_init
    assert_true elixir.is_potion
    assert_eq elixir.base_tier, 1
    assert_eq elixir.flask_id, "crystal_ampoule"
    assert_eq elixir.potency_bonus, 50

    # Verify polymorphic downcasting via as_a? preserves live state
    as_base : Godot::Resource = elixir
    downcast = as_base.as_a(SuitePotionDef)
    assert_true downcast.is_potion
    assert_eq downcast.flask_id, "crystal_ampoule"

    # Verify ResourceSaver / ResourceLoader round-trip preserves customized fields alongside godot_initialize defaults
    save_path = "user://test_suite_potion_def.tres"
    potion.flask_id = "erlenmeyer"
    save_err = Godot.resource_saver.save(potion, save_path)
    assert_eq save_err.to_i64, 0_i64, "ResourceSaver.save must succeed for custom resource with godot_initialize"

    loaded_raw = Godot.load(save_path, cache_mode: 0_i64) # CACHE_MODE_IGNORE to force fresh C++ create_proc instantiation
    loaded_potion = loaded_raw.as_a(SuitePotionDef)
    assert_true loaded_potion.alive?
    assert_true loaded_potion.was_alive_during_init, "C++ ResourceLoader create_proc must pass live godot_ptr into godot_initialize"
    assert_true loaded_potion.is_potion
    assert_eq loaded_potion.flask_id, "erlenmeyer"
    assert_eq loaded_potion.base_tier, 1

    loaded_potion.take_over_path("")
    loaded_potion.destroy
    potion.take_over_path("")
    potion.destroy
    elixir.destroy

    assert_no_leak do
      potions = Array(SuitePotionDef).new(25)
      25.times do
        tmp_p = Godot.create(SuitePotionDef)
        assert_true tmp_p.is_potion
        assert_eq tmp_p.flask_id, "test_tube"
        potions << tmp_p
      end
      potions.each(&.destroy)
      potions.clear
    end
  end

  test "Pillar 7: Context-aware create(Type), Type.create(for: owner), polymorphic metaclass dispatch, and detached zero-leak spawning" do
    assert_true Godot.engine_ready?, "Godot.engine_ready? must be true in live runtime"

    live_owner = Godot.create(SuiteChildEntity)
    assert_true live_owner.engine_backed?, "Engine-created node must report engine_backed? == true"
    assert_false live_owner.detached?

    # Polymorphic runtime metaclass union on engine-backed receiver
    live_pot = live_owner.create([true].first ? SuitePotionDef : SuiteIngredientDef)
    assert_true live_pot.is_a?(SuitePotionDef), "Polymorphic create(...) must construct concrete SuitePotionDef"
    assert_true live_pot.engine_backed?, "Child resource created from engine-backed owner must be engine-backed"
    assert_true live_pot.alive?
    assert_true live_pot.is_potion
    assert_eq live_pot.flask_id, "test_tube"

    live_ing = ([false].first ? SuitePotionDef : SuiteIngredientDef).create(for: live_owner) do |r|
      r.flask_id = "beaker"
    end
    assert_false live_ing.is_a?(SuitePotionDef)
    assert_true live_ing.engine_backed?
    assert_false live_ing.is_potion
    assert_eq live_ing.flask_id, "beaker"

    live_elixir = Godot.create([true].first ? SuiteElixirDef : SuiteIngredientDef)
    assert_true live_elixir.is_a?(SuiteElixirDef), "Godot.create must dispatch polymorphically on virtual metaclasses"
    assert_true live_elixir.engine_backed?
    assert_eq live_elixir.flask_id, "crystal_ampoule"

    live_pot.destroy
    live_ing.destroy
    live_elixir.destroy
    live_owner.destroy

    # Detached pure-Crystal owner inside live Godot runtime must allocate 0 C++ ObjectDB objects (no .destroy needed!)
    assert_no_leak do
      25.times do |i|
        detached_owner = SuiteChildEntity.new
        assert_true detached_owner.detached?, "SuiteChildEntity.new must report detached? == true"
        assert_false detached_owner.engine_backed?

        is_pot = i.even?
        def_res = detached_owner.create(is_pot ? SuitePotionDef : SuiteIngredientDef)
        assert_true def_res.detached?, "Detached owner.create(...) must produce detached resource with 0 ObjectDB allocations"
        assert_eq def_res.is_potion, is_pot
        if is_pot
          assert_true def_res.is_a?(SuitePotionDef)
          assert_eq def_res.flask_id, "test_tube"
        end

        via_for = (is_pot ? SuitePotionDef : SuiteIngredientDef).create(for: detached_owner)
        assert_true via_for.detached?

        spawned_child = detached_owner.add_child(SuiteChildEntity) do |c|
          c.faction = "detached_squad"
        end
        assert_true spawned_child.detached?, "Detached parent.add_child(Type) must not allocate orphaned C++ ObjectDB nodes"
        assert_eq detached_owner.child_count, 1
        assert_eq spawned_child.faction, "detached_squad"
      end
    end
  end
end
