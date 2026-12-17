# =============================================================================
# Lapis Web Editor Compiler Client (`WebCompilerClient`)
# =============================================================================
# Bridges `libplugin.wasm` (running inside `#editor-iframe`) to the outer shell's
# `window.parent.__lapisWebCompiler` Web Worker (`lapis_compiler.worker.js` +
# `lapis_compiler.wasm`) via `Godot::JavaScriptBridge`.
#
# Integrates directly into `Lapis::EmbeddedCompiler.start_async_pollable` and
# `poll_async!` so `CompileProgressController`, `CompileProgressDialog`, and
# `CrystalPanel` stream 60 FPS progress, diagnostics, and cancellation
# identically to Desktop and Android!
# =============================================================================

{% if flag?(:web_editor) %}
  require "json"
  require "file_utils"

  lib LibCrystalWebBridge
    fun lapis_web_load_game_dylib(dylib_name : LibC::Char*) : LibC::Int
  end

  module Lapis
    module WebCompilerClient
      EXIT_CANCELLED = 130

      @@active : Bool = false
      @@cancel_requested : Bool = false
      @@pending_dylib_name : String? = nil
      @@pending_exit_code : Int32 = 0
      @@start_instant : ::Time::Instant = ::Time.instant
      @@active_spec : EmbeddedCompiler::BuildSpec? = nil
      @@stages = [] of EmbeddedCompiler::StageEvent
      @@diagnostics = [] of EmbeddedCompiler::Diagnostic
      @@on_progress : Proc(EmbeddedCompiler::StageEvent, Nil)? = nil
      @@on_diagnostic : Proc(EmbeddedCompiler::Diagnostic, Nil)? = nil
      @@on_complete : Proc(EmbeddedCompiler::CompileResult, Nil)? = nil

      def self.available? : Bool
        return false unless Godot::Bridge.init_done?
        Godot::Web.eval(
          "(function(){ try { return !!(window.parent && window.parent.__lapisWebCompiler && window.parent.__lapisWebCompiler.isAvailable()); } catch (_e) { return false; } })()",
          true
        ).as_bool(false)
      end

      def self.warmup! : Void
        return unless available?
        Godot::Web.eval(
          "(function(){ try { if (window.parent && window.parent.__lapisWebCompiler) window.parent.__lapisWebCompiler.warmup(); return true; } catch (_e) { return false; } })()",
          true
        )
      rescue
      end

      def self.collect_project_sources(proj_root : String) : Hash(String, String)
        files = Hash(String, String).new
        return files if proj_root.empty? || !Dir.exists?(proj_root)

        ["shard.yml", "project.godot", "godot-version.yml"].each do |top_f|
          full = File.join(proj_root, top_f)
          if File.file?(full)
            files[top_f] = (File.read(full) rescue "")
          end
        end

        walk_dir = uninitialized Proc(String, String, Nil)
        walk_dir = ->(abs_dir : String, rel_prefix : String) : Nil do
          return unless Dir.exists?(abs_dir)
          Dir.each_child(abs_dir) do |entry|
            next if entry == "." || entry == ".." || entry == ".godot" || entry == ".git"
            full_p = File.join(abs_dir, entry)
            rel_p = rel_prefix.empty? ? entry : "#{rel_prefix}/#{entry}"
            if rel_p == "addons/crystal_integration/bin" || rel_p == "addons/crystal_integration/rsrc" ||
               rel_p == "lib/lapis" || rel_p == "lib/cradare2" || rel_p == "lib/opal" ||
               rel_p.ends_with?("/lib/lapis") || rel_p.ends_with?("/lib/cradare2") || rel_p.ends_with?("/lib/opal")
              next
            end
            if Dir.exists?(full_p)
              walk_dir.call(full_p, rel_p)
            elsif entry.ends_with?(".cr") || entry.ends_with?(".c") || entry.ends_with?(".h") ||
                  entry.ends_with?(".yml") || entry.ends_with?(".yaml") || entry.ends_with?(".gdextension")
              files[rel_p] = (File.read(full_p) rescue "")
            end
          end
        end

        ["src", "addons", "lib"].each do |sub|
          sub_abs = File.join(proj_root, sub)
          walk_dir.call(sub_abs, sub) if Dir.exists?(sub_abs)
        end
        files
      rescue
        Hash(String, String).new
      end

      def self.sync_project_sources_to_companion!(proj_root : String) : Void
        return unless available?
        files_json = collect_project_sources(proj_root).to_json
        js = <<-JS
          (function() {
            try {
              if (window.parent && window.parent.__lapisWebCompiler && window.parent.__lapisWebCompiler.syncFilesToCompanion) {
                window.parent.__lapisWebCompiler.syncFilesToCompanion(#{proj_root.to_json}, #{files_json});
                return true;
              }
            } catch (_e) {}
            return false;
          })()
        JS
        Godot::Web.eval(js, true)
      rescue
      end

      def self.start_async(
        spec : EmbeddedCompiler::BuildSpec,
        on_progress : Proc(EmbeddedCompiler::StageEvent, Nil)? = nil,
        on_diagnostic : Proc(EmbeddedCompiler::Diagnostic, Nil)? = nil,
        on_complete : Proc(EmbeddedCompiler::CompileResult, Nil)? = nil,
      ) : Bool
        return false if @@active
        unless available?
          if cb = on_complete
            diag = EmbeddedCompiler::Diagnostic.from_json(%({"severity":"error","message":"Web Editor compiler bridge (window.parent.__lapisWebCompiler) is not available."}))
            cb.call(EmbeddedCompiler::CompileResult.new(false, 1, 0.0, [diag], [] of EmbeddedCompiler::StageEvent))
          end
          return false
        end

        proj_root = spec.working_dir.presence || Dir.current
        files_map = collect_project_sources(proj_root)
        spec_json = spec.to_json
        files_json = files_map.to_json

        js = <<-JS
          (function() {
            try {
              var bridge = window.parent && window.parent.__lapisWebCompiler;
              if (!bridge) return 1;
              var filesObj = #{files_json};
              if (bridge.syncFilesToCompanion) {
                bridge.syncFilesToCompanion(#{proj_root.to_json}, filesObj);
              }
              return bridge.startBuild(#{spec_json.to_json}, filesObj);
            } catch (e) {
              console.error('[WebCompilerClient] startBuild failed:', e);
              return 1;
            }
          })()
        JS

        rc = Godot::Web.eval(js, true).as_i64(1_i64).to_i32
        if rc != 0
          if cb = on_complete
            diag = EmbeddedCompiler::Diagnostic.from_json(%({"severity":"error","message":"Failed to start Web Worker Crystal build (rc=#{rc})."}))
            cb.call(EmbeddedCompiler::CompileResult.new(false, rc, 0.0, [diag], [] of EmbeddedCompiler::StageEvent))
          end
          return false
        end

        @@active = true
        @@cancel_requested = false
        @@pending_dylib_name = nil
        @@pending_exit_code = 0
        @@start_instant = ::Time.instant
        @@active_spec = spec
        @@stages.clear
        @@diagnostics.clear
        @@on_progress = on_progress
        @@on_diagnostic = on_diagnostic
        @@on_complete = on_complete
        true
      end

      def self.cancel : Void
        @@cancel_requested = true
        return unless @@active
        Godot::Web.eval(
          "(function(){ try { if (window.parent && window.parent.__lapisWebCompiler) window.parent.__lapisWebCompiler.cancelBuild(); return true; } catch (_e) { return false; } })()",
          true
        )
      rescue
      end

      def self.cancel_requested? : Bool
        @@cancel_requested
      end

      private def self.stage_wasm_into_editor_vfs!(out_path : String, base_name : String) : Bool
        return true if out_path.empty?
        pba = Godot::Web.eval(
          "(function(){ try { var b = window.parent && window.parent.__lapisWebCompiler && window.parent.__lapisWebCompiler.getLatestWasmBytes(#{base_name.to_json}); return (b && b.byteLength > 0) ? new Uint8Array(b.buffer, b.byteOffset, b.byteLength) : null; } catch (_e) { return null; } })()",
          true
        ).as_packed_byte_array
        return false if pba.size <= 0

        FileUtils.mkdir_p(File.dirname(out_path)) rescue nil
        fa = Godot::FileAccess.open(out_path, Godot::FileAccess::ModeFlags::Write)
        if !fa.pointer.null?
          fa.store_buffer(pba)
          fa.close
          Godot::JavaScriptBridge.force_fs_sync rescue nil
          return true
        end
        false
      rescue ex
        Godot.printerr("[WebCompilerClient] Failed staging #{out_path} into editor VFS: #{ex.message}")
        false
      end

      private def self.subtree_has_missing_node?(node : Godot::Node) : Bool
        return false if node.pointer.null?
        cls = (node.get_class rescue "")
        return true if cls == "MissingNode"
        count = (node.get_child_count rescue 0_i64).to_i32
        i = 0
        while i < count
          if child = (node.get_child(i) rescue nil)
            return true if !child.pointer.null? && subtree_has_missing_node?(child)
          end
          i += 1
        end
        false
      rescue
        false
      end

      def self.refresh_editor_scenes_and_inspector! : Void
        return if Godot::EditorInterface.singleton_ptr.null?
        ed_iface = Godot::EditorInterface.new(Godot::EditorInterface.singleton_ptr)

        saved_sel_path : String? = nil
        if (inspector = ed_iface.get_inspector rescue nil) && !inspector.pointer.null?
          if (inspected = inspector.call_obj("get_edited_object") rescue nil) && !inspected.pointer.null?
            inspected.call("notify_property_list_changed") rescue nil
            if p = (inspected.call_str("get_path") rescue nil)
              saved_sel_path = p if !p.empty? && p.starts_with?("/")
            end
          end
        end

        if (root = ed_iface.get_edited_scene_root rescue nil) && !root.pointer.null?
          root.call("notify_property_list_changed") rescue nil
          if subtree_has_missing_node?(root)
            scene_path = (root.get_scene_file_path rescue "")
            if !scene_path.empty?
              Godot.print("[WebCompilerClient] Upgrading MissingNode placeholders in #{scene_path}...")
              ed_iface.call_deferred("reload_scene_from_path", scene_path) rescue nil
              if sel_p = saved_sel_path
                if (base_ctrl = ed_iface.get_base_control rescue nil) && !base_ctrl.pointer.null?
                  if (tree = base_ctrl.get_tree rescue nil) && !tree.pointer.null?
                    if timer = (tree.create_timer(0.2_f64) rescue nil)
                      timer.connect("timeout") do |_args|
                        if (new_root = ed_iface.get_edited_scene_root rescue nil) && !new_root.pointer.null?
                          if (target = new_root.call_obj("get_node_or_null", Godot::NodePath.new(sel_p)) rescue nil) && !target.pointer.null?
                            ed_iface.edit_node(target) rescue nil
                            target.call("notify_property_list_changed") rescue nil
                          end
                        end
                      end
                    end
                  end
                end
              end
            end
          end
        end
      rescue ex
        Godot.printerr("[WebCompilerClient] Scene/Inspector refresh warning: #{ex.message}")
      end

      private def self.finish_active_build!(exit_code : Int32) : Void
        elapsed = (::Time.instant - @@start_instant).total_seconds
        was_cancelled = (exit_code == EXIT_CANCELLED) || @@cancel_requested
        effective_code = was_cancelled ? EXIT_CANCELLED : exit_code
        complete_cb = @@on_complete
        diags_copy = @@diagnostics.dup
        stages_copy = @@stages.dup

        @@active = false
        @@pending_dylib_name = nil
        @@active_spec = nil
        @@on_progress = nil
        @@on_diagnostic = nil
        @@on_complete = nil

        res = EmbeddedCompiler::CompileResult.new(
          exit_code == 0 && !was_cancelled,
          effective_code,
          elapsed,
          diags_copy,
          stages_copy,
          was_cancelled
        )
        complete_cb.try(&.call(res))
      end

      def self.poll! : Void
        return unless @@active

        # If waiting on async `loadDynamicLibrary` of newly built `lapis_editor_game_<N>.wasm`, poll completion!
        if pending_dylib = @@pending_dylib_name
          state = Godot::Web.eval(
            "(function(){ try { return window.__lapisCheckPreloadState ? window.__lapisCheckPreloadState() : -1; } catch (_e) { return -1; } })()",
            true
          ).as_i64(-1_i64).to_i32
          return if state == 1 # still loading asynchronously
          if state == 2 && !@@cancel_requested
            rc = LibCrystalWebBridge.lapis_web_load_game_dylib(pending_dylib.to_unsafe)
            if rc != 0
              Godot.print("[WebCompilerClient] Hot-loaded #{pending_dylib} into Editor ClassDB!")
              refresh_editor_scenes_and_inspector!
            end
          end
          finish_active_build!(@@pending_exit_code)
          return
        end

        raw_events = Godot::Web.eval_str(
          "(function(){ try { return (window.parent && window.parent.__lapisWebCompiler) ? window.parent.__lapisWebCompiler.pollEventsJson() : '[]'; } catch (_e) { return '[]'; } })()",
          "[]",
          true
        )
        return if raw_events.empty? || raw_events == "[]"

        parsed = ::JSON.parse(raw_events).as_a?
        return unless parsed

        parsed.each do |item|
          ev_type = item["type"]?.try(&.as_s?) || ""
          case ev_type
          when "progress"
            idx = item["stageIdx"]?.try(&.as_i?) || 1
            tot = item["totalStages"]?.try(&.as_i?) || 14
            sname = item["stageName"]?.try(&.as_s?) || ""
            elapsed_ms = item["elapsedMs"]?.try(&.as_f?) || -1.0
            heap_mb = item["heapMb"]?.try(&.as_f?) || 0.0
            ev = EmbeddedCompiler.parse_stage_event(idx, tot, sname, elapsed_ms, heap_mb)
            @@stages << ev unless ev.sub_progress?
            @@on_progress.try(&.call(ev))
          when "diag"
            if dj = item["diagJson"]?.try(&.as_s?)
              if d = (EmbeddedCompiler::Diagnostic.from_json(dj) rescue nil)
                @@diagnostics << d
                @@on_diagnostic.try(&.call(d))
              end
            end
          when "done"
            exit_code = item["exitCode"]?.try(&.as_i?) || 1
            spec = @@active_spec
            out_path = item["outputPath"]?.try(&.as_s?).presence || spec.try(&.output) || ""
            base_name = item["baseName"]?.try(&.as_s?).presence || File.basename(out_path.empty? ? "game.wasm" : out_path)
            reload_dylib = item["reloadDylibName"]?.try(&.as_s?).presence

            if exit_code == 0 && !@@cancel_requested && !out_path.empty?
              stage_wasm_into_editor_vfs!(out_path, base_name)
            end

            if exit_code == 0 && !@@cancel_requested && reload_dylib
              started = Godot::Web.eval(
                "(function(){ try { return !!(window.__lapisPreloadEditorDylib && window.__lapisPreloadEditorDylib(#{reload_dylib.to_json})); } catch (_e) { return false; } })()",
                true
              ).as_bool(false)
              if started
                @@pending_dylib_name = reload_dylib
                @@pending_exit_code = exit_code
                return
              end
            end

            finish_active_build!(exit_code)
          end
        end
      rescue ex
        Godot.printerr("[WebCompilerClient] Poll exception: #{ex.message}")
      end
    end
  end
{% end %}
