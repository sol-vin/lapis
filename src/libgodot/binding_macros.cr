# ===========================================================================
# Method Binding Cache
# ===========================================================================

# Lazily retrieves and caches a GDExtension method bind handle from ClassDB.
# Automatically routes undeclared `@@mb_*` references from downstream addons through
# `::Godot::MethodBinds::<ClassName>` so zero class variables are cloned onto subclasses.
macro godot_bind(var_name, class_name, method_name, hash)
  {% v_str = var_name.stringify %}
  {% if v_str.starts_with?("@@") && !@type.class_vars.any? { |cv| cv.name.stringify == v_str.gsub(/^@@/, "") } %}
    {% local_name = "__lapis_mb_#{v_str.gsub(/^@@/, "").id}".id %}
    {% slot_name = "mb_#{method_name.id.stringify.gsub(/[^a-zA-Z0-9_]/, "_").id}".id %}
    {{local_name}} = ::Godot::MethodBinds::{{class_name.id}}.{{slot_name}}
  {% else %}
    if {{var_name.id}}.null?
      {{var_name.id}} = ::Godot::Bridge.get_method_bind({{class_name}}, {{method_name}}, {{hash}}.to_i64)
    end
  {% end %}
end

# Declares a zero-overhead, non-inherited method-bind cache slot backed by a simple UInt64 literal
# (avoids Crystal `__crystal_once` init/read functions and subclass class-variable cloning).
macro godot_mb_slot(slot_name, class_name, method_name, hash)
  @@{{slot_name.id}} : UInt64 = 0_u64

  @[AlwaysInline]
  def self.{{slot_name.id}} : Void*
    addr = @@{{slot_name.id}}
    return Pointer(Void).new(addr) if addr != 0_u64
    ptr = ::Godot::Bridge.get_method_bind({{class_name}}, {{method_name}}, {{hash}}.to_i64)
    @@{{slot_name.id}} = ptr.address.to_u64 unless ptr.null?
    ptr
  end
end

# ===========================================================================
# Argument Marshalling Macros
# ===========================================================================

# Marshals an enum or integer argument into a typed 64-bit pointer for ptrcall
macro godot_marshal_enum(name, idx)
  val_{{idx}} = {{name.id}}.is_a?(Int) ? {{name.id}}.to_i64 : {{name.id}}.value.to_i64
  arg_{{idx}} = pointerof(val_{{idx}}).as(Void*)
end

# Marshals a Godot Object wrapper into an unmanaged pointer-to-pointer for ptrcall (auto-scrubbing dead objects)
macro godot_marshal_obj(name, idx)
  arg_ptr_{{idx}} = {{name.id}} ? {{name.id}}.live_pointer : Pointer(Void).null
  arg_{{idx}} = pointerof(arg_ptr_{{idx}}).as(Void*)
end

# Marshals a primitive scalar (Float, Int, Bool, Vector2/3, Color) for ptrcall
macro godot_marshal_val(name, idx)
  val_{{idx}} = {{name.id}}
  arg_{{idx}} = pointerof(val_{{idx}}).as(Void*)
end

# Marshals a String argument into an unmanaged Godot String pointer
macro godot_marshal_str(name, idx)
  str_{{idx}} = ::Godot::Bridge.make_string({{name.id}})
  arg_{{idx}} = str_{{idx}}
end

# Marshals a String or StringName argument into an interned StringName pointer
macro godot_marshal_string_name(name, idx)
  sn_{{idx}} = ::Godot::Bridge.make_string_name({{name.id}})
  arg_{{idx}} = sn_{{idx}}
end

# Marshals a NodePath or String argument into an unmanaged Godot NodePath pointer
macro godot_marshal_nodepath(name, idx)
  np_{{idx}} = ::Godot::Bridge.make_nodepath({{name.id}}.to_s)
  arg_{{idx}} = np_{{idx}}
end

# ===========================================================================
# Ptrcall & Dispatch Macros
# ===========================================================================

