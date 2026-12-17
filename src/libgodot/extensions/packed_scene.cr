module Godot
  # ===========================================================================
  # PackedScene Generic Extensions
  # ===========================================================================
  class PackedScene
    # Convenience zero-argument instantiate defaulting edit_state to 0
    def instantiate : Node
      instantiate(0_i64)
    end

    # Instantiates the scene and casts directly to wrapper type T
    def instantiate_as(type : T.class, edit_state : Int64 = 0_i64) : T forall T
      node = instantiate(edit_state)
      if casted = node.as_a?(T)
        return casted
      end
      ptr = node.live_pointer
      ptr.null? ? T._null_return : T.new(ptr)
    end

    # Instantiates the scene and casts directly to wrapper type T (named argument alias)
    def instantiate(as type : T.class, edit_state : Int64 = 0_i64) : T forall T
      instantiate_as(type, edit_state)
    end

    # Instantiates the scene and attempts to cast directly to wrapper type T, returning nil on failure
    def instantiate_as?(type : T.class, edit_state : Int64 = 0_i64) : T? forall T
      return nil unless ensure_operation_allowed!("instantiate_as?")
      return nil if live_pointer.null?
      instantiate(edit_state).as_a?(T)
    end

    # Safe nil-returning instantiate
    def instantiate?(edit_state : Int64 = 0_i64) : Node?
      return nil unless ensure_operation_allowed!("instantiate?")
      ptr = live_pointer
      return nil if ptr.null?
      node_ptr = Bridge.packed_scene_instantiate(ptr, edit_state)
      Node._wrap_ptrcall_return_or_nil(node_ptr)
    end

    # Safe nil-returning instantiate with target type
    def instantiate?(as type : T.class, edit_state : Int64 = 0_i64) : T? forall T
      instantiate_as?(type, edit_state)
    end

    # Pipeline operator (>): Instantiates the scene directly typed as T (or T? returning nil on failure)
    def >(type : T.class) : T forall T
      {% if T.union? %}
        {% non_nil = T.union_types.reject { |t| t == Nil }.first %}
        instantiate_as?( {{non_nil}} )
      {% else %}
        instantiate_as(type)
      {% end %}
    end
  end
end

class String
  # Scene pipeline operator (>): Loads and instantiates the scene at path typed as T (or T? returning nil on failure)
  def >(type : T.class) : T forall T
    {% if T.union? %}
      {% non_nil = T.union_types.reject { |t| t == Nil }.first %}
      ::Godot.instantiate_scene?(self, {{non_nil}})
    {% else %}
      ::Godot.instantiate_scene(self, type)
    {% end %}
  end
end

