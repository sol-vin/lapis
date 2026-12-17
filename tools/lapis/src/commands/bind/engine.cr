require "../../core/env"
require "../../core/logger"
require "../../core/godot_finder"
require "../../core/process_runner"
require "json"
require "yaml"
require "file_utils"

module Lapis
  module Commands
    module Bind
      module Engine
        private def self.format_doc_comment(raw_text : String?, indent : String = "  ") : String
          return "" if raw_text.nil? || raw_text.to_s.strip.empty?

          text = raw_text.to_s
            .gsub(/\[codeblock\]/m, "```gdscript\n")
            .gsub(/\[\/codeblock\]/m, "\n```")
            .gsub(/\[codeblocks\]/m, "")
            .gsub(/\[\/codeblocks\]/m, "")
            .gsub(/\[gdscript\]/m, "```gdscript\n")
            .gsub(/\[\/gdscript\]/m, "\n```")
            .gsub(/\[csharp\]/m, "```csharp\n")
            .gsub(/\[\/csharp\]/m, "\n```")
            .gsub(/\[code\](.*?)\[\/code\]/m) { "`#{$1}`" }
            .gsub(/\[b\](.*?)\[\/b\]/m) { "**#{$1}**" }
            .gsub(/\[i\](.*?)\[\/i\]/m) { "*#{$1}*" }
            .gsub(/\[kbd\](.*?)\[\/kbd\]/m) { "`#{$1}`" }
            .gsub(/\[url=(.*?)\](.*?)\[\/url\]/m) { "[$2]($1)" }
            .gsub(/\[url\](.*?)\[\/url\]/m) { "[$1]($1)" }
            .gsub(/\[annotation\s+([^\]]+)\]/) { "`#{$1}`" }
            .gsub(/\[param\s+(\w+)\]/) { "`#{$1}`" }
            .gsub(/\[member\s+([\w\.]+)\]/) { "`#{$1}`" }
            .gsub(/\[method\s+([\w\.]+)\]/) { "`##{$1}`" }
            .gsub(/\[constant\s+([\w\.]+)\]/) { "`#{$1}`" }
            .gsub(/\[enum\s+([\w\.]+)\]/) { "`#{$1}`" }
            .gsub(/\[signal\s+([\w\.]+)\]/) { "`#{$1}`" }
            .gsub(/\[(\w+)\]/) { "`#{$1}`" }

          lines = text.strip.lines
          doc_lines = lines.map do |line|
            cleaned = line.rstrip
            cleaned.empty? ? "#{indent}#" : "#{indent}# #{cleaned}"
          end

          doc_lines.join("\n") + "\n"
        end

        private def self.sanitize_name(name : String, keywords : Hash(String, String)) : String
          clean = name.gsub(/[^a-zA-Z0-9_]/, "_").underscore
          if clean.starts_with?(/[0-9]/)
            clean = "arg_#{clean}"
          elsif clean.empty?
            clean = "arg"
          end
          keywords[clean]? || clean
        end

        PACKED_ARRAY_TYPES = {
          "PackedByteArray"    => {vtype: 29, ret_type: "Godot::PackedByteArray", param_type: "Godot::PackedByteArray | Bytes | ::Array(UInt8)"},
          "PackedInt32Array"   => {vtype: 30, ret_type: "Godot::PackedInt32Array", param_type: "Godot::PackedInt32Array | ::Array(Int32)"},
          "PackedInt64Array"   => {vtype: 31, ret_type: "Godot::PackedInt64Array", param_type: "Godot::PackedInt64Array | ::Array(Int64)"},
          "PackedFloat32Array" => {vtype: 32, ret_type: "Godot::PackedFloat32Array", param_type: "Godot::PackedFloat32Array | ::Array(Float32)"},
          "PackedFloat64Array" => {vtype: 33, ret_type: "Godot::PackedFloat64Array", param_type: "Godot::PackedFloat64Array | ::Array(Float64)"},
          "PackedStringArray"  => {vtype: 34, ret_type: "Godot::PackedStringArray", param_type: "Godot::PackedStringArray | ::Array(String)"},
          "PackedVector2Array" => {vtype: 35, ret_type: "Godot::PackedVector2Array", param_type: "Godot::PackedVector2Array | ::Array(Godot::Vector2)"},
          "PackedVector3Array" => {vtype: 36, ret_type: "Godot::PackedVector3Array", param_type: "Godot::PackedVector3Array | ::Array(Godot::Vector3)"},
          "PackedColorArray"   => {vtype: 37, ret_type: "Godot::PackedColorArray", param_type: "Godot::PackedColorArray | ::Array(Godot::Color)"},
          "PackedVector4Array" => {vtype: 38, ret_type: "Godot::PackedVector4Array", param_type: "Godot::PackedVector4Array | ::Array(Godot::Vector4)"},
        }

        private def self.resolve_typed_array_info(godot_type : String) : NamedTuple(elem_crystal: String, param_crystal: String, elem_vtype: Int32, elem_class: String)
          raw = godot_type.lchop("typedarray::").sub(/^\d+\/\d+:/, "")
          case raw
          when "bool"               then {elem_crystal: "Bool", param_crystal: "Enumerable(Bool)", elem_vtype: 1, elem_class: ""}
          when "int"                then {elem_crystal: "Int64", param_crystal: "Enumerable(Int64) | Enumerable(Int32)", elem_vtype: 2, elem_class: ""}
          when "float"              then {elem_crystal: "Float64", param_crystal: "Enumerable(Float64) | Enumerable(Float32)", elem_vtype: 3, elem_class: ""}
          when "String"             then {elem_crystal: "String", param_crystal: "Enumerable(String)", elem_vtype: 4, elem_class: ""}
          when "Vector2"            then {elem_crystal: "Godot::Vector2", param_crystal: "Enumerable(Godot::Vector2)", elem_vtype: 5, elem_class: ""}
          when "Vector2i"           then {elem_crystal: "Godot::Vector2i", param_crystal: "Enumerable(Godot::Vector2i)", elem_vtype: 6, elem_class: ""}
          when "Rect2"              then {elem_crystal: "Godot::Rect2", param_crystal: "Enumerable(Godot::Rect2)", elem_vtype: 7, elem_class: ""}
          when "Rect2i"             then {elem_crystal: "Godot::Rect2i", param_crystal: "Enumerable(Godot::Rect2i)", elem_vtype: 8, elem_class: ""}
          when "Vector3"            then {elem_crystal: "Godot::Vector3", param_crystal: "Enumerable(Godot::Vector3)", elem_vtype: 9, elem_class: ""}
          when "Vector3i"           then {elem_crystal: "Godot::Vector3i", param_crystal: "Enumerable(Godot::Vector3i)", elem_vtype: 10, elem_class: ""}
          when "Transform2D"        then {elem_crystal: "Godot::Transform2D", param_crystal: "Enumerable(Godot::Transform2D)", elem_vtype: 11, elem_class: ""}
          when "Vector4"            then {elem_crystal: "Godot::Vector4", param_crystal: "Enumerable(Godot::Vector4)", elem_vtype: 12, elem_class: ""}
          when "Vector4i"           then {elem_crystal: "Godot::Vector4i", param_crystal: "Enumerable(Godot::Vector4i)", elem_vtype: 13, elem_class: ""}
          when "Plane"              then {elem_crystal: "Godot::Plane", param_crystal: "Enumerable(Godot::Plane)", elem_vtype: 14, elem_class: ""}
          when "Quaternion"         then {elem_crystal: "Godot::Quaternion", param_crystal: "Enumerable(Godot::Quaternion)", elem_vtype: 15, elem_class: ""}
          when "AABB"               then {elem_crystal: "Godot::AABB", param_crystal: "Enumerable(Godot::AABB)", elem_vtype: 16, elem_class: ""}
          when "Basis"              then {elem_crystal: "Godot::Basis", param_crystal: "Enumerable(Godot::Basis)", elem_vtype: 17, elem_class: ""}
          when "Transform3D"        then {elem_crystal: "Godot::Transform3D", param_crystal: "Enumerable(Godot::Transform3D)", elem_vtype: 18, elem_class: ""}
          when "Projection"         then {elem_crystal: "Godot::Projection", param_crystal: "Enumerable(Godot::Projection)", elem_vtype: 19, elem_class: ""}
          when "Color"              then {elem_crystal: "Godot::Color", param_crystal: "Enumerable(Godot::Color)", elem_vtype: 20, elem_class: ""}
          when "StringName"         then {elem_crystal: "String", param_crystal: "Enumerable(String)", elem_vtype: 21, elem_class: ""}
          when "NodePath"           then {elem_crystal: "Godot::NodePath", param_crystal: "Enumerable(Godot::NodePath) | Enumerable(String)", elem_vtype: 22, elem_class: ""}
          when "RID"                then {elem_crystal: "Godot::RID", param_crystal: "Enumerable(Godot::RID) | Enumerable(Int64)", elem_vtype: 23, elem_class: ""}
          when "Dictionary"         then {elem_crystal: "Godot::Dictionary", param_crystal: "Enumerable(Godot::Dictionary)", elem_vtype: 27, elem_class: ""}
          when "Array"              then {elem_crystal: "Godot::GodotArray(Godot::Variant)", param_crystal: "Godot::GodotArray | ::Array", elem_vtype: 28, elem_class: ""}
          when "PackedByteArray"    then {elem_crystal: "Godot::PackedByteArray", param_crystal: "Enumerable(Godot::PackedByteArray)", elem_vtype: 29, elem_class: ""}
          when "PackedInt32Array"   then {elem_crystal: "Godot::PackedInt32Array", param_crystal: "Enumerable(Godot::PackedInt32Array)", elem_vtype: 30, elem_class: ""}
          when "PackedInt64Array"   then {elem_crystal: "Godot::PackedInt64Array", param_crystal: "Enumerable(Godot::PackedInt64Array)", elem_vtype: 31, elem_class: ""}
          when "PackedFloat32Array" then {elem_crystal: "Godot::PackedFloat32Array", param_crystal: "Enumerable(Godot::PackedFloat32Array)", elem_vtype: 32, elem_class: ""}
          when "PackedFloat64Array" then {elem_crystal: "Godot::PackedFloat64Array", param_crystal: "Enumerable(Godot::PackedFloat64Array)", elem_vtype: 33, elem_class: ""}
          when "PackedStringArray"  then {elem_crystal: "Godot::PackedStringArray", param_crystal: "Enumerable(Godot::PackedStringArray)", elem_vtype: 34, elem_class: ""}
          when "PackedVector2Array" then {elem_crystal: "Godot::PackedVector2Array", param_crystal: "Enumerable(Godot::PackedVector2Array)", elem_vtype: 35, elem_class: ""}
          when "PackedVector3Array" then {elem_crystal: "Godot::PackedVector3Array", param_crystal: "Enumerable(Godot::PackedVector3Array)", elem_vtype: 36, elem_class: ""}
          when "PackedColorArray"   then {elem_crystal: "Godot::PackedColorArray", param_crystal: "Enumerable(Godot::PackedColorArray)", elem_vtype: 37, elem_class: ""}
          when "PackedVector4Array" then {elem_crystal: "Godot::PackedVector4Array", param_crystal: "Enumerable(Godot::PackedVector4Array)", elem_vtype: 38, elem_class: ""}
          else
            clean = raw.gsub(/[^a-zA-Z0-9_]/, "")
            cls = "Godot::#{clean}"
            {elem_crystal: cls, param_crystal: "Enumerable(#{cls})", elem_vtype: 24, elem_class: clean}
          end
        end

        private def self.crystal_type_name(godot_type : String, type_map : Hash(String, String)) : String
          if godot_type.starts_with?("enum::") || godot_type.starts_with?("bitfield::")
            "Int64"
          elsif p_info = PACKED_ARRAY_TYPES[godot_type]?
            p_info[:ret_type]
          elsif godot_type == "Array"
            "Godot::GodotArray(Godot::Variant)"
          elsif godot_type == "Dictionary"
            "Godot::Dictionary"
          elsif godot_type.starts_with?("typedarray::")
            ta_info = resolve_typed_array_info(godot_type)
            "Godot::GodotArray(#{ta_info[:elem_crystal]})"
          elsif mapped = type_map[godot_type]?
            mapped
          elsif godot_type.ends_with?("*") || godot_type.starts_with?("const ") || godot_type.includes?("*")
            "Pointer(Void)"
          else
            godot_type.gsub(/[^a-zA-Z0-9_]/, "")
          end
        end

        private def self.resolve_type_info(godot_type : String, current_class : String, type_map : Hash(String, String)) : NamedTuple(crystal_type: String, is_enum: Bool, enum_type: String?)
          if godot_type.starts_with?("enum::") || godot_type.starts_with?("bitfield::")
            raw = godot_type.sub(/^(?:enum|bitfield)::/, "")
            if raw.includes?(".")
              target_class, target_enum = raw.split(".", 2)
              target_enum = target_enum.gsub(/[^a-zA-Z0-9_]/, "")
              enum_type_name = if target_class == current_class
                                 target_enum
                               else
                                 "Godot::#{target_class}::#{target_enum}"
                               end
              return {crystal_type: "#{enum_type_name} | Int", is_enum: true, enum_type: enum_type_name}
            else
              enum_name = raw.gsub(/[^a-zA-Z0-9_]/, "")
              enum_type_name = "Godot::#{enum_name}"
              return {crystal_type: "#{enum_type_name} | Int", is_enum: true, enum_type: enum_type_name}
            end
          elsif godot_type == "NodePath"
            return {crystal_type: "NodePath | String", is_enum: false, enum_type: nil}
          elsif p_info = PACKED_ARRAY_TYPES[godot_type]?
            return {crystal_type: p_info[:param_type], is_enum: false, enum_type: nil}
          elsif godot_type == "Array"
            return {crystal_type: "Godot::GodotArray | ::Array", is_enum: false, enum_type: nil}
          elsif godot_type == "Dictionary"
            return {crystal_type: "Godot::Dictionary | ::Hash", is_enum: false, enum_type: nil}
          elsif godot_type.starts_with?("typedarray::")
            ta_info = resolve_typed_array_info(godot_type)
            return {crystal_type: ta_info[:param_crystal], is_enum: false, enum_type: nil}
          elsif mapped = type_map[godot_type]?
            return {crystal_type: mapped, is_enum: false, enum_type: nil}
          elsif godot_type.ends_with?("*") || godot_type.starts_with?("const ") || godot_type.includes?("*")
            return {crystal_type: "Pointer(Void)", is_enum: false, enum_type: nil}
          else
            clean = godot_type.gsub(/[^a-zA-Z0-9_]/, "")
            return {crystal_type: clean, is_enum: false, enum_type: nil}
          end
        end

        private def self.resolve_return_type(godot_type : String, current_class : String, type_map : Hash(String, String)) : NamedTuple(crystal_type: String, is_enum: Bool)
          if godot_type.starts_with?("enum::") || godot_type.starts_with?("bitfield::")
            raw = godot_type.sub(/^(?:enum|bitfield)::/, "")
            if raw.includes?(".")
              target_class, target_enum = raw.split(".", 2)
              target_enum = target_enum.gsub(/[^a-zA-Z0-9_]/, "")
              enum_type_name = if target_class == current_class
                                 target_enum
                               else
                                 "Godot::#{target_class}::#{target_enum}"
                               end
              return {crystal_type: enum_type_name, is_enum: true}
            else
              enum_name = raw.gsub(/[^a-zA-Z0-9_]/, "")
              return {crystal_type: "Godot::#{enum_name}", is_enum: true}
            end
          elsif godot_type == "NodePath"
            return {crystal_type: "NodePath", is_enum: false}
          else
            mapped = crystal_type_name(godot_type, type_map)
            return {crystal_type: mapped, is_enum: false}
          end
        end

        private def self.to_snake_case(s : String) : String
          case s
          when "OS" then "os"
          when "IP" then "ip"
          else
            s.underscore.gsub(/_2_d\b/, "_2d").gsub(/_3_d\b/, "_3d")
          end
        end

        private def self.resolve_default_value(raw_val : String, godot_type : String, crystal_type : String, is_enum : Bool) : String?
          raw = raw_val.strip
          if is_enum
            return raw.matches?(/\A-?\d+\z/) ? raw : nil
          end

          if p_info = PACKED_ARRAY_TYPES[godot_type]?
            if raw == "#{godot_type}()" || raw == "[]"
              return "#{p_info[:ret_type]}.new"
            end
            return nil
          elsif godot_type == "Array"
            return raw == "[]" ? "Godot::GodotArray(Godot::Variant).new" : nil
          elsif godot_type == "Dictionary"
            return raw == "{}" ? "Godot::Dictionary.new" : nil
          elsif godot_type.starts_with?("typedarray::")
            if raw == "[]" || raw.ends_with?("([])")
              ta_info = resolve_typed_array_info(godot_type)
              return "Godot::GodotArray(#{ta_info[:elem_crystal]}).new"
            end
            return nil
          end

          case crystal_type
          when "Bool"
            case raw
            when "true", "1"  then "true"
            when "false", "0" then "false"
            else                   nil
            end
          when "Float64", "Float32"
            if raw.matches?(/\A-?\d+(\.\d+)?(e-?\d+)?\z/i)
              raw.includes?(".") || raw.includes?("e") ? "#{raw}_f64" : "#{raw}.0_f64"
            else
              nil
            end
          when "Int64", "Int32", "UInt64", "UInt32", "Int16", "UInt16", "Int8", "UInt8"
            if raw.matches?(/\A-?\d+\z/)
              "#{raw}_i64"
            else
              nil
            end
          when "String", "StringName"
            if raw.starts_with?("&\"") && raw.ends_with?("\"")
              "\"#{raw[2...-1]}\""
            elsif raw.starts_with?("\"") && raw.ends_with?("\"")
              raw
            else
              nil
            end
          when "NodePath | String"
            if raw == "NodePath(\"\")" || raw == "\"\""
              "\"\""
            elsif raw.starts_with?("&\"") && raw.ends_with?("\"")
              "\"#{raw[2...-1]}\""
            elsif raw.starts_with?("\"") && raw.ends_with?("\"")
              raw
            else
              nil
            end
          when "Vector2"
            if m = raw.match(/\AVector2\(([^,]+),\s*([^)]+)\)\z/)
              "Vector2.new(#{m[1]}.to_f32, #{m[2]}.to_f32)"
            else
              nil
            end
          when "Vector2i"
            if m = raw.match(/\AVector2i\(([^,]+),\s*([^)]+)\)\z/)
              "Vector2i.new(#{m[1]}.to_i32, #{m[2]}.to_i32)"
            else
              nil
            end
          when "Vector3"
            if m = raw.match(/\AVector3\(([^,]+),\s*([^,]+),\s*([^)]+)\)\z/)
              "Vector3.new(#{m[1]}.to_f32, #{m[2]}.to_f32, #{m[3]}.to_f32)"
            else
              nil
            end
          when "Vector3i"
            if m = raw.match(/\AVector3i\(([^,]+),\s*([^,]+),\s*([^)]+)\)\z/)
              "Vector3i.new(#{m[1]}.to_i32, #{m[2]}.to_i32, #{m[3]}.to_i32)"
            else
              nil
            end
          when "Color"
            if m = raw.match(/\AColor\(([^,]+),\s*([^,]+),\s*([^,]+),\s*([^)]+)\)\z/)
              "Color.new(#{m[1]}.to_f32, #{m[2]}.to_f32, #{m[3]}.to_f32, #{m[4]}.to_f32)"
            else
              nil
            end
          when "Rect2"
            if m = raw.match(/\ARect2\(([^,]+),\s*([^,]+),\s*([^,]+),\s*([^)]+)\)\z/)
              "Rect2.new(#{m[1]}.to_f32, #{m[2]}.to_f32, #{m[3]}.to_f32, #{m[4]}.to_f32)"
            else
              nil
            end
          else
            if raw == "null"
              "nil"
            else
              nil
            end
          end
        end

        private def self.visit(
          name : String,
          class_map : Hash(String, ::JSON::Any),
          inherits_map : Hash(String, String?),
          visited : Set(String),
          sorted_classes : Array(::JSON::Any),
        ) : Void
          return if visited.includes?(name)
          visited.add(name)
          if parent = inherits_map[name]?
            if class_map.has_key?(parent)
              visit(parent, class_map, inherits_map, visited, sorted_classes)
            end
          end
          if c = class_map[name]?
            sorted_classes << c
          end
        end

        private def self.generate_class_code(
          io : IO,
          c : ::JSON::Any,
          keywords : Hash(String, String),
          type_map : Hash(String, String),
          class_names : Set(String),
          all_method_names : Set(String),
          manual_methods : Hash(String, Set(String)),
        ) : Void
          name = c["name"].as_s
          parent = c["inherits"]?.try(&.as_s) || "Godot::Object"
          parent_type = parent == "Godot::Object" ? parent : (parent.starts_with?("Godot::") ? parent : "Godot::#{parent}")

          if methods_for_mb = c["methods"]?
            mb_entries = [] of NamedTuple(var: String, m_name: String, hash: Int64)
            seen_mb_vars = Set(String).new
            methods_for_mb.as_a.each do |m|
              m_name = m["name"].as_s
              next if m["is_virtual"]?.try(&.as_bool)
              next if m["is_vararg"]?.try(&.as_bool)
              next if name == "RefCounted" && ["init_ref", "reference", "unreference", "get_reference_count"].includes?(m_name)
              clean_var_name = m_name.gsub(/[^a-zA-Z0-9_]/, "_")
              next unless seen_mb_vars.add?(clean_var_name)
              hash_val = m["hash"]?.try(&.as_i64) || 0_i64
              mb_entries << {var: clean_var_name, m_name: m_name, hash: hash_val}
            end
            if !mb_entries.empty?
              io.puts "  module MethodBinds"
              io.puts "    module #{name}"
              mb_entries.each do |entry|
                slot = "mb_#{entry[:var]}"
                io.puts "      @@#{slot} : UInt64 = 0_u64"
                io.puts "      @[AlwaysInline]"
                io.puts "      def self.#{slot} : Void*"
                io.puts "        addr = @@#{slot}"
                io.puts "        return Pointer(Void).new(addr) if addr != 0_u64"
                io.puts "        ptr = ::Godot::Bridge.get_method_bind(\"#{name}\", \"#{entry[:m_name]}\", #{entry[:hash]}_i64)"
                io.puts "        @@#{slot} = ptr.address.to_u64 unless ptr.null?"
                io.puts "        ptr"
                io.puts "      end"
              end
              io.puts "    end"
              io.puts "  end\n"
            end
          end

          class_doc_parts = [] of String
          if brief = c["brief_description"]?.try(&.as_s.strip)
            class_doc_parts << brief unless brief.empty?
          end
          if desc = c["description"]?.try(&.as_s.strip)
            if !desc.empty? && !class_doc_parts.includes?(desc)
              class_doc_parts << desc
            end
          end
          full_class_doc = class_doc_parts.join("\n\n")
          if !full_class_doc.empty?
            io.print format_doc_comment(full_class_doc, indent: "  ")
          end

          if name == "Object"
            io.puts "  class Object"
            io.puts "    def initialize(@pointer : Void* = Pointer(Void).null)"
            io.puts "      if ::Godot::ObjectNullReturnTLS.creating_null_return?"
            io.puts "        @_null_engine_return = true"
            io.puts "        return"
            io.puts "      end"
            io.puts "      if !@pointer.null?"
            io.puts "        @instance_id = Bridge.object_get_instance_id(@pointer)"
            io.puts "        ::Godot::LeakTracker.register(@instance_id, self.class.name, __FILE__, __LINE__)"
            io.puts "      end"
            io.puts "      _godot_bind_static_signals"
            io.puts "      _after_object_init!"
            io.puts "    end\n"
          else
            io.puts "  class #{name} < #{parent_type}"
            io.puts "    def initialize(pointer : Void* = Pointer(Void).null)"
            io.puts "      super(pointer)"
            io.puts "    end\n"
          end

          if enums = c["enums"]?
            enums.as_a.each do |e|
              e_name = e["name"].as_s
              next if e_name.empty?
              if e_doc = e["description"]?.try(&.as_s.strip)
                io.print format_doc_comment(e_doc, indent: "    ")
              end
              io.puts "    enum #{e_name} : Int64"
              if values = e["values"]?
                values.as_a.each do |v|
                  val_name = v["name"].as_s
                  parts = val_name.split('_')
                  camel_val = parts.map(&.capitalize).join
                  camel_val = "Val#{camel_val}" if camel_val.starts_with?(/[0-9]/)
                  val_num = v["value"].as_i64
                  io.puts "      #{camel_val} = #{val_num}_i64"
                end
              end
              io.puts "    end\n"
            end
          end

          if methods = c["methods"]?
            methods.as_a.each do |m|
              m_name = m["name"].as_s
              next if m["is_virtual"]?.try(&.as_bool)
              next if m["is_vararg"]?.try(&.as_bool)
              next if name == "RefCounted" && ["init_ref", "reference", "unreference", "get_reference_count"].includes?(m_name)
              hash_val = m["hash"]?.try(&.as_i64) || 0_i64
              sanitized_m_name = sanitize_name(m_name, keywords)

              is_static = m["is_static"]?.try(&.as_bool) || false
              target_ptr = is_static ? "Pointer(Void).null" : "@pointer"
              method_prefix = is_static ? "def self." : "def "

              # Build argument list with default values
              args = m["arguments"]?.try(&.as_a) || [] of ::JSON::Any
              arg_defs = [] of String
              arg_names = [] of String
              arg_is_enum = [] of Bool

              # Resolve defaults for all arguments
              defaults = args.map do |a|
                if dv = a["default_value"]?
                  g_type = a["type"].as_s
                  t_info = resolve_type_info(g_type, name, type_map)
                  resolve_default_value(dv.as_s, g_type, t_info[:crystal_type], t_info[:is_enum])
                else
                  nil
                end
              end

              # Find first index from right that does NOT have a valid default value
              first_non_default_idx = -1
              (args.size - 1).downto(0) do |i|
                if defaults[i].nil?
                  first_non_default_idx = i
                  break
                end
              end

              args.each_with_index do |a, idx|
                raw_a_name = a["name"].as_s
                a_name = sanitize_name(raw_a_name, keywords)
                godot_arg_type = a["type"].as_s
                t_info = resolve_type_info(godot_arg_type, name, type_map)
                crystal_type = t_info[:crystal_type]
                def_val = (idx > first_non_default_idx) ? defaults[idx] : nil
                is_obj_arg = class_names.includes?(godot_arg_type) || godot_arg_type.starts_with?("Godot::") || ["Node", "Resource", "SceneTree", "Object", "Mesh"].includes?(godot_arg_type)
                if (def_val == "nil" || is_obj_arg) && !crystal_type.ends_with?("?")
                  crystal_type = "#{crystal_type}?"
                end
                if def_val
                  arg_defs << "#{a_name} : #{crystal_type} = #{def_val}"
                else
                  arg_defs << "#{a_name} : #{crystal_type}"
                end
                arg_names << a_name
                arg_is_enum << t_info[:is_enum]
              end

              ret_data = m["return_value"]?
              ret_type_godot = ret_data ? ret_data["type"].as_s : "void"
              ret_info = resolve_return_type(ret_type_godot, name, type_map)
              ret_type_crystal = ret_info[:crystal_type]
              is_ret_enum = ret_info[:is_enum]

              clean_var_name = m_name.gsub(/[^a-zA-Z0-9_]/, "_")
              uses_ptrcall_mb = ret_type_crystal != "String" && ret_type_crystal != "NodePath"
              is_ret_obj = class_names.includes?(ret_type_godot) && !is_ret_enum
              if m_doc = m["description"]?.try(&.as_s.strip)
                io.print format_doc_comment(m_doc, indent: "    ")
              end
              io.puts "    #{method_prefix}#{sanitized_m_name}(#{arg_defs.join(", ")}) : #{ret_type_crystal}"
              if uses_ptrcall_mb
                io.puts "      mb = ::Godot::MethodBinds::#{name}.mb_#{clean_var_name}"
              end

              cleanups = [] of String
              args_expr = if args.empty?
                            "Pointer(Pointer(Void)).null"
                          else
                            args.each_with_index do |a, idx|
                              a_name = arg_names[idx]
                              godot_type = a["type"].as_s
                              if arg_is_enum[idx]
                                io.puts "      val_#{idx} = #{a_name}.is_a?(Int) ? #{a_name}.to_i64 : #{a_name}.value.to_i64"
                                io.puts "      arg_#{idx} = pointerof(val_#{idx}).as(Void*)"
                              elsif class_names.includes?(godot_type) || godot_type.starts_with?("Godot::") || ["Node", "Resource", "SceneTree", "Object", "Mesh"].includes?(godot_type)
                                io.puts "      arg_ptr_#{idx} = #{a_name} ? #{a_name}.live_pointer : Pointer(Void).null"
                                io.puts "      arg_#{idx} = pointerof(arg_ptr_#{idx}).as(Void*)"
                              elsif godot_type == "String"
                                io.puts "      str_#{idx} = Bridge.make_string(#{a_name})"
                                io.puts "      arg_#{idx} = str_#{idx}"
                                cleanups << "Bridge.free_string(str_#{idx})"
                              elsif godot_type == "StringName"
                                io.puts "      sn_#{idx} = Bridge.make_string_name(#{a_name})"
                                io.puts "      arg_#{idx} = sn_#{idx}"
                                cleanups << "Bridge.free_string_name(sn_#{idx})"
                              elsif godot_type == "NodePath"
                                io.puts "      np_#{idx} = Bridge.make_nodepath(#{a_name}.to_s)"
                                io.puts "      arg_#{idx} = np_#{idx}"
                                cleanups << "Bridge.free_nodepath(np_#{idx})"
                              elsif godot_type == "Array"
                                io.puts "      arr_#{idx} = Bridge.make_godot_array(#{a_name})"
                                io.puts "      arg_#{idx} = arr_#{idx}"
                                cleanups << "Bridge.free_godot_container(28, arr_#{idx})"
                              elsif godot_type.starts_with?("typedarray::")
                                ta_info = resolve_typed_array_info(godot_type)
                                io.puts "      arr_#{idx} = Bridge.make_godot_array(#{a_name}, #{ta_info[:elem_vtype]}, #{ta_info[:elem_class].inspect})"
                                io.puts "      arg_#{idx} = arr_#{idx}"
                                cleanups << "Bridge.free_godot_container(28, arr_#{idx})"
                              elsif godot_type == "Dictionary"
                                io.puts "      dict_#{idx} = Bridge.make_godot_dictionary(#{a_name})"
                                io.puts "      arg_#{idx} = dict_#{idx}"
                                cleanups << "Bridge.free_godot_container(27, dict_#{idx})"
                              elsif p_info = PACKED_ARRAY_TYPES[godot_type]?
                                io.puts "      pba_#{idx} = Bridge.make_packed_array(#{p_info[:vtype]}, #{a_name})"
                                io.puts "      arg_#{idx} = pba_#{idx}"
                                cleanups << "Bridge.free_godot_container(#{p_info[:vtype]}, pba_#{idx})"
                              else
                                meta = a["meta"]? ? a["meta"].as_s : nil
                                if godot_type == "float" && meta == "float"
                                  io.puts "      val_#{idx} = #{a_name}.to_f32"
                                elsif godot_type == "int" && meta == "int32"
                                  io.puts "      val_#{idx} = #{a_name}.to_i32"
                                elsif godot_type == "int" && meta == "int16"
                                  io.puts "      val_#{idx} = #{a_name}.to_i16"
                                elsif godot_type == "int" && meta == "int8"
                                  io.puts "      val_#{idx} = #{a_name}.to_i8"
                                elsif godot_type == "int" && meta == "uint32"
                                  io.puts "      val_#{idx} = #{a_name}.to_u32"
                                elsif godot_type == "int" && meta == "uint16"
                                  io.puts "      val_#{idx} = #{a_name}.to_u16"
                                elsif godot_type == "int" && meta == "uint8"
                                  io.puts "      val_#{idx} = #{a_name}.to_u8"
                                else
                                  io.puts "      val_#{idx} = #{a_name}"
                                end
                                io.puts "      arg_#{idx} = pointerof(val_#{idx}).as(Void*)"
                              end
                            end
                            arg_array = (0...args.size).map { |i| "arg_#{i}" }
                            io.puts "      args = StaticArray[#{arg_array.join(", ")}]"
                            "args.to_unsafe.as(Void**)"
                          end

              if is_ret_enum
                io.puts "      godot_ptrcall_enum(mb, #{target_ptr}, #{args_expr}, #{ret_type_crystal})"
              elsif ret_type_crystal == "Void"
                io.puts "      godot_ptrcall_void(mb, #{target_ptr}, #{args_expr})"
              elsif ret_type_crystal == "Bool"
                io.puts "      godot_ptrcall_bool(mb, #{target_ptr}, #{args_expr})"
              elsif ret_type_crystal == "Int64" || ret_type_crystal == "Int32"
                io.puts "      godot_ptrcall_int(mb, #{target_ptr}, #{args_expr})"
              elsif ret_type_crystal == "Float64" || ret_type_crystal == "Float32"
                io.puts "      godot_ptrcall_float(mb, #{target_ptr}, #{args_expr})"
              elsif ["Vector2", "Vector2i", "Vector3", "Vector3i", "Vector4", "Vector4i", "Color", "Rect2", "Rect2i", "Transform2D", "Transform3D", "Basis", "Quaternion", "Plane", "AABB", "Projection"].includes?(ret_type_crystal)
                io.puts "      godot_ptrcall_val(mb, #{target_ptr}, #{args_expr}, #{ret_type_crystal})"
              elsif ret_type_godot == "Array"
                io.puts "      ret_buf = StaticArray(Pointer(Void), 2).new(Pointer(Void).null)"
                io.puts "      godot_ptrcall(mb, #{target_ptr}, #{args_expr}, ret_buf.to_unsafe.as(Void*))"
                io.puts "      Bridge.unpack_godot_array(ret_buf.to_unsafe.as(Void*), Godot::Variant, destroy: true)"
              elsif ret_type_godot.starts_with?("typedarray::")
                ta_info = resolve_typed_array_info(ret_type_godot)
                io.puts "      ret_buf = StaticArray(Pointer(Void), 2).new(Pointer(Void).null)"
                io.puts "      godot_ptrcall(mb, #{target_ptr}, #{args_expr}, ret_buf.to_unsafe.as(Void*))"
                io.puts "      Bridge.unpack_godot_array(ret_buf.to_unsafe.as(Void*), #{ta_info[:elem_crystal]}, destroy: true)"
              elsif ret_type_godot == "Dictionary"
                io.puts "      ret_buf = StaticArray(Pointer(Void), 2).new(Pointer(Void).null)"
                io.puts "      godot_ptrcall(mb, #{target_ptr}, #{args_expr}, ret_buf.to_unsafe.as(Void*))"
                io.puts "      Bridge.unpack_godot_dictionary(ret_buf.to_unsafe.as(Void*), destroy: true)"
              elsif p_ret = PACKED_ARRAY_TYPES[ret_type_godot]?
                io.puts "      ret_buf = StaticArray(Pointer(Void), 2).new(Pointer(Void).null)"
                io.puts "      godot_ptrcall(mb, #{target_ptr}, #{args_expr}, ret_buf.to_unsafe.as(Void*))"
                io.puts "      Bridge.unpack_packed_array(#{p_ret[:vtype]}, ret_buf.to_unsafe.as(Void*), #{p_ret[:ret_type]}, destroy: true)"
              elsif ret_type_crystal == "Void*" || ret_type_crystal == "Pointer(Void)"
                if ret_type_godot == "Variant"
                  io.puts "      ret_var = StaticArray(UInt8, 24).new(0_u8)"
                  io.puts "      godot_ptrcall(mb, #{target_ptr}, #{args_expr}, ret_var.to_unsafe.as(Void*))"
                  io.puts "      Bridge.unpack_variant_return_ptr(ret_var.to_unsafe.as(Void*))"
                elsif ["Callable", "Signal"].includes?(ret_type_godot)
                  io.puts "      ret_buf = StaticArray(UInt64, 2).new(0_u64)"
                  io.puts "      godot_ptrcall(mb, #{target_ptr}, #{args_expr}, ret_buf.to_unsafe.as(Void*))"
                  io.puts "      addr = ret_buf[0] != 0_u64 ? ret_buf[0] : ret_buf[1]"
                  io.puts "      Pointer(Void).new(addr)"
                else
                  io.puts "      ret_ptr = Pointer(Void).null"
                  io.puts "      godot_ptrcall(mb, #{target_ptr}, #{args_expr}, pointerof(ret_ptr).as(Void*))"
                  io.puts "      ret_ptr"
                end
              elsif ret_type_crystal == "String"
                args_str = arg_names.empty? ? "" : ", #{arg_names.join(", ")}"
                if is_static
                  io.puts "      godot_static_call_str(\"#{m_name}\"#{args_str})"
                else
                  io.puts "      godot_call_str(\"#{m_name}\"#{args_str})"
                end
              elsif ret_type_crystal == "NodePath"
                args_str = arg_names.empty? ? "" : ", #{arg_names.join(", ")}"
                if is_static
                  io.puts "      NodePath.new(godot_static_call_str(\"#{m_name}\"#{args_str}))"
                else
                  io.puts "      NodePath.new(godot_call_str(\"#{m_name}\"#{args_str}))"
                end
              else
                io.puts "      godot_ptrcall_obj(mb, #{target_ptr}, #{args_expr}, #{ret_type_crystal})"
              end

              if !cleanups.empty?
                io.puts "    ensure"
                cleanups.each do |c|
                  io.puts "      #{c}"
                end
              end

              io.puts "    end\n"

              if is_static
                io.puts "    # Instance convenience delegator for static method `#{sanitized_m_name}`"
                io.puts "    def #{sanitized_m_name}(#{arg_defs.join(", ")}) : #{ret_type_crystal}"
                io.puts "      self.class.#{sanitized_m_name}(#{arg_names.join(", ")})"
                io.puts "    end\n"
              end

              if sanitized_m_name != m_name && m_name == "begin" && !args.empty?
                io.puts "    def begin(#{arg_defs.join(", ")}) : #{ret_type_crystal}"
                io.puts "      begin_val(#{arg_names.join(", ")})"
                io.puts "    end\n"
              end

              class_manuals = manual_methods[name]?
              if is_ret_obj && !sanitized_m_name.ends_with?('?')
                primary_q = "#{sanitized_m_name}?"
                if !(class_manuals && class_manuals.includes?(primary_q))
                  io.puts "    #{method_prefix}#{primary_q}(#{arg_defs.join(", ")}) : #{ret_type_crystal}?"
                  call_recv = is_static ? "self." : ""
                  io.puts "      #{call_recv}#{sanitized_m_name}(#{arg_names.join(", ")}).if_alive"
                  io.puts "    end\n"
                end
              end
            end
          end

          if props = c["properties"]?.try(&.as_a)
            existing_methods = Set(String).new
            c["methods"]?.try(&.as_a.each { |m| existing_methods.add(sanitize_name(m["name"].as_s, keywords)) })

            props.each do |p|
              raw_p_name = p["name"].as_s
              next if raw_p_name.empty? || raw_p_name.includes?("/")
              clean_p_name = sanitize_name(raw_p_name, keywords)
              next if existing_methods.includes?(clean_p_name)

              raw_setter = p["setter"]?.try(&.as_s) || ""
              raw_getter = p["getter"]?.try(&.as_s) || ""
              index = p["index"]?
              has_index = index && !index.raw.nil? && !index.to_s.empty?
              index_val = has_index ? "#{index}_i64" : ""

              resolved_getter = if all_method_names.includes?(raw_getter)
                                  raw_getter
                                elsif raw_getter.starts_with?("_") && all_method_names.includes?(raw_getter.lstrip('_'))
                                  raw_getter.lstrip('_')
                                else
                                  nil
                                end

              resolved_setter = if all_method_names.includes?(raw_setter)
                                  raw_setter
                                elsif raw_setter.starts_with?("_") && all_method_names.includes?(raw_setter.lstrip('_'))
                                  raw_setter.lstrip('_')
                                else
                                  nil
                                end

              clean_getter = resolved_getter ? sanitize_name(resolved_getter, keywords) : nil
              clean_setter = resolved_setter ? sanitize_name(resolved_setter, keywords) : nil
              p_type = p["type"].as_s
              class_manuals = manual_methods[name]?

              if clean_getter
                has_manual_getter = class_manuals && (class_manuals.includes?(clean_p_name) || class_manuals.includes?("#{clean_p_name}?"))
                if !has_manual_getter
                  io.puts "    # Property `#{raw_p_name}` getter"
                  if has_index
                    io.puts "    def #{clean_p_name}"
                    io.puts "      #{clean_getter}(#{index_val})"
                    io.puts "    end\n"
                  else
                    io.puts "    def #{clean_p_name}"
                    io.puts "      #{clean_getter}"
                    io.puts "    end\n"
                  end

                  if p_type == "bool" || raw_getter.starts_with?("is_") || raw_getter.starts_with?("has_")
                    io.puts "    def #{clean_p_name}?"
                    io.puts "      #{clean_p_name}"
                    io.puts "    end\n"
                  elsif class_names.includes?(p_type) && !(class_manuals && class_manuals.includes?("#{clean_p_name}?"))
                    prop_ret_type = resolve_return_type(p_type, name, type_map)[:crystal_type]
                    io.puts "    def #{clean_p_name}? : #{prop_ret_type}?"
                    io.puts "      #{clean_p_name}.if_alive"
                    io.puts "    end\n"
                  end
                end
              end

              if clean_setter
                has_manual_setter = class_manuals && class_manuals.includes?("#{clean_p_name}=")
                if !has_manual_setter
                  io.puts "    # Property `#{raw_p_name}` setter"
                  if p_type == "float"
                    if has_index
                      io.puts "    def #{clean_p_name}=(val : Number)"
                      io.puts "      #{clean_setter}(#{index_val}, val.to_f64)"
                      io.puts "    end\n"
                    else
                      io.puts "    def #{clean_p_name}=(val : Number)"
                      io.puts "      #{clean_setter}(val.to_f64)"
                      io.puts "    end\n"
                    end
                  elsif p_type == "int"
                    if has_index
                      io.puts "    def #{clean_p_name}=(val : Int)"
                      io.puts "      #{clean_setter}(#{index_val}, val.to_i64)"
                      io.puts "    end\n"
                    else
                      io.puts "    def #{clean_p_name}=(val : Int)"
                      io.puts "      #{clean_setter}(val.to_i64)"
                      io.puts "    end\n"
                    end
                  else
                    if has_index
                      io.puts "    def #{clean_p_name}=(val)"
                      io.puts "      #{clean_setter}(#{index_val}, val)"
                      io.puts "    end\n"
                    else
                      io.puts "    def #{clean_p_name}=(val)"
                      io.puts "      #{clean_setter}(val)"
                      io.puts "    end\n"
                    end
                  end
                end
              end
            end
          end

          # Signals
          if signals = c["signals"]?
            signals.as_a.each do |sig|
              sig_name = sig["name"].as_s
              next if all_method_names.includes?(sig_name)
              clean_sig_name = sanitize_name(sig_name, keywords)
              sig_args = sig["arguments"]?.try(&.as_a) || [] of ::JSON::Any
              sig_arg_types = sig_args.map do |a|
                t_info = resolve_return_type(a["type"].as_s, name, type_map)
                t_info[:crystal_type]
              end
              if sig_arg_types.empty?
                io.puts "    signal #{clean_sig_name}"
              else
                io.puts "    signal #{clean_sig_name}, #{sig_arg_types.join(", ")}"
              end
            end
          end

          io.puts "  end\n"
        end

        def self.generate(
          api_path : Path? = nil,
          output_dir : Path? = nil,
          overrides_path : Path? = nil,
          dump_api : Bool = false,
        ) : Int32
          root = Core::Env::ROOT_DIR

          out_dir = output_dir || root.join("src/libgodot/generated")
          classes_out_dir = out_dir.join("classes")

          # Locate or dump extension_api.json
          api_file = api_path || [
            root.join("extension_api.json"),
            root.join("rsrc/extension_api.json"),
          ].find { |p| File.exists?(p) }

          if dump_api || api_file.nil? || !File.exists?(api_file)
            godot_exe = Core::GodotFinder.resolve
            if godot_exe.nil?
              Core::Logger.error("Godot executable not found to dump extension_api.json!")
              return 1
            end

            Core::Logger.step("Bind:Engine", "Dumping GDExtension API from #{godot_exe}...")
            temp_dump_dir = Path.new(Dir.tempdir, "lapis_api_dump_#{Process.pid}")
            FileUtils.mkdir_p(temp_dump_dir)
            dumped_path = api_path || root.join("extension_api.json")
            FileUtils.mkdir_p(dumped_path.parent) unless Dir.exists?(dumped_path.parent)
            begin
              isolated_exe = temp_dump_dir.join(File.basename(godot_exe))
              FileUtils.cp(godot_exe, isolated_exe.to_s)
              File.chmod(isolated_exe, 0o755) unless Core::Env.windows?
              dump_res = Core::ProcessRunner.run(
                isolated_exe.to_s,
                ["--headless", "--dump-extension-api"],
                chdir: temp_dump_dir.to_s,
                env: {"LAPIS_SKIP_VERSION_CHECK" => "1"}
              )
              temp_dumped = temp_dump_dir.join("extension_api.json")
              if File.exists?(temp_dumped)
                FileUtils.cp(temp_dumped.to_s, dumped_path.to_s)
                rsrc_api = root.join("rsrc/extension_api.json")
                FileUtils.cp(temp_dumped.to_s, rsrc_api.to_s) if File.exists?(rsrc_api)
              end
              unless dump_res.success? || File.exists?(dumped_path)
                Core::Logger.error("Failed to dump extension_api.json from Godot engine.")
                return 1
              end
            ensure
              FileUtils.rm_rf(temp_dump_dir) if Dir.exists?(temp_dump_dir)
            end
            api_file = dumped_path
          end

          unless File.exists?(api_file)
            Core::Logger.error("API definition file not found: #{api_file}")
            return 1
          end
          generator_script = root.join("tools/api_generator/generate_bindings.cr")
          if File.exists?(generator_script)
            Core::Logger.step("Bind:Engine", "Executing canonical #{generator_script.basename}...")
            res = Core::ProcessRunner.run("crystal", [generator_script.to_s], chdir: root.to_s)
            return res.success? ? 0 : 1
          end

          Core::Logger.step("Bind:Engine", "Loading #{api_file}...")
          api_json = File.read(api_file)
          api_data = ::JSON.parse(api_json)

          # Load overrides
          ov_file = overrides_path || [
            root.join("tools/api_generator/overrides.yml"),
            root.join("scripts/overrides.yml"),
          ].find { |p| File.exists?(p) }

          overrides = if ov_file && File.exists?(ov_file)
                        YAML.parse(File.read(ov_file))
                      else
                        YAML.parse("{}")
                      end

          keywords = Hash(String, String).new
          if kw = overrides["keywords"]?
            kw.as_h.each { |k, v| keywords[k.to_s] = v.to_s }
          end

          type_map = Hash(String, String).new
          if tm = overrides["type_map"]?
            tm.as_h.each { |k, v| type_map[k.to_s] = v.to_s }
          end

          FileUtils.mkdir_p(out_dir)
          FileUtils.mkdir_p(classes_out_dir)

          # 1. Global Enums
          Core::Logger.step("Bind:Engine", "Generating global enums -> #{out_dir.join("global_enums.cr")}...")
          File.open(out_dir.join("global_enums.cr"), "w") do |f|
            f.puts "# Generated Global Enums for Godot 4.8+"
            f.puts "module Godot"
            if global_enums = api_data["global_enums"]?
              global_enums.as_a.each do |e|
                raw_enum_name = e["name"].as_s
                enum_name = raw_enum_name.starts_with?("Variant.") ? raw_enum_name.gsub("Variant.", "") : raw_enum_name
                next if enum_name.empty?

                f.puts "  # Godot `#{enum_name}` global enum."
                f.puts "  enum #{enum_name} : Int64"
                enum_prefix = "#{enum_name.underscore.upcase}_"
                alt_prefix = "#{enum_name.upcase}_"
                if values = e["values"]?
                  values.as_a.each do |v|
                    val_name = v["name"].as_s
                    clean_val = if val_name.starts_with?(enum_prefix)
                                  val_name[enum_prefix.size..]
                                elsif val_name.starts_with?(alt_prefix)
                                  val_name[alt_prefix.size..]
                                else
                                  val_name
                                end
                    parts = clean_val.split('_')
                    camel_val = parts.map(&.capitalize).join
                    camel_val = "Val#{camel_val}" if camel_val.starts_with?(/[0-9]/)
                    camel_val = "None" if camel_val.empty?
                    val_num = v["value"].as_i64
                    f.puts "    #{camel_val} = #{val_num}_i64"
                  end
                end
                f.puts "  end\n"
              end
            end
            f.puts "end"
          end

          # 2. Singletons
          Core::Logger.step("Bind:Engine", "Generating singletons -> #{out_dir.join("singletons.cr")}...")
          File.open(out_dir.join("singletons.cr"), "w") do |f|
            f.puts "# Generated Singletons for Godot 4.8+"
            f.puts "module Godot"
            if singletons = api_data["singletons"]?
              singletons.as_a.each do |s|
                s_name = s["name"].as_s
                s_type = s["type"]?.try(&.as_s) || s_name
                parent_type = s_name == "GDScriptLanguageProtocol" ? "Godot::JSONRPC" : "Godot::Object"
                f.puts "  # Godot `#{s_name}` singleton (#{s_type})."
                f.puts "  godot_singleton(#{s_name}, \"#{s_name}\", #{parent_type})"
                snake_name = to_snake_case(s_name)
                f.puts "  godot_singleton_accessor(#{snake_name}, #{s_name})"
                if snake_name.includes?("_2d")
                  f.puts "  godot_singleton_accessor(#{snake_name.gsub(/_2d/, "2d")}, #{s_name})"
                elsif snake_name.includes?("_3d")
                  f.puts "  godot_singleton_accessor(#{snake_name.gsub(/_3d/, "3d")}, #{s_name})"
                end
                f.puts ""
              end
            end
            f.puts "end"
          end

          # 3. Classes (Topological Sort)
          classes = api_data["classes"].as_a.reject do |c|
            api_type = c["api_type"]?.try(&.as_s)
            api_type == "extension" || api_type == "editor_extension"
          end

          class_map = Hash(String, ::JSON::Any).new
          inherits_map = Hash(String, String?).new
          classes.each do |c|
            name = c["name"].as_s
            class_map[name] = c
            inherits_map[name] = c["inherits"]?.try(&.as_s)
          end

          visited = Set(String).new
          sorted_classes = Array(::JSON::Any).new

          class_map.keys.each do |name|
            visit(name, class_map, inherits_map, visited, sorted_classes)
          end

          Core::Logger.step("Bind:Engine", "Generating #{sorted_classes.size} classes topologically...")

          class_names = Set(String).new
          class_map.keys.each { |k| class_names.add(k) }

          all_method_names = Set(String).new
          classes.each do |c|
            c["methods"]?.try(&.as_a.each { |m| all_method_names.add(m["name"].as_s) })
          end

          manual_methods = Hash(String, Set(String)).new
          [root.join("src/libgodot/object.cr"), root.join("src/lapis.cr")].each do |manual_file|
            next unless File.exists?(manual_file)
            curr_class : String? = nil
            File.each_line(manual_file) do |line|
              if line =~ /^\s*class\s+([A-Za-z0-9_]+)/
                curr_class = $1
                manual_methods[curr_class] ||= Set(String).new
              elsif curr_class
                if line =~ /^\s*(?:def|property|getter|setter)\??\s+([A-Za-z0-9_]+[=?]?)/
                  m_ident = $1
                  manual_methods[curr_class].add(m_ident)
                  manual_methods[curr_class].add("#{m_ident}=") unless m_ident.ends_with?("=")
                end
              end
            end
          end

          num_parts = 6
          chunk_size = (sorted_classes.size.to_f / num_parts).ceil.to_i
          total_chunked = 0

          num_parts.times do |part_idx|
            start_idx = part_idx * chunk_size
            end_idx = Math.min((part_idx + 1) * chunk_size, sorted_classes.size)
            part_classes = sorted_classes[start_idx...end_idx]
            total_chunked += part_classes.size
            part_num = part_idx + 1

            out_part_file = classes_out_dir.join("classes_part#{part_num}.cr")
            File.open(out_part_file, "w") do |f|
              f.puts "# Generated classes part #{part_num} (in topological order)"
              f.puts "module Godot"
              part_classes.each do |c|
                generate_class_code(f, c, keywords, type_map, class_names, all_method_names, manual_methods)
              end
              f.puts "end"
            end
          end

          # 4. Master index
          master_file = classes_out_dir.join("all_classes.cr")
          File.open(master_file, "w") do |f|
            f.puts "# Master index requiring all classes in topological dependency order"
            f.puts "module Godot"
            f.puts "  # :nodoc:"
            f.puts "  module MethodBinds"
            f.puts "  end"
            f.puts "end"
            f.puts
            num_parts.times do |part_idx|
              f.puts "require \"./classes_part#{part_idx + 1}\""
            end
          end

          Core::Logger.success("Engine bindings generated successfully (#{total_chunked} classes) in #{out_dir}!")
          0
        end
      end
    end
  end
end
