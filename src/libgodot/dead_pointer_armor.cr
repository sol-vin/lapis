module Godot
  # ===========================================================================
  # Automatic Dead-Pointer & Null-Wrapper Armor Policy Engine
  # ===========================================================================
  # Governs how Lapis handles operations dispatched against Godot objects whose
  # native C++ instances have been freed or destroyed in ObjectDB:
  #
  #   - Absorb (default): Scrubs the wrapper's dangling `@pointer` to null,
  #     marks `@destroyed = true`, increments telemetry, and safely returns the
  #     method's default/zero value (or `T._null_return`) without crashing or raising.
  #   - Warn (`-Dwarn_dead_pointers`): Same safe absorption as `Absorb`, plus
  #     emits a deduplicated warning (with tombstone provenance when enabled).
  #   - Raise (`-Dstrict_dead_pointers`): Scrubs `@pointer` and immediately
  #     raises `Godot::DisposedObjectError` for strict fail-fast debugging.
  #
  # Explicit lifecycle assertions (`Object#check_alive!`, `await!`, `AwaitStatus#value!`)
  # always raise `Godot::DisposedObjectError` regardless of the global policy.
  module DeadPointerArmor
    enum Policy
      Absorb
      Warn
      Raise
    end

    DEFAULT_POLICY = {% if flag?(:strict_dead_pointers) %}
                       Policy::Raise
                     {% elsif flag?(:warn_dead_pointers) %}
                       Policy::Warn
                     {% else %}
                       Policy::Absorb
                     {% end %}

    MAX_WARNED_IDS = 512

    class_property policy : Policy = DEFAULT_POLICY

    @[ThreadLocal]
    @@thread_policy_override : Policy? = nil

    @@absorbed_count = Atomic(UInt64).new(0_u64)
    @@warn_mutex = ::Thread::Mutex.new
    @@warned_ids = Set(UInt64).new

    # Returns the active policy for the current thread/fiber (honoring `with_policy` scopes).
    @[AlwaysInline]
    def self.current_policy : Policy
      @@thread_policy_override || @@policy
    end

    # Total number of dead-pointer dispatches intercepted and scrubbed by the armor layer.
    @[AlwaysInline]
    def self.absorbed_count : UInt64
      @@absorbed_count.get
    end

    # Resets telemetry counters and deduplicated warning history.
    def self.reset_stats! : Void
      @@absorbed_count.set(0_u64)
      @@warn_mutex.synchronize do
        @@warned_ids.clear
      end
    end

    # Restores default policy and clears all thread overrides and telemetry stats.
    def self.reset! : Void
      @@policy = DEFAULT_POLICY
      @@thread_policy_override = nil
      reset_stats!
    end

    # Temporarily overrides the dead-pointer policy for the duration of the block on the current thread.
    def self.with_policy(temp_policy : Policy, &)
      prev = @@thread_policy_override
      @@thread_policy_override = temp_policy
      begin
        yield
      ensure
        @@thread_policy_override = prev
      end
    end

    # Symbol convenience overload (`:absorb`, `:warn`, `:raise`).
    def self.with_policy(mode : Symbol, &)
      resolved = case mode
                 when :absorb, :silent, :noop
                   Policy::Absorb
                 when :warn, :log
                   Policy::Warn
                 when :raise, :strict
                   Policy::Raise
                 else
                   raise ArgumentError.new("Unknown DeadPointerArmor policy #{mode.inspect} (expected :absorb, :warn, or :raise)")
                 end
      with_policy(resolved) { yield }
    end

    # Invoked whenever an engine operation detects that a previously engine-backed wrapper is now dead.
    def self.handle_dead_access!(instance_id : UInt64, class_name : String = "Godot::Object", operation : String = "") : Void
      @@absorbed_count.add(1_u64)

      case current_policy
      when Policy::Absorb
        return
      when Policy::Warn
        should_log = true
        if instance_id != 0_u64
          @@warn_mutex.synchronize do
            if @@warned_ids.includes?(instance_id)
              should_log = false
            else
              @@warned_ids.clear if @@warned_ids.size >= MAX_WARNED_IDS
              @@warned_ids.add(instance_id)
            end
          end
        end
        if should_log
          op_suffix = operation.empty? ? "" : " during '#{operation}'"
          msg = if ::Godot::TombstoneTracker.enabled? && instance_id != 0_u64
                  "[DeadPointerArmor] #{::Godot::TombstoneTracker.format_disposed_message(instance_id)}#{op_suffix}"
                else
                  "[DeadPointerArmor] Absorbed call#{op_suffix} on freed #{class_name} (instance ID: #{instance_id})"
                end
          ::Godot::Bridge.warning("DeadPointerArmor", msg, "handle_dead_access!", __FILE__, __LINE__)
        end
      when Policy::Raise
        if ::Godot::TombstoneTracker.enabled? && instance_id != 0_u64
          msg = ::Godot::TombstoneTracker.format_disposed_message(instance_id)
          raise ::Godot::DisposedObjectError.new(instance_id, msg)
        else
          raise ::Godot::DisposedObjectError.new(instance_id)
        end
      end
    end
  end
end
