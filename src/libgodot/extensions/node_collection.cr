# =============================================================================
# Collection Filtering Extensions & Automatic Live Registries for Godot Objects
# =============================================================================

class Array(T)
  # Filters the collection and downcasts all elements matching type U into an Array(U)
  def filter_as(type : U.class) : ::Array(U) forall U
    res = ::Array(U).new
    each do |item|
      if item.is_a?(Godot::Object)
        if typed = item.as_a?(U)
          res << typed
        end
      elsif item.is_a?(U)
        res << item
      end
    end
    res
  end

  # In-place removes any `Godot::Object` elements that have been freed or are null engine returns.
  # When `exclude_queued` is true, also removes engine-backed nodes queued for deletion (`queue_free`).
  def prune_dead!(exclude_queued : Bool = false) : self
    reject! do |item|
      if item.is_a?(Godot::Object)
        !item.active? || (exclude_queued && item.engine_backed? && item.queued_for_deletion_fast?)
      else
        item.nil?
      end
    end
    self
  end

  # Returns a new Array containing only active (non-freed, non-null) elements.
  def select_alive(exclude_queued : Bool = false) : ::Array(T)
    self.select do |item|
      if item.is_a?(Godot::Object)
        item.active? && !(exclude_queued && item.engine_backed? && item.queued_for_deletion_fast?)
      else
        !item.nil?
      end
    end
  end

  # Yields each active (non-freed, non-null) element in the array.
  def each_alive(exclude_queued : Bool = false, & : T ->) : Void
    each do |item|
      if item.is_a?(Godot::Object)
        next unless item.active?
        next if exclude_queued && item.engine_backed? && item.queued_for_deletion_fast?
        yield item
      elsif !item.nil?
        yield item
      end
    end
  end
end

module Godot
  # Self-pruning, shutdown-safe registry of active `Godot::Object` instances (such as active
  # gameplay entities, homes, spawners, or light samplers).
  #
  # - Automatically clears itself when the Godot main loop shuts down (`Bridge.register_shutdown_callback`).
  # - Deduplicates instances by monotonic `Godot::Object#==` (`instance_id` / identity) rather than raw pointers.
  # - Automatically evicts freed (and optionally `queue_free`d) instances whenever queried or iterated.
  class LiveRegistry(T)
    include Enumerable(T)

    @items = ::Array(T).new
    @shutdown_hooked : Bool = false
    getter? exclude_queued : Bool
    getter? require_engine : Bool

    def initialize(@exclude_queued : Bool = true, @require_engine : Bool = false)
    end

    private def ensure_shutdown_hook! : Void
      return if @shutdown_hooked
      @shutdown_hooked = true
      ::Godot::Bridge.register_shutdown_callback { clear }
    end

    @[AlwaysInline]
    private def usable?(item : T) : Bool
      if @require_engine
        return false unless item.alive?
      else
        return false unless item.active?
      end
      if @exclude_queued && item.engine_backed?
        return !item.queued_for_deletion_fast?
      end
      true
    end

    # Prunes all freed (or queued-for-deletion) instances in-place and returns the underlying live array.
    def prune! : ::Array(T)
      @items.reject! { |item| !usable?(item) }
      @items
    end

    # Registers `item` if usable and not already present.
    def register(item : T) : self
      return self unless usable?(item)
      ensure_shutdown_hook!
      prune!
      unless @items.any? { |existing| existing == item }
        @items << item
      end
      self
    end

    def <<(item : T) : self
      register(item)
    end

    # Removes `item` from the registry (matching by `same?` or monotonic `Godot::Object#==`).
    def unregister(item : T) : Bool
      before = @items.size
      @items.reject! { |existing| existing.same?(item) || (!item.instance_id.zero? && existing.instance_id == item.instance_id) || !usable?(existing) }
      @items.size != before
    end

    def delete(item : T) : Bool
      unregister(item)
    end

    def each(& : T ->) : Void
      prune!
      # Snapshot or iterate safely even if callbacks mutate the registry mid-iteration
      idx = 0
      while idx < @items.size
        item = @items[idx]
        idx += 1
        yield item if usable?(item)
      end
    end

    def to_a : ::Array(T)
      prune!
    end

    def size : Int32
      prune!.size
    end

    def empty? : Bool
      prune!.empty?
    end

    def includes?(item : T) : Bool
      return false unless usable?(item)
      prune!.any? { |existing| existing == item }
    end

    def clear : Void
      @items.clear
    end
  end

  # Self-pruning, shutdown-safe key-value cache for `Godot::Object` / `Godot::Resource` values.
  #
  # - Automatically clears cached wrappers on engine shutdown so zero `RefCounted` references leak.
  # - Automatically evicts freed or null entries upon lookup (`[]?`, `fetch`, `has_key?`).
  class LiveCache(K, V)
    @entries = ::Hash(K, V).new
    @shutdown_hooked : Bool = false

    private def ensure_shutdown_hook! : Void
      return if @shutdown_hooked
      @shutdown_hooked = true
      ::Godot::Bridge.register_shutdown_callback { clear }
    end

    def []?(key : K) : V?
      if val = @entries[key]?
        if val.active?
          val
        else
          @entries.delete(key)
          nil
        end
      end
    end

    def []=(key : K, val : V) : V
      if val.active?
        ensure_shutdown_hook!
        @entries[key] = val
      else
        @entries.delete(key)
      end
      val
    end

    def fetch(key : K, & : K -> V) : V
      if existing = self[key]?
        existing
      else
        computed = yield key
        self[key] = computed
        computed
      end
    end

    def has_key?(key : K) : Bool
      !self[key]?.nil?
    end

    def delete(key : K) : V?
      if val = @entries.delete(key)
        val.active? ? val : nil
      end
    end

    def prune! : self
      @entries.reject! { |_k, v| !v.active? }
      self
    end

    def each(& : (K, V) ->) : Void
      prune!
      @entries.each do |k, v|
        yield k, v if v.active?
      end
    end

    def size : Int32
      prune!
      @entries.size
    end

    def empty? : Bool
      size == 0
    end

    def clear : Void
      @entries.clear
    end
  end
end
