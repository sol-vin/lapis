require "./spec_helper"
require "../src/commands/doctor"

describe "Boehm GC Parked-Fiber Root Scanner & Dual-Compiler Parity (Issue #12)" do
  describe "Doctor.binary_missing_fiber_gc_roots?" do
    it "flags Crystal GDExtension binaries that import GC_malloc without GC_set_push_other_roots / GC_push_all_eager" do
      LapisSpecHelper.with_temp_dir("doctor_gc_roots_audit") do |dir|
        broken_so = dir.join("broken_0_7_9_game.so")
        File.write(broken_so, "\0ELF\0crystal_godot_init\0GC_malloc\0GC_register_my_thread\0")
        Lapis::Commands::Doctor.binary_missing_fiber_gc_roots?(broken_so).should be_true

        healthy_so = dir.join("healthy_game.so")
        File.write(healthy_so, "\0ELF\0crystal_godot_init\0GC_malloc\0GC_set_push_other_roots\0GC_push_all_eager\0")
        Lapis::Commands::Doctor.binary_missing_fiber_gc_roots?(healthy_so).should be_false

        bridge_so = dir.join("crystal_bridge.so")
        File.write(bridge_so, "\0ELF\0crystal_library_init\0GC_register_my_thread\0")
        Lapis::Commands::Doctor.binary_missing_fiber_gc_roots?(bridge_so).should be_false

        gc_none_wasm = dir.join("game_gc_none.wasm")
        File.write(gc_none_wasm, "\0asm\0crystal_godot_init\0")
        Lapis::Commands::Doctor.binary_missing_fiber_gc_roots?(gc_none_wasm).should be_false
      end
    end
  end

  describe "External Crystal CLI vs. Embedded liblapis_compiler GDExtension Parity" do
    it "wires GC_set_push_other_roots + GC_push_all_eager and passes headless parked-fiber GC stress under external Crystal (LAPIS_DISABLE_EMBEDDED_COMPILER=1)" do
      next unless Process.find_executable("crystal")
      root = LapisSpecHelper.repo_root
      bridge_src = root.join("bin", Lapis::Core::Env.bridge_file)
      next unless File.exists?(bridge_src)

      LapisSpecHelper.with_temp_dir("issue12_ext_crystal_parity") do |dir|
        proj = dir.join("repro_proj")
        bin_dir = proj.join("addons/crystal_integration/bin")
        FileUtils.mkdir_p(proj.join("src"))
        FileUtils.mkdir_p(proj.join("scenes"))
        FileUtils.mkdir_p(bin_dir)
        FileUtils.mkdir_p(proj.join(".godot"))

        File.write(proj.join("src/.gdignore"), "")
        File.copy(root.join("godot-version.yml").to_s, proj.join("godot-version.yml").to_s) if File.exists?(root.join("godot-version.yml"))
        File.copy(root.join("addons/crystal_integration/crystal.gdextension").to_s, proj.join("addons/crystal_integration/crystal.gdextension").to_s)
        File.copy(bridge_src.to_s, bin_dir.join(Lapis::Core::Env.bridge_file).to_s)
        Lapis::Commands::Deps.run(["-t", bin_dir.to_s])

        File.write(proj.join(".godot/extension_list.cfg"), "res://addons/crystal_integration/crystal.gdextension\n")
        File.write(proj.join("project.godot"), <<-INI)
          config_version=5

          [application]
          config/name="lapis-issue12-parity"
          run/main_scene="res://scenes/main.tscn"
          config/features=PackedStringArray("4.8")

          [rendering]
          renderer/rendering_method="gl_compatibility"
          INI
        File.write(proj.join("scenes/main.tscn"), <<-TSCN)
          [gd_scene format=3]

          [node name="ReproHost" type="ReproHost"]
          TSCN

        File.write(proj.join("src/main.cr"), <<-'CRYSTAL')
          require "lapis"

          module Repro
            @@game : Fiber? = nil
            @@host : Fiber? = nil
            class_property frames = 0_i64
            class_property? finished = false
            class_property? failed = false
            class_property sink = 0
            class_getter limit : Int64 = (ENV["REPRO_FRAMES"]? || "300").to_i64
            class_getter host_alloc : Int32 = (ENV["REPRO_HOST_ALLOC"]? || "1200").to_i

            def self.start : Nil
              if !GC.lapis_initialized? || !GC.lapis_fiber_roots_active?
                Godot.print("[repro] corrupt: GC fiber roots inactive!")
                @@failed = true
              end
              @@game = Fiber.new("repro-game") do
                begin
                  Game.new.run
                rescue ex
                  Godot.print("[repro] corrupt: game raised #{ex.inspect}")
                  @@failed = true
                end
                @@finished = true
                loop { @@host.not_nil!.resume }
              end
            end

            def self.step : Nil
              return if @@finished
              @@host = Fiber.current
              @@game.not_nil!.resume
            end

            def self.end_frame : Nil
              @@frames += 1
              @@host.not_nil!.resume
            end
          end

          class Ground
            def initialize(@width : Int32, @height : Int32, seed : Int32)
              rng = Random.new(seed)
              @crest = Array(Float64).new(@width * @height) { rng.rand }
              @rock = Array(Float64).new(@width * @height) { rng.rand }
            end

            def crest_points : Array({Float64, Float64})
              sample_points { |k| @crest[k] > 0.7 && @rock[k] <= 0.5 }
            end

            private def sample_points(&keep : Int32 -> Bool) : Array({Float64, Float64})
              points = [] of {Float64, Float64}
              (0...@height).step(3) do |y|
                (0...@width).step(2) do |x|
                  k = y * @width + x
                  points << {(x * 4).to_f, (y * 4).to_f} if keep.call(k)
                end
              end
              points
            end
          end

          class Game
            @cache = {} of UInt64 => {Array({Float64, Float64}), Float64}

            def run : Nil
              ground = Ground.new(240, 135, 1)
              until Repro.frames >= Repro.limit
                frame(ground)
                menu(ground, 2) if Repro.frames % 30 == 0
                ground = Ground.new(240, 135, Repro.frames.to_i32) if Repro.frames % 71 == 0
              end
              Godot.print("[repro] done: #{Repro.frames} frames, no crash")
            end

            private def menu(ground : Ground, depth : Int32) : Nil
              8.times do
                frame(ground)
                menu(ground, depth - 1) if depth > 0 && Repro.frames % 5 == 0
              end
            end

            private def frame(ground : Ground) : Nil
              pts = ground.crest_points
              sum = pts.sum { |(x, y)| x + y }
              key = ground.object_id
              if cached = @cache[key]?
                old, old_sum = cached
                again = old.sum { |(x, y)| x + y }
                if again != old_sum
                  Godot.print("[repro] corrupt: cached points changed #{old_sum} -> #{again}")
                  Repro.failed = true
                end
              end
              @cache[key] = {pts, sum}
              @cache.shift if @cache.size > 48
              Repro.end_frame
            end
          end

          node ReproHost < Godot::Node do
            @tick : Int32 = 0

            def _ready : Nil
              Repro.start
            end

            def _process(delta : Float64) : Nil
              @tick += 1
              junk = Array(Array(Int32)).new(Repro.host_alloc) { |i| Array(Int32).new(64, i) }
              Repro.sink = junk.size
              GC.collect if @tick % 20 == 0
              Repro.step
              get_tree.quit(Repro.failed? ? 1_i64 : 0_i64) if Repro.finished?
            end
          end
          CRYSTAL

        out_lib = bin_dir.join(Lapis::Core::Env.game_file)
        godot_cand = root.join("godot#{Lapis::Core::Env.exe_ext}")

        # 1. Force external Crystal compiler (Crystal 1.22.x stdlib path that triggered Issue #12)
        prev_disable = ENV["LAPIS_DISABLE_EMBEDDED_COMPILER"]?
        begin
          ENV["LAPIS_DISABLE_EMBEDDED_COMPILER"] = "1"
          rc = Lapis::Commands::Build.run([
            "--entry", proj.join("src/main.cr").to_s,
            "--output", out_lib.to_s,
            "--source-path", root.join("src").to_s,
            "--flags", "-Dgodot -Drelease -Dno_editor -Dno_testing -Dno_benchmarks -Dno_profiler -Dno_doc",
            "--force",
          ])
          rc.should eq(0)
        ensure
          prev_disable ? (ENV["LAPIS_DISABLE_EMBEDDED_COMPILER"] = prev_disable) : ENV.delete("LAPIS_DISABLE_EMBEDDED_COMPILER")
        end

        File.exists?(out_lib).should be_true
        Lapis::Commands::Doctor.binary_missing_fiber_gc_roots?(out_lib).should be_false

        if File.exists?(godot_cand)
          run_res = Lapis::Core::ProcessRunner.capture(godot_cand.to_s, ["--headless", "--path", proj.to_s])
          run_res[:output].should contain("no crash")
          run_res[:output].should_not contain("corrupt")
          run_res[:status].exit_code.should eq(0)
        end

        # 2. Also verify embedded liblapis_compiler parity when available on this host
        if Lapis::EmbeddedCompiler.available?(root.to_s) && Lapis::EmbeddedCompiler.ensure_loaded!(search_hint: root.to_s)
          File.delete(out_lib) if File.exists?(out_lib)
          prev_disable2 = ENV["LAPIS_DISABLE_EMBEDDED_COMPILER"]?
          begin
            ENV.delete("LAPIS_DISABLE_EMBEDDED_COMPILER")
            rc2 = Lapis::Commands::Build.run([
              "--entry", proj.join("src/main.cr").to_s,
              "--output", out_lib.to_s,
              "--source-path", root.join("src").to_s,
              "--flags", "-Dgodot -Drelease -Dno_editor -Dno_testing -Dno_benchmarks -Dno_profiler -Dno_doc",
              "--force",
            ])
            rc2.should eq(0)
          ensure
            prev_disable2 ? (ENV["LAPIS_DISABLE_EMBEDDED_COMPILER"] = prev_disable2) : ENV.delete("LAPIS_DISABLE_EMBEDDED_COMPILER")
          end

          File.exists?(out_lib).should be_true
          Lapis::Commands::Doctor.binary_missing_fiber_gc_roots?(out_lib).should be_false

          if File.exists?(godot_cand)
            run_res2 = Lapis::Core::ProcessRunner.capture(godot_cand.to_s, ["--headless", "--path", proj.to_s])
            run_res2[:output].should contain("no crash")
            run_res2[:output].should_not contain("corrupt")
            run_res2[:status].exit_code.should eq(0)
          end
        end
      end
    end
  end
end
