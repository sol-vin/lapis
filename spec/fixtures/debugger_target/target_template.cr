require "lapis"
include Godot

{% if flag?(:linux) %}
  lib LibDebuggerTargetPrctl
    PR_SET_PTRACER     = 0x59616d61
    PR_SET_PTRACER_ANY = -1_i64.to_u64
    fun prctl(option : LibC::Int, arg2 : LibC::ULong, arg3 : LibC::ULong, arg4 : LibC::ULong, arg5 : LibC::ULong) : LibC::Int
  end
{% end %}

node DebuggerHero < Node2D do
  property hp : Int32 = 100
  property combo : Int32 = 0
  property hero_name : String = "CrystalKnight"
  property velocity : Vector2 = Vector2.new(120.0_f32, -45.0_f32)

  @tick_accum : Float64 = 0.0
  @hud_label : Label? = nil
  @gate_released : Bool = false

  @[NoInline]
  def _ready : Void
    {% if flag?(:linux) %}
      LibDebuggerTargetPrctl.prctl(LibDebuggerTargetPrctl::PR_SET_PTRACER, LibDebuggerTargetPrctl::PR_SET_PTRACER_ANY, 0_u64, 0_u64, 0_u64)
    {% end %}

    initial_shield = 25
    banner = "#{@hero_name}:READY:#{initial_shield}" # BP_READY_LINE
    setup_visible_hud(banner)

    if pid_file = ENV["LAPIS_DBG_TARGET_PID_FILE"]?
      File.write(pid_file, Process.pid.to_s) rescue nil
    end
  end

  def _process(delta : Float64) : Void
    if gate_file = ENV["LAPIS_DBG_WAIT_GATE_FILE"]?
      unless @gate_released
        return unless File.exists?(gate_file)
        @gate_released = true
      end
    end

    @tick_accum += delta
    if @tick_accum >= 0.12
      @tick_accum = 0.0
      apply_damage_tick(12, 1)
    end
  end

  @[NoInline]
  def compute_effective_damage(base_dmg : Int32, mult : Int32) : Int32
    scaled = base_dmg * mult # BP_COMPUTE_LINE
    scaled
  end

  @[NoInline]
  def apply_damage_tick(raw_damage : Int32, bonus_multiplier : Int32) : Void
    effective = compute_effective_damage(raw_damage, bonus_multiplier) # BP_TICK_ENTRY_LINE
    next_combo = @combo + 1                                            # BP_TICK_STEP_LINE
    @combo = next_combo
    @hp = @hp - effective # BP_HP_WRITE_LINE
    if @hp <= 4
      @hp = 100
    end
    update_hud_text(effective) # BP_TICK_TAIL_LINE
  end

  private def setup_visible_hud(initial_text : String) : Void
    bg = Godot.create(Godot::ColorRect)
    if bg
      bg.color = Color.new(0.08_f32, 0.11_f32, 0.18_f32, 1.0_f32)
      bg.size = Vector2.new(560.0_f32, 180.0_f32)
      bg.position = Vector2.new(24.0_f32, 24.0_f32)
      add_child(bg)
    end

    lbl = Godot.create(Godot::Label)
    if lbl
      lbl.name = "DebuggerHeroHudLabel"
      lbl.position = Vector2.new(44.0_f32, 44.0_f32)
      lbl.text = "Crystal Debugger Target\n#{initial_text}\nHP: #{@hp} | Combo: #{@combo}"
      add_child(lbl)
      @hud_label = lbl
    end
  end

  private def update_hud_text(last_dmg : Int32) : Void
    if lbl = @hud_label
      if !lbl.pointer.null? && lbl.alive?
        lbl.text = "Crystal Debugger Target [PID #{Process.pid}]\nHero: #{@hero_name}\nHP: #{@hp} (-#{last_dmg}) | Combo: #{@combo}\nVelocity: #{@velocity}"
      end
    end
  end
end
