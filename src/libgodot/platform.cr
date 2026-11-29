module Godot
  # ===========================================================================
  # Platform & Runtime Capability Queries
  # ===========================================================================

  # Annotation documenting or enforcing platform restrictions on classes or methods.
  annotation UnsupportedOn
  end

  module Platform
    extend self

    @[AlwaysInline]
    def web? : Bool
      {% if flag?(:wasm) || flag?(:web) || flag?(:emscripten) %}
        true
      {% else %}
        false
      {% end %}
    end

    @[AlwaysInline]
    def wasm? : Bool
      {% if flag?(:wasm) %}
        true
      {% else %}
        false
      {% end %}
    end

    @[AlwaysInline]
    def windows? : Bool
      {% if flag?(:win32) || flag?(:windows) %}
        true
      {% else %}
        false
      {% end %}
    end

    @[AlwaysInline]
    def linux? : Bool
      {% if flag?(:linux) && !flag?(:android) %}
        true
      {% else %}
        false
      {% end %}
    end

    @[AlwaysInline]
    def macos? : Bool
      {% if flag?(:darwin) %}
        true
      {% else %}
        false
      {% end %}
    end

    @[AlwaysInline]
    def android? : Bool
      {% if flag?(:android) %}
        true
      {% else %}
        false
      {% end %}
    end

    @[AlwaysInline]
    def mobile? : Bool
      {% if flag?(:android) || flag?(:ios) %}
        true
      {% else %}
        false
      {% end %}
    end

    @[AlwaysInline]
    def desktop? : Bool
      !web? && !mobile?
    end

    @[AlwaysInline]
    def threads_available? : Bool
      {% if flag?(:without_mt) %}
        false
      {% else %}
        true
      {% end %}
    end
  end
end

module Lapis
  @[AlwaysInline]
  def self.web? : Bool
    Godot::Platform.web?
  end

  @[AlwaysInline]
  def self.wasm? : Bool
    Godot::Platform.wasm?
  end

  @[AlwaysInline]
  def self.desktop? : Bool
    Godot::Platform.desktop?
  end

  @[AlwaysInline]
  def self.mobile? : Bool
    Godot::Platform.mobile?
  end

  @[AlwaysInline]
  def self.android? : Bool
    Godot::Platform.android?
  end

  @[AlwaysInline]
  def self.windows? : Bool
    Godot::Platform.windows?
  end

  @[AlwaysInline]
  def self.linux? : Bool
    Godot::Platform.linux?
  end

  @[AlwaysInline]
  def self.macos? : Bool
    Godot::Platform.macos?
  end

  @[AlwaysInline]
  def self.threads_available? : Bool
    Godot::Platform.threads_available?
  end
end
