# =============================================================================
# LibGodot - Hardware Watchpoint & Tracepoint Variable Tracing Engine
# =============================================================================
# Supports two complementary native variable-tracing workflows via radare2:
# 1. Hardware Read/Write Watchpoints (`dbw <addr> w|rw|r`) that pause execution
#    at the exact CPU instruction mutating or reading a variable or `@ivar`.
# 2. Watch Expressions & Non-Stopping Line Tracepoints that record chronological
#    `old_value -> new_value` transitions into a live Variable Trace timeline.

require "cradare2"
require "./pdb_symbol_engine"

module Lapis
  module Debugger
    enum WatchMode
      Write
      ReadWrite
      Read
      TraceLog

      def r2_perm : String
        case self
        when .write?      then "w"
        when .read_write? then "rw"
        when .read?       then "r"
        else                   ""
        end
      end

      def hardware? : Bool
        !trace_log?
      end
    end

    class WatchedVariable
      property id : Int32
      property name : String
      property type_name : String
      property address : UInt64
      property size : Int32
      property mode : WatchMode
      property last_value : String
      property hit_count : Int32
      property enabled : Bool
      property trace_file : String
      property trace_line : Int32
      property tracepoint_address : UInt64
      property tracepoint_vars : Array(String)

      def initialize(
        @id : Int32,
        @name : String,
        @type_name : String,
        @address : UInt64,
        @size : Int32 = 8,
        @mode : WatchMode = WatchMode::Write,
        @last_value : String = "",
        @hit_count : Int32 = 0,
        @enabled : Bool = true,
        @trace_file : String = "",
        @trace_line : Int32 = 0,
        @tracepoint_address : UInt64 = 0_u64,
        @tracepoint_vars : Array(String) = [] of String,
      )
      end

      def tracepoint? : Bool
        @tracepoint_address > 0_u64 || (!@trace_file.empty? && @trace_line > 0)
      end
    end

    class VariableTraceEvent
      getter seq : Int32
      getter watch_id : Int32
      getter name : String
      getter type_name : String
      getter address : UInt64
      getter old_value : String
      getter new_value : String
      getter pc : UInt64
      getter function : String
      getter file : String
      getter line : Int32
      getter trigger : String
      getter timestamp_ms : Int64

      def initialize(
        @seq : Int32,
        @watch_id : Int32,
        @name : String,
        @type_name : String,
        @address : UInt64,
        @old_value : String,
        @new_value : String,
        @pc : UInt64,
        @function : String = "",
        @file : String = "",
        @line : Int32 = 0,
        @trigger : String = "watchpoint",
        @timestamp_ms : Int64 = ::Time.utc.to_unix_ms,
      )
      end

      def location_label : String
        if !@file.empty? && @line > 0
          "#{File.basename(@file)}:#{@line}"
        elsif !@function.empty?
          @function
        else
          "0x#{@pc.to_s(16)}"
        end
      end

      def summary : String
        "[Trace ##{@seq} | #{@trigger}] #{@name} (#{@type_name}): #{@old_value} -> #{@new_value} at #{location_label}"
      end
    end

    class VariableTracer
      getter watches : Hash(Int32, WatchedVariable) = Hash(Int32, WatchedVariable).new
      getter history : Array(VariableTraceEvent) = [] of VariableTraceEvent

      @mutex : ::Thread::Mutex = ::Thread::Mutex.new
      @next_watch_id : Int32 = 0
      @next_event_seq : Int32 = 0

      # Traces a local variable, `self.@ivar` instance field, or explicit `0x...` address.
      # For hardware watchpoint modes (`Write`, `ReadWrite`, `Read`), immediately arms `dbw` in radare2.
      def watch_variable(
        client : Cradare2::Client?,
        symbol_engine : SymbolEngine,
        var_name : String,
        mode : WatchMode = WatchMode::Write,
        explicit_type : String = "Int32",
        explicit_size : Int32 = 4,
      ) : WatchedVariable?
        clean = var_name.strip
        return nil if clean.empty?

        addr = 0_u64
        tname = explicit_type
        bsize = explicit_size
        init_val = "<pending>"

        if clean.starts_with?("0x") || clean.starts_with?("0X")
          addr = clean[2..].to_u64?(16) || 0_u64
          if addr > 0_u64 && client && !client.closed?
            init_val = symbol_engine.read_typed_value_at(client, addr, tname, bsize)
          end
        elsif client && !client.closed?
          live_vars = symbol_engine.inspect_variables(client)
          if found = symbol_engine.find_variable(live_vars, clean)
            addr = found.address
            tname = found.type_name
            bsize = found.size > 0 ? found.size : explicit_size
            init_val = found.value
          end
        end

        # Hardware watchpoints require a concrete memory address unless queued as a TraceLog expression
        if mode.hardware? && addr == 0_u64
          return nil
        end

        watch = @mutex.synchronize do
          if existing = @watches.values.find { |w| !w.tracepoint? && ((addr > 0_u64 && w.address == addr && w.mode == mode) || (w.name == clean && w.mode == mode)) }
            return existing
          end
          @next_watch_id += 1
          w = WatchedVariable.new(
            id: @next_watch_id,
            name: clean,
            type_name: tname,
            address: addr,
            size: bsize,
            mode: mode,
            last_value: init_val
          )
          @watches[w.id] = w
          w
        end

        if mode.hardware? && addr > 0_u64 && client && !client.closed?
          client.cmd("dbw 0x#{addr.to_s(16)} #{mode.r2_perm}") rescue nil
        end

        watch
      end

      # Registers a non-stopping source-line tracepoint that samples `var_names` whenever `(file, line)` is executed.
      def add_line_tracepoint(
        client : Cradare2::Client?,
        symbol_engine : SymbolEngine,
        file : String,
        line : Int32,
        var_names : Array(String),
      ) : WatchedVariable?
        clean_file = file.strip.gsub('\\', '/')
        return nil if clean_file.empty? || line <= 0

        clean_vars = var_names.map(&.strip).reject(&.empty?)
        clean_vars << "self" if clean_vars.empty?

        tp_addr = 0_u64
        resolved_line = line
        if client && !client.closed?
          if res = symbol_engine.resolve_line_to_address(clean_file, line, client)
            tp_addr = res.address
            resolved_line = res.line
          end
        end

        label = "#{File.basename(clean_file)}:#{resolved_line} [#{clean_vars.join(", ")}]"
        watch = @mutex.synchronize do
          @next_watch_id += 1
          w = WatchedVariable.new(
            id: @next_watch_id,
            name: label,
            type_name: "tracepoint",
            address: tp_addr,
            size: 0,
            mode: WatchMode::TraceLog,
            last_value: "",
            trace_file: clean_file,
            trace_line: resolved_line,
            tracepoint_address: tp_addr,
            tracepoint_vars: clean_vars
          )
          @watches[w.id] = w
          w
        end

        if tp_addr > 0_u64 && client && !client.closed?
          client.debug.breakpoint(tp_addr) rescue nil
        end

        watch
      end

      # Synchronizes any queued hardware watchpoints and line tracepoints after process attach.
      def sync_to_client(client : Cradare2::Client, symbol_engine : SymbolEngine) : Nil
        return if client.closed?
        snapshot = @mutex.synchronize { @watches.values.dup }

        snapshot.each do |w|
          next unless w.enabled
          if w.tracepoint?
            if w.tracepoint_address == 0_u64
              if res = symbol_engine.resolve_line_to_address(w.trace_file, w.trace_line, client)
                w.tracepoint_address = res.address
                w.address = res.address
                w.trace_line = res.line
              end
            end
            if w.tracepoint_address > 0_u64
              client.debug.breakpoint(w.tracepoint_address) rescue nil
            end
          elsif w.mode.hardware? && w.address > 0_u64
            client.cmd("dbw 0x#{w.address.to_s(16)} #{w.mode.r2_perm}") rescue nil
          end
        end
      end

      # Returns the active non-stopping tracepoint matching `pc`, if any.
      def tracepoint_at(pc : UInt64) : WatchedVariable?
        return nil if pc == 0_u64
        @mutex.synchronize do
          @watches.values.find { |w| w.enabled && w.tracepoint? && w.tracepoint_address == pc }
        end
      end

      # Samples a non-stopping line tracepoint when hit during execution and returns generated trace events.
      def record_tracepoint_hit(
        watch : WatchedVariable,
        client : Cradare2::Client,
        symbol_engine : SymbolEngine,
        pc : UInt64,
        loc : ResolvedLocation?,
      ) : Array(VariableTraceEvent)
        events = [] of VariableTraceEvent
        live_vars = symbol_engine.inspect_variables(client, pc)
        fn_name = loc ? loc.function : ""
        file_name = loc && !loc.file.empty? ? loc.file : watch.trace_file
        line_num = loc && loc.line > 0 ? loc.line : watch.trace_line

        @mutex.synchronize do
          watch.hit_count += 1
          watch.tracepoint_vars.each do |vname|
            if found = symbol_engine.find_variable(live_vars, vname)
              prev = watch.last_value.empty? ? "<initial>" : watch.last_value
              watch.last_value = found.value
              @next_event_seq += 1
              ev = VariableTraceEvent.new(
                seq: @next_event_seq,
                watch_id: watch.id,
                name: found.name,
                type_name: found.type_name,
                address: found.address,
                old_value: prev,
                new_value: found.value,
                pc: pc,
                function: fn_name,
                file: file_name,
                line: line_num,
                trigger: "tracepoint"
              )
              @history << ev
              events << ev
            end
          end
        end

        events
      end

      # Evaluates all active hardware watchpoints and watched expressions on a debugger stop/step,
      # recording a `VariableTraceEvent` whenever a watched variable's value changed (or read watchpoint triggered).
      def evaluate_on_stop(
        client : Cradare2::Client,
        symbol_engine : SymbolEngine,
        pc : UInt64,
        loc : ResolvedLocation?,
        live_vars : Array(VariableInfo)? = nil,
      ) : Tuple(Array(VariableTraceEvent), Bool)
        events = [] of VariableTraceEvent
        hit_hw_watchpoint = false
        snapshot = @mutex.synchronize { @watches.values.reject(&.tracepoint?) }
        return {events, false} if snapshot.empty?

        vars = live_vars || symbol_engine.inspect_variables(client, pc)
        fn_name = loc ? loc.function : ""
        file_name = loc ? loc.file : ""
        line_num = loc ? loc.line : 0

        snapshot.each do |w|
          next unless w.enabled
          new_val : String? = nil
          var_addr = w.address
          var_type = w.type_name

          if w.address > 0_u64
            new_val = symbol_engine.read_typed_value_at(client, w.address, w.type_name, w.size > 0 ? w.size : 4)
          elsif found = symbol_engine.find_variable(vars, w.name)
            new_val = found.value
            var_addr = found.address
            var_type = found.type_name
          end

          next unless nv = new_val
          next if nv.starts_with?("<unreadable")

          @mutex.synchronize do
            changed = (nv != w.last_value)
            if changed || w.mode.read?
              old_v = w.last_value.empty? ? "<initial>" : w.last_value
              w.last_value = nv
              w.hit_count += 1
              hit_hw_watchpoint = true if w.mode.hardware?
              @next_event_seq += 1
              ev = VariableTraceEvent.new(
                seq: @next_event_seq,
                watch_id: w.id,
                name: w.name,
                type_name: var_type,
                address: var_addr,
                old_value: old_v,
                new_value: nv,
                pc: pc,
                function: fn_name,
                file: file_name,
                line: line_num,
                trigger: w.mode.hardware? ? "watchpoint" : "step"
              )
              @history << ev
              events << ev
            end
          end
        end

        {events, hit_hw_watchpoint}
      end

      def remove_watch(id : Int32, client : Cradare2::Client? = nil) : Bool
        removed = @mutex.synchronize { @watches.delete(id) }
        return false unless w = removed

        if client && !client.closed?
          if w.tracepoint? && w.tracepoint_address > 0_u64
            client.debug.remove_breakpoint(w.tracepoint_address) rescue nil
          elsif w.mode.hardware? && w.address > 0_u64
            client.debug.remove_watchpoint(w.address) rescue nil
          end
        end
        true
      end

      def clear_watches(client : Cradare2::Client? = nil) : Nil
        old = @mutex.synchronize do
          vals = @watches.values.dup
          @watches.clear
          vals
        end

        if client && !client.closed?
          old.each do |w|
            if w.tracepoint? && w.tracepoint_address > 0_u64
              client.debug.remove_breakpoint(w.tracepoint_address) rescue nil
            elsif w.mode.hardware? && w.address > 0_u64
              client.debug.remove_watchpoint(w.address) rescue nil
            end
          end
        end
      end

      def clear_history : Nil
        @mutex.synchronize { @history.clear }
      end
    end
  end
end
