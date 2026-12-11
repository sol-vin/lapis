module Lapis
  include Godot


  # Crystal scripting language implementation.
  # Provides language metadata, templates, and code completion to Godot's ScriptServer.
  @[Tool]
  @[Icon("res://addons/crystal_integration/crystal_icon.svg")]
  node CrystalLanguage < ScriptLanguageExtension do
    @@instance : CrystalLanguage? = nil
    @@registered : Bool = false
    @@created_by_us : Bool = false

    def self.ensure_registered : Void
      return if @@registered && @@instance && !@@instance.not_nil!.pointer.null?
      ptr = Bridge.get_language_object
      if !ptr.null?
        @@instance = Godot::CrystalLanguage.new(ptr)
        @@registered = true
        @@created_by_us = false
        return
      end
      eng_ptr = Bridge.get_singleton("Engine")
      return if eng_ptr.null?
      engine = Godot::Engine.new(eng_ptr)

      # Check if CrystalLanguage is already registered in Engine from another addon/host
      begin
        count = engine.get_script_language_count
        count.times do |i|
          existing = engine.get_script_language(i)
          if existing && !existing.pointer.null?
            cls = existing.call_str("get_class") rescue ""
            lname = (existing.call_str("get_name") rescue "")
            lname = (existing.call_str("_get_name") rescue "") if lname.empty?
            lext = (existing.call_str("get_extension") rescue "")
            lext = (existing.call_str("_get_extension") rescue "") if lext.empty?
            if cls == "CrystalLanguage" || lname == "Crystal" || lext == "cr"
              @@instance = Godot::CrystalLanguage.new(existing.pointer)
              @@registered = true
              @@created_by_us = false
              Bridge.set_language_registered(true)
              Bridge.set_language_object(existing.pointer)
              return
            end
          end
        end
      rescue
      end

      if lang = Godot.create(Godot::CrystalLanguage)
        @@instance = lang
        @@created_by_us = true
        err = engine.register_script_language(lang)
        Bridge.set_language_registered(true)
        Bridge.set_language_object(lang.pointer)
        @@registered = true
      end
    end

    def self.unregister : Void
      return unless @@registered
      was_creator = @@created_by_us
      lang = @@instance
      @@instance = nil
      @@registered = false
      @@created_by_us = false

      return unless was_creator
      Bridge.set_language_registered(false)
      Bridge.set_language_object(Pointer(Void).null)

      return unless lang && !lang.pointer.null? && lang.alive?
      eng_ptr = Bridge.get_singleton("Engine")
      unless eng_ptr.null?
        engine = Godot::Engine.new(eng_ptr)
        begin
          if lang.alive?
            engine.unregister_script_language(lang) rescue nil
          end
        rescue
        end
      end
      if lang.alive?
        lang.destroy rescue nil
      end
    end

    def self.singleton_instance : CrystalLanguage
      if inst = @@instance
        return inst unless inst.pointer.null?
      end
      ensure_registered
      if inst = @@instance
        return inst unless inst.pointer.null?
      end
      ptr = Bridge.get_language_object
      if !ptr.null?
        inst = Godot::CrystalLanguage.new(ptr)
        @@instance = inst
        return inst
      end
      eng_ptr = Bridge.get_singleton("Engine")
      if !eng_ptr.null?
        engine = Godot::Engine.new(eng_ptr)
        count = engine.call_i64("get_script_language_count") rescue 0_i64
        count.times do |i|
          lang_obj = engine.call_obj("get_script_language", i.to_i64) rescue nil
          if lang_obj && !lang_obj.pointer.null?
            cls = lang_obj.call_str("get_class") rescue ""
            lext = lang_obj.call_str("get_extension") rescue ""
            lname = lang_obj.call_str("get_name") rescue ""
            if cls == "CrystalLanguage" || lext == "cr" || lname == "Crystal"
              inst = Godot::CrystalLanguage.new(lang_obj.pointer)
              @@instance = inst
              Bridge.set_language_object(lang_obj.pointer)
              Bridge.set_language_registered(true)
              return inst
            end
          end
        end
        if lang = Godot.create(Godot::CrystalLanguage)
          @@instance = lang
          @@created_by_us = true
          engine.call("register_script_language", lang) rescue nil
          Bridge.set_language_registered(true)
          Bridge.set_language_object(lang.pointer)
          @@registered = true
          return lang
        end
      end
      new
    end

    def self.instance : CrystalLanguage
      singleton_instance
    end

    godot_initialize

    def get_name : String
      "Crystal"
    end

    def get_type : String
      "CrystalScript"
    end

    def get_extension : String
      "cr"
    end

    def get_recognized_extensions : Array(String)
      ["cr"]
    end

    def get_reserved_words : Array(String)
      [
        "node", "resource", "gdclass", "godot_initialize", "class", "module", "struct", "def", "end", "property", "getter", "setter",
        "signal", "alias", "enum", "lib", "fun", "macro", "onready",
        "if", "else", "elsif", "unless", "while", "until", "for", "in", "case", "when",
        "return", "break", "next", "yield", "begin", "rescue", "ensure", "raise", "do",
        "self", "super", "nil", "true", "false", "await", "spawn", "select",
      ]
    end

    def is_control_flow_keyword(kw : String) : Bool
      [
        "if", "else", "elsif", "unless", "while", "until", "for", "in",
        "case", "when", "return", "break", "next", "yield", "begin", "rescue", "ensure", "raise",
      ].includes?(kw)
    end

    def _get_name : String
      get_name
    end

    def _get_type : String
      get_type
    end

    def _get_extension : String
      get_extension
    end

    def _get_recognized_extensions : Array(String)
      get_recognized_extensions
    end

    def _get_reserved_words : Array(String)
      get_reserved_words
    end

    def _is_control_flow_keyword(kw : String) : Bool
      is_control_flow_keyword(kw)
    end

    def make_template(template : String, class_name : String, base_class_name : String) : String
      c_name = class_name.empty? ? "NewNode" : class_name
      b_name = base_class_name.empty? ? "Node" : base_class_name
      if template == "tool"
        "require \"lapis\"\n\n@[Tool]\nnode #{c_name} < #{b_name} do\n  def _ready : Void\n  end\n\n  def _process(delta : Float64) : Void\n  end\nend\n"
      else
        "require \"lapis\"\n\nnode #{c_name} < #{b_name} do\n  def _ready : Void\n  end\n\n  def _process(delta : Float64) : Void\n  end\nend\n"
      end
    end

    def complete_code(code : String, path : String, line : Int32 = 1, column : Int32 = 0) : Array(CompletionItem)
      completions = [] of CompletionItem

      # Extract line prefix before cursor if available
      prefix = ""
      if !code.empty? && line >= 1
        lines = code.split('\n')
        if line <= lines.size
          l_str = lines[line - 1]
          prefix = (column >= 0 && column <= l_str.size) ? l_str[0...column] : l_str
        end
      end
      trimmed_prefix = prefix.strip

      # 1. Comprehensive list of Godot engine classes
      classes = [
        "Node", "Node2D", "Node3D", "CharacterBody2D", "CharacterBody3D",
        "Sprite2D", "Sprite3D", "AnimatedSprite2D", "AnimatedSprite3D",
        "Camera2D", "Camera3D", "Area2D", "Area3D",
        "CollisionShape2D", "CollisionShape3D", "CollisionPolygon2D", "CollisionPolygon3D",
        "RigidBody2D", "RigidBody3D", "StaticBody2D", "StaticBody3D",
        "Path2D", "PathFollow2D", "Path3D", "PathFollow3D",
        "Line2D", "Polygon2D", "Marker2D", "Marker3D",
        "RayCast2D", "RayCast3D", "ShapeCast2D", "ShapeCast3D",
        "SpringArm3D", "Decal", "PointLight2D", "DirectionalLight2D", "DirectionalLight3D", "OmniLight3D", "SpotLight3D",
        "CanvasModulate", "ParallaxBackground", "ParallaxLayer", "RemoteTransform2D",
        "Control", "Label", "Button", "TextureRect", "Panel", "PanelContainer", "ProgressBar",
        "VBoxContainer", "HBoxContainer", "GridContainer", "MarginContainer", "ScrollContainer",
        "LineEdit", "TextEdit", "CodeEdit", "TabBar", "Tree", "ItemList", "ColorRect", "NinePatchRect",
        "AudioStreamPlayer", "AudioStreamPlayer2D", "AudioStreamPlayer3D", "AudioListener2D", "AudioListener3D",
        "AnimationPlayer", "AnimationTree", "Timer", "Skeleton3D", "MeshInstance3D",
        "Resource", "RefCounted", "Image", "Texture2D", "PackedScene", "Shader", "Material", "StandardMaterial3D", "ShaderMaterial",
      ]

      # 2. Context: Inheritance (< ) -> prioritize Godot Classes
      if trimmed_prefix.ends_with?("<") || trimmed_prefix.ends_with?("< ") || trimmed_prefix =~ /<\s*([A-Za-z0-9_]*)$/
        classes.each do |cls|
          completions << CompletionItem.new("class", cls, cls, kind_id: 0_i64, location: 0_i64)
        end
        return completions
      end

      # 3. Context: Annotations (@ or @[) -> prioritize Annotations
      annotations = [
        CompletionItem.new("annotation", "@[Export]", "@[Export]", kind_id: 10_i64, location: 0_i64),
        CompletionItem.new("annotation", "@[Export(range: ...)]", "@[Export(range: 0.0_f32..100.0_f32, step: 1.0_f32)]", kind_id: 10_i64, location: 0_i64),
        CompletionItem.new("annotation", "@[ExportEnum(...)]", "@[ExportEnum(OptionA, OptionB)]", kind_id: 10_i64, location: 0_i64),
        CompletionItem.new("annotation", "@[ExportFile]", "@[ExportFile(\"*.png,*.jpg\")]", kind_id: 10_i64, location: 0_i64),
        CompletionItem.new("annotation", "@[ExportDir]", "@[ExportDir]", kind_id: 10_i64, location: 0_i64),
        CompletionItem.new("annotation", "@[ExportFlags(...)]", "@[ExportFlags(FlagA, FlagB)]", kind_id: 10_i64, location: 0_i64),
        CompletionItem.new("annotation", "@[ExportExpEasing]", "@[ExportExpEasing]", kind_id: 10_i64, location: 0_i64),
        CompletionItem.new("annotation", "@[Tool]", "@[Tool]", kind_id: 10_i64, location: 0_i64),
        CompletionItem.new("annotation", "@[Icon(...)]", "@[Icon(\"res://icon.svg\")]", kind_id: 10_i64, location: 0_i64),
        CompletionItem.new("annotation", "@[RPC]", "@[RPC]", kind_id: 10_i64, location: 0_i64),
        CompletionItem.new("annotation", "@[Abstract]", "@[Abstract]", kind_id: 10_i64, location: 0_i64),
        CompletionItem.new("annotation", "@[StaticUnload]", "@[StaticUnload]", kind_id: 10_i64, location: 0_i64),
      ]

      if trimmed_prefix.starts_with?("@") || trimmed_prefix.ends_with?("@") || trimmed_prefix.ends_with?("@[") || trimmed_prefix =~ /@\[?([A-Za-z0-9_]*)$/
        annotations.each { |a| completions << a }
        return completions
      end

      # 4. Context: Virtual callbacks (def _ or _ or def )
      def_already_typed = trimmed_prefix.starts_with?("def ") || trimmed_prefix.starts_with?("def") || trimmed_prefix =~ /def\s+/
      cb_prefix = def_already_typed ? "" : "def "
      virtual_callbacks = [
        CompletionItem.new("method", "_ready : Void", "#{cb_prefix}_ready : Void\n  \nend", kind_id: 1_i64, location: 0_i64),
        CompletionItem.new("method", "_process(delta : Float64) : Void", "#{cb_prefix}_process(delta : Float64) : Void\n  \nend", kind_id: 1_i64, location: 0_i64),
        CompletionItem.new("method", "_physics_process(delta : Float64) : Void", "#{cb_prefix}_physics_process(delta : Float64) : Void\n  \nend", kind_id: 1_i64, location: 0_i64),
        CompletionItem.new("method", "_enter_tree : Void", "#{cb_prefix}_enter_tree : Void\n  \nend", kind_id: 1_i64, location: 0_i64),
        CompletionItem.new("method", "_exit_tree : Void", "#{cb_prefix}_exit_tree : Void\n  \nend", kind_id: 1_i64, location: 0_i64),
        CompletionItem.new("method", "_input(event : InputEvent) : Void", "#{cb_prefix}_input(event : InputEvent) : Void\n  \nend", kind_id: 1_i64, location: 0_i64),
        CompletionItem.new("method", "_unhandled_input(event : InputEvent) : Void", "#{cb_prefix}_unhandled_input(event : InputEvent) : Void\n  \nend", kind_id: 1_i64, location: 0_i64),
        CompletionItem.new("method", "_unhandled_key_input(event : InputEvent) : Void", "#{cb_prefix}_unhandled_key_input(event : InputEvent) : Void\n  \nend", kind_id: 1_i64, location: 0_i64),
        CompletionItem.new("method", "_shortcut_input(event : InputEvent) : Void", "#{cb_prefix}_shortcut_input(event : InputEvent) : Void\n  \nend", kind_id: 1_i64, location: 0_i64),
        CompletionItem.new("method", "_gui_input(event : InputEvent) : Void", "#{cb_prefix}_gui_input(event : InputEvent) : Void\n  \nend", kind_id: 1_i64, location: 0_i64),
      ]

      if trimmed_prefix.starts_with?("def _") || trimmed_prefix == "_" || trimmed_prefix == "def" || trimmed_prefix == "def " || trimmed_prefix.ends_with?("def ") || trimmed_prefix.ends_with?("_")
        virtual_callbacks.each { |cb| completions << cb }
        if trimmed_prefix.starts_with?("def _") || trimmed_prefix == "_" || trimmed_prefix.ends_with?("_")
          return completions
        end
      end

      # 5. Context: Godot Namespace & Singletons (Godot:: or ::)
      godot_singletons = [
        "Engine", "Input", "Time", "DisplayServer", "RenderingServer", "AudioServer",
        "PhysicsServer2D", "PhysicsServer3D", "NavigationServer2D", "NavigationServer3D",
        "ClassDB", "ResourceLoader", "ResourceSaver", "TranslationServer",
        "Vector2", "Vector2i", "Vector3", "Vector3i", "Vector4", "Vector4i",
        "Color", "Rect2", "Rect2i", "Transform2D", "Transform3D", "Basis", "Quaternion", "Plane", "AABB",
        "RID", "Callable", "Signal",
      ]
      if trimmed_prefix.ends_with?("::") || trimmed_prefix.ends_with?("Godot::") || trimmed_prefix =~ /(?:Godot)?::([A-Za-z0-9_]*)$/
        godot_singletons.each do |s|
          completions << CompletionItem.new("constant", s, s, kind_id: 6_i64, location: 0_i64)
        end
        classes.each do |cls|
          completions << CompletionItem.new("class", cls, cls, kind_id: 0_i64, location: 0_i64)
        end
        return completions
      end

      # 6. Context: Common Node member access (. or self.)
      if trimmed_prefix.ends_with?(".") || trimmed_prefix =~ /\.\s*([a-zA-Z0-9_]*)$/
        node_members = [
          CompletionItem.new("property", "name", "name", kind_id: 4_i64, location: 0_i64),
          CompletionItem.new("property", "position", "position", kind_id: 4_i64, location: 0_i64),
          CompletionItem.new("property", "rotation", "rotation", kind_id: 4_i64, location: 0_i64),
          CompletionItem.new("property", "scale", "scale", kind_id: 4_i64, location: 0_i64),
          CompletionItem.new("property", "visible", "visible", kind_id: 4_i64, location: 0_i64),
          CompletionItem.new("method", "queue_free", "queue_free", kind_id: 1_i64, location: 0_i64),
          CompletionItem.new("method", "add_child(node)", "add_child(node)", kind_id: 1_i64, location: 0_i64),
          CompletionItem.new("method", "remove_child(node)", "remove_child(node)", kind_id: 1_i64, location: 0_i64),
          CompletionItem.new("method", "get_child(idx)", "get_child(idx)", kind_id: 1_i64, location: 0_i64),
          CompletionItem.new("method", "get_child_count", "get_child_count", kind_id: 1_i64, location: 0_i64),
          CompletionItem.new("method", "get_parent", "get_parent", kind_id: 1_i64, location: 0_i64),
          CompletionItem.new("method", "get_node(path)", "get_node(\"path\")", kind_id: 1_i64, location: 0_i64),
          CompletionItem.new("method", "get_tree", "get_tree", kind_id: 1_i64, location: 0_i64),
          CompletionItem.new("method", "call_deferred(method)", "call_deferred(\"method\")", kind_id: 1_i64, location: 0_i64),
        ]
        node_members.each { |m| completions << m }
        return completions
      end

      # 7. Node DSL macros & declarations (kind: 10 Keyword / Macro)
      completions << CompletionItem.new("macro", "node <Class> < <Parent>", "node Name < Node do\n  \nend", kind_id: 10_i64, location: 0_i64)
      completions << CompletionItem.new("macro", "resource <Class> do", "resource Name do\n  \nend", kind_id: 10_i64, location: 0_i64)
      completions << CompletionItem.new("macro", "godot_initialize do", "godot_initialize do\n  \nend", kind_id: 10_i64, location: 0_i64)
      completions << CompletionItem.new("keyword", "property <name> : <Type>", "property name : String", kind_id: 4_i64, location: 0_i64)
      completions << CompletionItem.new("keyword", "getter <name> : <Type>", "getter name : String", kind_id: 4_i64, location: 0_i64)
      completions << CompletionItem.new("keyword", "setter <name> : <Type>", "setter name : String", kind_id: 4_i64, location: 0_i64)
      completions << CompletionItem.new("keyword", "signal <name>", "signal name", kind_id: 2_i64, location: 0_i64)
      completions << CompletionItem.new("keyword", "signal <name>(<args>)", "signal name(arg : String)", kind_id: 2_i64, location: 0_i64)
      completions << CompletionItem.new("keyword", "await(<signal>)", "await(signal)", kind_id: 10_i64, location: 0_i64)

      # 8. Include annotations and virtual callbacks
      annotations.each { |a| completions << a }
      virtual_callbacks.each do |cb|
        unless completions.any? { |c| c.display_text == cb.display_text }
          completions << cb
        end
      end

      # 9. Crystal control flow & keywords (kind: 10 Keyword)
      keywords = [
        "def", "class", "module", "struct", "enum", "alias", "lib", "fun",
        "if", "else", "elsif", "unless", "while", "until", "for", "in", "case", "when",
        "return", "break", "next", "yield", "begin", "rescue", "ensure", "raise", "do", "end",
        "self", "super", "nil", "true", "false", "spawn", "select",
      ]
      keywords.each do |kw|
        completions << CompletionItem.new("keyword", kw, kw, kind_id: 10_i64, location: 0_i64)
      end

      # 10. Core Godot Classes (location: 512 so local symbols/keywords rank first)
      classes.each do |cls|
        completions << CompletionItem.new("class", cls, cls, kind_id: 0_i64, location: 512_i64)
      end

      # 11. Parse local symbols from active code buffer (location: 0)
      if !code.empty?
        code.each_line do |line_str|
          stripped = line_str.strip
          if stripped =~ /def\s+([a-zA-Z0-9_]+)/
            fn_name = $1
            unless completions.any? { |c| c.display_text == fn_name || c.display_text.starts_with?("#{fn_name}(") || c.display_text.starts_with?("#{fn_name} ") }
              completions << CompletionItem.new("method", "#{fn_name}()", "#{fn_name}()", kind_id: 1_i64, location: 0_i64)
            end
          elsif stripped =~ /(?:property|getter|setter)\s+([a-zA-Z0-9_]+)/
            prop_name = $1
            unless completions.any? { |c| c.display_text == prop_name || c.display_text.starts_with?("#{prop_name} ") }
              completions << CompletionItem.new("property", prop_name, prop_name, kind_id: 4_i64, location: 0_i64)
            end
          elsif stripped =~ /signal\s+([a-zA-Z0-9_]+)/
            sig_name = $1
            unless completions.any? { |c| c.display_text == sig_name || c.display_text.starts_with?("#{sig_name} ") }
              completions << CompletionItem.new("signal", sig_name, sig_name, kind_id: 2_i64, location: 0_i64)
              completions << CompletionItem.new("method", "emit_#{sig_name}", "emit_#{sig_name}", kind_id: 1_i64, location: 0_i64)
            end
          end
        end
      end

      completions
    end

    def self._godot_has_virtual_method(method_name : String) : Bool
      norm = method_name.starts_with?('_') ? method_name : "_#{method_name}"
      case norm
      when "_init", "_finish", "_thread_enter", "_thread_exit", "_frame",
           "_get_name", "_get_type", "_get_extension", "_get_recognized_extensions",
           "_get_reserved_words", "_is_control_flow_keyword", "_get_comment_delimiters",
           "_get_doc_comment_delimiters", "_get_string_delimiters", "_make_template",
           "_get_built_in_templates", "_is_using_templates", "_validate", "_validate_path",
           "_create_script", "_has_named_classes", "_supports_builtin_mode",
           "_supports_documentation", "_can_inherit_from_file", "_find_function",
           "_make_function", "_can_make_function",
           "_open_in_external_editor", "_overrides_external_editor",
           "_preferred_file_name_casing", "_complete_code",
           "_lookup_code", "_auto_indent_code", "_handles_global_class_type",
           "_get_global_class_name", "_debug_get_error", "_debug_get_stack_level_count",
           "_debug_get_stack_level_line", "_debug_get_stack_level_function",
           "_debug_get_stack_level_source", "_debug_get_stack_level_locals",
           "_debug_get_stack_level_members", "_debug_get_globals",
           "_debug_get_stack_level_instance", "_debug_parse_stack_level_expression",
           "_debug_get_current_stack_info", "_reload_all_scripts", "_reload_scripts",
           "_reload_tool_script", "_get_public_functions", "_get_public_constants",
           "_get_public_annotations", "_profiling_start", "_profiling_stop",
           "_profiling_set_save_native_calls", "_profiling_get_accumulated_data",
           "_profiling_get_frame_data",
           "_add_global_constant", "_add_named_global_constant", "_remove_named_global_constant"
        true
      else
        false
      end
    end

    def _godot_call_virtual_with_data(method_name : String, args : Void**, ret : Void*) : Void
      norm = method_name.starts_with?('_') ? method_name : "_#{method_name}"
      case norm
      when "_init", "_finish", "_thread_enter", "_thread_exit", "_frame"
        # No-op void lifecycle hooks
        return
      when "_get_name"
        Bridge.ret_string(ret, "Crystal")
      when "_get_type"
        Bridge.ret_string(ret, "CrystalScript")
      when "_get_extension"
        Bridge.ret_string(ret, "cr")
      when "_get_recognized_extensions"
        Bridge.ret_packed_string_array(ret, ["cr"])
      when "_get_reserved_words"
        words = [
          "node", "resource", "gdclass", "godot_initialize", "class", "module", "struct", "def", "end", "property", "getter", "setter",
          "signal", "alias", "enum", "lib", "fun", "macro", "onready",
          "if", "else", "elsif", "unless", "while", "until", "for", "in", "case", "when",
          "return", "break", "next", "yield", "begin", "rescue", "ensure", "raise", "do",
          "self", "super", "nil", "true", "false", "await", "spawn", "select",
        ]
        Bridge.ret_packed_string_array(ret, words)
      when "_is_control_flow_keyword"
        kw = Bridge.arg_to_string(args[0])
        is_ctrl = [
          "if", "else", "elsif", "unless", "while", "until", "for", "in",
          "case", "when", "return", "break", "next", "yield", "begin", "rescue", "ensure", "raise",
        ].includes?(kw)
        ret.as(UInt8*).value = is_ctrl ? 1_u8 : 0_u8
      when "_get_comment_delimiters"
        Bridge.ret_packed_string_array(ret, ["#"])
      when "_get_doc_comment_delimiters"
        Bridge.ret_packed_string_array(ret, ["##"])
      when "_get_string_delimiters"
        Bridge.ret_packed_string_array(ret, ["\" \"", "' '"])
      when "_make_template"
        begin
          template = (!args.null? && !args[0].null?) ? (Bridge.arg_to_string(args[0]) rescue "") : ""
          c_name = (!args.null? && !args[1].null?) ? (Bridge.arg_to_string(args[1]) rescue "") : ""
          b_name = (!args.null? && !args[2].null?) ? (Bridge.arg_to_string(args[2]) rescue "") : ""
          c_name = "NewNode" if c_name.empty?
          b_name = "Node" if b_name.empty?

          code = if !template.empty?
                   template.gsub("_CLASS_", c_name).gsub("_BASE_", b_name)
                 else
                   "require \"lapis\"\n\n# #{c_name} node\nnode #{c_name} < #{b_name} do\n  def _ready : Void\n    Godot.print(\"#{c_name} initialized\")\n  end\n\n  def _process(delta : Float64) : Void\n  end\nend\n"
                 end

          script = Godot.create(Godot::CrystalScript)
          if script && !script.pointer.null?
            script.source_code = code
            Bridge.ret_ref(ret, script.pointer)
          else
            Godot.printerr("[CrystalLanguage._make_template] Error: Failed to create CrystalScript resource!")
            Bridge.ret_ref(ret, Pointer(Void).null)
          end
        rescue ex
          Godot.printerr("[CrystalLanguage._make_template] Exception: #{ex.message}")
          Bridge.ret_ref(ret, Pointer(Void).null)
        end
      when "_get_built_in_templates"
        begin
          base_class = (!args.null? && !args[0].null?) ? (Bridge.arg_to_string(args[0]) rescue "") : ""
          templates = CrystalLanguage.get_built_in_templates(base_class)
          Bridge.ret_script_templates(ret, templates)
        rescue ex
          Godot.printerr("[CrystalLanguage._get_built_in_templates] Exception: #{ex.message}")
          Bridge.ret_array_empty(ret)
        end
      when "_is_using_templates"
        ret.as(UInt8*).value = 1_u8
      when "_validate"
        begin
          script_code = (!args.null? && !args[0].null?) ? (Bridge.arg_to_string(args[0]) rescue "") : ""
          script_path = (!args.null? && !args[1].null?) ? (Bridge.arg_to_string(args[1]) rescue "") : ""

          # 1. Fast static syntax analysis (< 1ms)
          val_res = CrystalValidator.validate(script_code, script_path)

          # 2. Check Lapis LSP (Ameba + Ameba-Security) diagnostics if syntax is clean
          all_errors = val_res.errors.dup
          all_warnings = val_res.warnings.dup

          if CrystalLSP.instance.running?
            CrystalLSP.instance.sync_document(script_path, script_code)
            if lsp_diags = CrystalLSP.instance.get_diagnostics(script_path)
              lsp_diags.each do |diag|
                if diag.severity == 1
                  all_errors << diag unless all_errors.any? { |e| e.line == diag.line }
                else
                  all_warnings << diag unless all_warnings.any? { |w| w.line == diag.line }
                end
              end
            end
          elsif CrystalLSP.instance.available?
            CrystalLSP.instance.ensure_started_async
          end

          is_valid = all_errors.empty?

          c_errors = all_errors.map do |err|
            Bridge::BridgeValidationError.new(
              err.line,
              err.column,
              err.message.to_unsafe
            )
          end

          c_warnings = all_warnings.map do |warn|
            Bridge::BridgeValidationWarning.new(
              warn.line,
              0,
              warn.message.to_unsafe
            )
          end

          Bridge.ret_dictionary_validate_ex(ret, is_valid, c_errors, c_warnings)
        rescue ex
          Godot.printerr("[CrystalLanguage._validate] Exception: #{ex.message}")
          Bridge.ret_dictionary_validate(ret, true)
        end
      when "_validate_path"
        Bridge.ret_string(ret, "")
      when "_create_script"
        begin
          script = Godot.create(Godot::CrystalScript)
          if script && !script.pointer.null?
            Bridge.ret_object(ret, script.pointer)
          else
            Bridge.ret_object(ret, Pointer(Void).null)
          end
        rescue ex
          Godot.printerr("[CrystalLanguage._create_script] Exception: #{ex.message}")
          Bridge.ret_object(ret, Pointer(Void).null)
        end
      when "_has_named_classes"
        ret.as(UInt8*).value = 0_u8
      when "_supports_builtin_mode"
        ret.as(UInt8*).value = 0_u8
      when "_supports_documentation"
        ret.as(UInt8*).value = 1_u8
      when "_can_inherit_from_file"
        ret.as(UInt8*).value = 0_u8
      when "_find_function"
        fn = Bridge.arg_to_string(args[0])
        code = Bridge.arg_to_string(args[1])
        pattern = /^def\s+#{Regex.escape(fn)}(?:\b|\s|\(|:|$)/
        line_found = -1
        code.split("\n").each_with_index do |l, idx|
          if l.strip =~ pattern
            line_found = idx + 1
            break
          end
        end
        ret.as(Int32*).value = line_found.to_i32
      when "_make_function"
        c_name = Bridge.arg_to_string(args[0])
        fn = Bridge.arg_to_string(args[1])
        Bridge.ret_string(ret, "def #{fn} : Void\nend\n")
      when "_can_make_function"
        ret.as(UInt8*).value = 1_u8
      when "_open_in_external_editor"
        ret.as(Int32*).value = 2_i32 # ERR_UNAVAILABLE
      when "_overrides_external_editor"
        ret.as(UInt8*).value = 0_u8
      when "_preferred_file_name_casing"
        ret.as(Int32*).value = 2_i32 # SnakeCase
      when "_complete_code"
        begin
          raw_code = (!args.null? && !args[0].null?) ? (Bridge.arg_to_string(args[0]) rescue "") : ""
          path = (!args.null? && !args[1].null?) ? (Bridge.arg_to_string(args[1]) rescue "") : ""

          # Detect caret position from Godot's CodeEdit Unicode sentinel \u{FFFF}
          caret_line = 1
          caret_col = 0
          clean_code = raw_code
          cursor_prefix = ""

          if idx = raw_code.index('\u{FFFF}')
            prefix_text = raw_code[0...idx]
            lines_before = prefix_text.split('\n')
            caret_line = lines_before.size
            caret_col = lines_before.last?.try(&.size) || 0
            clean_code = raw_code.delete('\u{FFFF}')
            cursor_prefix = lines_before.last? || ""
          end

          # Determine whether to force-open popup (at trigger boundaries or empty prefix)
          trimmed_cp = cursor_prefix.strip
          force_popup = trimmed_cp.empty? ||
                        trimmed_cp.ends_with?("@") ||
                        trimmed_cp.ends_with?("@[") ||
                        trimmed_cp.ends_with?("<") ||
                        trimmed_cp.ends_with?("::") ||
                        trimmed_cp.ends_with?(".") ||
                        trimmed_cp.ends_with?("_") ||
                        trimmed_cp.ends_with?("def") ||
                        trimmed_cp.ends_with?("def ")

          # 1. Query LSP only if running and advertising completion support (non-blocking)
          items : Array(CompletionItem)? = nil
          if CrystalLSP.instance.running?
            items = CrystalLSP.instance.request_completion(clean_code, path, caret_line, caret_col, timeout_ms: 60)
          end

          # 2. Rich built-in completions
          builtin_items = complete_code(clean_code, path, caret_line, caret_col)

          # 3. Merge LSP with built-ins (prioritize LSP, ensure built-in keywords/macros remain)
          final_items = if items && !items.empty?
            seen = Set(String).new
            merged = [] of CompletionItem
            items.each do |it|
              seen << it.display_text
              merged << it
            end
            builtin_items.each do |it|
              unless seen.includes?(it.display_text)
                seen << it.display_text
                merged << it
              end
            end
            merged
          else
            builtin_items
          end

          # Convert to BridgeCompletionOption structs
          c_options = final_items.map do |it|
            Bridge::BridgeCompletionOption.new(
              it.kind_id,
              it.display_text.to_unsafe,
              it.insert_text.to_unsafe,
              it.default_value.to_unsafe,
              it.location
            )
          end

          Godot.log_trace("Language", "[CrystalLanguage._complete_code] Returning #{c_options.size} items to Godot (force=#{force_popup})")
          Bridge.ret_dictionary_complete_code_ex(ret, 0_i64, force_popup, "", c_options)
        rescue ex
          Godot.printerr("[CrystalLanguage._complete_code] Exception: #{ex.message}")
          Bridge.ret_dictionary_complete_code(ret)
        end
      when "_lookup_code"
        begin
          code = (!args.null? && !args[0].null?) ? (Bridge.arg_to_string(args[0]) rescue "") : ""
          symbol = (!args.null? && !args[1].null?) ? (Bridge.arg_to_string(args[1]) rescue "") : ""
          path = (!args.null? && !args[2].null?) ? (Bridge.arg_to_string(args[2]) rescue "") : ""

          if symbol.empty?
            Bridge.ret_dictionary_lookup_code(ret)
            return
          end

          # Determine exact line and column where symbol appears in code
          caret_line = 1
          caret_col = 0
          code.split('\n').each_with_index do |l, idx|
            if c_idx = l.index(symbol)
              caret_line = idx + 1
              caret_col = c_idx
              break
            end
          end

          # 1. Query LSP definition and hover documentation if running and supported
          target = CrystalLSP.instance.request_definition(code, path, caret_line, caret_col, timeout_ms: 150)
          hover_doc = CrystalLSP.instance.request_hover(code, path, caret_line, caret_col, timeout_ms: 80)
          doc_text = hover_doc || (target ? "Defined in #{target[0]}:#{target[1]}" : "")

          if target
            target_path, target_line = target
            Bridge.ret_dictionary_lookup_code_ex(
              ret,
              0_i64, # OK
              0_i64, # LookupResultScriptLocation
              "",
              symbol,
              doc_text,
              target_path,
              target_line.to_i64
            )
            return
          end

          # 2. Check local script buffer for def/property/signal/node declaration
          target_line = -1
          code.split("\n").each_with_index do |line_content, idx|
            trimmed = line_content.strip
            if trimmed =~ /(?:def|property|getter|setter|signal|node)\s+#{Regex.escape(symbol)}(?:\b|\s|\()/
              target_line = idx + 1
              break
            end
          end

          if target_line > 0
            desc = doc_text.empty? ? "Defined at line #{target_line}" : doc_text
            Bridge.ret_dictionary_lookup_code_ex(
              ret,
              0_i64, # OK
              0_i64, # LookupResultScriptLocation
              "",
              symbol,
              desc,
              path,
              target_line.to_i64
            )
            return
          end

          # 3. Check registered global classes from ClassRegistry
          entry = ClassRegistry.entries.find { |e| e.class_name == symbol }
          if entry && !entry.script_path.empty?
            Bridge.ret_dictionary_lookup_code_ex(
              ret,
              0_i64, # OK
              0_i64, # LookupResultScriptLocation
              entry.class_name,
              "",
              "Crystal class #{entry.class_name}",
              entry.script_path,
              1_i64
            )
            return
          end

          # 4. Check Godot engine ClassDB classes
          eng_ptr = Bridge.get_singleton("ClassDB")
          if !eng_ptr.null?
            cdb = Godot::ClassDB.new(eng_ptr)
            if cdb.class_exists(symbol)
              Bridge.ret_dictionary_lookup_code_ex(
                ret,
                0_i64, # OK
                1_i64, # LookupResultClass
                symbol,
                "",
                "Godot Engine Class #{symbol}",
                "",
                -1_i64
              )
              return
            end
          end

          # Fallback: symbol not found
          Bridge.ret_dictionary_lookup_code(ret)
        rescue ex
          Bridge.ret_dictionary_lookup_code(ret)
        end
      when "_auto_indent_code"
        code = Bridge.arg_to_string(args[0])
        from_line = args[1].as(Int32*).value
        to_line = args[2].as(Int32*).value
        Bridge.ret_string(ret, auto_indent_code(code, from_line, to_line))
      when "_handles_global_class_type"
        t = Bridge.arg_to_string(args[0])
        ret.as(UInt8*).value = (t.compare("CrystalScript", case_insensitive: true) == 0 ||
                                t.compare("Crystal", case_insensitive: true) == 0 ||
                                t.compare("Script", case_insensitive: true) == 0) ? 1_u8 : 0_u8
      when "_get_global_class_name"
        path = Bridge.arg_to_string(args[0])
        clean_path = path.sub(/^res:\/\//, "").lstrip('/').gsub('\\', '/')
        if !clean_path.downcase.ends_with?(".cr") ||
           clean_path.starts_with?("src/") ||
           clean_path.starts_with?("addons/") ||
           clean_path.starts_with?("template/") ||
           clean_path.starts_with?("template-addon/") ||
           clean_path.starts_with?("lib/") ||
           clean_path.starts_with?("spec/") ||
           clean_path.starts_with?("tools/") ||
           clean_path.starts_with?("benchmarks/") ||
           clean_path.starts_with?("scratch/") ||
           clean_path.starts_with?("examples/") ||
           clean_path.starts_with?(".agents/") ||
           clean_path.starts_with?("docs/") ||
           clean_path.starts_with?("bin/") ||
           clean_path.includes?("/src/")
          Bridge.ret_dictionary_empty(ret)
        else
          begin
            c_name, b_type, icon_path = CrystalLanguage.inspect_file_global_class(path)
            if !c_name.empty? && !ClassRegistry.find(c_name)
              Bridge.ret_dictionary_global_class(ret, c_name, b_type, icon_path)
            else
              Bridge.ret_dictionary_empty(ret)
            end
          rescue
            Bridge.ret_dictionary_empty(ret)
          end
        end
      when "_debug_get_error"
        Bridge.ret_string(ret, "")
      when "_debug_get_stack_level_count"
        ret.as(Int32*).value = 0_i32
      when "_debug_get_stack_level_line"
        ret.as(Int32*).value = 0_i32
      when "_debug_get_stack_level_function"
        Bridge.ret_string(ret, "")
      when "_debug_get_stack_level_source"
        Bridge.ret_string(ret, "")
      when "_debug_get_stack_level_locals", "_debug_get_stack_level_members", "_debug_get_globals"
        Bridge.ret_dictionary_empty(ret)
      when "_debug_get_stack_level_instance"
        ret.as(Void**).value = Pointer(Void).null
      when "_debug_parse_stack_level_expression"
        Bridge.ret_string(ret, "")
      when "_debug_get_current_stack_info"
        return
      when "_reload_all_scripts", "_reload_scripts", "_reload_tool_script",
           "_profiling_start", "_profiling_stop", "_profiling_set_save_native_calls",
           "_add_global_constant", "_add_named_global_constant", "_remove_named_global_constant"
        return
      when "_get_public_functions", "_get_public_annotations"
        return
      when "_get_public_constants"
        return
      when "_profiling_get_accumulated_data", "_profiling_get_frame_data"
        ret.as(Int32*).value = 0_i32
      else
        super
      end
    end

    def auto_indent_code(code : String, from_line : Int32, to_line : Int32) : String
      crlf = code.includes?("\r\n")
      newline = crlf ? "\r\n" : "\n"
      lines = code.gsub("\r\n", "\n").split('\n')
      indent_level = 0
      result = [] of String

      lines.each_with_index do |line, idx|
        stripped = line.strip
        macro_inner = if stripped.starts_with?("{%") && stripped.ends_with?("%}")
                        stripped[2...-2].strip
                      else
                        ""
                      end

        if stripped.starts_with?("end") || stripped.starts_with?("else") ||
           stripped.starts_with?("elsif") || stripped.starts_with?("rescue") ||
           stripped.starts_with?("ensure") || stripped.starts_with?("when") ||
           macro_inner == "end" || macro_inner.starts_with?("end ") ||
           macro_inner == "else" || macro_inner.starts_with?("elsif ")
          indent_level = Math.max(0, indent_level - 1)
        end

        if idx >= from_line && idx <= to_line
          result << ("  " * indent_level) + stripped
        else
          result << line
        end

        macro_opens = !macro_inner.empty? &&
                      !macro_inner.ends_with?(" end") && !macro_inner.includes?("; end") &&
                      (macro_inner.starts_with?("if ") || macro_inner.starts_with?("unless ") ||
                       macro_inner.starts_with?("for ") || macro_inner == "begin" ||
                       macro_inner.starts_with?("begin ") || macro_inner == "else" ||
                       macro_inner.starts_with?("elsif "))

        if stripped.ends_with?(" do") || stripped.starts_with?("def ") ||
           stripped.starts_with?("class ") || stripped.starts_with?("module ") ||
           stripped.starts_with?("struct ") || stripped.starts_with?("if ") ||
           stripped.starts_with?("unless ") || stripped.starts_with?("while ") ||
           stripped.starts_with?("case ") || stripped.starts_with?("begin") ||
           stripped.starts_with?("else") || stripped.starts_with?("elsif ") ||
           macro_opens
          indent_level += 1
        end
      end

      result.join(newline)
    end

    def self.inspect_file_global_class(path : String) : Tuple(String, String, String)
      return {"", "", ""} unless path.downcase.ends_with?(".cr")
      clean_path = path.sub(/^res:\/\//, "").lstrip('/')
      if clean_path.starts_with?("src/") ||
         clean_path.starts_with?("addons/") ||
         clean_path.starts_with?("template/") ||
         clean_path.starts_with?("template-addon/") ||
         clean_path.starts_with?("lib/") ||
         clean_path.starts_with?("spec/") ||
         clean_path.starts_with?("tools/") ||
         clean_path.starts_with?("benchmarks/") ||
         clean_path.starts_with?("scratch/") ||
         clean_path.starts_with?("examples/") ||
         clean_path.starts_with?(".agents/") ||
         clean_path.starts_with?("docs/") ||
         clean_path.starts_with?("bin/") ||
         clean_path.includes?("/src/")
        return {"", "", ""}
      end
      fs_path = ResourceFormatSaverCrystal.resolve_save_path(path)
      if fs_path.empty? || !File.exists?(fs_path)
        fs_path = path.starts_with?("res://") ? path.sub("res://", "") : path
      end
      return {"", "", ""} unless File.exists?(fs_path)
      begin
        content = File.read(fs_path)
        return {"", "", ""} unless content.valid_encoding?
        class_name = ""
        base_type = "Node"
        icon_path = ""
        content.each_line do |line|
          trimmed = line.strip
          if trimmed =~ /@\[Icon\("([^"]+)"\)\]/
            icon_path = $1
          end
          if trimmed =~ /(?:^|\s)node\s+([A-Za-z0-9_]+)(?:\s*<\s*([A-Za-z0-9_:]+))?(?:\s+do|\s*$)/
            class_name = $1
            base_type = $2 ? $2.split("::").last : "Node"
            break
          end
        end
        {class_name, base_type, icon_path}
      rescue
        {"", "", ""}
      end
    end

    def self.get_built_in_templates(base_class : String = "") : Array(Bridge::BridgeScriptTemplate)
      templates = [] of Bridge::BridgeScriptTemplate

      # 1. Standard Node Template
      t_std = "require \"lapis\"\n\n# _CLASS_ node\nnode _CLASS_ < _BASE_ do\n  def _ready : Void\n    Godot.print(\"_CLASS_ initialized\")\n  end\n\n  def _process(delta : Float64) : Void\n  end\nend\n"
      templates << Bridge::BridgeScriptTemplate.new(
        "Node".to_unsafe,
        "Standard Node".to_unsafe,
        "Base node with _ready and _process lifecycle callbacks".to_unsafe,
        t_std.to_unsafe,
        1_i64
      )

      # 2. Physics Movement 2D Template
      if base_class.empty? || base_class == "Node" || base_class == "Node2D" || base_class == "CharacterBody2D" || base_class.includes?("2D")
        t_2d = "require \"lapis\"\n\n# _CLASS_ 2D character controller\nnode _CLASS_ < CharacterBody2D do\n  @[Export]\n  property speed : Float32 = 300.0_f32\n\n  @[Export]\n  property jump_velocity : Float32 = -400.0_f32\n\n  def _physics_process(delta : Float64) : Void\n    unless is_on_floor\n      vel = velocity\n      vel.y += 980.0_f32 * delta.to_f32\n      self.velocity = vel\n    end\n\n    if Godot::Input.is_action_just_pressed(\"ui_accept\") && is_on_floor\n      vel = velocity\n      vel.y = jump_velocity\n      self.velocity = vel\n    end\n\n    direction = Godot::Input.get_axis(\"ui_left\", \"ui_right\")\n    vel = velocity\n    if direction != 0.0_f32\n      vel.x = direction * speed\n    else\n      vel.x = Math.step(vel.x, 0.0_f32, speed * delta.to_f32)\n    end\n    self.velocity = vel\n\n    move_and_slide\n  end\nend\n"
        templates << Bridge::BridgeScriptTemplate.new(
          "CharacterBody2D".to_unsafe,
          "Physics Movement (2D)".to_unsafe,
          "2D platformer movement controller with gravity and jump".to_unsafe,
          t_2d.to_unsafe,
          2_i64
        )
      end

      # 3. Physics Movement 3D Template
      if base_class.empty? || base_class == "Node" || base_class == "Node3D" || base_class == "CharacterBody3D" || base_class.includes?("3D")
        t_3d = "require \"lapis\"\n\n# _CLASS_ 3D character controller\nnode _CLASS_ < CharacterBody3D do\n  @[Export]\n  property speed : Float32 = 5.0_f32\n\n  @[Export]\n  property jump_velocity : Float32 = 4.5_f32\n\n  def _physics_process(delta : Float64) : Void\n    unless is_on_floor\n      vel = velocity\n      vel.y -= 9.8_f32 * delta.to_f32\n      self.velocity = vel\n    end\n\n    if Godot::Input.is_action_just_pressed(\"ui_accept\") && is_on_floor\n      vel = velocity\n      vel.y = jump_velocity\n      self.velocity = vel\n    end\n\n    input_dir = Godot::Input.get_vector(\"ui_left\", \"ui_right\", \"ui_up\", \"ui_down\")\n    direction = (transform.basis * Vector3.new(input_dir.x, 0.0_f32, input_dir.y)).normalized\n    vel = velocity\n    if direction.length_squared > 0.001_f32\n      vel.x = direction.x * speed\n      vel.z = direction.z * speed\n    else\n      vel.x = Math.step(vel.x, 0.0_f32, speed * delta.to_f32)\n      vel.z = Math.step(vel.z, 0.0_f32, speed * delta.to_f32)\n    end\n    self.velocity = vel\n\n    move_and_slide\n  end\nend\n"
        templates << Bridge::BridgeScriptTemplate.new(
          "CharacterBody3D".to_unsafe,
          "Physics Movement (3D)".to_unsafe,
          "3D movement controller with directional input, gravity, and jump".to_unsafe,
          t_3d.to_unsafe,
          3_i64
        )
      end

      # 4. In-Editor Tool Script Template
      t_tool = "require \"lapis\"\n\n# _CLASS_ in-editor tool script\n@[Tool]\nnode _CLASS_ < _BASE_ do\n  @[Export]\n  property active : Bool = true\n\n  @[ExportToolButton(\"Execute Action\")]\n  def execute_action : Void\n    Godot.print(\"[_CLASS_] Action executed in editor!\")\n  end\n\n  def _ready : Void\n    if Godot::Engine.is_editor_hint\n      Godot.print(\"[_CLASS_] Running in editor\")\n    end\n  end\nend\n"
      templates << Bridge::BridgeScriptTemplate.new(
        "Node".to_unsafe,
        "Tool Script (@[Tool])".to_unsafe,
        "In-editor tool script with inspector buttons and @[Tool] execution".to_unsafe,
        t_tool.to_unsafe,
        4_i64
      )

      # 5. Custom Resource Template
      if base_class.empty? || base_class == "Resource" || base_class == "RefCounted"
        t_res = "require \"lapis\"\n\n# _CLASS_ custom resource data model\nclass _CLASS_ < Godot::Resource\n  @[Export]\n  property title : String = \"Default Item\"\n\n  @[Export]\n  property value : Int32 = 100\nend\n"
        templates << Bridge::BridgeScriptTemplate.new(
          "Resource".to_unsafe,
          "Custom Resource".to_unsafe,
          "Custom Godot::Resource data asset with exported properties".to_unsafe,
          t_res.to_unsafe,
          5_i64
        )
      end

      # 6. Empty Class Template
      t_empty = "require \"lapis\"\n\n# _CLASS_ node\nnode _CLASS_ < _BASE_ do\nend\n"
      templates << Bridge::BridgeScriptTemplate.new(
        "Node".to_unsafe,
        "Empty Class".to_unsafe,
        "Empty class declaration inheriting from base node".to_unsafe,
        t_empty.to_unsafe,
        6_i64
      )

      templates
    end
  end
end

alias CrystalLanguage = Lapis::CrystalLanguage

module Godot
  alias CrystalLanguage = ::Lapis::CrystalLanguage
end