# Executes a low-overhead GDExtension ptrcall with automatic dead-pointer armor on instance receivers
macro godot_ptrcall(mb, target_ptr, args_slice, ret_ptr)
  {% mb_str = mb.stringify %}
  {% if mb_str.starts_with?("@@") && !@type.class_vars.any? { |cv| cv.name.stringify == mb_str.gsub(/^@@/, "") } %}
    {% resolved_mb = "__lapis_mb_#{mb_str.gsub(/^@@/, "").id}".id %}
  {% else %}
    {% resolved_mb = mb %}
  {% end %}
  {% if target_ptr.stringify == "Pointer(Void).null" %}
    ::Godot::Bridge.static_ptrcall({{resolved_mb}}, {{args_slice}}, {{ret_ptr}})
  {% elsif target_ptr.stringify == "@pointer" %}
    if @destroyed
      _on_dead_engine_access!
    elsif !@pointer.null?
      unless ::Godot::Bridge.ptrcall_checked({{resolved_mb}}, @pointer, @instance_id, {{args_slice}}, {{ret_ptr}})
        _on_dead_engine_access!
      end
    end
  {% else %}
    ::Godot::Bridge.ptrcall({{resolved_mb}}, {{target_ptr}}, {{args_slice}}, {{ret_ptr}})
  {% end %}
end

# Dynamically calls an instance method and returns the result as a Crystal String
macro godot_call_str(method_name, *args)
  call_str({{method_name}}{% if !args.empty? %}, {{args.splat}}{% end %})
end

# Dynamically calls a static engine method and returns the result as a Crystal String
macro godot_static_call_str(method_name, *args)
  ::Godot::Bridge.object_call_ret_string(Pointer(Void).null, {{method_name}}{% if !args.empty? %}, {{args.splat}}{% end %})
end

# Executes a void ptrcall with no return buffer
macro godot_ptrcall_void(mb, target_ptr, args_slice)
  godot_ptrcall({{mb}}, {{target_ptr}}, {{args_slice}}, Pointer(Void).null)
end

# Executes a ptrcall returning a boolean
macro godot_ptrcall_bool(mb, target_ptr, args_slice)
  ret_bool_val = 0_u8
  godot_ptrcall({{mb}}, {{target_ptr}}, {{args_slice}}, pointerof(ret_bool_val).as(Void*))
  ret_bool_val != 0_u8
end

# Executes a ptrcall returning an integer (Int64)
macro godot_ptrcall_int(mb, target_ptr, args_slice)
  ret_int_val = 0_i64
  godot_ptrcall({{mb}}, {{target_ptr}}, {{args_slice}}, pointerof(ret_int_val).as(Void*))
  ret_int_val
end

# Executes a ptrcall returning a float (Float64 / Float32)
macro godot_ptrcall_float(mb, target_ptr, args_slice)
  ret_float_val = 0.0_f64
  godot_ptrcall({{mb}}, {{target_ptr}}, {{args_slice}}, pointerof(ret_float_val).as(Void*))
  ret_float_val
end

macro godot_ptrcall_float32(mb, target_ptr, args_slice)
  godot_ptrcall_float({{mb}}, {{target_ptr}}, {{args_slice}})
end

macro godot_ptrcall_float64(mb, target_ptr, args_slice)
  godot_ptrcall_float({{mb}}, {{target_ptr}}, {{args_slice}})
end

# Executes a ptrcall returning a value type with default constructor (e.g. Vector2, Vector3, Color, Transform3D)
macro godot_ptrcall_val(mb, target_ptr, args_slice, type_name)
  ret_val = {{type_name.id}}.new
  godot_ptrcall({{mb}}, {{target_ptr}}, {{args_slice}}, pointerof(ret_val).as(Void*))
  ret_val
end

# Executes a ptrcall returning a typed object wrapper, reusing alive instance if present
macro godot_ptrcall_obj(mb, target_ptr, args_slice, class_type)
  ret_obj_ptr = Pointer(Void).null
  godot_ptrcall({{mb}}, {{target_ptr}}, {{args_slice}}, pointerof(ret_obj_ptr).as(Void*))
  {{class_type.id}}._wrap_ptrcall_return(ret_obj_ptr)
end

# Executes a ptrcall returning a typed object wrapper, or nil if Godot returned nullptr
macro godot_ptrcall_obj_or_nil(mb, target_ptr, args_slice, class_type)
  ret_obj_ptr = Pointer(Void).null
  godot_ptrcall({{mb}}, {{target_ptr}}, {{args_slice}}, pointerof(ret_obj_ptr).as(Void*))
  {{class_type.id}}._wrap_ptrcall_return_or_nil(ret_obj_ptr)
end

