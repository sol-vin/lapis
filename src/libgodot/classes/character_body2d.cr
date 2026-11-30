module Godot
  module CharacterBody2DHandcraftedBinds
    @@mb_is_on_floor : UInt64 = 0_u64
    @@mb_is_on_wall : UInt64 = 0_u64
    @@mb_is_on_ceiling : UInt64 = 0_u64
    @@mb_move_and_slide : UInt64 = 0_u64

    @[AlwaysInline]
    def self.mb_is_on_floor : Void*
      addr = @@mb_is_on_floor
      return Pointer(Void).new(addr) if addr != 0_u64
      ptr = ::Godot::Bridge.get_method_bind("CharacterBody2D", "is_on_floor", 36873697_i64)
      @@mb_is_on_floor = ptr.address.to_u64 unless ptr.null?
      ptr
    end

    @[AlwaysInline]
    def self.mb_is_on_wall : Void*
      addr = @@mb_is_on_wall
      return Pointer(Void).new(addr) if addr != 0_u64
      ptr = ::Godot::Bridge.get_method_bind("CharacterBody2D", "is_on_wall", 36873697_i64)
      @@mb_is_on_wall = ptr.address.to_u64 unless ptr.null?
      ptr
    end

    @[AlwaysInline]
    def self.mb_is_on_ceiling : Void*
      addr = @@mb_is_on_ceiling
      return Pointer(Void).new(addr) if addr != 0_u64
      ptr = ::Godot::Bridge.get_method_bind("CharacterBody2D", "is_on_ceiling", 36873697_i64)
      @@mb_is_on_ceiling = ptr.address.to_u64 unless ptr.null?
      ptr
    end

    @[AlwaysInline]
    def self.mb_move_and_slide : Void*
      addr = @@mb_move_and_slide
      return Pointer(Void).new(addr) if addr != 0_u64
      ptr = ::Godot::Bridge.get_method_bind("CharacterBody2D", "move_and_slide", 2240911060_i64)
      @@mb_move_and_slide = ptr.address.to_u64 unless ptr.null?
      ptr
    end
  end

  class CharacterBody2D < PhysicsBody2D
    @velocity : Vector2 = Vector2.new
    @up_direction : Vector2 = Vector2.new(0.0_f32, -1.0_f32)
    @floor_snap_length : Float64 = 0.1
    @floor_max_angle : Float64 = 0.785398
    @floor_stop_on_slope : Bool = true
    @floor_constant_speed : Bool = false
    @max_slides : Int64 = 4_i64

    def velocity : Vector2
      if !@pointer.null?
        get_velocity
      else
        @velocity
      end
    end

    def velocity=(v : Vector2)
      @velocity = v
      if !@pointer.null?
        set_velocity(v)
      end
    end

    def up_direction : Vector2
      if !@pointer.null?
        get_up_direction
      else
        @up_direction
      end
    end

    def up_direction=(v : Vector2)
      @up_direction = v
      if !@pointer.null?
        set_up_direction(v)
      end
    end

    def floor_normal : Vector2
      if !@pointer.null?
        get_floor_normal
      else
        Vector2::UP
      end
    end

    def real_velocity : Vector2
      if !@pointer.null?
        get_real_velocity
      else
        @velocity
      end
    end

    def is_on_floor : Bool
      if !@pointer.null?
        begin
          res = 0_u8
          Bridge.ptrcall(CharacterBody2DHandcraftedBinds.mb_is_on_floor, @pointer, Pointer(Pointer(Void)).null, pointerof(res).as(Void*))
          res != 0_u8
        rescue
          true
        end
      else
        true
      end
    end

    def on_floor? : Bool
      is_on_floor
    end

    def is_on_floor? : Bool
      is_on_floor
    end

    def is_on_wall : Bool
      if !@pointer.null?
        begin
          res = 0_u8
          Bridge.ptrcall(CharacterBody2DHandcraftedBinds.mb_is_on_wall, @pointer, Pointer(Pointer(Void)).null, pointerof(res).as(Void*))
          res != 0_u8
        rescue
          false
        end
      else
        false
      end
    end

    def on_wall? : Bool
      is_on_wall
    end

    def is_on_wall? : Bool
      is_on_wall
    end

    def is_on_ceiling : Bool
      if !@pointer.null?
        begin
          res = 0_u8
          Bridge.ptrcall(CharacterBody2DHandcraftedBinds.mb_is_on_ceiling, @pointer, Pointer(Pointer(Void)).null, pointerof(res).as(Void*))
          res != 0_u8
        rescue
          false
        end
      else
        false
      end
    end

    def on_ceiling? : Bool
      is_on_ceiling
    end

    def is_on_ceiling? : Bool
      is_on_ceiling
    end

    def move_and_slide : Bool
      if !@pointer.null?
        begin
          res = 0_u8
          Bridge.ptrcall(CharacterBody2DHandcraftedBinds.mb_move_and_slide, @pointer, Pointer(Pointer(Void)).null, pointerof(res).as(Void*))
          res != 0_u8
        rescue
          true
        end
      else
        true
      end
    end
  end

  # Base class for all 3D collision and physics objects.
end
