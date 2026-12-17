module Godot
  class Node3D < Node
    @position : Vector3 = Vector3.new
    @global_position : Vector3 = Vector3.new
    @rotation : Vector3 = Vector3.new
    @rotation_degrees : Vector3 = Vector3.new
    @global_rotation : Vector3 = Vector3.new
    @global_rotation_degrees : Vector3 = Vector3.new
    @scale : Vector3 = Vector3.new(1.0_f32, 1.0_f32, 1.0_f32)
    @transform : Transform3D = Transform3D.new
    @global_transform : Transform3D = Transform3D.new
    @basis : Basis = Basis.new
    @global_basis : Basis = Basis.new
    @visible : Bool = true
    @top_level : Bool = false

    def position : Vector3
      if !live_pointer.null?
        get_position
      else
        @position
      end
    end

    def position=(v : Vector3)
      @position = v
      if live_pointer.null? && !@has_explicit_global_pos
        @global_position = v
      end
      if !live_pointer.null?
        set_position(v)
      end
    end

    def global_position : Vector3
      if !live_pointer.null?
        is_inside_tree ? get_global_position : global_transform.origin
      else
        @global_position
      end
    end

    def global_position=(v : Vector3)
      @global_position = v
      @has_explicit_global_pos = true
      if !live_pointer.null?
        if is_inside_tree
          set_global_position(v)
        elsif !is_set_as_top_level && (p = parent?.try(&.godot_as?(Node3D)))
          set_position(p.global_transform.affine_inverse * v)
        else
          set_position(v)
        end
      end
    end

    def rotation : Vector3
      if !live_pointer.null?
        get_rotation
      else
        @rotation
      end
    end

    def rotation=(v : Vector3)
      @rotation = v
      if !live_pointer.null?
        set_rotation(v)
      end
    end

    def rotation_degrees : Vector3
      if !live_pointer.null?
        get_rotation_degrees
      else
        @rotation_degrees
      end
    end

    def rotation_degrees=(v : Vector3)
      @rotation_degrees = v
      if !live_pointer.null?
        set_rotation_degrees(v)
      end
    end

    def global_rotation : Vector3
      if !live_pointer.null?
        is_inside_tree ? get_global_rotation : global_transform.basis.get_euler
      else
        @global_rotation
      end
    end

    def global_rotation=(v : Vector3)
      @global_rotation = v
      if !live_pointer.null?
        if is_inside_tree
          set_global_rotation(v)
        elsif !is_set_as_top_level && (p = parent?.try(&.godot_as?(Node3D)))
          local_basis = p.global_basis.inverse * Basis.from_euler(v).scaled(get_scale)
          set_basis(local_basis)
        else
          set_rotation(v)
        end
      end
    end

    def global_rotation_degrees : Vector3
      if !live_pointer.null?
        if is_inside_tree
          get_global_rotation_degrees
        else
          rad = global_rotation
          rad2deg = (180.0 / Math::PI).to_f32
          Vector3.new(rad.x * rad2deg, rad.y * rad2deg, rad.z * rad2deg)
        end
      else
        @global_rotation_degrees
      end
    end

    def global_rotation_degrees=(v : Vector3)
      @global_rotation_degrees = v
      if !live_pointer.null?
        if is_inside_tree
          set_global_rotation_degrees(v)
        else
          deg2rad = (Math::PI / 180.0).to_f32
          self.global_rotation = Vector3.new(v.x * deg2rad, v.y * deg2rad, v.z * deg2rad)
        end
      end
    end

    def scale : Vector3
      if !live_pointer.null?
        get_scale
      else
        @scale
      end
    end

    def scale=(v : Vector3)
      @scale = v
      if !live_pointer.null?
        set_scale(v)
      end
    end

    def transform : Transform3D
      if !live_pointer.null?
        get_transform
      else
        @transform
      end
    end

    def transform=(v : Transform3D)
      @transform = v
      if !live_pointer.null?
        set_transform(v)
      end
    end

    def global_transform : Transform3D
      if !live_pointer.null?
        if is_inside_tree
          get_global_transform
        elsif !is_set_as_top_level && (p = parent?.try(&.godot_as?(Node3D)))
          p.global_transform * get_transform
        else
          get_transform
        end
      else
        @global_transform
      end
    end

    def global_transform=(v : Transform3D)
      @global_transform = v
      if !live_pointer.null?
        if is_inside_tree
          set_global_transform(v)
        elsif !is_set_as_top_level && (p = parent?.try(&.godot_as?(Node3D)))
          set_transform(p.global_transform.affine_inverse * v)
        else
          set_transform(v)
        end
      end
    end

    def basis : Basis
      if !live_pointer.null?
        get_basis
      else
        @basis
      end
    end

    def basis=(v : Basis)
      @basis = v
      if !live_pointer.null?
        set_basis(v)
      end
    end

    def global_basis : Basis
      if !live_pointer.null?
        is_inside_tree ? get_global_basis : global_transform.basis
      else
        @global_basis
      end
    end

    def global_basis=(v : Basis)
      @global_basis = v
      if !live_pointer.null?
        if is_inside_tree
          set_global_basis(v)
        elsif !is_set_as_top_level && (p = parent?.try(&.godot_as?(Node3D)))
          set_basis(p.global_basis.inverse * v)
        else
          set_basis(v)
        end
      end
    end

    def visible : Bool
      if !live_pointer.null?
        is_visible
      else
        @visible
      end
    end

    def visible=(v : Bool)
      @visible = v
      if !live_pointer.null?
        set_visible(v)
      end
    end

    def visible? : Bool
      visible
    end

    def top_level : Bool
      if !live_pointer.null?
        is_set_as_top_level
      else
        @top_level
      end
    end

    def top_level=(v : Bool)
      @top_level = v
      if !live_pointer.null?
        set_as_top_level(v)
      end
    end
  end

  # Base class for all 2D collision and physics objects.
end
