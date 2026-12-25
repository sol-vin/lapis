require "ameba"
require "ameba/ameba/cli/cmd"
require "ameba-security"
require "ameba-ls"

# =============================================================================
# Lapis Customizations for Ameba, Ameba-Security, and Ameba-LS
# =============================================================================
# 1. Registers Lapis's ArchiveSecurity path sanitizers in Ameba-Security so
#    verified zip/tar extraction helpers are recognized out of the box.
# 2. Disables `Lint/VoidOutsideLib` by default (unless explicitly enabled in
#    `.ameba.yml`) because Lapis Node DSL & GDExtension virtual callbacks
#    idiomatically use `: Void` (e.g. `def _ready : Void`).
# 3. Filters generated engine bindings (`src/libgodot/generated`), nested
#    `lib/` directories, `docs/`, `scratch/`, `dist/`, and `.godot/` out of
#    both `Ameba::Config::DEFAULT_EXCLUDED` and `Ameba::Security::Flow::DiskFiles`
#    so cross-file analysis and LSP startup stay sub-millisecond.
# =============================================================================

{% for sanitizer in [
                      "ArchiveSecurity.resolve_safe_destination",
                      "Core::ArchiveSecurity.resolve_safe_destination",
                      "Lapis::Core::ArchiveSecurity.resolve_safe_destination",
                    ] %}
  unless Ameba::Security::Support::PathChecks::DEFAULT_SANITIZERS.includes?({{ sanitizer }})
    Ameba::Security::Support::PathChecks::DEFAULT_SANITIZERS << {{ sanitizer }}
  end
{% end %}

Ameba::Config::DEFAULT_EXCLUDED.concat([
  "**/lib/**/*.cr",
  "**/generated/**/*.cr",
  "**/docs/**/*.cr",
  "**/docs.cr",
  "src/libgodot/generated",
  "src/libgodot/docs",
  "src/generated",
  "src/docs",
  "src/docs.cr",
  "scratch",
  "dist",
])

# Normalize Windows CRLF line endings before comparing against Crystal.format
# so properly formatted files checked out with git core.autocrlf=true do not
# trigger false-positive 1:1 Lint/Formatting diagnostics on Windows.
class Ameba::Rule::Lint::Formatting
  def test(source)
    source_code = source.code
    return if source_code.empty?

    has_crlf = source_code.includes?("\r\n")
    normalized = has_crlf ? source_code.gsub("\r\n", "\n") : source_code

    result = Crystal.format(normalized, source.path.to_s)
    return if result == normalized

    formatted = has_crlf ? result.gsub("\n", "\r\n") : result
    issue_for(LOCATION, MSG) do |corrector|
      corrector.replace(0...source_code.size, formatted)
    end
  rescue ex : Crystal::SyntaxException
    if fail_on_error?
      issue_for({ex.line_number, ex.column_number}, MSG_ERROR % ex.message)
    end
  rescue ex
    if fail_on_error?
      issue_for(LOCATION, MSG_ERROR % ex.message)
    end
  end
end

# Fix upstream Ameba::Rule::Base#excluded? on Windows where Dir[path.to_posix]
# returns forward-slash strings while source.fullpath.to_s uses backslashes,
# causing per-rule `Excluded:` entries in .ameba.yml to never match on Windows.
abstract class Ameba::Rule::Base
  def excluded?(source, root = Dir.current)
    src_posix = source.fullpath.to_posix.to_s
    !!excluded.try &.any? do |entry|
      expanded = Path.posix(entry).to_native.expand(root)
      exp_posix = expanded.to_posix.to_s.rstrip('/')
      src_posix == exp_posix ||
        src_posix.starts_with?(exp_posix + "/") ||
        File.match?(exp_posix, src_posix) ||
        Dir[expanded.to_posix].any? { |match_path| Path.new(match_path).to_posix.to_s == src_posix }
    end
  end
end

class Ameba::Rule::Lint::VoidOutsideLib
  def self.new(config = nil)
    yaml : String? = nil
    explicit_enabled = false
    if (raw = config.try(&.raw)).is_a?(Hash)
      if rule_cfg = raw[rule_name]?
        yaml = rule_cfg.to_yaml
        explicit_enabled = rule_cfg.as_h?.try(&.has_key?("Enabled")) || false
      end
    end
    inst = from_yaml(yaml || "{}")
    inst.enabled = false unless explicit_enabled
    inst
  end
end

class Ameba::Security::Flow::DiskFiles
  SKIPPED_FOLDERS = Set{
    "lib",
    "generated",
    "docs",
    "docs_src",
    "scratch",
    "dist",
    "bin",
    "log",
    "reports",
    "recordings",
  }

  private def collect(folder : Path, found = Array(String).new) : Array(String)
    Dir.each_child(File.join(@root, folder.to_s)) do |name|
      next if name.starts_with?('.')
      next if SKIPPED_FOLDERS.includes?(name)

      relative = folder.join(name)
      info = File.info?(File.join(@root, relative.to_s), follow_symlinks: false)
      next unless info

      if info.directory?
        collect(relative, found)
      elsif info.file? && name.ends_with?(EXTENSION)
        found << relative.to_s
      end
    end
    found
  rescue File::Error
    found
  end
end

module Lapis
  module Core
    module AmebaExt
      AMEBA_VERSION    = Ameba::VERSION
      AMEBA_LS_VERSION = AmebaLS::VERSION

      def self.security_rule_count : Int32
        Ameba::Rule.rules.count { |r| r.rule_name.starts_with?("Security/") }
      end

      def self.total_rule_count : Int32
        Ameba::Rule.rules.size
      end

      def self.default_project_ameba_yml(addon : Bool = false) : String
        header = addon ? "# Lapis Addon Project - Ameba & Security Linter Configuration" : "# Lapis Game Project - Ameba & Security Linter Configuration"
        extra_exclude = addon ? "" : "  - addons\n"
        <<-YAML
#{header}
Globs:
  - src/**/*.cr
  - spec/**/*.cr

Excluded:
  - lib
  - "**/lib/**/*.cr"
  - src/generated
  - src/docs
  - src/docs.cr
#{extra_exclude}  - dist
  - scratch

# Lapis Node DSL & GDExtension virtual callbacks idiomatically return `: Void`
# (e.g. `def _ready : Void`, `def _process(delta : Float64) : Void`).
Lint/VoidOutsideLib:
  Enabled: false

Lint/NotNil:
  Excluded:
    - spec
YAML
      end
    end
  end
end
