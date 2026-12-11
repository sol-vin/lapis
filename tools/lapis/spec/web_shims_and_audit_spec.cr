require "./spec_helper"

describe "Lapis Web Browser Shims & WebAudit" do
  describe "Package.inject_web_browser_shims" do
    it "injects PointerLock, WebAudio unlock, and GodotFS IDBFS auto-sync shims idempotently" do
      raw_html = <<-HTML
      <!DOCTYPE html>
      <html>
      <body>
        <canvas id="canvas"></canvas>
        <script src="index.js"></script>
        <script>const engine = new Engine({});</script>
      </body>
      </html>
      HTML

      patched = Lapis::Commands::Package.inject_web_browser_shims(raw_html)
      patched.should contain("__lapisBrowserShimsInstalled")
      patched.should contain("__lapisPointerLockGuarded")
      patched.should contain("wrapAC('AudioContext')")
      patched.should contain("__lapisSyncUserFs")
      patched.should contain("__lapisGodotEngine")
      patched.should contain("visibilitychange")
      patched.should contain("pagehide")

      # Idempotence check: second pass must not duplicate shim tags
      Lapis::Commands::Package.inject_web_browser_shims(patched).should eq(patched)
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

  describe "WebAssembly Side-Module Cross-Compilation & V8 Validation" do
    it "cross-compiles a Crystal GDExtension side-module (.wasm) and validates exports via V8 when toolchain is available" do
      root = LapisSpecHelper.repo_root
      wtc = Lapis::Commands::WebToolchain.resolve(root)
      next unless wtc.crystal_bin && wtc.empp_bin && wtc.wasm_opt_bin && wtc.nothreads_deps_dir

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
              cb = ->(x : Int32) { x + 1 }
              Godot.print("WASM ready: \#{cb.call(41)}")
            end
          end
        CR

        rc = Lapis::Commands::Build.build_web(["-p", proj.to_s, "-r"])
        rc.should eq(0)

        wasm_file = proj.join("addons/crystal_integration/bin/web/game.wasm")
        File.exists?(wasm_file).should be_true
        bytes = File.read(wasm_file).to_slice
        bytes[0, 4].should eq(Bytes[0x00, 0x61, 0x73, 0x6d]) # "\0asm" magic

        if node_bin = wtc.node_bin
          js_check = "const fs=require('fs');const b=fs.readFileSync(process.argv[1]);if(!WebAssembly.validate(b))process.exit(2);const m=new WebAssembly.Module(b);const ex=WebAssembly.Module.exports(m).map(e=>e.name);if(!ex.includes('crystal_library_init')&&!ex.includes('_crystal_library_init'))process.exit(3);"
          v_res = Lapis::Core::ProcessRunner.capture(node_bin, ["-e", js_check, wasm_file.to_s])
          v_res[:status].success?.should be_true
        end
      end
    end
  end
end