# Executes a ptrcall returning a strongly-typed enum
macro godot_ptrcall_enum(mb, target_ptr, args_slice, enum_type)
  ret_enum_val = 0_i64
  godot_ptrcall({{mb}}, {{target_ptr}}, {{args_slice}}, pointerof(ret_enum_val).as(Void*))
  {{enum_type.id}}.new(ret_enum_val)
end

# ===========================================================================
# Return Marshalling Macros
# ===========================================================================

# Instantiates a strongly-typed enum from a 64-bit ptrcall return buffer
macro godot_return_enum(enum_type, ret_var)
  {{enum_type.id}}.new({{ret_var.id}})
end

# Wraps a returned native object pointer into its typed Crystal wrapper
macro godot_return_obj(class_type, ret_ptr)
  {{class_type.id}}.new({{ret_ptr.id}})
end

# ===========================================================================
# Delegation Macros
# ===========================================================================

# Forwards class-level methods to the class singleton instance (e.g. Input, AudioServer)
macro delegate_to_instance(*method_names)
  {% for method in method_names %}
    def self.{{method.id}}(*args, **kwargs)
      instance.{{method.id}}(*args, **kwargs)
    end
  {% end %}
end

# Forwards class-level properties to the class singleton instance
macro delegate_property_to_instance(*prop_names)
  {% for prop in prop_names %}
    def self.{{prop.id}}
      instance.{{prop.id}}
    end

    def self.{{prop.id}}=(val)
      instance.{{prop.id}} = val
    end
  {% end %}
end

# ===========================================================================
# Property Synthesizer Macros
# ===========================================================================

# Synthesizes an ergonomic getter and setter pair
macro godot_prop(prop_name, getter_name, setter_name = nil)
  def {{prop_name.id}}
    {{getter_name.id}}
  end

  {% if setter_name %}
    def {{prop_name.id}}=(val)
      {{setter_name.id}}(val)
    end
  {% end %}
end

# ===========================================================================
# Signal Synthesizer Macros
# ===========================================================================

# Synthesizes a first-class typed signal accessor, StaticSignalSlot view, and direct emission helper
macro godot_signal(name, *types)
  # Identity setter enabling compound operator sugar (`node.{{name.id}} += ->handler`, `node.{{name.id}} -= ->handler`)
  def {{name.id}}=(val : ::Godot::BoundSignal) : ::Godot::BoundSignal
    val
  end

  @[ZeroAllocation]
  @[HotPath]
  @[AlwaysInline]
  def {{name.id}}_signal_hash : UInt64
    ::Lapis::Core::StaticSignalTable.hash_signal_name({{name.stringify}})
  end

  {% if types.empty? %}
    @[ZeroAllocation]
    @[HotPath]
    @[AlwaysInline]
    def {{name.id}}_slot : ::Lapis::Core::StaticSignalSlot()
      ::Lapis::Core::StaticSignalSlot().from_table(
        ::Lapis::Core::StaticSignalTable.global,
        signal_target_id,
        {{name.id}}_signal_hash
      )
    end

    @[ZeroAllocation]
    @[HotPath]
    @[AlwaysInline]
    def bind_{{name.id}}(callback : Proc(R), once : Bool = false) : UInt64 forall R
      ::Lapis::Core::StaticSignalTable.global.bind_by_hash(
        signal_target_id,
        {{name.id}}_signal_hash,
        callback,
        once: once
      )
    end

    def bind_{{name.id}}(once : Bool = false, &block : -> Void) : UInt64
      bind_{{name.id}}(block, once: once)
    end

    @[ZeroAllocation]
    @[HotPath]
    @[AlwaysInline]
    def unbind_{{name.id}}(token : UInt64) : Bool
      ::Lapis::Core::StaticSignalTable.global.unbind(token)
    end

    @[ZeroAllocation]
    @[HotPath]
    @[AlwaysInline]
    def unbind_{{name.id}}(callback : Proc(R)) : Bool forall R
      ::Lapis::Core::StaticSignalTable.global.unbind_proc_by_hash(
        signal_target_id,
        {{name.id}}_signal_hash,
        callback
      )
    end

    def {{name.id}} : ::Godot::TypedSignal()
      cache = (@_bound_signal_cache ||= ::Hash(String, ::Godot::BoundSignal).new)
      if existing = cache[{{name.stringify}}]?
        existing.as(::Godot::TypedSignal())
      else
        sig = ::Godot::TypedSignal().new(self, {{name.stringify}})
        cache[{{name.stringify}}] = sig
        sig
      end
    end

    def emit_{{name.id}} : Void
      {{name.id}}.emit
    end
  {% else %}
    @[ZeroAllocation]
    @[HotPath]
    @[AlwaysInline]
    def {{name.id}}_slot : ::Lapis::Core::StaticSignalSlot({{types.splat}})
      ::Lapis::Core::StaticSignalSlot({{types.splat}}).from_table(
        ::Lapis::Core::StaticSignalTable.global,
        signal_target_id,
        {{name.id}}_signal_hash
      )
    end

    @[ZeroAllocation]
    @[HotPath]
    @[AlwaysInline]
    def bind_{{name.id}}(callback : Proc({{types.splat}}, R), once : Bool = false) : UInt64 forall R
      ::Lapis::Core::StaticSignalTable.global.bind_by_hash(
        signal_target_id,
        {{name.id}}_signal_hash,
        callback,
        once: once
      )
    end

    def bind_{{name.id}}(once : Bool = false, &block : {{types.splat}} -> Void) : UInt64
      bind_{{name.id}}(block, once: once)
    end

    @[ZeroAllocation]
    @[HotPath]
    @[AlwaysInline]
    def unbind_{{name.id}}(token : UInt64) : Bool
      ::Lapis::Core::StaticSignalTable.global.unbind(token)
    end

    @[ZeroAllocation]
    @[HotPath]
    @[AlwaysInline]
    def unbind_{{name.id}}(callback : Proc({{types.splat}}, R)) : Bool forall R
      ::Lapis::Core::StaticSignalTable.global.unbind_proc_by_hash(
        signal_target_id,
        {{name.id}}_signal_hash,
        callback
      )
    end

    def {{name.id}} : ::Godot::TypedSignal({{types.splat}})
      cache = (@_bound_signal_cache ||= ::Hash(String, ::Godot::BoundSignal).new)
      if existing = cache[{{name.stringify}}]?
        existing.as(::Godot::TypedSignal({{types.splat}}))
      else
        sig = ::Godot::TypedSignal({{types.splat}}).new(self, {{name.stringify}})
        cache[{{name.stringify}}] = sig
        sig
      end
    end

    def emit_{{name.id}}(*args) : Void
      emit_signal({{name.stringify}}, *args)
    end
  {% end %}
