# =============================================================================
# LibGodot - Crystal Game Instance Debug Agent
# =============================================================================
# Runs inside the running game process (game.dll or standalone game.exe).
# Communicates with the Godot Editor via EngineDebugger TCP messaging and a
# zero-overhead pre-`_ready` file handshake so radare2 attaches and arms
# breakpoints BEFORE the very first scene node `_enter_tree` or `_ready` executes.

require "json"
require "../generated/singletons"

module Lapis
  include Godot

  module Debugger
    class Agent
      class_getter? initialized : Bool = false
      @@cached_role : String = "Peer"
      @@cached_peer_id : Int32 = 0

      # Initializes the debug agent inside the running game instance
      def self.initialize_agent : Bool
        return true if @@initialized

        # Never trigger inside the -Deditor plugin DLL (`crystal_integration.dll`) or inside the Editor host itself.
        # Only the actual runtime game module initializes the debug agent once `game.dll` is mapped in memory.
        {% if flag?(:editor) %}
          return false
        {% end %}

        if !Godot::Engine.singleton_ptr.null?
          eng = Godot::Engine.new(Godot::Engine.singleton_ptr)
          if (eng.call_bool("is_editor_hint") rescue false)
            return false
          end
        end

        if !Godot::EngineDebugger.singleton_ptr.null?
          ed = Godot::EngineDebugger.new(Godot::EngineDebugger.singleton_ptr)
          if ed.call_bool("is_active")
            pid = Process.pid.to_i64
            role = detect_role
            msg = "crystal_debugger:ready:#{pid}:#{role}:#{@@cached_peer_id}"
            empty_data = Godot::GodotArray(String).new
            ed.call("send_message", msg, empty_data)
            @@initialized = true
            Godot.print("[CrystalDebugAgent] Connected to editor debugger. Reported PID: #{pid}, Role: #{role}")
            perform_pre_ready_handshake(pid, role)
            return true
          end
        end
        false
      rescue ex
        Godot.print("[CrystalDebugAgent] Notice: #{ex.message}")
        false
      end

      # Updates the multiplayer role of this instance (e.g. Server, Client 1, Client 2)
      def self.report_role(role : String, peer_id : Int32 = 0) : Void
        @@cached_role = role
        @@cached_peer_id = peer_id

        if !Godot::EngineDebugger.singleton_ptr.null?
          ed = Godot::EngineDebugger.new(Godot::EngineDebugger.singleton_ptr)
          if ed.call_bool("is_active")
            pid = Process.pid.to_i64
            msg = "crystal_debugger:role:#{pid}:#{role}:#{peer_id}"
            empty_data = Godot::GodotArray(String).new
            ed.call("send_message", msg, empty_data)
            Godot.print("[CrystalDebugAgent] Updated multiplayer role: #{role} (ID: #{peer_id})")
          end
        end
      rescue
      end

      # Triggers Godot's built-in debug pause loop or traps into attached debugger
      def self.debug_break(can_continue : Bool = true, is_error : Bool = false) : Void
        if !Godot::EngineDebugger.singleton_ptr.null?
          ed = Godot::EngineDebugger.new(Godot::EngineDebugger.singleton_ptr)
          if ed.call_bool("is_active")
            ed.call("debug", can_continue, is_error)
            return
          end
        end
      rescue
      end

      # Alias for debug_break
      def self.breakpoint(can_continue : Bool = true, is_error : Bool = false) : Void
        debug_break(can_continue, is_error)
      end

      # Synchronizes with the Godot Editor's CrystalDebuggerPlugin so radare2 attaches
      # and sets `.cr` breakpoints before `_enter_tree` / `_ready` runs.
      # Zero overhead when running standalone, headless, or when auto-attach is disabled.
      private def self.perform_pre_ready_handshake(pid : Int64, role : String) : Void
        {% unless flag?(:wasm) || flag?(:web) || flag?(:android) || flag?(:no_debugger) %}
          return if ENV["LAPIS_DEBUGGER_NO_WAIT"]? == "1"

          godot_dir = resolve_dot_godot_dir
          return unless godot_dir && Dir.exists?(godot_dir)

          session_file = File.join(godot_dir, "crystal_debugger_session.json")
          return unless File.file?(session_file)

          parsed = ::JSON.parse(File.read(session_file)) rescue nil
          return unless parsed
          auto_attach = parsed["auto_attach"]?.try(&.as_bool?) || false
          return unless auto_attach

          editor_pid = parsed["editor_pid"]?.try(&.as_i64?) || 0_i64
          if editor_pid > 0_i64
            alive_ed = (Process.exists?(editor_pid.to_i) rescue true)
            return unless alive_ed
          end

          ts_ms = parsed["timestamp_ms"]?.try(&.as_i64?) || 0_i64
          now_ms = ::Time.utc.to_unix_ms
          # Ignore stale session manifests from previous editor crashes (> 5 min if editor alive, > 45s otherwise)
          max_age_ms = editor_pid > 0_i64 ? 300_000_i64 : 45_000_i64
          return if ts_ms <= 0_i64 || (now_ms - ts_ms).abs > max_age_ms

          ready_file = File.join(godot_dir, "crystal_debugger_ready_#{pid}.json")
          ack_file = File.join(godot_dir, "crystal_debugger_ack_#{pid}")

          File.delete(ack_file) if File.exists?(ack_file)
          payload = {
            "pid"          => pid,
            "role"         => role,
            "peer_id"      => @@cached_peer_id,
            "timestamp_ms" => now_ms,
          }.to_json
          File.write(ready_file, payload)

          deadline = ::Time.instant + 6.seconds
          while ::Time.instant < deadline
            break if File.exists?(ack_file)
            Crystal::System::Thread.sleep(10.milliseconds)
          end

          File.delete(ready_file) if File.exists?(ready_file)
          File.delete(ack_file) if File.exists?(ack_file)
        {% end %}
      rescue
      end

      private def self.resolve_dot_godot_dir : String?
        if !Godot::ProjectSettings.singleton_ptr.null?
          ps = Godot::ProjectSettings.new(Godot::ProjectSettings.singleton_ptr)
          proj_root = (ps.call_str("globalize_path", "res://") rescue "").strip
          if !proj_root.empty?
            cand = File.join(proj_root, ".godot")
            return cand if Dir.exists?(cand)
          end
        end
        local_cand = File.join(Dir.current, ".godot")
        Dir.exists?(local_cand) ? local_cand : nil
      rescue
        nil
      end

      # Automatically determines if this game instance is Server, Client, or Standalone
      private def self.detect_role : String
        return @@cached_role if @@cached_role != "Peer"

        begin
          ARGV.each do |arg|
            if arg.includes?("--server") || arg.includes?("-server") || arg.includes?("dedicated")
              return "Server"
            elsif arg.includes?("--client") || arg.includes?("-client")
              return "Client"
            end
          end
        rescue
        end

        "Game Instance"
      end
    end
  end
end

module Godot
  {% unless Godot.has_constant?(:Debugger) %}
    alias Debugger = ::Lapis::Debugger
  {% end %}

  # Pauses execution in Godot's engine debugger or attached radare2 session
  def self.breakpoint(can_continue : Bool = true) : Void
    Debugger::Agent.debug_break(can_continue)
  end
end
