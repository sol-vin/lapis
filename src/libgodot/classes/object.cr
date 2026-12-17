module Godot
  module ObjectNullReturnTLS
    @[ThreadLocal]
    class_property? creating_null_return : Bool = false
  end

  module ObjectHandcraftedBinds
    @@mb_get_meta : UInt64 = 0_u64

    @[AlwaysInline]
    def self.mb_get_meta : Void*
      addr = @@mb_get_meta
      return Pointer(Void).new(addr) if addr != 0_u64
      ptr = ::Godot::Bridge.get_method_bind("Object", "get_meta", 3990617847_i64)
      @@mb_get_meta = ptr.address.to_u64 unless ptr.null?
      ptr
    end
  end

  # Base class for all Godot engine objects and extension classes.
  # Provides identity, lifecycle dispatch hooks, and signal emission functionality.
  class Object
    property pointer : Void* = Pointer(Void).null
    getter instance_id : UInt64 = 0_u64
    getter? destroyed : Bool = false
    getter? _null_engine_return : Bool = false
    @_bound_signal_cache : ::Hash(String, ::Godot::BoundSignal)? = nil
    @_static_signals_bound_tid : UInt64 = 0_u64
    @_script_linked : Bool = false

    def initialize(@pointer : Void* = Pointer(Void).null)
      if ::Godot::ObjectNullReturnTLS.creating_null_return?
        @_null_engine_return = true
        return
      end
      if !@pointer.null?
        @instance_id = Bridge.object_get_instance_id(@pointer)
        ::Godot::LeakTracker.register(@instance_id, self.class.name, __FILE__, __LINE__)
      end
      _godot_bind_static_signals
      _after_object_init!
    end

    protected def _after_object_init! : Void
      RefCounted._clear_constructed_ptr_if_matches(@pointer) unless @pointer.null?
    end

    # Internal tagger marking this wrapper as a C++ `nullptr` engine return value.
    def _mark_null_engine_return! : self
      @_null_engine_return = true
      self
    end

    # Constructs a lightweight Null-Object sentinel representing a C++ `nullptr` return.
    # Distinct from a pure-Crystal detached unit-spec instance (`MyNode.new`):
    # `active?` and `alive?` are false, `null?` is true, and `as_a?` / `godot_as?` return `nil`.
    def self._null_return : self
      {% if @type.abstract? %}
        raise "Cannot instantiate abstract Godot class #{self}"
      {% else %}
        prev = ::Godot::ObjectNullReturnTLS.creating_null_return?
        ::Godot::ObjectNullReturnTLS.creating_null_return = true
        begin
          inst = {{ @type }}.new(Pointer(Void).null)
          inst._mark_null_engine_return!
          inst
        ensure
          ::Godot::ObjectNullReturnTLS.creating_null_return = prev
        end
      {% end %}
    end

    def pointer=(val : Void*)
      if @pointer == val
        return val if val.null? || @instance_id != 0_u64 || Bridge.api.null?
      end
      @pointer = val
      if !@pointer.null?
        @_null_engine_return = false
        @instance_id = Bridge.object_get_instance_id(@pointer)
        ::Godot::LeakTracker.register(@instance_id, self.class.name, __FILE__, __LINE__)
        _godot_bind_static_signals
      else
        @instance_id = 0_u64
      end
    end

    # Idempotently scrubs a dangling `@pointer` on an externally freed wrapper.
    def _scrub_dead_pointer!(unregister_bridge : Bool = true) : Void
      old_ptr = @pointer
      was_destroyed = @destroyed
      @pointer = Pointer(Void).null
      @destroyed = true
      if unregister_bridge && !old_ptr.null?
        Bridge.unregister_alive_instance_by_ptr(old_ptr, self)
      end
      if !was_destroyed && @instance_id != 0_u64
        ::Godot::TombstoneTracker.record_freed(@instance_id, self.class.name)
        ::Godot::LeakTracker.unregister(@instance_id)
      end
    end

    # Scrubs this wrapper upon detecting a freed native object and applies `DeadPointerArmor` policy.
    def _on_dead_engine_access!(operation : String = "") : Void
      _scrub_dead_pointer!
      ::Godot::DeadPointerArmor.handle_dead_access!(@instance_id, self.class.name, operation)
    end

    # Fast-path live native pointer accessor for FFI / `ptrcall` argument marshalling.
    # Validates `@instance_id` against ObjectDB with zero syscalls; if the underlying
    # engine object was freed, scrubs `@pointer` to null, triggers `DeadPointerArmor`, and returns null.
    @[AlwaysInline]
    def live_pointer(operation : String = "") : Void*
      return Pointer(Void).null if @pointer.null?
      if @destroyed || (@instance_id > 0_u64 && !Bridge.is_instance_valid(@instance_id)) || (@instance_id == 0_u64 && Bridge.ready? && !Bridge.is_object_valid(@pointer))
        _on_dead_engine_access!(operation)
        return Pointer(Void).null
      end
      @pointer
    end

    # Validates whether an operation (reflection, metadata, signal emission) may proceed on `self`.
    # Returns `true` for live engine objects and pure-Crystal detached unit-spec instances;
    # returns `false` for `_null_return` wrappers and freed engine objects (applying `DeadPointerArmor`).
    @[AlwaysInline]
    def ensure_operation_allowed!(operation : String = "") : Bool
      return false if @_null_engine_return
      if @destroyed || (@instance_id > 0_u64 && !Bridge.is_instance_valid(@instance_id)) || (!@pointer.null? && @instance_id == 0_u64 && Bridge.ready? && !Bridge.is_object_valid(@pointer))
        _on_dead_engine_access!(operation)
        return false
      end
      true
    end

    # Wraps a raw pointer returned by `godot_ptrcall`, reusing any live extension instance.
    # Overridden on `Godot::RefCounted` to adopt the +1 reference returned by `PtrToArg<Ref<T>>::encode`.
    def self._wrap_ptrcall_return(ptr : Void*) : self
      if ptr.null?
        return _null_return
      end
      {% if @type == ::Godot::Object %}
        if Bridge.object_is_class(ptr, "RefCounted")
          return RefCounted._wrap_returned_ref(RefCounted, ptr).as(self)
        end
      {% end %}
      if alive = Bridge.find_alive_instance(ptr)
        if !alive.active?
          alive._scrub_dead_pointer!
          return _null_return
        end
        alive.as?(self) || new(ptr)
      else
        inst = new(ptr)
        if Bridge.ready? && inst.instance_id == 0_u64
          return _null_return
        end
        inst
      end
    end

    def self._wrap_ptrcall_return_or_nil(ptr : Void*) : self?
      return nil if ptr.null?
      res = _wrap_ptrcall_return(ptr)
      res._null_engine_return? ? nil : res
    end

    # Returns true if the underlying engine pointer is null, a null engine return, or freed in ObjectDB.
    def null? : Bool
      return true if @pointer.null? || @destroyed || @_null_engine_return
      if (@instance_id > 0_u64 && !Bridge.is_instance_valid(@instance_id)) || (@instance_id == 0_u64 && Bridge.ready? && !Bridge.is_object_valid(@pointer))
        _scrub_dead_pointer!
        return true
      end
      false
    end

    # Returns true if the underlying engine pointer is non-null and currently valid
    def not_null? : Bool
      !@pointer.null? && alive?
    end

    # Returns `self` when active (live engine object or detached unit-spec instance), or `nil` if null/freed.
    @[AlwaysInline]
    def presence : self?
      active? ? self : nil
    end

    # Returns true when this object wraps a non-null native Godot pointer and the C++ bridge is live.
    @[AlwaysInline]
    def engine_backed? : Bool
      !@pointer.null? && !@destroyed && !@_null_engine_return && ::Godot::Bridge.ready?
    end

    # Returns true when this object is running as a pure-Crystal detached instance without a live engine pointer.
    @[AlwaysInline]
    def detached? : Bool
      !engine_backed?
    end

    # Alias for `#detached?` for headless unit specification readability.
    @[AlwaysInline]
    def headless? : Bool
      !engine_backed?
    end

    # Ergonomic aliases for polymorphic downcasting
    def as_g?(type : T.class) : T? forall T
      as_a?(type)
    end

    def as_g(type : T.class) : T forall T
      as_a(type)
    end

    # Configures this existing object in-place using with-yield semantics
    def configure(& : self ->) : self
      with self yield self
      self
    end

    # Instantiates a new native Godot object and configures it in a block
    def self.new(&block : self ->) : self
      inst = _godot_construct
      with inst yield inst
      inst
    end

    # Returns the Godot ClassDB name for this class.
    def self.godot_class_name : String
      {{ @type.name.stringify.split("::").last }}
    end

    # Virtually dispatched native ClassDB constructor (falls back to a detached wrapper when Bridge is inactive).
    def self._godot_construct : self
      {% if @type.abstract? %}
        raise "Cannot instantiate abstract Godot class #{self}"
      {% else %}
        ptr = ::Godot::Bridge.construct_object(godot_class_name)
        if !ptr.null? && (inst = ::Godot::Bridge.find_alive_instance(ptr))
          if casted = inst.as?({{ @type }})
            if casted.is_a?(::Godot::RefCounted)
              casted._acquire_extension_self_ref!
            end
            return casted
          end
        end
        res = {{ @type }}.new(ptr)
        {% unless @type <= ::Godot::RefCounted %}
          if !ptr.null? && !res.is_a?(::Godot::RefCounted) && (::Godot::Bridge.api.null? || !::Godot::Bridge.object_is_class(ptr, "RefCounted"))
            ::Godot::Bridge.register_alive_instance_by_ptr(ptr, res)
          end
        {% end %}
        res
      {% end %}
    end

    # Virtually dispatched pure-Crystal detached constructor (zero ObjectDB allocations even when Bridge is active).
    def self._godot_new_detached : self
      {% if @type.abstract? %}
        raise "Cannot instantiate abstract Godot class #{self}"
      {% else %}
        {{ @type }}.new(Pointer(Void).null)
      {% end %}
    end

    # Class-level constructor returning a new native Godot instance
    def self.create : self
      _godot_construct
    end

    # Class-level constructor configuring a new native Godot instance in a block
    def self.create(&block : self ->) : self
      inst = _godot_construct
      with inst yield inst
      inst
    end

    # Context-aware class constructor matching `context`'s backing mode (`create` when engine-backed, detached `new` otherwise).
    def self.create(*, for context : Godot::Object?) : self
      if ctx = context
        ctx.engine_backed? ? _godot_construct : _godot_new_detached
      else
        ::Godot.engine_ready? ? _godot_construct : _godot_new_detached
      end
    end

    # Context-aware class constructor matching `context`'s backing mode and configuring the instance in a block.
    def self.create(*, for context : Godot::Object?, &block : self ->) : self
      inst = create(for: context)
      with inst yield inst
      inst
    end

    # Instantiates `type` matching this receiver's backing mode:
    # allocates a native Godot ClassDB object when `self.engine_backed?`, or a pure-Crystal detached instance when `self.detached?`.
    def create(type : T.class) : T forall T
      {% if T <= ::Godot::Object %}
        engine_backed? ? type._godot_construct : type._godot_new_detached
      {% else %}
        engine_backed? ? ::Godot.create(type) : type.new
      {% end %}
    end

    # Instantiates `type` matching this receiver's backing mode and configures it in a block.
    def create(type : T.class, &block : T ->) : T forall T
      inst = create(type)
      with inst yield inst
      inst
    end

    # Ergonomic alias for `#create(type)` matching this receiver's backing mode.
    def instantiate(type : T.class) : T forall T
      create(type)
    end

    # Ergonomic alias for `#create(type, &block)` matching this receiver's backing mode.
    def instantiate(type : T.class, &block : T ->) : T forall T
      inst = create(type)
      with inst yield inst
      inst
    end

    macro inherited
      {% if @type.annotation(::GodotClass) && !@type.annotation(::GodotClass)[:from_node_macro] %}
        {% unless @type.class.methods.map(&.name.stringify).includes?("godot_class_name") %}
          def self.godot_class_name : String
            {{ @type.name.stringify.split("::").last }}
          end

          def self.godot_parent_class_name : String
            {{ @type.superclass ? @type.superclass.name.stringify.split("::").last : "Object" }}
          end

          def self._godot_has_virtual_method(method_name : String) : Bool
            norm = method_name.starts_with?('_') ? method_name : "_#{method_name}"
            \{% for m in @type.methods %}
              \{% if m.name.stringify.starts_with?("_") %}
                return true if norm == \{{ m.name.stringify }}
              \{% end %}
            \{% end %}
            super
          end

          def _godot_call_virtual(method_name : String, delta : Float64) : Void
            case method_name
            when "_enter_tree"
              _enter_tree if responds_to?(:_enter_tree)
            when "_exit_tree"
              _exit_tree if responds_to?(:_exit_tree)
            when "_ready"
              _ready if responds_to?(:_ready)
            when "_process"
              ::Godot::ThreadSafety.flush_main_thread_queue!
              _process(delta) if responds_to?(:_process)
            when "_physics_process"
              ::Godot::ThreadSafety.flush_main_thread_queue!
              _physics_process(delta) if responds_to?(:_physics_process)
            else
              super
            end
          end

          def _godot_set_property(prop_name : String, val_ptr : Void*) : Void
            \{% for ivar in @type.instance_vars %}
              \{% if ivar.annotation(::Export) %}
                if prop_name == \{{ ivar.name.stringify }}
                  \{% non_nil_t = ivar.type.nilable? ? ivar.type.union_types.reject { |ut| ut.stringify == "Nil" || ut.stringify == "::Nil" }[0] : ivar.type %}
                  \{% ivar_type = non_nil_t.stringify.gsub(/^(::)?Godot::/, "") %}
                  \{% if ivar_type == "Float32" %}
                    self.\{{ ivar.name.id }} = val_ptr.as(Float64*).value.to_f32
                  \{% elsif ivar_type == "Float64" %}
                    self.\{{ ivar.name.id }} = val_ptr.as(Float64*).value
                  \{% elsif ivar_type == "Int32" %}
                    self.\{{ ivar.name.id }} = val_ptr.as(Int64*).value.to_i32
                  \{% elsif ivar_type == "Int64" %}
                    self.\{{ ivar.name.id }} = val_ptr.as(Int64*).value
                  \{% elsif ivar_type == "Bool" %}
                    self.\{{ ivar.name.id }} = val_ptr.as(UInt8*).value != 0_u8
                  \{% elsif ivar_type == "String" %}
                    c_str = val_ptr.as(Pointer(UInt8)*).value
                    self.\{{ ivar.name.id }} = c_str.null? ? "" : String.new(c_str)
                  \{% elsif ivar_type == "Vector2" %}
                    self.\{{ ivar.name.id }} = val_ptr.as(::Godot::Vector2*).value
                  \{% elsif ivar_type == "Vector3" %}
                    self.\{{ ivar.name.id }} = val_ptr.as(::Godot::Vector3*).value
                  \{% elsif ivar_type == "Color" %}
                    self.\{{ ivar.name.id }} = val_ptr.as(::Godot::Color*).value
                  \{% elsif ["PackedByteArray", "PackedInt32Array", "PackedInt64Array", "PackedFloat32Array", "PackedFloat64Array", "PackedStringArray", "PackedVector2Array", "PackedVector3Array", "PackedColorArray", "PackedVector4Array"].includes?(ivar_type) %}
                    self.\{{ ivar.name.id }} = ::Godot::\{{ ivar_type.id }}.from_bridge_payload(val_ptr)
                  \{% elsif ivar_type == "Dictionary" || ivar_type == "GodotDictionary" %}
                    self.\{{ ivar.name.id }} = ::Godot::Dictionary.from_bridge_payload(val_ptr)
                  \{% elsif non_nil_t < Enum %}
                    self.\{{ ivar.name.id }} = \{{ non_nil_t }}.from_value?(val_ptr.as(Int64*).value) || self.\{{ ivar.name.id }}
                  \{% elsif non_nil_t <= ::Godot::Object %}
                    obj_ptr = val_ptr.as(Void**).value
                    if obj_ptr.null?
                      \{% if ivar.type.nilable? %}
                        self.\{{ ivar.name.id }} = nil
                      \{% else %}
                        self.\{{ ivar.name.id }} = \{{ non_nil_t }}._null_return
                      \{% end %}
                    else
                      self.\{{ ivar.name.id }} = ::Godot::Bridge.find_alive_instance(obj_ptr).as?(\{{ non_nil_t }}) || \{{ non_nil_t }}.new(obj_ptr)
                    end
                  \{% end %}
                  return
                end
              \{% end %}
            \{% end %}
            super
          end

          def _godot_get_property(prop_name : String, ret_ptr : Void*) : Void
            \{% for ivar in @type.instance_vars %}
              \{% if ivar.annotation(::Export) %}
                if prop_name == \{{ ivar.name.stringify }}
                  \{% non_nil_t = ivar.type.nilable? ? ivar.type.union_types.reject { |ut| ut.stringify == "Nil" || ut.stringify == "::Nil" }[0] : ivar.type %}
                  \{% ivar_type = non_nil_t.stringify.gsub(/^(::)?Godot::/, "") %}
                  \{% if ivar_type == "Float32" || ivar_type == "Float64" %}
                    ret_ptr.as(Float64*).value = self.\{{ ivar.name.id }}.to_f64
                  \{% elsif ivar_type == "Int32" || ivar_type == "Int64" %}
                    ret_ptr.as(Int64*).value = self.\{{ ivar.name.id }}.to_i64
                  \{% elsif ivar_type == "Bool" %}
                    ret_ptr.as(UInt8*).value = self.\{{ ivar.name.id }} ? 1_u8 : 0_u8
                  \{% elsif ivar_type == "String" %}
                    ret_ptr.as(Pointer(UInt8)*).value = self.\{{ ivar.name.id }}.to_unsafe
                  \{% elsif ivar_type == "Vector2" %}
                    ret_ptr.as(::Godot::Vector2*).value = self.\{{ ivar.name.id }}
                  \{% elsif ivar_type == "Vector3" %}
                    ret_ptr.as(::Godot::Vector3*).value = self.\{{ ivar.name.id }}
                  \{% elsif ivar_type == "Color" %}
                    ret_ptr.as(::Godot::Color*).value = self.\{{ ivar.name.id }}
                  \{% elsif ["PackedByteArray", "PackedInt32Array", "PackedInt64Array", "PackedFloat32Array", "PackedFloat64Array", "PackedStringArray", "PackedVector2Array", "PackedVector3Array", "PackedColorArray", "PackedVector4Array", "Dictionary", "GodotDictionary"].includes?(ivar_type) %}
                    self.\{{ ivar.name.id }}.write_bridge_payload(ret_ptr)
                  \{% elsif non_nil_t < Enum %}
                    ret_ptr.as(Int64*).value = self.\{{ ivar.name.id }}.try(&.to_i64) || 0_i64
                  \{% elsif non_nil_t <= ::Godot::Object %}
                    obj_val = self.\{{ ivar.name.id }}
                    ret_ptr.as(Void**).value = obj_val ? obj_val.live_pointer : Pointer(Void).null
                  \{% end %}
                  return
                end
              \{% end %}
            \{% end %}
            super
          end

          def self._godot_auto_register_class : Void
            props = ::Array(::Godot::PropertyInfo).new
            \{% for ivar in @type.instance_vars %}
              \{% if ivar.annotation(::Export) && !(@type.superclass && @type.superclass.instance_vars.map(&.name.stringify).includes?(ivar.name.stringify)) %}
                \{% non_nil_t = ivar.type.nilable? ? ivar.type.union_types.reject { |ut| ut.stringify == "Nil" || ut.stringify == "::Nil" }[0] : ivar.type %}
                \{% ivar_type = non_nil_t.stringify.gsub(/^(::)?Godot::/, "") %}
                \{%
                  vtype = 0
                  hint = 0_u32
                  hint_str = ""
                  if ivar_type == "Bool"
                    vtype = 1
                  elsif ivar_type == "Int32" || ivar_type == "Int64"
                    vtype = 2
                  elsif ivar_type == "Float32" || ivar_type == "Float64"
                    vtype = 3
                  elsif ivar_type == "String"
                    vtype = 4
                  elsif ivar_type == "Vector2"
                    vtype = 5
                  elsif ivar_type == "Vector3"
                    vtype = 9
                  elsif ivar_type == "Color"
                    vtype = 20
                  elsif ivar_type == "Dictionary" || ivar_type == "GodotDictionary"
                    vtype = 27
                  elsif ivar_type == "PackedByteArray"
                    vtype = 29
                  elsif ivar_type == "PackedInt32Array"
                    vtype = 30
                  elsif ivar_type == "PackedInt64Array"
                    vtype = 31
                  elsif ivar_type == "PackedFloat32Array"
                    vtype = 32
                  elsif ivar_type == "PackedFloat64Array"
                    vtype = 33
                  elsif ivar_type == "PackedStringArray"
                    vtype = 34
                  elsif ivar_type == "PackedVector2Array"
                    vtype = 35
                  elsif ivar_type == "PackedVector3Array"
                    vtype = 36
                  elsif ivar_type == "PackedColorArray"
                    vtype = 37
                  elsif ivar_type == "PackedVector4Array"
                    vtype = 38
                  elsif non_nil_t < Enum
                    vtype = 2
                    hint = 2_u32
                    hint_str = non_nil_t.constants.map { |c| "#{c.id}:#{non_nil_t.constant(c).id}" }.join(",")
                  elsif non_nil_t <= ::Godot::Node
                    vtype = 24
                    hint = 34_u32
                    hint_str = ivar_type
                  elsif non_nil_t <= ::Godot::Object
                    vtype = 24
                    if ivar_type != "Object" && ivar_type != "RefCounted"
                      hint = 17_u32
                      hint_str = ivar_type
                    end
                  end
                  exp_anno = ivar.annotation(::Export)
                  if exp_anno && exp_anno[:suffix]
                    raw_sfx = exp_anno[:suffix].id.stringify
                    sfx = raw_sfx.starts_with?("suffix:") ? raw_sfx : "suffix:#{raw_sfx.id}"
                    hint_str = hint_str.empty? ? sfx : "#{hint_str.id},#{sfx.id}"
                  end
                %}
                props << ::Godot::PropertyInfo.new(
                  \{{ ivar.name.stringify }},
                  \{{ ivar_type }},
                  \{{ vtype }},
                  \{{ hint }},
                  \{{ hint_str }},
                  6_u32
                )
              \{% end %}
            \{% end %}

            is_tool_class = \{{ @type.annotation(::Tool) != nil }}
            base_name = \{{ @type.superclass ? @type.superclass.name.stringify.split("::").last : "Object" }}

            ::Godot::ClassRegistry.register(
              ::Godot::ClassRegistry::Entry.new(
                \{{ @type.name.stringify.split("::").last }},
                base_name,
                ->(godot_ptr : Void*) {
                  inst = \{{@type}}.new(godot_ptr)
                  inst.pointer = godot_ptr
                  inst.as(::Godot::Object)
                },
                is_tool_class,
                _godot_has_virtual_method("_ready"),
                _godot_has_virtual_method("_process"),
                _godot_has_virtual_method("_physics_process"),
                _godot_has_virtual_method("_enter_tree"),
                _godot_has_virtual_method("_exit_tree"),
                _godot_has_virtual_method("_input"),
                _godot_has_virtual_method("_unhandled_input"),
                _godot_has_virtual_method("_unhandled_key_input"),
                _godot_has_virtual_method("_shortcut_input"),
                _godot_has_virtual_method("_gui_input"),
                props,
                ::Array(::Godot::SignalInfo).new,
                "",
                false,
                ([] of NamedTuple(name: String, rpc_mode: Int32, transfer_mode: Int32, call_local: Bool, channel: Int32)),
                has_virtual_proc: ->(m : String) { _godot_has_virtual_method(m) }
              )
            )
          end
        {% end %}
      {% end %}
    end

    # Idiomatic Crystal pointer conversion
    def to_unsafe : Void*
      @pointer
    end

    # Identifier used for signal routing and lifecycle tracking (engine instance ID or Crystal object_id)
    def signal_target_id : UInt64
      @instance_id > 0 ? @instance_id : object_id.to_u64
    end

    # Value equality based on Godot engine identity (instance ID, underlying pointer, or reference identity)
    def ==(other : Godot::Object) : Bool
      if @instance_id > 0 && other.instance_id > 0
        @instance_id == other.instance_id
      elsif !@pointer.null? || !other.pointer.null?
        @pointer == other.pointer
      else
        same?(other)
      end
    end

    def ==(other : Nil) : Bool
      null?
    end

    # Hashing based on engine instance ID for use in Sets and Hash keys
    def hash(hasher)
      if @instance_id > 0
        @instance_id.hash(hasher)
      else
        @pointer.address.hash(hasher)
      end
    end

    # Returns true if this object instance has a valid engine pointer and is alive in Godot's ObjectDB
    def alive? : Bool
      return false if @destroyed || @_null_engine_return || @pointer.null? || @instance_id == 0_u64
      if Bridge.is_instance_valid(@instance_id)
        true
      else
        _scrub_dead_pointer!
        false
      end
    end

    # Returns true if the object is active and usable (true for live engine objects and detached pure-Crystal unit-spec instances; false for freed engine objects and `_null_return` wrappers).
    def active? : Bool
      return false if @destroyed || @_null_engine_return
      if @instance_id > 0_u64
        if Bridge.is_instance_valid(@instance_id)
          true
        else
          _scrub_dead_pointer!
          false
        end
      elsif !@pointer.null? && Bridge.ready?
        if Bridge.is_object_valid(@pointer)
          true
        else
          _scrub_dead_pointer!
          false
        end
      else
        true
      end
    end

    def is_valid? : Bool
      alive?
    end

    # Convenient nil-coalescing helper: returns self if alive, otherwise nil
    def if_alive : self?
      alive? ? self : nil
    end

    # Safe nil-coalescing check: returns self if alive in Godot's ObjectDB, otherwise nil.
    def try? : self?
      alive? ? self : nil
    end

    # Evaluates the given block with self if this object is alive and valid in Godot's ObjectDB.
    # Returns nil if this object has been destroyed or freed, preventing dead pointer crashes.
    def try?(&block)
      return nil unless alive?
      yield self
    end

    # Re-wraps or downcasts this Godot object pointer to the requested Godot wrapper class or mixin T,
    # verifying that the object is active and inherits from T. Returns nil if null engine return, dead, or incompatible.
    def as_a?(type : T.class) : T? forall T
      return nil unless active?
      if self.is_a?(T)
        return self.as?(T)
      end
      ptr = live_pointer
      if !ptr.null?
        if alive = Bridge.find_alive_instance(ptr)
          if typed = alive.as?(T)
            return typed
          end
        end
        {% if T <= Godot::Object %}
          class_name = {{ T.name.stringify.split("::").last }}
          if Bridge.object_is_class(ptr, class_name)
            return T.new(ptr)
          end
        {% end %}
      end
      nil
    end

    # Re-wraps or downcasts this Godot object pointer to the requested Godot wrapper class T,
    # raising TypeCastError if incompatible.
    def as_a(type : T.class) : T forall T
      if casted = as_a?(type)
        casted
      else
        raise TypeCastError.new("Cannot cast Godot object #{self.class.name} to #{T}")
      end
    end

    # Shorthand alias for as_a?(T)
    def cast_to?(type : T.class) : T? forall T
      as_a?(type)
    end

    # Shorthand alias for as_a(T)
    def cast_to(type : T.class) : T forall T
      as_a(type)
    end

    # Shorthand alias matching Variant#as_t(T)
    def as_t(type : T.class) : T forall T
      as_a(type)
    end

    # Shorthand alias for as_t?(T)
    def as_t?(type : T.class) : T? forall T
      as_a?(type)
    end

    # Alias for as_a?(T) used in gameplay codebases
    def godot_as?(type : T.class) : T? forall T
      as_a?(type)
    end

    # Alias for as_a(T) used in gameplay codebases
    def godot_as(type : T.class) : T forall T
      as_a(type)
    end

    # Resolves the live Crystal subclass instance registered for this native pointer, or returns self.
    def live_instance : Godot::Object
      ptr = live_pointer
      if !ptr.null?
        if alive = Bridge.find_alive_instance(ptr)
          return alive
        end
      end
      self
    end

    # Internal hooks overridden by Lapis `node`/`gdclass`/`resource` classes to expose Crystal-defined methods.
    def _godot_has_crystal_method?(method : String) : Bool
      false
    end

    def _godot_dispatch_crystal_0(method : String) : Bool
      false
    end

    def _godot_dispatch_crystal_1(method : String, a0 : Variant) : Bool
      false
    end

    def _godot_dispatch_crystal_2(method : String, a0 : Variant, a1 : Variant) : Bool
      false
    end

    # Computes a deterministic 64-bit hash of all `@[Export]` properties on this object.
    def export_config_hash : UInt64
      0_u64
    end

    # Populates `@[Export]` properties on this object from a `Godot::Dictionary`.
    def apply_dictionary_properties!(dict : ::Godot::Dictionary) : Void
    end

    # Class-level casting helper
    def self.cast_to?(obj : Object, type : T.class) : T? forall T
      obj.as_a?(type)
    end

    # Class-level casting helper raising TypeCastError
    def self.cast_to(obj : Object, type : T.class) : T forall T
      obj.as_a(type)
    end

    def destroyed? : Bool
      @destroyed || !alive?
    end

    def explicitly_freed? : Bool
      @destroyed
    end

    # Fast check if this object is queued for deletion (`queue_free`) or already destroyed.
    def queued_for_deletion_fast? : Bool
      return true if @destroyed
      return false if @pointer.null?
      return true if @instance_id > 0 && !Bridge.is_instance_valid(@instance_id)
      is_queued_for_deletion?
    rescue
      true
    end

    # Internal helper invoked by Bridge `free_fn` when Godot C++ deallocates a Crystal object.
    def _mark_destroyed_by_engine! : Void
      return if @destroyed
      @destroyed = true
      @pointer = Pointer(Void).null
      ::Godot::TombstoneTracker.record_freed(@instance_id, self.class.name)
      ::Godot::LeakTracker.unregister(@instance_id)
    end

    # Returns true if running inside the Godot Editor
    def editor_hint? : Bool
      Godot.editor_hint?
    end

    # Validates that the underlying engine object is still alive before executing explicit strict checks.
    # Always raises `DisposedObjectError` if the object was destroyed by GDScript, engine, or Crystal.
    def check_alive! : Void
      if @destroyed || (@instance_id > 0 && !Bridge.is_instance_valid(@instance_id)) || (!@pointer.null? && @instance_id == 0_u64 && Bridge.ready? && !Bridge.is_object_valid(@pointer))
        _scrub_dead_pointer!
        if ::Godot::TombstoneTracker.enabled?
          msg = ::Godot::TombstoneTracker.format_disposed_message(@instance_id)
          raise DisposedObjectError.new(@instance_id, msg)
        else
          raise DisposedObjectError.new(@instance_id)
        end
      end
    end

    # Destroys this Object in the Godot engine and invalidates the Crystal pointer.
    def destroy : Void
      return if @destroyed
      @destroyed = true
      ::Godot::TombstoneTracker.record_freed(@instance_id, self.class.name)
      ::Godot::LeakTracker.unregister(@instance_id)
      tid = signal_target_id
      if !@pointer.null?
        target_ptr = @pointer
        inst_id = @instance_id
        @pointer = Pointer(Void).null
        still_valid = (inst_id == 0_u64 || Bridge.is_instance_valid(inst_id))
        if still_valid && !self.is_a?(RefCounted)
          Bridge.unregister_alive_instance_by_ptr(target_ptr)
          # RefCounted instances are managed by Godot's atomic reference counter;
          # calling memdelete directly corrupts engine memory and causes heap corruption.
          Bridge.object_destroy(target_ptr)
        else
          Bridge.unregister_alive_instance_by_ptr(target_ptr, self)
        end
      end
      Godot.clear_signal_subscriptions(tid, yield_awaiters: true)
    end

    # Destroys this Object in the Godot engine (alias to #destroy).
    def free : Void
      destroy
    end

    # Checks if a 64-bit instance ID is currently valid in Godot's ObjectDB
    def self.is_instance_id_valid(id : Int | UInt64) : Bool
      Bridge.is_instance_valid(id.to_u64)
    end

    @@discovered_script_paths = Hash(String, String).new
    @@discovered_script_locations = Hash(String, Tuple(String, Int32)).new

    # Returns true if the given class name is a built-in engine class, internal Lapis class, or UniBuilder brush class
    def self.is_internal_or_brush_class?(cls_name : String) : Bool
      return true if cls_name.empty? || cls_name == "Node" || cls_name == "Node2D" || cls_name == "Node3D" || cls_name == "Object"
      return true if cls_name.starts_with?("Crystal") || cls_name.starts_with?("UB") || cls_name.includes?("Plugin") || cls_name.starts_with?("ResourceFormat")
      false
    end

    # Discovers the .cr source file and 1-based line number corresponding to a custom node/resource class
    def self.find_script_location_for_class(target_cls : String) : Tuple(String, Int32)
      return {"", 1} if is_internal_or_brush_class?(target_cls)
      if cached = @@discovered_script_locations[target_cls]?
        return cached
      end

      proj_root = if !Godot::ProjectSettings.singleton_ptr.null?
                    ps = Godot::ProjectSettings.new(Godot::ProjectSettings.singleton_ptr)
                    ps.call_str("globalize_path", "res://").gsub('\\', '/').chomp('/')
                  else
                    ""
                  end

      decl_regex = /^\s*(?:node|node2d|node3d|resource|resource_card|gdclass|autoload|class)\s+#{Regex.escape(target_cls)}\b/m

      # 1. Check ClassRegistry if script_path points to a valid project/addon file (not internal lapis/unibuilder)
      if entry = ClassRegistry.find(target_cls)
        sp = entry.script_path
        if !sp.empty? && !sp.includes?("/lib/") && !sp.includes?("libgodot") && !sp.includes?("unibuilder") && !sp.includes?("crystal_integration")
          rel = sp.sub(/^res:\/\//, "")
          fs_path = !proj_root.empty? ? "#{proj_root}/#{rel}" : rel
          if File.exists?(fs_path)
            line_num = 1
            begin
              idx = 0
              File.each_line(fs_path) do |l|
                idx += 1
                if l =~ decl_regex
                  line_num = idx
                  break
                end
              end
            rescue
            end
            res = {sp.starts_with?("res://") ? sp : "res://#{rel}", line_num}
            @@discovered_script_locations[target_cls] = res
            @@discovered_script_paths[target_cls] = res[0]
            return res
          end
        end
      end

      src_dir = !proj_root.empty? && Dir.exists?("#{proj_root}/src") ? "#{proj_root}/src" : (Dir.exists?("src") ? "src" : "")

      snake = target_cls.underscore
      candidates = [
        "src/#{snake}.cr",
        "src/#{snake.sub(/_node$/, "")}.cr",
        "src/#{snake.sub(/_mesh$/, "")}.cr",
        "src/#{snake.sub(/^my_/, "")}.cr",
        "src/#{snake.sub(/^my_/, "").sub(/_node$/, "")}.cr",
        "src/#{snake.gsub("_crystal_", "_")}.cr",
        "src/#{snake.sub(/^my_crystal_/, "my_")}.cr",
      ]
      candidates.each do |c|
        rel_c = c.sub(/^src\//, "")
        fs_path = !src_dir.empty? ? "#{src_dir}/#{rel_c}" : c
        actual_fs = File.exists?(fs_path) ? fs_path : (File.exists?(c) ? c : "")
        if !actual_fs.empty? && !actual_fs.includes?("libgodot")
          line_num = 1
          begin
            idx = 0
            File.each_line(actual_fs) do |l|
              idx += 1
              if l =~ decl_regex
                line_num = idx
                break
              end
            end
          rescue
          end
          path = "res://#{c}"
          res = {path, line_num}
          @@discovered_script_locations[target_cls] = res
          @@discovered_script_paths[target_cls] = path
          return res
        end
      end

      # Scan src/**/*.cr and addons/**/*.cr (excluding crystal_integration and unibuilder) for definition matching target_cls
      search_dirs = [] of Tuple(String, String)
      if !src_dir.empty? && Dir.exists?(src_dir)
        search_dirs << {src_dir, "res://src"}
      end
      addons_dir = !proj_root.empty? && Dir.exists?("#{proj_root}/addons") ? "#{proj_root}/addons" : (Dir.exists?("addons") ? "addons" : "")
      if !addons_dir.empty? && Dir.exists?(addons_dir)
        search_dirs << {addons_dir, "res://addons"}
      end

      search_dirs.each do |(s_dir, res_prefix)|
        begin
          Dir.glob("#{s_dir}/**/*.cr") do |file|
            norm = file.gsub('\\', '/')
            next if norm.includes?("/libgodot/") || norm.includes?("/crystal_integration/") || norm.includes?("/unibuilder/")
            content = File.read(file) rescue ""
            if content =~ decl_regex
              line_num = 1
              content.each_line.with_index(1) do |l, idx|
                if l =~ decl_regex
                  line_num = idx
                  break
                end
              end
              res_path = if norm.starts_with?(s_dir)
                           res_prefix + norm[s_dir.size..-1]
                         else
                           "res://#{norm.sub(/^\.\//, "")}"
                         end
              res = {res_path, line_num}
              @@discovered_script_locations[target_cls] = res
              @@discovered_script_paths[target_cls] = res_path
              return res
            end
          end
        rescue
        end
      end

      @@discovered_script_locations[target_cls] = {"", 1}
      @@discovered_script_paths[target_cls] = ""
      {"", 1}
    end

    # Discovers a .cr source file corresponding to a custom node/class
    def self.find_script_path_for_class(target_cls : String) : String
      find_script_location_for_class(target_cls)[0]
    end

    # Resolves the Crystal script path, 1-based line number, class name, parent class, and tool flag for a SceneTree node
    @@class_script_info_cache = Hash(String, NamedTuple(path: String, line: Int32, class_name: String, parent_name: String, is_tool: Bool)?).new

    def self.clear_script_info_cache! : Void
      @@class_script_info_cache.clear
      @@discovered_script_locations.clear
      @@discovered_script_paths.clear
    end

    def self.resolve_cached_class_script_info(cls_name : String, default_parent : String = "Node", default_tool : Bool = false) : NamedTuple(path: String, line: Int32, class_name: String, parent_name: String, is_tool: Bool)?
      return nil if is_internal_or_brush_class?(cls_name)
      if @@class_script_info_cache.has_key?(cls_name)
        return @@class_script_info_cache[cls_name]
      end
      entry = ClassRegistry.find(cls_name)
      # Fast-path built-in Godot engine classes that are not in ClassRegistry and have no discovered script
      if entry.nil? && !@@discovered_script_locations.has_key?(cls_name)
        cdb_ptr = Bridge.get_singleton("ClassDB")
        if !cdb_ptr.null?
          cdb = Godot::ClassDB.new(cdb_ptr)
          if (cdb.class_exists(cls_name) rescue false)
            @@class_script_info_cache[cls_name] = nil
            return nil
          end
        end
      end
      loc = find_script_location_for_class(cls_name)
      if !loc[0].empty?
        cdb_ptr = Bridge.get_singleton("ClassDB")
        cdb = !cdb_ptr.null? ? Godot::ClassDB.new(cdb_ptr) : nil
        parent_name = entry ? entry.parent_name : (cdb ? (cdb.get_parent_class(cls_name) rescue default_parent) : default_parent)
        is_tool = entry ? entry.is_tool : default_tool
        info = {path: loc[0], line: loc[1], class_name: cls_name, parent_name: parent_name, is_tool: is_tool}
        @@class_script_info_cache[cls_name] = info
        return info
      end
      @@class_script_info_cache[cls_name] = nil
      nil
    end

    def self.find_script_info_for_node(node : Godot::Object) : NamedTuple(path: String, line: Int32, class_name: String, parent_name: String, is_tool: Bool)?
      return nil if node.pointer.null?

      # 1. Check the node's own Godot class
      cls_name = node.call_str("get_class") rescue ""
      if info = resolve_cached_class_script_info(cls_name, "Node", false)
        return info
      end

      # 2. If it's a MeshInstance3D, check if its .mesh resource is a custom Crystal resource class (e.g. VaseMesh on Vase/Vase2)
      if cls_name == "MeshInstance3D" || (node.call_bool("is_class", "MeshInstance3D") rescue false)
        if mesh_obj = (node.call_obj("get_mesh") rescue nil)
          if !mesh_obj.pointer.null?
            mesh_cls = mesh_obj.call_str("get_class") rescue ""
            if info = resolve_cached_class_script_info(mesh_cls, "Resource", true)
              return info
            end
          end
        end

        # Also check if node's base name (stripping trailing digits, e.g. "Vase2" -> "Vase") matches "<BaseName>Mesh" in ClassRegistry
        node_name = (node.call_str("get_name") rescue "").sub(/\d+$/, "").strip
        if !node_name.empty?
          candidate_mesh_cls = "#{node_name}Mesh"
          if ClassRegistry.find(candidate_mesh_cls) || @@discovered_script_locations.has_key?(candidate_mesh_cls)
            if info = resolve_cached_class_script_info(candidate_mesh_cls, "Resource", true)
              return info
            end
          end
        end
      end

      nil
    rescue
      nil
    end

    # Automatically links this node's registered CrystalScript resource if running inside the Godot Editor
    def link_class_script : Void
      return unless Godot.editor_hint?
      return if @pointer.null? || @_script_linked
      return if self.is_a?(Godot::Script) || self.class.name.includes?("Script") || self.class.name.includes?("Plugin")

      # Guard against linking script to nodes that are not inside the active scene tree (prevents 'Cannot get path of node' error)
      is_node = self.call_bool("is_class", "Node") rescue false
      if is_node
        return unless (self.call_bool("is_inside_tree") rescue false)
      end

      @_script_linked = true

      curr_script = self.get_script
      return if !curr_script.null?

      c_name = self.class.name.split("::").last
      entry = ClassRegistry.find(c_name)
      if !entry
        godot_cls = self.call_str("get_class") rescue ""
        entry = ClassRegistry.find(godot_cls) unless godot_cls.empty?
      end

      target_cls = if entry
                     entry.class_name
                   else
                     godot_cls = self.call_str("get_class") rescue ""
                     (!godot_cls.empty? && godot_cls != "Node" && godot_cls != "Object") ? godot_cls : c_name
                   end
      return if target_cls.empty? || target_cls.includes?("Script") || target_cls.includes?("Plugin") || target_cls == "Node" || target_cls == "Object"

      # Native GDExtension classes registered in ClassRegistry or ClassDB expose their properties
      # and virtual methods directly via ClassDB (`_instance_create` returns null for native classes).
      # Calling `set_script` on them causes Godot's `Object::set_script` to reject the null script instance
      # and emit `notify_property_list_changed()`, which tears down active Inspector input fields.
      return if entry
      cdb_ptr = Bridge.get_singleton("ClassDB")
      if !cdb_ptr.null?
        return if (Bridge.object_call_ret_bool(cdb_ptr, "class_exists", target_cls) rescue false)
      end

      path = Godot::Object.find_script_path_for_class(target_cls)
      return if path.empty? || path == "res://" || path == "res:///"

      parent_name = "Node"
      if !cdb_ptr.null?
        cdb = Godot::ClassDB.new(cdb_ptr)
        parent_name = cdb.get_parent_class(target_cls) rescue "Node"
      end

      if script = ClassRegistry.get_or_load_script(path, target_cls, parent_name, false)
        self.call("set_script", script)
        self.call("update_configuration_warnings") rescue nil
      end
    rescue ex
      Godot.print("[LibGodot] Notice: could not link script for #{self.class.name}: #{ex.message}")
    end

    # Virtual method and property dispatch hooks overridden by class registration macros.
    # Delta timestep is received with 64-bit precision (`Float64`).
    def _godot_call_virtual(method_name : String, delta : Float64) : Void
    end

    # Lifecycle callback called when the node enters the tree hierarchy.
    def _enter_tree : Void
    end

    # Lifecycle callback called when the node exits the tree hierarchy.
    def _exit_tree : Void
    end

    # Lifecycle callback called when the node enters the active scene tree.
    def _ready : Void
    end

    # Per-frame process callback receiving delta timestep in seconds (`Float64`).
    def _process(delta : Float64) : Void
    end

    # Fixed-rate physics process callback receiving delta timestep in seconds (`Float64`).
    def _physics_process(delta : Float64) : Void
    end

    # Invoked by the GDExtension bridge when setting an exposed `@export` property.
    def _godot_set_property(prop_name : String, val_ptr : Void*) : Void
    end

    # Invoked by the GDExtension bridge when retrieving an exposed `@export` property.
    def _godot_get_property(prop_name : String, ret_ptr : Void*) : Void
    end

    # Checks if this object class overrides a generic virtual method.
    def self._godot_has_virtual_method(method_name : String) : Bool
      false
    end

    # Dispatches generic virtual methods with raw arguments and return buffer.
    def _godot_call_virtual_with_data(method_name : String, args : Void**, ret : Void*) : Void
    end

    # Dispatches inspector tool button clicks on this object.
    def _godot_call_tool_button(button_name : String) : Void
    end

    # Binds declarative class-level `on_signal` and `@[OnSignal]` callbacks to `StaticSignalTable` slots.
    # Invokes `_godot_bind_static_signals_impl` synthesized by the `node` and `gmodule` macros.
    @[ZeroAllocation]
    def _godot_bind_static_signals(force : Bool = false) : Void
      tid = signal_target_id
      return if !force && @_static_signals_bound_tid == tid
      if @_static_signals_bound_tid != 0_u64 && @_static_signals_bound_tid != tid
        ::Lapis::Core::StaticSignalTable.global.clear_emitter(@_static_signals_bound_tid)
      end
      @_static_signals_bound_tid = tid
      _godot_bind_static_signals_impl(tid)
    end

    # Internal hook overridden by `node` and `gmodule` macros to bind compile-time typed procs to `StaticSignalTable`.
    @[ZeroAllocation]
    def _godot_bind_static_signals_impl(tid : UInt64) : Void
    end

    # Explicitly rebinds all declarative `on_signal` and `@[OnSignal]` callbacks to `StaticSignalTable` slots.
    @[ZeroAllocation]
    def rebind_static_signals! : Void
      _godot_bind_static_signals(force: true)
    end

    # Emits a parameterless signal on this Godot object with zero GC heap allocations.
    @[ZeroAllocation]
    @[HotPath]
    def emit_signal(name : String) : Void
      return unless ensure_operation_allowed!("emit_signal")
      ::Godot::SignalSpy.record(self.class.name, name, 0)
      tid = signal_target_id
      ::Lapis::Core::StaticSignalTable.global.emit_standalone_zero_arg(tid, name)
      if !@pointer.null? && Bridge.available?
        Bridge.emit_signal(@pointer, name)
      else
        Godot.notify_signal(tid, name, Godot::EMPTY_VARIANT_ARGS)
      end
    end

    # Emits a signal with variable arguments on this Godot object.
    def emit_signal(name : String, *args) : Void
      return unless ensure_operation_allowed!("emit_signal")
      ::Godot::SignalSpy.record(self.class.name, name, args.size)
      if !@pointer.null? && Bridge.available?
        Bridge.emit_signal(@pointer, name, *args)
      else
        tid = signal_target_id
        if Godot.has_signal_subscribers?(tid, name)
          var_args = args.map { |a| Variant.new(a) }.to_a
          Godot.notify_signal(tid, name, var_args)
        end
      end
    end

    # Cooperatively awaits a signal emitted on this object.
    # Returns `AwaitStatus(Array(Variant))` indicating completion or timeout.
    def await_signal(signal_name : String | Symbol, timeout_sec : Float64? = nil) : AwaitStatus(::Array(Variant))
      Godot.await(self, signal_name.to_s, timeout_sec)
    end

    def await_signal(signal_name : String | Symbol, timeout_sec : Number) : AwaitStatus(::Array(Variant))
      await_signal(signal_name, timeout_sec.to_f64)
    end

    # Cooperatively awaits a signal emitted on this object, raising `TimeoutError` if timeout expires.
    def await_signal!(signal_name : String | Symbol, timeout_sec : Float64? = nil) : ::Array(Variant)
      Godot.await!(self, signal_name.to_s, timeout_sec)
    end

    def await_signal!(signal_name : String | Symbol, timeout_sec : Number) : ::Array(Variant)
      await_signal!(signal_name, timeout_sec.to_f64)
    end

    # Cooperatively awaits a signal emitted on this object, returning nil if timeout expires.
    def await_signal?(signal_name : String | Symbol, timeout_sec : Float64? = nil) : ::Array(Variant)?
      Godot.await?(self, signal_name.to_s, timeout_sec)
    end

    def await_signal?(signal_name : String | Symbol, timeout_sec : Number) : ::Array(Variant)?
      await_signal?(signal_name, timeout_sec.to_f64)
    end

    # Returns a bound signal representation for the named signal.
    # Enables idiomatic usage: `enemy.signal("died").await` or `button.signal(:pressed).connect { ... }`.
    def signal(name : String) : Godot::BoundSignal
      Godot::BoundSignal.new(self, name)
    end

    # Returns a bound signal representation for the named signal symbol.
    def signal(sym : Symbol) : Godot::BoundSignal
      signal(sym.to_s)
    end

    # Calls the named method on the object during idle time.
    def call_deferred(method : String, *args) : Void*
      return Pointer(Void).null unless ensure_operation_allowed!("call_deferred")
      return Pointer(Void).null if @pointer.null?
      Bridge.object_call_deferred(@pointer, method, *args)
      Pointer(Void).null
    end

    # Calls the named method on the object with variable arguments, returning the result as a `Godot::Variant`.
    # If this wrapper points to a live Crystal subclass instance, dispatches polymorphically through it.
    def call(method : String, *args) : Variant
      return Variant.new(nil) unless ensure_operation_allowed!("call")
      target = (!@pointer.null? && (alive = Bridge.find_alive_instance(@pointer))) ? alive : self
      if args.size == 0
        return Variant.new(nil) if target._godot_dispatch_crystal_0(method)
      elsif args.size == 1
        if (v0 = Variant.from_any?(args[0]?)) && target._godot_dispatch_crystal_1(method, v0)
          return Variant.new(nil)
        end
      elsif args.size == 2
        if (v0 = Variant.from_any?(args[0]?)) && (v1 = Variant.from_any?(args[1]?)) && target._godot_dispatch_crystal_2(method, v0, v1)
          return Variant.new(nil)
        end
      end
      return Variant.new(nil) if @pointer.null?
      Bridge.object_call_ret_variant(@pointer, method, *args)
    end

    # Calls the named method on the object with an array of Variants, returning the result as a `Godot::Variant`.
    def call(method : String, args : ::Array(Variant)) : Variant
      return Variant.new(nil) unless ensure_operation_allowed!("call")
      case args.size
      when 0
        call(method)
      when 1
        call(method, args[0].raw)
      when 2
        call(method, args[0].raw, args[1].raw)
      when 3
        call(method, args[0].raw, args[1].raw, args[2].raw)
      when 4
        call(method, args[0].raw, args[1].raw, args[2].raw, args[3].raw)
      else
        call(method, args[0].raw, args[1].raw, args[2].raw, args[3].raw, args[4].raw)
      end
    end

    # Dynamically sets a property value on this object.
    def set(property : String | Symbol, value : T) : Void forall T
      return unless ensure_operation_allowed!("set")
      if !@pointer.null?
        call("set", property.to_s, value)
      end
    end

    # Attaches or detaches a Godot Script (e.g. `Godot::GDScript` or `Godot::Script`) on this object.
    def set_script(script : Godot::Object?) : Void
      return unless ensure_operation_allowed!("set_script")
      return unless engine_backed?
      if script && !script.live_pointer.null?
        Bridge.object_call(@pointer, "set_script", script)
      else
        call("set_script", nil)
      end
    end

    # Sets arbitrary metadata on this object with automatic Variant conversion.
    #
    # Supports both `String` and `Symbol` keys.
    #
    # ### Example:
    # ```crystal
    # node.set_meta(:enemy_tier, 3)
    # node.set_meta("spawner_id", "wave_01")
    # ```
    def set_meta(key : String | Symbol, value : String | Int32 | Int64 | Float32 | Float64 | Bool | Symbol | Vector2 | Vector2i | Vector3 | Vector3i | Color | Transform3D | Basis | AABB | Quaternion | Plane | Rect2) : Void
      return unless ensure_operation_allowed!("set_meta")
      if engine_backed?
        call("set_meta", key.to_s, value)
      end
    end

    def set_meta(key : String | Symbol, value : Godot::Object) : Void
      return unless ensure_operation_allowed!("set_meta")
      if engine_backed?
        Bridge.object_call(@pointer, "set_meta", key.to_s, value)
      end
    end

    def set_meta(name : String, value : Pointer(Void)) : Void
      return unless ensure_operation_allowed!("set_meta")
      if engine_backed?
        call("set_meta", name, value.address.to_i64)
      end
    end

    def set_meta(key : Symbol, value : Pointer(Void)) : Void
      set_meta(key.to_s, value)
    end

    def set_meta(key : String | Symbol, value : Variant) : Void
      return unless ensure_operation_allowed!("set_meta")
      if engine_backed?
        call("set_meta", [Variant.new(key.to_s), value])
      end
    end

    def get_meta(name : String, default : Pointer(Void)? = nil) : Pointer(Void)
      fallback = default || Pointer(Void).null
      return fallback unless ensure_operation_allowed!("get_meta")
      return fallback unless engine_backed?
      return fallback unless has_meta(name)
      addr = call_i64("get_meta", name)
      return Pointer(Void).new(addr.to_u64) if addr != 0_i64
      ptr = Bridge.object_call_ret_object(@pointer, "get_meta", name)
      if !ptr.null? && Bridge.object_is_class(ptr, "RefCounted")
        Bridge.unref_raw_once(ptr)
      end
      !ptr.null? ? ptr : fallback
    end

    def get_meta(key : Symbol, default : Pointer(Void)? = nil) : Pointer(Void)
      get_meta(key.to_s, default)
    end

    def get_meta_vector2(key : String | Symbol, default : Vector2 = Vector2.zero) : Vector2
      return default unless ensure_operation_allowed!("get_meta_vector2")
      return default unless engine_backed?
      return default unless has_meta(key)
      mb = ObjectHandcraftedBinds.mb_get_meta
      sn_0 = Bridge.make_string_name(key.to_s)
      def_var = StaticArray(UInt8, 24).new(0_u8)
      arg_1 = def_var.to_unsafe.as(Void*)
      args = StaticArray[sn_0, arg_1]
      ret_var = StaticArray(UInt8, 24).new(0_u8)
      godot_ptrcall(mb, @pointer, args.to_unsafe.as(Void**), ret_var.to_unsafe.as(Void*))
      v2 = default
      Bridge.type_from_variant(5, pointerof(v2).as(Void*), ret_var.to_unsafe.as(Void*))
      v2
    ensure
      Bridge.variant_destroy(ret_var.to_unsafe.as(Void*)) if ret_var
      Bridge.free_string_name(sn_0) if sn_0
    end

    def get_meta_vector3(key : String | Symbol, default : Vector3 = Vector3.zero) : Vector3
      return default unless ensure_operation_allowed!("get_meta_vector3")
      return default unless engine_backed?
      return default unless has_meta(key)
      mb = ObjectHandcraftedBinds.mb_get_meta
      sn_0 = Bridge.make_string_name(key.to_s)
      def_var = StaticArray(UInt8, 24).new(0_u8)
      arg_1 = def_var.to_unsafe.as(Void*)
      args = StaticArray[sn_0, arg_1]
      ret_var = StaticArray(UInt8, 24).new(0_u8)
      godot_ptrcall(mb, @pointer, args.to_unsafe.as(Void**), ret_var.to_unsafe.as(Void*))
      v3 = default
      Bridge.type_from_variant(9, pointerof(v3).as(Void*), ret_var.to_unsafe.as(Void*))
      v3
    ensure
      Bridge.variant_destroy(ret_var.to_unsafe.as(Void*)) if ret_var
      Bridge.free_string_name(sn_0) if sn_0
    end

    def get_meta_transform3d(key : String | Symbol, default : Transform3D = Transform3D.identity) : Transform3D
      return default unless ensure_operation_allowed!("get_meta_transform3d")
      return default unless engine_backed?
      return default unless has_meta(key)
      mb = ObjectHandcraftedBinds.mb_get_meta
      sn_0 = Bridge.make_string_name(key.to_s)
      def_var = StaticArray(UInt8, 24).new(0_u8)
      arg_1 = def_var.to_unsafe.as(Void*)
      args = StaticArray[sn_0, arg_1]
      ret_var = StaticArray(UInt8, 24).new(0_u8)
      godot_ptrcall(mb, @pointer, args.to_unsafe.as(Void**), ret_var.to_unsafe.as(Void*))
      xf = default
      Bridge.type_from_variant(18, pointerof(xf).as(Void*), ret_var.to_unsafe.as(Void*))
      xf
    ensure
      Bridge.variant_destroy(ret_var.to_unsafe.as(Void*)) if ret_var
      Bridge.free_string_name(sn_0) if sn_0
    end

    def get_meta_color(key : String | Symbol, default : Color = Color::WHITE) : Color
      return default unless ensure_operation_allowed!("get_meta_color")
      return default unless engine_backed?
      return default unless has_meta(key)
      mb = ObjectHandcraftedBinds.mb_get_meta
      sn_0 = Bridge.make_string_name(key.to_s)
      def_var = StaticArray(UInt8, 24).new(0_u8)
      arg_1 = def_var.to_unsafe.as(Void*)
      args = StaticArray[sn_0, arg_1]
      ret_var = StaticArray(UInt8, 24).new(0_u8)
      godot_ptrcall(mb, @pointer, args.to_unsafe.as(Void**), ret_var.to_unsafe.as(Void*))
      col = default
      Bridge.type_from_variant(20, pointerof(col).as(Void*), ret_var.to_unsafe.as(Void*))
      col
    ensure
      Bridge.variant_destroy(ret_var.to_unsafe.as(Void*)) if ret_var
      Bridge.free_string_name(sn_0) if sn_0
    end

    # Retrieves boolean metadata stored on this object, or `default` if not set.
    def get_meta_bool(key : String | Symbol, default : Bool = false) : Bool
      return default unless ensure_operation_allowed!("get_meta_bool")
      return default unless engine_backed?
      return default unless has_meta(key)
      call_bool("get_meta", key.to_s)
    end

    # Retrieves string metadata stored on this object, or `default` if not set.
    #
    # ### Example:
    # ```crystal
    # id = node.get_meta_str(:spawner_id)
    # ```
    def get_meta_str(key : String | Symbol, default : String = "") : String
      return default unless ensure_operation_allowed!("get_meta_str")
      return default unless engine_backed?
      return default unless has_meta(key)
      call_str("get_meta", key.to_s)
    end

    # Retrieves integer metadata stored on this object as an `Int64`, or `default` if not set.
    #
    # ### Example:
    # ```crystal
    # tier = node.get_meta_i64(:enemy_tier)
    # ```
    def get_meta_i64(key : String | Symbol, default : Int64 = 0_i64) : Int64
      return default unless ensure_operation_allowed!("get_meta_i64")
      return default unless engine_backed?
      return default unless has_meta(key)
      call_i64("get_meta", key.to_s)
    end

    # Retrieves integer metadata stored on this object as an `Int32`, or `default` if not set.
    def get_meta_i32(key : String | Symbol, default : Int32 = 0_i32) : Int32
      get_meta_i64(key, default.to_i64).to_i32
    end

    # Retrieves floating-point metadata stored on this object as a `Float64`, or `default` if not set.
    #
    # ### Example:
    # ```crystal
    # multiplier = node.get_meta_f64(:difficulty_multiplier)
    # ```
    def get_meta_f64(key : String | Symbol, default : Float64 = 0.0) : Float64
      return default unless ensure_operation_allowed!("get_meta_f64")
      return default unless engine_backed?
      return default unless has_meta(key)
      call_f64("get_meta", key.to_s)
    end

    # Retrieves floating-point metadata stored on this object as a `Float32`, or `default` if not set.
    def get_meta_f32(key : String | Symbol, default : Float32 = 0.0_f32) : Float32
      get_meta_f64(key, default.to_f64).to_f32
    end

    # Safely stores a reference to a `Godot::Object` in metadata using its monotonic 64-bit ObjectDB `instance_id`.
    # Passing `nil` or a disposed object removes the metadata entry.
    def set_meta_object(key : String | Symbol, obj : Godot::Object?) : Void
      return unless ensure_operation_allowed!("set_meta_object")
      return unless engine_backed?
      if obj.nil? || !obj.alive?
        remove_meta(key.to_s) if has_meta(key.to_s)
      else
        iid = obj.instance_id > 0_u64 ? obj.instance_id : Bridge.get_instance_id(obj.pointer)
        set_meta(key.to_s, iid.to_i64)
      end
    end

    # Safely retrieves a `Godot::Object` from metadata by validating its 64-bit ObjectDB `instance_id`
    # (or direct object Variant) and resolving any live Crystal subclass instance.
    def get_meta_object(key : String | Symbol, type : T.class = Godot::Object) : T? forall T
      return nil unless ensure_operation_allowed!("get_meta_object")
      return nil unless engine_backed?
      return nil unless has_meta(key.to_s)
      raw_id = call_i64("get_meta", key.to_s)
      if raw_id != 0_i64
        u_id = raw_id.to_u64
        if Bridge.is_instance_valid(u_id)
          ptr = Bridge.instance_from_id(u_id)
          if !ptr.null?
            if alive = Bridge.find_alive_instance(ptr)
              return alive.as?(T) || alive.as_a?(T)
            end
            return T.new(ptr)
          end
        end
        ptr = Pointer(Void).new(u_id)
        if alive = Bridge.find_alive_instance(ptr)
          return alive.as?(T) if alive.alive?
        end
        return nil
      end
      ptr = Bridge.object_call_ret_object(@pointer, "get_meta", key.to_s)
      return nil if ptr.null?
      {% if T <= ::Godot::RefCounted %}
        RefCounted._wrap_returned_ref_or_nil(T, ptr)
      {% elsif T == ::Godot::Object %}
        if Bridge.object_is_class(ptr, "RefCounted")
          RefCounted._wrap_returned_ref_or_nil(RefCounted, ptr).try(&.as(T))
        elsif alive = Bridge.find_alive_instance(ptr)
          alive.as?(T) || alive.as_a?(T)
        else
          T.new(ptr)
        end
      {% else %}
        if alive = Bridge.find_alive_instance(ptr)
          return alive.as?(T) || alive.as_a?(T)
        end
        T.new(ptr)
      {% end %}
    end

    # Returns `true` if this object has metadata stored under `key`.
    #
    # ### Example:
    # ```crystal
    # if node.has_meta(:quest_target)
    #   highlight_target(node)
    # end
    # ```
    def has_meta(key : String | Symbol) : Bool
      return false unless ensure_operation_allowed!("has_meta")
      return false unless engine_backed?
      call_bool("has_meta", key.to_s)
    end

    # Removes the metadata entry under `key` from this object.
    #
    # ### Example:
    # ```crystal
    # node.remove_meta(:temporary_status)
    # ```
    def remove_meta(key : String | Symbol) : Void
      return unless ensure_operation_allowed!("remove_meta")
      if !@pointer.null?
        call("remove_meta", key.to_s)
      end
    end

    # Calls the named method and returns an Object/Node (or nil if null)
    def call_obj(method : String, *args) : Node?
      return nil unless ensure_operation_allowed!("call_obj")
      return nil if @pointer.null?
      ptr = Bridge.object_call_ret_object(@pointer, method, *args)
      return nil if ptr.null?
      if Bridge.object_is_class(ptr, "RefCounted")
        rc = RefCounted._wrap_returned_ref(RefCounted, ptr)
        return nil if rc._null_engine_return?
        node = Node.new(ptr)
        node._held_ref = rc
        return node
      end
      if inst = Bridge.find_alive_instance(ptr)
        if node = inst.as?(Node)
          return node
        end
      end
      Node.new(ptr)
    end

    # Calls the named method and returns the result cast to T (or nil if null)
    def call_obj_as(type : T.class, method : String, *args) : T? forall T
      return nil unless ensure_operation_allowed!("call_obj_as")
      return nil if @pointer.null?
      ptr = Bridge.object_call_ret_object(@pointer, method, *args)
      return nil if ptr.null?
      {% if T <= ::Godot::RefCounted %}
        RefCounted._wrap_returned_ref_or_nil(T, ptr)
      {% elsif T == ::Godot::Object %}
        if Bridge.object_is_class(ptr, "RefCounted")
          RefCounted._wrap_returned_ref_or_nil(RefCounted, ptr).try(&.as(T))
        elsif inst = Bridge.find_alive_instance(ptr)
          inst.as?(T) || T.new(ptr)
        else
          T.new(ptr)
        end
      {% else %}
        if Bridge.object_is_class(ptr, "RefCounted")
          Bridge.unref_raw_once(ptr)
        end
        if inst = Bridge.find_alive_instance(ptr)
          if casted = inst.as?(T)
            return casted
          end
        end
        T.new(ptr)
      {% end %}
    end

    # Calls the named method and returns the result as Int64
    def call_i64(method : String, *args) : Int64
      return 0_i64 unless ensure_operation_allowed!("call_i64")
      return 0_i64 if @pointer.null?
      Bridge.object_call_ret_int(@pointer, method, *args)
    end

    # Calls the named method and returns the result as Float64
    def call_f64(method : String, *args) : Float64
      return 0.0 unless ensure_operation_allowed!("call_f64")
      return 0.0 if @pointer.null?
      Bridge.object_call_ret_float(@pointer, method, *args)
    end

    # Calls the named method and returns the result as Bool
    def call_bool(method : String, *args) : Bool
      return false unless ensure_operation_allowed!("call_bool")
      return false if @pointer.null?
      Bridge.object_call_ret_bool(@pointer, method, *args)
    end

    # Calls the named method and returns the result as String
    def call_str(method : String, *args) : String
      return "" unless ensure_operation_allowed!("call_str")
      return "" if @pointer.null?
      Bridge.object_call_ret_string(@pointer, method, *args)
    end

    # Fluent inline configuration block yielding self and returning self
    def build(&block : self -> Void) : self
      with self yield self
      self
    end

    # Fluent configuration block alias
    def configure(&block : self -> Void) : self
      with self yield self
      self
    end

    # Connects a callback proc to the named signal.
    def connect(signal_name : String, flags : ::Godot::ConnectFlags = ::Godot::ConnectFlags::None, callback : Proc(::Array(Variant), Void)? = nil, receiver : Godot::Object? = nil) : SignalSubscription
      unless ensure_operation_allowed!("connect")
        sub = SignalSubscription.new(signal_target_id, signal_name, flags, callback, receiver)
        sub.mark_unsubscribed!
        return sub
      end
      resolved_receiver = receiver || ::Godot.infer_signal_receiver(self, callback.try(&.closure_data))
      sub = Godot.subscribe_signal(signal_target_id, signal_name, flags, callback, resolved_receiver)
      if !@pointer.null? && @instance_id > 0
        Bridge.object_connect_signal(@pointer, signal_name, flags.value)
      end
      sub
    end

    # Connects a callback block accepting Array(Variant) to the named signal.
    def connect(signal_name : String, flags : ::Godot::ConnectFlags = ::Godot::ConnectFlags::None, receiver : Godot::Object? = nil, &block : ::Array(Variant) -> Void) : SignalSubscription
      unless ensure_operation_allowed!("connect")
        sub = SignalSubscription.new(signal_target_id, signal_name, flags, block, receiver)
        sub.mark_unsubscribed!
        return sub
      end
      resolved_receiver = receiver || ::Godot.infer_signal_receiver(self, block.closure_data)
      sub = Godot.subscribe_signal(signal_target_id, signal_name, flags, block, resolved_receiver)
      if !@pointer.null? && @instance_id > 0
        Bridge.object_connect_signal(@pointer, signal_name, flags.value)
      end
      sub
    end

    # Connects a callback block to the named signal symbol.
    def connect(signal_name : Symbol, flags : ::Godot::ConnectFlags = ::Godot::ConnectFlags::None, &block : ::Array(Variant) -> Void) : SignalSubscription
      connect(signal_name.to_s, flags, &block)
    end

    # Connects a one-shot callback block to the named signal (backwards compatibility).
    def connect_one_shot(signal_name : String, &block : ::Array(Variant) -> Void) : SignalSubscription
      connect(signal_name, flags: ::Godot::ConnectFlags::OneShot, &block)
    end

    # Connects the named signal to a method call on a listener target by symbol name.
    def connect(signal_name : String, listener_target : Godot::Object, method_name : Symbol, flags : ::Godot::ConnectFlags = ::Godot::ConnectFlags::None) : SignalSubscription
      signal(signal_name).connect(listener_target, method_name, flags)
    end

    # Disconnects all signal subscriptions for the named signal on this object.
    def disconnect(signal_name : String) : Void
      tid = signal_target_id
      ::Lapis::Core::StaticSignalTable.global.clear_signal(tid, signal_name)
      key = {tid, signal_name}
      Godot.signal_subs_mutex.synchronize do
        if list = Godot.signal_subs.delete(key)
          list.each(&.mark_unsubscribed!)
        end
      end
      if !@pointer.null? && @instance_id > 0
        Bridge.object_disconnect_signal(@pointer, signal_name)
      end
    end

    # Disconnects all subscriptions for the specified signal (Symbol overload)
    def disconnect(signal_name : Symbol) : Void
      disconnect(signal_name.to_s)
    end

    # Disconnects all subscriptions for the specified signal, returning self
    def disconnect_all(signal_name : String | Symbol) : self
      disconnect(signal_name.to_s)
      self
    end

    # Disconnects all subscriptions across ALL signals on this object, returning self
    def disconnect_all : self
      tid = signal_target_id
      @_static_signals_bound_tid = 0_u64
      ::Lapis::Core::StaticSignalTable.global.clear_emitter(tid)
      keys_to_delete = [] of Tuple(UInt64, String)
      Godot.signal_subs_mutex.synchronize do
        Godot.signal_subs.each_key do |k|
          keys_to_delete << k if k[0] == tid
        end
        keys_to_delete.each do |k|
          if list = Godot.signal_subs.delete(k)
            list.each(&.mark_unsubscribed!)
          end
        end
      end
      if !@pointer.null? && @instance_id > 0
        keys_to_delete.each do |k|
          Bridge.object_disconnect_signal(@pointer, k[1])
        end
      end
      self
    end

    # Emits the named signal with arguments, returning self
    def emit(signal_name : String | Symbol, *args) : self
      emit_signal(signal_name.to_s, *args)
      self
    end

    # Emits a bound or typed signal with arguments, returning self
    def emit(signal : BoundSignal, *args) : self
      signal.emit(*args)
      self
    end

    # Returns true if this object or its registered class defines the given signal.
    def has_signal?(signal_name : String) : Bool
      return false unless ensure_operation_allowed!("has_signal?")
      if !@pointer.null? && @instance_id > 0
        return true if has_signal(signal_name)
      end
      class_name = self.class.name.split("::").last
      if entry = Godot::ClassRegistry.find(class_name)
        return true if entry.signals.any? { |s| s.name == signal_name }
      end
      tid = signal_target_id
      return true if ::Lapis::Core::StaticSignalTable.global.has_listeners?(tid, signal_name)
      key = {tid, signal_name}
      Godot.signal_subs_mutex.synchronize do
        return true if Godot.signal_subs.has_key?(key)
      end
      false
    end

    # Returns the count of active subscriptions for the given signal on this object.
    def signal_connection_count(signal_name : String) : Int32
      tid = signal_target_id
      key = {tid, signal_name}
      count = 0
      Godot.signal_subs_mutex.synchronize do
        if list = Godot.signal_subs[key]?
          list.each do |sub|
            count += 1 if sub.active?
          end
        end
      end
      count + ::Lapis::Core::StaticSignalTable.global.standalone_listener_count(tid, signal_name)
    end

    # Prints a message to Godot's debug console.
    def print(*args)
      Godot.print(*args)
    end

    # Prints an error message to Godot's error console.
    def printerr(*args)
      Godot.printerr(*args)
    end

    # Prints a message to Godot's debug console.
    def puts(*args)
      Godot.print(*args)
    end

    def to_s(io : IO) : Void
      io << "<Godot::" << self.class.name << " #" << @instance_id << " @" << @pointer << ">"
    end

    def inspect(io : IO) : Void
      to_s(io)
    end
  end

  # Base class for reference-counted engine objects.
end
