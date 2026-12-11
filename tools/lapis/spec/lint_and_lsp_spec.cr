require "./spec_helper"
require "../src/commands/lint"
require "../src/commands/lsp"
require "../src/commands/analyze"

private def frame_jsonrpc(payload : String) : String
  "Content-Length: #{payload.bytesize}\r\n\r\n#{payload}"
end

private def read_one_jsonrpc(io : IO) : JSON::Any?
  content_len : Int32? = nil
  loop do
    line = io.gets("\r\n", chomp: true)
    return nil if line.nil?
    break if line.empty?
    if line.downcase.starts_with?("content-length:")
      content_len = line.split(":", 2)[1].strip.to_i
    end
  end
  return nil unless len = content_len
  buf = Bytes.new(len)
  return nil if io.read_fully?(buf).nil?
  JSON.parse(String.new(buf))
end

describe "Lapis Built-in Ameba Linter, Ameba-Security & Ameba-LS" do
  describe "Core::AmebaExt & Lapis::Commands::Lint" do
    it "registers all 30 Ameba-Security rules alongside core Ameba rules" do
      Lapis::Core::AmebaExt.security_rule_count.should be >= 30
      Lapis::Core::AmebaExt.total_rule_count.should be > 130
    end

    it "accepts Lapis Node DSL with : Void virtual callbacks out of the box without .ameba.yml" do
      LapisSpecHelper.with_temp_dir("lint_lapis_dsl_clean") do |dir|
        File.write(dir.join("shard.yml"), "name: test_game\nversion: 0.1.0\n")
        src_dir = dir.join("src")
        FileUtils.mkdir_p(src_dir)
        code_text = [
          "require \"lapis\"",
          "",
          "# Player controller node",
          "node Player < CharacterBody3D do",
          "  @[Export]",
          "  property speed : Float32 = 8.0_f32",
          "",
          "  signal jumped",
          "",
          "  def _ready : Void",
          "    Godot.print(\"ready\")",
          "  end",
          "",
          "  def _process(delta : Float64) : Void",
          "  end",
          "end",
          "",
        ].join("\n")
        File.write(src_dir.join("player.cr"), code_text)

        io = IO::Memory.new
        code = Lapis::Commands::Lint.run(["-p", dir.to_s, "--json", "--ignore-config"], output: io)
        code.should eq(0), "Expected clean lint exit 0, got #{code}:\n#{io}"
        parsed = JSON.parse(io.to_s)
        parsed["summary"]["issues_count"].as_i.should eq(0)
      end
    end

    it "does not flag properly formatted CRLF files with Lint/Formatting while still flagging unformatted CRLF code" do
      LapisSpecHelper.with_temp_dir("lint_crlf_formatting") do |dir|
        File.write(dir.join("shard.yml"), "name: test_crlf\nversion: 0.1.0\n")
        src_dir = dir.join("src")
        FileUtils.mkdir_p(src_dir)
        clean_crlf = "require \"lapis\"\r\n\r\ndef greet(name : String) : String\r\n  \"hello \#{name}\"\r\nend\r\n"
        File.write(src_dir.join("clean.cr"), clean_crlf)

        io = IO::Memory.new
        code = Lapis::Commands::Lint.run(["-p", dir.to_s, "--json", "--ignore-config"], output: io)
        code.should eq(0), "Expected CRLF formatted file to pass, got:\n#{io}"

        File.write(src_dir.join("dirty.cr"), "def bad(a,b=1)\r\n  a+b\r\nend\r\n")
        io_dirty = IO::Memory.new
        code_dirty = Lapis::Commands::Lint.run(["-p", dir.to_s, "--only", "Lint/Formatting", "--json", "--ignore-config"], output: io_dirty)
        code_dirty.should eq(1)
        JSON.parse(io_dirty.to_s)["summary"]["issues_count"].as_i.should eq(1)
      end
    end

    it "detects security vulnerabilities via --security --min-confidence=Low" do
      LapisSpecHelper.with_temp_dir("lint_security_detect") do |dir|
        File.write(dir.join("shard.yml"), "name: test_game\nversion: 0.1.0\n")
        src_dir = dir.join("src")
        FileUtils.mkdir_p(src_dir)
        File.write(
          src_dir.join("net_reader.cr"),
          "module NetReader\n  def self.read_packet(io : IO) : Bytes\n    size = io.gets.to_s.to_i\n    buf = Bytes.new(size)\n    io.read_fully(buf)\n    buf\n  end\nend\n"
        )

        io = IO::Memory.new
        code = Lapis::Commands::Lint.run(
          ["-p", dir.to_s, "--security", "--min-confidence=Low", "--json", "--ignore-config"],
          output: io
        )
        code.should eq(1)
        parsed = JSON.parse(io.to_s)
        parsed["summary"]["issues_count"].as_i.should be >= 1
        rules = parsed["sources"].as_a.flat_map { |s| s["issues"].as_a.map(&.["rule_name"].as_s) }
        rules.should contain("Security/UnboundedWireAllocation")
      end
    end

    it "recognizes ArchiveSecurity.resolve_safe_destination as a trusted zip-extraction sanitizer" do
      LapisSpecHelper.with_temp_dir("lint_archive_sanitizer") do |dir|
        File.write(dir.join("shard.yml"), "name: test_game\nversion: 0.1.0\n")
        src_dir = dir.join("src")
        FileUtils.mkdir_p(src_dir)
        extractor_code = [
          "require \"compress/zip\"",
          "",
          "module Extractor",
          "  def self.unpack(zip_path : String, target_dir : Path) : Bool",
          "    File.open(zip_path, \"rb\") do |f|",
          "      Compress::Zip::Reader.open(f) do |zip|",
          "        zip.each_entry do |entry|",
          "          dest = ArchiveSecurity.resolve_safe_destination(target_dir, entry.filename)",
          "          next unless dest",
          "          File.open(dest.to_s, \"wb\") { |out_io| IO.copy(entry.io, out_io) }",
          "        end",
          "      end",
          "    end",
          "    true",
          "  end",
          "end",
          "",
        ].join("\n")
        File.write(src_dir.join("extractor.cr"), extractor_code)

        io = IO::Memory.new
        code = Lapis::Commands::Lint.run(
          ["-p", dir.to_s, "--only=Security/ArchiveEntryPath", "--min-confidence=Low", "--json", "--ignore-config"],
          output: io
        )
        code.should eq(0), "ArchiveSecurity sanitizer should suppress false positive:\n#{io}"
      end
    end

    it "scaffolds .ameba.yml via lapis lint --init and delegates from lapis analyze --security" do
      LapisSpecHelper.with_temp_dir("lint_init_and_analyze") do |dir|
        File.write(dir.join("project.godot"), "config_version=5\n")
        File.write(dir.join("shard.yml"), "name: clean_game\nversion: 0.1.0\n")
        FileUtils.mkdir_p(dir.join("src"))
        File.write(dir.join("src/main.cr"), "module CleanGame\nend\n")

        Lapis::Commands::Lint.run(["--init", "-p", dir.to_s]).should eq(0)
        File.exists?(dir.join(".ameba.yml")).should be_true
        File.read(dir.join(".ameba.yml")).should contain("Lint/VoidOutsideLib")

        report_file = dir.join("sec_report.json")
        code = Lapis::Commands::Analyze.run(["--security", "-p", dir.to_s, "--json", "-o", report_file.to_s])
        code.should eq(0)
        File.exists?(report_file).should be_true
        JSON.parse(File.read(report_file))["summary"]["issues_count"].as_i.should eq(0)
      end
    end
  end

  describe "Lapis::Commands::Lsp (Ameba-LS + Ameba-Security JSON-RPC)" do
    it "serves initialize, didOpen, publishDiagnostics, and codeAction over stdio" do
      LapisSpecHelper.with_temp_dir("lsp_inproc_rpc") do |dir|
        File.write(dir.join("shard.yml"), "name: lsp_test_game\nversion: 0.1.0\n")
        src_dir = dir.join("src")
        FileUtils.mkdir_p(src_dir)
        sample_file = src_dir.join("player.cr")
        sample_code = [
          "require \"lapis\"",
          "",
          "node Player < CharacterBody2D do",
          "  def _ready : Void",
          "    unused_health = 100",
          "  end",
          "end",
          "",
        ].join("\n")
        File.write(sample_file, sample_code)

        root_uri = "file:///" + dir.to_s.gsub('\\', '/').lstrip('/')
        doc_uri = "file:///" + sample_file.to_s.gsub('\\', '/').lstrip('/')

        proc = Process.new(
          LapisSpecHelper.lapis_bin.to_s,
          args: ["lsp", "--stdio"],
          chdir: dir.to_s,
          input: Process::Redirect::Pipe,
          output: Process::Redirect::Pipe,
          error: Process::Redirect::Pipe
        )

        begin
          init_req = {
            jsonrpc: "2.0",
            id:      1,
            method:  "initialize",
            params:  {
              processId:    Process.pid,
              rootUri:      root_uri,
              capabilities: {} of String => String,
            },
          }.to_json
          proc.input << frame_jsonrpc(init_req)
          proc.input.flush

          init_resp = read_one_jsonrpc(proc.output)
          init_resp.should_not be_nil
          init_resp.not_nil!["result"]["serverInfo"]["name"].as_s.should eq("ameba-ls")

          proc.input << frame_jsonrpc({jsonrpc: "2.0", method: "initialized", params: {} of String => String}.to_json)

          did_open = {
            jsonrpc: "2.0",
            method:  "textDocument/didOpen",
            params:  {
              textDocument: {
                uri:        doc_uri,
                languageId: "crystal",
                version:    1,
                text:       sample_code,
              },
            },
          }.to_json
          proc.input << frame_jsonrpc(did_open)
          proc.input.flush

          diag_ntf : JSON::Any? = nil
          6.times do
            msg = read_one_jsonrpc(proc.output)
            break unless msg
            if msg["method"]?.try(&.as_s?) == "textDocument/publishDiagnostics"
              diag_ntf = msg
              break
            end
          end

          diag_ntf.should_not be_nil
          diags = diag_ntf.not_nil!["params"]["diagnostics"].as_a
          diags.map(&.["code"].as_s).should contain("Lint/UselessAssign")
          diags.map(&.["code"].as_s).should_not contain("Lint/VoidOutsideLib")

          code_action_req = {
            jsonrpc: "2.0",
            id:      2,
            method:  "textDocument/codeAction",
            params:  {
              textDocument: {uri: doc_uri},
              range:        {
                start: {line: 4, character: 4},
                end:   {line: 4, character: 17},
              },
              context: {diagnostics: [] of String},
            },
          }.to_json
          proc.input << frame_jsonrpc(code_action_req)
          proc.input.flush

          ca_resp : JSON::Any? = nil
          6.times do
            msg = read_one_jsonrpc(proc.output)
            break unless msg
            if msg["id"]?.try(&.as_i?) == 2
              ca_resp = msg
              break
            end
          end

          ca_resp.should_not be_nil
          actions = ca_resp.not_nil!["result"].as_a
          actions.any? { |a| a["title"].as_s.includes?("Ignore Lint/UselessAssign") }.should be_true

          proc.input << frame_jsonrpc({jsonrpc: "2.0", id: 3, method: "shutdown", params: nil}.to_json)
          proc.input.flush
          read_one_jsonrpc(proc.output)
          proc.input << frame_jsonrpc({jsonrpc: "2.0", method: "exit", params: nil}.to_json)
          proc.input.flush
          proc.input.close rescue nil
          proc.wait.exit_code.should eq(0)
        ensure
          proc.terminate rescue nil unless proc.terminated?
        end
      end
    end
  end
end
