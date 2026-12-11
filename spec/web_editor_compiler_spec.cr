require "spec"
require "json"
require "file_utils"
require "compress/zip"
require "../tools/lapis/src/core/godot_finder"

describe "Godot Web Editor Integration & In-Browser Crystal Compiler (wasm32)" do
  repo_root = Path.new(__DIR__, "..").expand
  expected_godot_ver = Lapis::Core::GodotFinder.expected_version(repo_root.to_s)

  it "resolves Godot version strictly from godot-version.yml SSOT without hardcoding" do
    expected_godot_ver.should_not be_empty
    ver_yml = File.read(repo_root.join("godot-version.yml"))
    ver_yml.should contain(expected_godot_ver)

    # Ensure Web Editor build scripts & setup download URL derive version dynamically from SSOT
    [
      "scripts/build_godot_web_editor.ps1",
      "scripts/build_godot_web_editor.sh",
      "scripts/patch_godot_web_editor_html.py",
      "scripts/patch_godot_web_editor_source.py",
    ].each do |rel|
      txt = File.read(repo_root.join(rel))
      txt.should_not contain("4.8-rc1")
      txt.should_not contain("4.8-stable")
    end

    setup_txt = File.read(repo_root.join("tools/lapis/src/commands/setup.cr"))
    setup_txt.should contain(%q(zip_name = "godot-crystal-web-editor-#{target_version}.zip"))
    setup_txt.should contain(%q(url = "https://github.com/sol-vin/lapis/releases/download/#{target_version}/#{zip_name}"))
  end

  it "declares distinct web.editor.editor_hint.wasm32 and web.editor.editor_runtime.wasm32 entries in crystal.gdextension" do
    gdext = File.read(repo_root.join("addons/crystal_integration/crystal.gdextension"))
    gdext.should contain(%q(web.editor.editor_hint.wasm32 = "res://addons/crystal_integration/bin/web/libplugin.wasm"))
    gdext.should contain(%q(web.editor.editor_hint.threads.wasm32 = "res://addons/crystal_integration/bin/web/libplugin.wasm"))
    gdext.should contain(%q(web.editor.editor_runtime.wasm32 = "res://addons/crystal_integration/bin/web/game.wasm"))
    gdext.should contain(%q(web.editor.editor_runtime.threads.wasm32 = "res://addons/crystal_integration/bin/web/game.wasm"))
  end

  it "validates libplugin.wasm SIDE_MODULE=2 ABI and godot-crystal-web-editor archive when built" do
    require_web_editor = ENV["LAPIS_REQUIRE_WEB_EDITOR_SPEC"]? == "1"
    plugin_wasm = repo_root.join("addons/crystal_integration/bin/web/libplugin.wasm")
    editor_zip = repo_root.join("dist/godot-crystal-web-editor-#{expected_godot_ver}.zip")

    if !require_web_editor && (!File.exists?(plugin_wasm) || !File.exists?(editor_zip))
      next
    end

    File.exists?(plugin_wasm).should be_true
    File.size(plugin_wasm).should be > 100_000
    plugin_hdr = File.open(plugin_wasm, "rb") { |f| b = Bytes.new(64); n = f.read(b); b[0, n] }
    String.new(plugin_hdr[0, 4]).should eq("\0asm")
    String.new(plugin_hdr).should contain("dylink.0")

    File.exists?(editor_zip).should be_true
    File.size(editor_zip).should be > 10_000_000

    entry_names = [] of String
    editor_wasm_hdr = Bytes.empty
    editor_html = ""
    File.open(editor_zip, "rb") do |f|
      Compress::Zip::Reader.open(f) do |zip|
        zip.each_entry do |entry|
          entry_names << entry.filename
          if entry.filename == "godot.editor.wasm"
            buf = Bytes.new(64)
            n = entry.io.read(buf)
            editor_wasm_hdr = buf[0, n]
          elsif entry.filename == "godot.editor.html"
            editor_html = entry.io.gets_to_end
          end
        end
      end
    end

    entry_names.should contain("godot.editor.wasm")
    entry_names.should contain("godot.editor.side.wasm")
    entry_names.should contain("godot.editor.html")
    entry_names.should contain("godot.editor.iframe.html")
    entry_names.should contain("lapis_web_editor_bridge.js")
    entry_names.should contain("lapis_compiler.worker.js")
    String.new(editor_wasm_hdr).should contain("dylink.0")
    editor_html.should contain("lapis_web_editor_bridge.js")
    editor_html.should contain("__lapisPrepareGameConfig")
    editor_html.should contain("__lapisPrepareEditorConfig")
  end

  it "boots lapis_compiler.wasm in Node V8, compiles Crystal to a SIDE_MODULE=2 .wasm via in-process wasm-ld, reports diagnostics, and cancels cleanly" do
    require_web_editor = ENV["LAPIS_REQUIRE_WEB_EDITOR_SPEC"]? == "1"
    compiler_js = repo_root.join("addons/crystal_integration/bin/web/lapis_compiler.js")
    compiler_wasm = repo_root.join("addons/crystal_integration/bin/web/lapis_compiler.wasm")
    link_kit_zip = repo_root.join("addons/crystal_integration/rsrc/web/web_link_kit.zip")
    sdk_zip = repo_root.join("addons/crystal_integration/rsrc/sdk/lapis_sdk.zip")

    if !require_web_editor && (!File.exists?(compiler_js) || !File.exists?(compiler_wasm))
      next
    end

    File.exists?(compiler_js).should be_true
    File.exists?(compiler_wasm).should be_true
    File.exists?(link_kit_zip).should be_true
    File.exists?(sdk_zip).should be_true

    node_exe = Process.find_executable("node") ||
               Dir.glob("C:/SolVinCache/tools/emsdk/node/**/node.exe").first?
    node_exe.should_not be_nil

    tmp_dir = Path.new(Dir.tempdir, "lapis_web_compiler_spec_#{Time.utc.to_unix_ms}")
    FileUtils.mkdir_p(tmp_dir.join("sdk"))
    FileUtils.mkdir_p(tmp_dir.join("kit"))
    begin
      [{sdk_zip, tmp_dir.join("sdk")}, {link_kit_zip, tmp_dir.join("kit")}].each do |(zip_p, dst_dir)|
        File.open(zip_p, "rb") do |f|
          Compress::Zip::Reader.open(f) do |zip|
            zip.each_entry do |entry|
              next if entry.dir?
              dest = dst_dir.join(entry.filename)
              FileUtils.mkdir_p(dest.parent)
              File.open(dest, "wb") { |out_io| IO.copy(entry.io, out_io) }
            end
          end
        end
      end

      harness_js = tmp_dir.join("run_harness.js")
      File.write(harness_js, <<-JS)
        const fs = require('fs');
        const path = require('path');

        function copyDirToMemFS(FS, hostDir, memDir) {
          try { FS.mkdir(memDir); } catch (_) {}
          for (const entry of fs.readdirSync(hostDir, { withFileTypes: true })) {
            const hPath = path.join(hostDir, entry.name);
            const mPath = memDir + '/' + entry.name;
            if (entry.isDirectory()) {
              copyDirToMemFS(FS, hPath, mPath);
            } else {
              FS.writeFile(mPath, fs.readFileSync(hPath));
            }
          }
        }

        (async () => {
          const compilerJsPath = process.argv[2];
          const sdkDir = process.argv[3];
          const kitDir = process.argv[4];

          let stages = [];
          let diags = [];
          let shouldCancel = false;

          globalThis.self = globalThis;
          globalThis.__lapisWorkerCheckCancel = () => (shouldCancel ? 1 : 0);
          globalThis.__lapisWorkerOnProgress = (idx, tot, name, elapsedMs, heapMb) => {
            stages.push({ idx, tot, name, elapsedMs, heapMb });
          };
          globalThis.__lapisWorkerOnDiag = (diagJson) => {
            diags.push(JSON.parse(diagJson));
          };

          const LapisCompilerModule = require(compilerJsPath);
          const mod = await LapisCompilerModule({
            locateFile: (p) => path.join(path.dirname(compilerJsPath), p),
            print: () => {},
            printErr: (t) => process.stderr.write('[WasmCompiler] ' + t + '\\n'),
          });

          const FS = mod.FS;
          for (const d of ['/cache', '/work', '/work/proj', '/work/proj/src', '/lapis_sdk', '/web_link_kit']) {
            try { FS.mkdir(d); } catch (_) {}
          }
          copyDirToMemFS(FS, sdkDir, '/lapis_sdk');
          copyDirToMemFS(FS, kitDir, '/web_link_kit');

          const initRc = mod.ccall('lapis_compiler_wasm_init', 'number', ['string'], ['/cache']);
          if (initRc !== 0) throw new Error('lapis_compiler_wasm_init failed: ' + initRc);

          // 1. Valid SIDE_MODULE=2 build using Lapis runtime + C++ static bridge + wasm-ld
          FS.writeFile('/work/proj/src/main.cr', Buffer.from(
            'require "lapis"\\n' +
            'node WebSpecSpinner < Node2D do\\n' +
            '  property speed : Float64 = 3.5\\n' +
            'end\\n'
          ));

          const baseReq = {
            entry: '/work/proj/src/main.cr',
            output: '/work/out_game.wasm',
            working_dir: '/work/proj',
            cache_dir: '/cache',
            crystal_paths: ['/work/proj/src', '/lapis_sdk', '/lapis_sdk/lapis/src'],
            target_triple: 'wasm32-unknown-emscripten',
            mattr: '+mutable-globals,+bulk-memory,+sign-ext,+nontrapping-fptoint',
            flags: [
              'web', 'wasm_side_module', 'no_editor', 'no_debugger', 'no_crash_handler',
              'no_testing', 'no_doc', 'without_iconv', 'without_openssl', 'without_zlib',
              'no_thread_safety', 'no_wasm_fibers'
            ],
            release: false,
            debug: false,
            single_module: true,
            wasm_side_module: true,
            web_link_kit_dir: '/web_link_kit/nothreads',
          };

          const rc1 = mod.ccall('lapis_compiler_wasm_build', 'number', ['string'], [JSON.stringify(baseReq)]);
          if (rc1 !== 0) {
            throw new Error('Valid build failed with rc=' + rc1 + ' diags=' + JSON.stringify(diags));
          }
          const wasmBytes = FS.readFile('/work/out_game.wasm');
          if (!WebAssembly.validate(wasmBytes)) {
            throw new Error('V8 WebAssembly.validate rejected compiled out_game.wasm');
          }
          const compiledMod = new WebAssembly.Module(wasmBytes);
          const expNames = WebAssembly.Module.exports(compiledMod).map(e => e.name);
          if (!expNames.includes('crystal_library_init')) {
            throw new Error('Missing crystal_library_init export: ' + expNames.join(','));
          }
          const validStagesCount = stages.length;

          // 2. Syntax error diagnostic test
          stages = [];
          diags = [];
          FS.writeFile('/work/proj/src/broken.cr', Buffer.from('def broken(\\n  1 +\\n'));
          const errReq = Object.assign({}, baseReq, { entry: '/work/proj/src/broken.cr', output: '/work/broken.wasm' });
          const rc2 = mod.ccall('lapis_compiler_wasm_build', 'number', ['string'], [JSON.stringify(errReq)]);
          const errDiags = diags.slice();

          // 3. Cooperative cancellation test (EXIT_CANCELLED = 130)
          stages = [];
          diags = [];
          shouldCancel = true;
          const rc3 = mod.ccall('lapis_compiler_wasm_build', 'number', ['string'], [JSON.stringify(baseReq)]);

          console.log(JSON.stringify({
            ok: true,
            rc1,
            wasmSize: wasmBytes.byteLength,
            exports: expNames,
            stagesCount: validStagesCount,
            rc2,
            errDiagsCount: errDiags.length,
            firstErrSeverity: errDiags[0] ? errDiags[0].severity : '',
            rc3,
          }));
        })().catch((err) => {
          console.error(err);
          process.exit(1);
        });
      JS

      out_io = IO::Memory.new
      err_io = IO::Memory.new
      status = Process.run(
        node_exe.not_nil!,
        [harness_js.to_s, compiler_js.to_s, tmp_dir.join("sdk").to_s, tmp_dir.join("kit").to_s],
        output: out_io,
        error: err_io
      )
      unless status.success?
        STDERR.puts err_io.to_s
      end
      status.success?.should be_true

      last_json_line = out_io.to_s.lines.map(&.strip).reject(&.empty?).last
      res = JSON.parse(last_json_line)
      res["ok"].as_bool.should be_true
      res["rc1"].as_i.should eq(0)
      res["wasmSize"].as_i.should be > 50_000
      res["exports"].as_a.map(&.as_s).should contain("crystal_library_init")
      res["exports"].as_a.map(&.as_s).should contain("crystal_godot_init")
      res["stagesCount"].as_i.should be >= 10
      res["rc2"].as_i.should_not eq(0)
      res["errDiagsCount"].as_i.should be >= 1
      res["firstErrSeverity"].as_s.should eq("error")
      res["rc3"].as_i.should eq(130)
    ensure
      FileUtils.rm_rf(tmp_dir)
    end
  end
end
