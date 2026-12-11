# Multi-module GC & Thread/Fiber safety guard for LibGodot GDExtension shared libraries.
#
# When multiple Crystal shared libraries (game.dll, addons/*.dll) are loaded into
# the same engine process, they share a single Boehm GC (gc.dll) instance.
# During GC collection sweeps (triggered by LibGC.collect or heap exhaustion),
# Boehm GC invokes all registered `before_collect` callbacks via `LibGC.set_push_other_roots`.
#
# If a shared library's runtime is still initializing (between GC.init and Crystal.init_runtime),
# or if a module has not initialized its own fiber/thread linked lists,
# `Fiber.@@fibers` and `Thread.@@threads` remain NULL (0x0).
# Crystal stdlib's `unsafe_each` attempts to iterate `@head` at offset 8 on NULL,
# resulting in an unrecoverable `ACCESS_VIOLATION (0xC0000005)` at address `0x8`.
#
# These guards ensure `unsafe_each` safely returns if the linked list pointer is null.

class Fiber
  def self.unsafe_each(&)
    ptr = pointerof(@@fibers).as(Pointer(Void*)).value
    return if ptr.null?
    previous_def { |f| yield f }
  end
end

lib LibGC
  fun register_finalizer_no_order = GC_register_finalizer_no_order(obj : Void*, fn : Finalizer, cd : Void*, ofn : Finalizer*, ocd : Void**)
  fun invoke_finalizers = GC_invoke_finalizers : Int32
end

class Thread
  def self.unsafe_each(&)
    ptr = pointerof(@@threads).as(Pointer(Void*)).value
    return if ptr.null?
    previous_def { |t| yield t }
  end
end

{% if !flag?(:wasm) && !flag?(:wasm32) && !flag?(:without_mt) && !flag?(:gc_none) && !flag?(:interpreted) %}
  module GC
    @@lapis_prev_start_cb : Void* = Pointer(Void).null

    # Crystal 1.22+ sets `LibGC.set_start_callback { GC.lock_write }` without chaining
    # any previous callback. When multiple GDExtension shared libraries (.dll/.so/.dylib)
    # share one Boehm GC instance, unchained `set_start_callback` leaves earlier modules'
    # RWLocks unlocked when `GC.before_collect` calls `GC.unlock_write`.
    def self.init : Nil
      prev_cb = LibGC.get_start_callback
      previous_def
      prev_ptr = prev_cb.is_a?(Proc) ? prev_cb.pointer : prev_cb
      if !prev_ptr.null?
        @@lapis_prev_start_cb = prev_ptr
        LibGC.set_start_callback -> : Nil do
          GC.lock_write
          cb_ptr = @@lapis_prev_start_cb
          Proc(Nil).new(cb_ptr, Pointer(Void).null).call unless cb_ptr.null?
          nil
        end
      end
    end

    # Prevent idle GDExtension addon modules (whose main-thread `current_fiber` stays on
    # `main_fiber`) from overwriting `stackbottom` when another module has switched that
    # OS thread onto a child Fiber stack.
    def self.set_stackbottom(thread_handle : Void*, stack_bottom : Void*)
      cur = Thread.current?
      if cur && cur.gc_thread_handler == thread_handle
        if cf = cur.current_fiber?
          local_probe = 0_u64
          sp = pointerof(local_probe).as(Void*)
          return if sp < cf.@stack.pointer || sp > cf.@stack.bottom
        end
      else
        # Collection is running on a different thread (or a thread created by another
        # GDExtension module where `Thread.current?` is nil in this module): only allow
        # this module to update `thread_handle` if this module actively switched that
        # thread onto a non-main fiber.
        owns_child_fiber = false
        Thread.unsafe_each do |th|
          if th.gc_thread_handler == thread_handle
            if (cf = th.current_fiber?) && cf != th.main_fiber?
              owns_child_fiber = true
            end
            break
          end
        end
        return unless owns_child_fiber
      end
      previous_def(thread_handle, stack_bottom)
    end
  end

  # On macOS (`darwin_stop_world.c`), Boehm GC invokes `GC_push_all_stacks()` inside
  # `GC_stop_world()` BEFORE `GC_push_other_roots` (`GC.before_collect`) runs.
  # In Crystal 1.22.x (where ExecutionContexts are enabled by default without a
  # `:execution_context` flag), neither `Fiber::ExecutionContext::Scheduler#swapcontext`
  # nor `Fiber::ExecutionContext::ThreadPool#resume` updates `GC_set_stackbottom` before
  # `Fiber.swapcontext`. Synchronize `LibGC.set_stackbottom` eagerly under `GC.lock_read`
  # in both context-switch paths so Darwin never scans across unmapped guard pages
  # between an OS pthread stack and an mmap'd Fiber stack.
  module Fiber::ExecutionContext::Scheduler
    protected def swapcontext(fiber : Fiber) : Nil
      t = thread
      current_fiber = t.current_fiber

      GC.lock_read
      t.current_fiber = fiber
      sb = LibGC::StackBase.new
      sb.mem_base = fiber.@stack.bottom
      LibGC.set_stackbottom(t.gc_thread_handler, pointerof(sb))
      Fiber.swapcontext(pointerof(current_fiber.@context), pointerof(fiber.@context))
      GC.unlock_read
    end
  end

  class Fiber::ExecutionContext::ThreadPool
    private def resume(fiber) : Nil
      Crystal.trace :thread, "resume", fiber: fiber

      attempts = 0
      until fiber.resumable?
        raise "BUG: tried to resume dead fiber #{fiber} (#{inspect})" if fiber.dead?
        attempts = Thread.delay(attempts)
      end

      t = Thread.current
      current_fiber = t.current_fiber

      GC.lock_read
      t.current_fiber = fiber
      sb = LibGC::StackBase.new
      sb.mem_base = fiber.@stack.bottom
      LibGC.set_stackbottom(t.gc_thread_handler, pointerof(sb))
      Fiber.swapcontext(pointerof(current_fiber.@context), pointerof(fiber.@context))
      GC.unlock_read
    end
  end
{% end %}
