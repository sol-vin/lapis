module Godot
  class PackedScene < Resource
    # Instantiates the scene's node hierarchy.
    def instantiate(edit_state : Int64 = 0_i64) : Node
      return Node._null_return unless ensure_operation_allowed!("instantiate")
      ptr = live_pointer
      return Node._null_return if ptr.null?
      node_ptr = Bridge.packed_scene_instantiate(ptr, edit_state)
      Node._wrap_ptrcall_return(node_ptr)
    end
  end

end
