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
end