end

# ===========================================================================
# Singleton Macros
# ===========================================================================

# Defines a Godot singleton accessor and pointer caching
macro godot_singleton(cls_name, godot_name, parent_type = Godot::Object)
  class {{cls_name.id}} < {{parent_type.id}}
    @@instance_ptr_addr : UInt64 = 0_u64
    @@typed_instance : {{cls_name.id}}? = nil

    def self.singleton_ptr : Void*
      addr = @@instance_ptr_addr
      return Pointer(Void).new(addr) if addr != 0_u64
      ptr = ::Godot::Bridge.get_singleton({{godot_name}})
      @@instance_ptr_addr = ptr.address.to_u64 unless ptr.null?
      ptr
    end

    def self.instance : {{cls_name.id}}
      ptr = singleton_ptr
      if inst = @@typed_instance
        if inst.pointer.null? && !ptr.null?
          inst.pointer = ptr
        end
        inst
      else
        inst = {{cls_name.id}}.new(ptr)
        @@typed_instance = inst unless ptr.null?
        inst
      end
    end

    def self.singleton : {{cls_name.id}}
      instance
    end
  end
end

# Emits top-level Godot module singleton helper
macro godot_singleton_accessor(method_name, cls_name)
  def self.{{method_name.id}} : {{cls_name.id}}
    {{cls_name.id}}.instance
  end
end

# ===========================================================================
# Physics Query Macros
# ===========================================================================

# Synthesizes null-safe #get_collider? query on raycasts and shapecasts
macro godot_collider_query(cls_name, indexed = false)
  class {{cls_name.id}}
    {% if indexed %}
      # Convenience query returning the collider as Godot::Object? if alive, or nil if no hit or dead
      def get_collider?(index : Int = 0) : Godot::Object?
        return nil unless is_colliding
        return nil if index < 0 || index.to_i64 >= get_collision_count
        col = get_collider(index.to_i64)
        col.if_alive
      end
    {% else %}
      # Convenience query returning the collider as Godot::Object? if alive, or nil if no hit or dead
      def get_collider? : Godot::Object?
        return nil unless is_colliding
        col = get_collider
        col.if_alive
      end
    {% end %}
  end
end
