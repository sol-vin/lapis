require "./spec_helper"

describe "Lapis Web Browser Shims & WebAudit" do
  describe "Package.inject_web_browser_shims" do
    it "injects PointerLock, WebAudio background suspend/resume, single-threaded-scene, shortcut guards, and GodotFS IDBFS auto-sync shims idempotently" do
      raw_html = <<-HTML
      <!DOCTYPE html>
      <html>
      <body>
        <canvas id="canvas"></canvas>
        <script src="index.js"></script>
        <script>
      const GODOT_CONFIG = {"args":[],"canvasResizePolicy":2,"executable":"index"};
      const GODOT_THREADS_ENABLED = false;
      const engine = new Engine(GODOT_CONFIG);
        </script>
      </body>
      </html>
      HTML

      patched = Lapis::Commands::Package.inject_web_browser_shims(raw_html)
      patched.should contain("__lapisBrowserShimsInstalled")
      patched.should contain("__lapisPointerLockGuarded")
      patched.should contain("\"args\":[\"--single-threaded-scene\"]")
      patched.should contain("wrapAC('AudioContext')")
      patched.should contain("suspendBackgroundAudio")
      patched.should contain("resumeBackgroundAudio")
      patched.should contain("ServiceWorkerContainer.prototype,'getRegistration'")
      patched.should contain("navigator.keyboard.lock")
      patched.should contain("beforeunload")
      patched.should contain("typeof engine==='object'&&engine")
      patched.should contain("__lapisSyncUserFs")
      patched.should contain("__lapisGodotEngine")
      patched.should contain("visibilitychange")
      patched.should contain("pagehide")

      # Idempotence check: second pass must not duplicate shim tags
      Lapis::Commands::Package.inject_web_browser_shims(patched).should eq(patched)

      # Threaded builds must NOT have --single-threaded-scene injected
      threaded_html = raw_html.sub("const GODOT_THREADS_ENABLED = false;", "const GODOT_THREADS_ENABLED = true;")
      Lapis::Commands::Package.inject_web_browser_shims(threaded_html).should_not contain("--single-threaded-scene")
    end
  end

  describe "WebAudit.audit_project" do
    it "flags unguarded sockets, HTTP::Client, native @[Link], and RenderingDevice while honoring wasm/web macro exclusions" do
      tmp_dir = Path.new(Dir.tempdir, "lapis_web_audit_spec_#{Process.pid}_#{Random.rand(100000)}")
      FileUtils.mkdir_p(tmp_dir.join("src"))
      begin
        File.write(tmp_dir.join("src/main.cr"), <<-CR)
          {% unless flag?(:wasm) || flag?(:web) %}
            @[Link("native_only")]
            lib LibNative; end
            sock = TCPSocket.new("127.0.0.1", 8080)
          {% end %}

          {% if flag?(:web) %}
            # Safe on web
          {% else %}
            HTTP::Client.get("https://example.com")
          {% end %}

          {% if flag?(:windows) %}
            @[Link("kernel32")]
            @[Link("psapi")]
            lib LibPsapi; end
          {% elsif flag?(:linux) %}
            @[Link("dl")]
            lib LibDl; end
          {% end %}

          bad_sock = UDPSocket.new
          rd = RenderingServer.create_local_rendering_device
          @[Link("unguarded_native")]
          lib LibUnguarded; end
        CR

        findings = Lapis::Commands::WebAudit.audit_project(tmp_dir)
        labels = findings.map(&.pattern)
        labels.should contain("Direct POSIX socket / HTTP::Client call")
        labels.should contain("RenderingDevice / CompositorEffect usage on Web")
        labels.should contain("Native @[Link] FFI library")
        findings.count { |f| f.severity == :error }.should eq(1)
        findings.count { |f| f.severity == :warn }.should eq(2)
      ensure
        FileUtils.rm_rf(tmp_dir) if Dir.exists?(tmp_dir)
      end
    end
  end

  describe "WebToolchain & Embedded Compiler Discovery" do
    it "discovers embedded liblapis_compiler for standalone project directories when present" do
      root = LapisSpecHelper.repo_root
      emb = Lapis::Core::ToolChecker.find_embedded_compiler(root)
      if emb
        File.exists?(emb).should be_true
        Lapis::EmbeddedCompiler.find_library_path(root.to_s).should_not be_nil
        wtc = Lapis::Commands::WebToolchain.resolve(root)
        wtc.embedded_compiler_lib.should_not be_nil
      end
    end
  end

  describe "WebAssembly Side-Module Cross-Compilation & V8 Validation" do
    it "cross-compiles a Crystal GDExtension side-module (.wasm) via embedded compiler or CRYSTAL_WASM_BIN and validates exports via V8" do
      root = LapisSpecHelper.repo_root
      wtc = Lapis::Commands::WebToolchain.resolve(root)
      emb_ready = Lapis::EmbeddedCompiler.available?(root.to_s)
      has_compiler = emb_ready || !wtc.crystal_bin.nil?
      next unless has_compiler && wtc.wasm_opt_bin && wtc.nothreads_deps_dir
      has_linker = emb_ready || !wtc.empp_bin.nil?
      next unless has_linker

      LapisSpecHelper.with_temp_dir("wasm_build_spec") do |dir|
        proj = dir.join("mini_wasm_game")
        FileUtils.mkdir_p(proj.join("src"))
        FileUtils.mkdir_p(proj.join("addons/crystal_integration"))
        File.copy(root.join("addons/crystal_integration/crystal.gdextension").to_s, proj.join("addons/crystal_integration/crystal.gdextension").to_s)
        File.write(proj.join("project.godot"), "config_version=5\n[application]\nconfig/name=\"MiniWasmGame\"\nconfig/features=PackedStringArray(\"4.8\")\n")
        File.write(proj.join("godot-version.yml"), "version: \"4.8-stable\"\n")
        File.write(proj.join("src/main.cr"), <<-CR)
          require "lapis"

          node MiniWasmNode < Node do
            def _ready : Void
              mixed = [1, "hello-wasm-gc", 2, "roots"] of Int32 | String
              cb = ->(x : Int32) { x + 1 }
              Godot.print("WASM ready: \#{cb.call(41)} \#{mixed[1]}")
            end
          end
        CR

        prev_wasm_bin = ENV["CRYSTAL_WASM_BIN"]?
        begin
          ENV.delete("CRYSTAL_WASM_BIN") if emb_ready
          rc = Lapis::Commands::Build.build_web(["-p", proj.to_s, "-r"])
          rc.should eq(0)
        ensure
          if prev_wasm_bin
            ENV["CRYSTAL_WASM_BIN"] = prev_wasm_bin
          else
            ENV.delete("CRYSTAL_WASM_BIN")
          end
        end

        wasm_file = proj.join("addons/crystal_integration/bin/web/game.wasm")
        File.exists?(wasm_file).should be_true
        bytes = File.read(wasm_file).to_slice
        bytes[0, 4].should eq(Bytes[0x00, 0x61, 0x73, 0x6d]) # "\0asm" magic

        if node_bin = wtc.node_bin
          js_check = "const fs=require('fs');const b=fs.readFileSync(process.argv[1]);if(!WebAssembly.validate(b))process.exit(2);const m=new WebAssembly.Module(b);const dylink=WebAssembly.Module.customSections(m,'dylink.0');if(dylink.length===0)process.exit(4);const ims=WebAssembly.Module.imports(m);if(ims.some(i=>i.name==='sbrk'))process.exit(6);if(ims.some(i=>i.module==='asyncify'))process.exit(7);const ex=WebAssembly.Module.exports(m).map(e=>e.name);if(!ex.includes('crystal_library_init')&&!ex.includes('_crystal_library_init'))process.exit(3);"
          v_res = Lapis::Core::ProcessRunner.capture(node_bin, ["-e", js_check, wasm_file.to_s])
          v_res[:status].success?.should be_true
        end
      end
    end

    it "cross-compiles a fiber-using project via embedded liblapis_compiler + in-process wasm-ld without CRYSTAL_WASM_BIN" do
      root = LapisSpecHelper.repo_root
      wtc = Lapis::Commands::WebToolchain.resolve(root)
      next unless Lapis::EmbeddedCompiler.available?(root.to_s) && wtc.wasm_opt_bin && wtc.nothreads_deps_dir
      next unless File.exists?(wtc.nothreads_deps_dir.not_nil!.join("crystal_bridge.o"))

      LapisSpecHelper.with_temp_dir("wasm_embedded_inproc_spec") do |dir|
        proj = dir.join("mini_fiber_wasm_game")
        FileUtils.mkdir_p(proj.join("src"))
        FileUtils.mkdir_p(proj.join("addons/crystal_integration"))
        File.copy(root.join("addons/crystal_integration/crystal.gdextension").to_s, proj.join("addons/crystal_integration/crystal.gdextension").to_s)
        File.write(proj.join("project.godot"), "config_version=5\n[application]\nconfig/name=\"MiniFiberWasm\"\nconfig/features=PackedStringArray(\"4.8\")\n")
        File.write(proj.join("godot-version.yml"), "version: \"4.8-stable\"\n")
        File.write(proj.join("src/main.cr"), <<-CR)
          require "lapis"

          node MiniFiberWasmNode < Node do
            def _ready : Void
              mixed : Int32 | String = "rescue-fiber-root"
              begin
                Fiber.yield
                raise "boom" if mixed.is_a?(Int32)
              rescue ex
                Fiber.yield
                Godot.print("Rescued: \#{ex.message} \#{mixed}")
              ensure
                Fiber.yield
              end
              Godot.print("Fiber WASM ready: \#{mixed}")
            end
          end
        CR

        prev_wasm_bin = ENV["CRYSTAL_WASM_BIN"]?
        prev_linker = ENV["LAPIS_WEB_LINKER"]?
        begin
          ENV.delete("CRYSTAL_WASM_BIN")
          ENV.delete("LAPIS_WEB_LINKER")
          rc = Lapis::Commands::Build.build_web(["-p", proj.to_s, "--fibers"])
          rc.should eq(0)
        ensure
          prev_wasm_bin ? (ENV["CRYSTAL_WASM_BIN"] = prev_wasm_bin) : ENV.delete("CRYSTAL_WASM_BIN")
          prev_linker ? (ENV["LAPIS_WEB_LINKER"] = prev_linker) : ENV.delete("LAPIS_WEB_LINKER")
        end

        wasm_file = proj.join("addons/crystal_integration/bin/web/game.wasm")
        File.exists?(wasm_file).should be_true
        if node_bin = wtc.node_bin
          js_check = "const fs=require('fs');const b=fs.readFileSync(process.argv[1]);if(!WebAssembly.validate(b))process.exit(2);const m=new WebAssembly.Module(b);const ims=WebAssembly.Module.imports(m);if(ims.some(i=>i.name==='sbrk'))process.exit(6);if(ims.some(i=>i.module==='asyncify'))process.exit(7);const ex=WebAssembly.Module.exports(m).map(e=>e.name);if(!ex.includes('crystal_library_init')||!ex.includes('crystal_godot_init'))process.exit(3);if(!ex.includes('asyncify_start_unwind'))process.exit(5);"
          v_res = Lapis::Core::ProcessRunner.capture(node_bin, ["-e", js_check, wasm_file.to_s])
          v_res[:status].success?.should be_true
        end
        rm_txt = proj.join(".godot/lapis_web/nothreads/asyncify_remove.txt")
        if File.exists?(rm_txt)
          File.read(rm_txt).should contain("*platform_get_mem*")
        end
      end
    end
  end

  describe "Lapis::Commands::Package.embed_pck_in_executable" do
    it "embeds GDPC footer for PE/ELF binaries and skips Mach-O binaries to preserve Apple Silicon code signatures" do
      LapisSpecHelper.with_temp_dir("embed_pck_macho_guard") do |dir|
        pck = dir.join("game.pck")
        File.write(pck, "GODOT_PCK_PAYLOAD")

        pe_exe = dir.join("game_pe.exe")
        File.open(pe_exe.to_s, "wb") { |f| f.write(Bytes[0x4D, 0x5A, 0x90, 0x00, 0x01, 0x02]) }
        pe_out = dir.join("game_pe_portable.exe")
        Lapis::Commands::Package.embed_pck_in_executable(pe_exe, pck, pe_out).should be_true
        File.exists?(pe_out).should be_true
        File.size(pe_out).should eq(6 + "GODOT_PCK_PAYLOAD".bytesize + 12)

        macho64_exe = dir.join("game_macho64")
        File.open(macho64_exe.to_s, "wb") { |f| f.write(Bytes[0xCF, 0xFA, 0xED, 0xFE, 0x0C, 0x00, 0x00, 0x01]) }
        macho64_out = dir.join("game_macho64_portable")
        Lapis::Commands::Package.embed_pck_in_executable(macho64_exe, pck, macho64_out).should be_false
        File.exists?(macho64_out).should be_false

        fat_exe = dir.join("game_universal")
        File.open(fat_exe.to_s, "wb") { |f| f.write(Bytes[0xCA, 0xFE, 0xBA, 0xBE, 0x00, 0x00, 0x00, 0x02]) }
        fat_out = dir.join("game_universal_portable")
        Lapis::Commands::Package.embed_pck_in_executable(fat_exe, pck, fat_out).should be_false
        File.exists?(fat_out).should be_false
      end
    end
  end

  describe "Lapis::Commands::Editor.resolve_positional_target" do
    it "routes 'lapis editor web', 'lapis run web', 'lapis editor android', and disambiguates literal ./web/project.godot directories" do
      LapisSpecHelper.with_temp_dir("editor_pos_target_spec") do |dir|
        res_web_ed = Lapis::Commands::Editor.resolve_positional_target(["web"], nil, run_standalone: false, cwd: dir)
        res_web_ed.web_editor_mode.should be_true
        res_web_ed.web_mode.should be_false
        res_web_ed.proj_path.should be_nil

        res_web_ed_path = Lapis::Commands::Editor.resolve_positional_target(["web", "my_game"], nil, run_standalone: false, cwd: dir)
        res_web_ed_path.web_editor_mode.should be_true
        res_web_ed_path.proj_path.should eq("my_game")

        res_run_web = Lapis::Commands::Editor.resolve_positional_target(["web"], nil, run_standalone: true, cwd: dir)
        res_run_web.web_mode.should be_true
        res_run_web.web_editor_mode.should be_false

        res_android = Lapis::Commands::Editor.resolve_positional_target(["android", "my_apk_proj"], nil, run_standalone: false, cwd: dir)
        res_android.android_mode.should be_true
        res_android.proj_path.should eq("my_apk_proj")

        # When `<cwd>/web/project.godot` actually exists, single-arg `lapis editor web` opens that folder on desktop,
        # while `lapis editor web-editor` or `lapis editor web ./web` unambiguously opens the Web Editor.
        FileUtils.mkdir_p(dir.join("web"))
        File.write(dir.join("web/project.godot"), "config_version=5\n")

        res_literal_dir = Lapis::Commands::Editor.resolve_positional_target(["web"], nil, run_standalone: false, cwd: dir)
        res_literal_dir.web_editor_mode.should be_false
        res_literal_dir.proj_path.should eq("web")

        res_explicit_webed = Lapis::Commands::Editor.resolve_positional_target(["web-editor"], nil, run_standalone: false, cwd: dir)
        res_explicit_webed.web_editor_mode.should be_true
        res_explicit_webed.proj_path.should be_nil

        res_two_args = Lapis::Commands::Editor.resolve_positional_target(["web", "./web"], nil, run_standalone: false, cwd: dir)
        res_two_args.web_editor_mode.should be_true
        res_two_args.proj_path.should eq("./web")
      end
    end
  end

  describe "Lapis::Commands::WebServer companion seeding & port fallback" do
    it "includes essential .godot startup caches while pruning nested lib/lapis SDK copies, .gdignore scratch folders, and shard bloat" do
      LapisSpecHelper.with_temp_dir("companion_seed_filter_spec") do |dir|
        FileUtils.mkdir_p(dir.join(".godot/imported"))
        FileUtils.mkdir_p(dir.join(".godot/lapis_web"))
        FileUtils.mkdir_p(dir.join("src"))
        FileUtils.mkdir_p(dir.join("scenes"))
        FileUtils.mkdir_p(dir.join("addons/crystal_integration/bin/web"))
        FileUtils.mkdir_p(dir.join("addons/crystal_integration/bin"))
        FileUtils.mkdir_p(dir.join("addons/succ_cr/src"))
        FileUtils.mkdir_p(dir.join("addons/succ_cr/lib/lapis/src"))
        FileUtils.mkdir_p(dir.join("addons/succ_cr/bin"))
        FileUtils.mkdir_p(dir.join("lib/diorite/src"))
        FileUtils.mkdir_p(dir.join("lib/diorite/demos"))
        FileUtils.mkdir_p(dir.join("lib/lapis/src"))
        FileUtils.mkdir_p(dir.join("_dev"))
        FileUtils.mkdir_p(dir.join("docs"))
        FileUtils.mkdir_p(dir.join("raw_wip"))

        File.write(dir.join("project.godot"), "config_version=5\n")
        File.write(dir.join(".godot/extension_list.cfg"), "res://addons/crystal_integration/crystal.gdextension\n")
        File.write(dir.join(".godot/global_script_class_cache.cfg"), "list=[]\n")
        File.write(dir.join(".godot/uid_cache.bin"), "UIDS")
        File.write(dir.join(".godot/imported/tex.ctex"), "DESKTOP_VRAM_TEX")
        File.write(dir.join(".godot/lapis_web/game.raw.wasm"), "RAW")
        File.write(dir.join("src/main.cr"), "require \"lapis\"\n")
        File.write(dir.join("scenes/main.tscn"), "[gd_scene format=3]\n")
        File.write(dir.join("addons/crystal_integration/crystal.gdextension"), "[configuration]\n")
        File.write(dir.join("addons/crystal_integration/bin/web/game.wasm"), "\0asm")
        File.write(dir.join("addons/crystal_integration/bin/web/libplugin.wasm"), "\0asm")
        File.write(dir.join("addons/crystal_integration/bin/crystal_bridge.dll"), "MZ")
        File.write(dir.join("addons/succ_cr/src/succ.cr"), "class SUCC; end\n")
        File.write(dir.join("addons/succ_cr/lib/lapis/src/lapis.cr"), "DUPLICATE_SDK\n")
        File.write(dir.join("addons/succ_cr/bin/crystal_bridge.dll"), "MZ")
        File.write(dir.join("lib/diorite/src/diorite.cr"), "module Diorite; end\n")
        File.write(dir.join("lib/diorite/demos/recording.cast"), "BIG_CAST")
        File.write(dir.join("lib/lapis/src/lapis.cr"), "ROOT_DUPLICATE_SDK\n")
        File.write(dir.join("_dev/huge_audio.aup3"), "AUDACITY")
        File.write(dir.join("docs/search-index.js"), "DOCS")
        File.write(dir.join("raw_wip/.gdignore"), "")
        File.write(dir.join("raw_wip/unimported.psd"), "PSD")

        entries = Lapis::Commands::WebServer.collect_companion_project_entries(dir)
        paths = entries.map(&.path)

        paths.should contain("project.godot")
        paths.should contain(".godot/extension_list.cfg")
        paths.should contain(".godot/global_script_class_cache.cfg")
        paths.should contain(".godot/uid_cache.bin")
        paths.should contain("src/main.cr")
        paths.should contain("scenes/main.tscn")
        paths.should contain("addons/crystal_integration/crystal.gdextension")
        paths.should contain("addons/crystal_integration/bin/web/game.wasm")
        paths.should contain("addons/succ_cr/src/succ.cr")
        paths.should contain("lib/diorite/src/diorite.cr")

        paths.should_not contain(".godot/imported/tex.ctex")
        paths.should_not contain(".godot/lapis_web/game.raw.wasm")
        paths.should_not contain("addons/crystal_integration/bin/web/libplugin.wasm")
        paths.should_not contain("addons/crystal_integration/bin/crystal_bridge.dll")
        paths.should_not contain("addons/succ_cr/lib/lapis/src/lapis.cr")
        paths.should_not contain("addons/succ_cr/bin/crystal_bridge.dll")
        paths.should_not contain("lib/diorite/demos/recording.cast")
        paths.should_not contain("lib/lapis/src/lapis.cr")
        paths.should_not contain("_dev/huge_audio.aup3")
        paths.should_not contain("docs/search-index.js")
        paths.should_not contain("raw_wip/unimported.psd")
      end
    end

    it "falls back to the next available TCP port when allow_fallback is true" do
      occupier = TCPServer.new("127.0.0.1", 0)
      busy_port = occupier.local_address.port
      server = HTTP::Server.new { |ctx| ctx.response.print("ok") }
      begin
        expect_raises(Socket::BindError) do
          Lapis::Commands::WebServer.bind_with_fallback(server, "127.0.0.1", busy_port, allow_fallback: false)
        end

        bound = Lapis::Commands::WebServer.bind_with_fallback(server, "127.0.0.1", busy_port, allow_fallback: true)
        bound.port.should be > busy_port
      ensure
        server.close rescue nil
        occupier.close rescue nil
      end
    end
  end
end
