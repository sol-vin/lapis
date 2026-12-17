# =============================================================================
# LibGodot Test Suite: Advanced Dead-Pointer Safety & Automatic Armor
# =============================================================================

include Lapis::Test

node DeadArmorHolderProbe < Godot::Node do
  property tracked_sprite : Godot::Sprite2D? = nil
  getter tracked_mat : Godot::ShaderMaterial? = nil

  def cache_material(m : Godot::ShaderMaterial?) : Void
    @tracked_mat = m
  end
end

node DeadArmorAutoRecvListener < Godot::Node do
  property hits : Int32 = 0

  def subscribe_via_on(emitter : SignalSafetyEmitterNode) : Void
    on emitter.ping do |_seq|
      @hits += 1
    end
  end

  def on_ping_proc(_seq : Int32) : Void
    @hits += 10
  end
end

test_suite "DeadPointerSafety" do
  test "Multi-wrapper aliasing detects remote destruction, absorbs by default, and raises in strict policy" do
    node_native = Godot.create(Godot::Node2D)
    node_id = node_native.instance_id
    assert_true node_native.alive?

    # Create a second wrapper referencing the exact same native object
    wrapper2 = Godot::Node2D.new(node_native.pointer)
    assert_eq wrapper2.instance_id, node_id
    assert_true wrapper2.alive?

    # Destroy via first wrapper
    node_native.destroy
    assert_true node_native.destroyed?

    # Second wrapper must defensively detect that the underlying native object is gone and scrub @pointer
    assert_false wrapper2.alive?
    assert_true wrapper2.destroyed?
    assert_true wrapper2.pointer.null?

    # Default Policy::Absorb: both ptrcall and dynamic call safely return default values without crashing or raising
    before_absorbed = Godot::DeadPointerArmor.absorbed_count
    assert_eq wrapper2.get_position, Godot::Vector2.zero
    wrapper2.set_position(Godot::Vector2.new(99.0_f32, 99.0_f32))
    assert_eq wrapper2.call_str("get_name"), ""
    assert_true Godot::DeadPointerArmor.absorbed_count > before_absorbed

    # Explicit check_alive! always raises DisposedObjectError even under Policy::Absorb
    caught_explicit = false
    begin
      wrapper2.check_alive!
    rescue ex : Godot::DisposedObjectError
      caught_explicit = true
      assert_eq ex.instance_id, node_id
    end
    assert_true caught_explicit, "check_alive! must always raise DisposedObjectError"

    # Strict Policy::Raise raises DisposedObjectError on both ptrcall and dynamic call
    caught_ptrcall = false
    Godot::DeadPointerArmor.with_policy(:raise) do
      begin
        wrapper2.get_position
      rescue ex : Godot::DisposedObjectError
        caught_ptrcall = true
        assert_eq ex.instance_id, node_id
      end
    end
    assert_true caught_ptrcall, "ptrcall on dead wrapper must raise DisposedObjectError under Policy::Raise"

    caught_call = false
    Godot::DeadPointerArmor.with_policy(:raise) do
      begin
        wrapper2.call("get_name")
      rescue ex : Godot::DisposedObjectError
        caught_call = true
        assert_eq ex.instance_id, node_id
      end
    end
    assert_true caught_call, "Dynamic call on dead wrapper must raise DisposedObjectError under Policy::Raise"
  end

  test "Built-in C++ child nodes freed via parent destruction are scrubbed on first ptrcall without segfault" do
    parent = Godot.create(Godot::Node2D)
    child1 = Godot.create(Godot::Node2D)
    child2 = Godot.create(Godot::Sprite2D)
    grandchild = Godot.create(Godot::Label)

    parent.add_child(child1)
    child1.add_child(grandchild)
    parent.add_child(child2)

    child1_id = child1.instance_id
    child2_id = child2.instance_id
    grandchild_id = grandchild.instance_id

    # Note: child2 and grandchild are built-in C++ nodes whose @pointer is still non-null right when parent is destroyed!
    parent.destroy

    assert_false Godot::Object.is_instance_id_valid(child1_id)
    assert_false Godot::Object.is_instance_id_valid(child2_id)
    assert_false Godot::Object.is_instance_id_valid(grandchild_id)

    # First ptrcall directly on un-scrubbed child2 & grandchild must safely detect invalid ObjectID in C++,
    # scrub @pointer to null, mark @destroyed = true, and return default values with zero crash!
    child2.set_modulate(Godot::Color::RED)
    assert_true child2.pointer.null?, "ptrcall_checked must scrub dangling @pointer to null"
    assert_true child2.destroyed?
    assert_false child2.is_inside_tree

    grandchild.set_text("should be absorbed")
    assert_true grandchild.pointer.null?
    assert_eq grandchild.get_text, ""

    # Passing a dead node as an Object argument into a live parent must also silently no-op
    live_parent = Godot.create(Godot::Node2D)
    live_parent.add_child(child1)
    assert_eq live_parent.get_child_count, 0_i64
    live_parent.destroy

    # Strict policy raises DisposedObjectError on child1
    caught = false
    Godot::DeadPointerArmor.with_policy(:raise) do
      begin
        child1.call("get_child_count")
      rescue ex : Godot::DisposedObjectError
        caught = true
      end
    end
    assert_true caught, "Child method dispatch must raise DisposedObjectError under Policy::Raise"
  end

  test "Nil-returning ? engine getters and 4-state godot_as? downcasting handle null and freed objects cleanly" do
    spr = Godot.create(Godot::Sprite2D)

    # Unset material/texture/parent/tree
    assert_nil spr.material?
    assert_nil spr.get_material?
    assert_nil spr.texture?
    assert_nil spr.parent?
    assert_nil spr.tree?
    assert_true spr.get_material._null_engine_return?
    assert_nil spr.get_material.godot_as?(Godot::ShaderMaterial)

    # Assign a real ShaderMaterial and verify ? getter + downcast
    mat = Godot.create(Godot::ShaderMaterial)
    spr.material = mat
    resolved_mat = spr.material?.try(&.godot_as?(Godot::ShaderMaterial))
    assert_not_nil resolved_mat

    # Clear material and verify nil again
    spr.material = nil
    assert_nil spr.material?
    assert_nil spr.get_material.godot_as?(Godot::ShaderMaterial)

    spr.destroy
    mat.destroy
    assert_nil spr.material?
  end

  test "Auto-nullifying nilable Object properties and LiveRegistry / LiveCache in engine runtime" do
    holder = Godot.create(DeadArmorHolderProbe)
    spr = Godot.create(Godot::Sprite2D)
    mat = Godot.create(Godot::ShaderMaterial)

    holder.tracked_sprite = spr
    holder.cache_material(mat)
    assert_not_nil holder.tracked_sprite
    assert_not_nil holder.tracked_mat

    reg = Godot::LiveRegistry(Godot::Sprite2D).new
    reg.register(spr)
    assert_eq reg.size, 1

    # Free spr externally; both property read and LiveRegistry must auto-evict it to nil / empty!
    spr.destroy
    assert_nil holder.tracked_sprite
    assert_eq reg.size, 0

    mat.destroy
    holder.destroy
  end

  test "Dynamic call variants absorb safely by default and raise DisposedObjectError under Policy::Raise" do
    sprite = Godot.create(Godot::Sprite2D)
    sprite.destroy
    assert_false sprite.alive?

    # Default Policy::Absorb returns safe defaults
    assert_true sprite.call("is_visible").is_nil?
    assert_false sprite.call_bool("is_visible")
    assert_eq sprite.call_str("get_name"), ""
    assert_eq sprite.call_i64("get_index"), 0_i64
    assert_eq sprite.call_f64("get_rotation"), 0.0
    sprite.set_meta("dead_key", 42)
    assert_false sprite.has_meta("dead_key")

    # Policy::Raise raises DisposedObjectError across all dynamic call variants
    disposed_count = 0
    Godot::DeadPointerArmor.with_policy(:raise) do
      begin
        sprite.call("is_visible")
      rescue Godot::DisposedObjectError
        disposed_count += 1
      end
      begin
        sprite.call_bool("is_visible")
      rescue Godot::DisposedObjectError
        disposed_count += 1
      end
      begin
        sprite.call_str("get_name")
      rescue Godot::DisposedObjectError
        disposed_count += 1
      end
      begin
        sprite.call_i64("get_index")
      rescue Godot::DisposedObjectError
        disposed_count += 1
      end
    end
    assert_eq disposed_count, 4, "All dynamic call variants must raise DisposedObjectError under Policy::Raise"
  end

  test "Collections of node references safely filter out disposed entities via prune_dead! and select_alive" do
    entities = [] of Godot::Node2D
    3.times do |i|
      n = Godot.create(Godot::Node2D)
      n.call("set_name", "Entity_#{i}")
      entities << n
    end

    assert_eq entities.size, 3
    entities[1].destroy

    active = entities.select_alive
    assert_eq active.size, 2
    assert_eq active[0].call_str("get_name"), "Entity_0"
    assert_eq active[1].call_str("get_name"), "Entity_2"

    entities.prune_dead!
    assert_eq entities.size, 2

    entities.each(&.destroy)
    assert_true entities.all?(&.destroyed?)
  end

  test "try? and if_alive safely guard against dead pointers without raising DisposedObjectError" do
    sprite = Godot.create(Godot::Sprite2D)
    sprite.call("set_name", "AliveSprite")

    name = sprite.try?(&.call_str("get_name"))
    assert_eq name, "AliveSprite"
    assert_not_nil sprite.try?
    assert_not_nil sprite.if_alive

    sprite.destroy
    assert_false sprite.alive?

    dead_res = sprite.try?(&.call_str("get_name"))
    assert_nil dead_res
    assert_nil sprite.try?
    assert_nil sprite.if_alive

    nil_node : Godot::Sprite2D? = nil
    assert_nil nil_node.try?(&.call_str("get_name"))
    assert_nil nil_node.try?
    assert_nil nil_node.if_alive
  end

  test "Scrubbing or destroying a stale wrapper after native C++ address reuse never evicts the new live extension instance" do
    parent = Godot.create(Godot::Node)
    stale_child = Godot.create(Godot::Node)
    parent.add_child(stale_child)

    # Free parent in C++ so stale_child's native object is freed while stale_child.@pointer is still un-scrubbed
    parent.destroy
    assert_false stale_child.pointer.null?

    live_probe = Godot.create(DeadArmorHolderProbe)
    live_ptr = live_probe.live_pointer
    assert_false live_ptr.null?

    # Deterministically simulate C++ allocator reusing stale_child's old address for live_probe:
    # register live_probe at stale_child's un-scrubbed pointer to test the exact address-collision path.
    reused_addr = stale_child.pointer
    Godot::Bridge.register_alive_instance_by_ptr(reused_addr, live_probe)

    # Scrubbing stale_child must NOT evict live_probe from Bridge.@@alive_instances_by_ptr[reused_addr] or @@alive_instances_by_object_id!
    assert_false stale_child.alive?
    assert_true stale_child.pointer.null?
    mapped = Godot::Bridge.find_alive_instance_by_object_id(live_probe.object_id)
    assert_true mapped.same?(live_probe), "Scrubbing stale wrapper must keep live extension instance registered"

    # Also verify live_probe itself remains mapped at its own live_ptr and godot_as? preserves exact Crystal object identity
    Godot::Bridge.register_alive_instance_by_ptr(live_ptr, live_probe)
    generic_wrap = Godot::Node.new(live_ptr)
    resolved = generic_wrap.godot_as?(DeadArmorHolderProbe)
    assert_true resolved.same?(live_probe), "godot_as? must return the exact live Crystal extension instance without split-brain"

    # Clean up test mapping at reused_addr and destroy live_probe
    Godot::Bridge.unregister_alive_instance_by_ptr(reused_addr, live_probe)
    Godot::Bridge.register_alive_instance_by_ptr(live_ptr, live_probe)
    live_probe.destroy
  end
end
