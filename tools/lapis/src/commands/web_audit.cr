require "../core/env"
require "../core/logger"
require "../core/process_runner"
require "../core/crystal_toolchain"
require "../core/tool_checker"
require "http/server"
require "socket"
require "file_utils"

module Lapis
  module Commands
    module WebToolchain
      record ToolchainInfo,
        crystal_bin : String?,
        crystal_stdlib_path : String?,
        llvm_dll_dir : String?,
        empp_bin : String?,
        emcc_bin : String?,
        wasm_opt_bin : String?,
        node_bin : String?,
        python_bin : String?,
        emsdk_env_path : String,
        nothreads_deps_dir : Path?,
        threads_deps_dir : Path?,
        embedded_compiler_lib : String? = nil

      def self.portable_binaryen_dir : Path
        cache_base = Core::Env.windows? ? Path.new(ENV["LOCALAPPDATA"]? || Path.home.join("AppData/Local").to_s) : Path.home.join(".cache")
        cache_base.join("lapis", "binaryen")
      end

      def self.portable_wasm_opt_path : Path
        portable_binaryen_dir.join("bin", "wasm-opt#{Core::Env.exe_ext}")
      end

      def self.resolve(project_dir : Path = Core::Env::ROOT_DIR) : ToolchainInfo
        root = Core::Env::ROOT_DIR
        exe_ext = Core::Env.exe_ext
        sep = Core::Env.path_sep

        # 1. Resolve WASM-capable Crystal compiler (LLVM >= 24 + WebAssembly target)
        crystal_candidates = [] of String
        if (env_bin = ENV["CRYSTAL_WASM_BIN"]?) && !env_bin.empty?
          crystal_candidates << env_bin
        end
        cache_base = Core::Env.windows? ? Path.new(ENV["LOCALAPPDATA"]? || Path.home.join("AppData/Local").to_s) : Path.home.join(".cache")
        crystal_candidates << cache_base.join("lapis", "crystal-wasm", "crystal#{exe_ext}").to_s
        crystal_candidates << root.parent.join("crystal", ".build", "crystal#{exe_ext}").to_s
        crystal_candidates << project_dir.parent.join("crystal", ".build", "crystal#{exe_ext}").to_s
        if Core::Env.windows?
          crystal_candidates << "C:/Users/sol.vin/GitHub/crystal/.build/crystal.exe"
          crystal_candidates << "C:/SolVinCache/tools/crystal-wasm/crystal.exe"
        end
        if path_cr = Process.find_executable("crystal")
          crystal_candidates << path_cr
        end

        llvm_dll_dir : String? = nil
        if Core::Env.windows?
          ["C:/SolVinCache/tools/llvm-24-wasm/dlls", ENV["LAPIS_LLVM24_DLL_DIR"]?].compact.each do |d|
            if !d.empty? && Dir.exists?(d)
              llvm_dll_dir = Path.new(d).expand.to_s
              break
            end
          end
        end

        resolved_crystal : String? = nil
        resolved_stdlib : String? = nil
        probe_env = Hash(String, String).new
        if ldir = llvm_dll_dir
          probe_env["PATH"] = "#{ldir}#{sep}#{ENV["PATH"]? || ""}"
        end

        active_prov = Core::CrystalToolchain.active_config
        crystal_candidates.uniq.each do |cand|
          next unless File.exists?(cand)
          ver_res = Core::ProcessRunner.capture(cand, ["--version"], env: probe_env)
          next unless ver_res[:status].success?
          out = ver_res[:output]
          c_path = Path.new(cand).expand
          repo_dir = c_path.parent.basename == ".build" ? c_path.parent.parent : c_path.parent
          cap_rep = Core::CrystalToolchain.probe_capabilities(nil, repo_dir, probe_env)
          if out =~ /LLVM:\s*(\d+)/
            llvm_major = $1.to_i? || 0
            next if llvm_major < active_prov.llvm_major && !cap_rep.wasm_ready?
          end
          resolved_crystal = c_path.to_s
          if (env_std = ENV["CRYSTAL_WASM_PATH"]?) && !env_std.empty?
            resolved_stdlib = env_std
          else
            c_path = Path.new(resolved_crystal.not_nil!)
            repo_dir = c_path.parent.basename == ".build" ? c_path.parent.parent : c_path.parent
            if Dir.exists?(repo_dir.join("src"))
              parts = [repo_dir.join("src").to_s]
              parts << repo_dir.join("lib").to_s if Dir.exists?(repo_dir.join("lib"))
              resolved_stdlib = parts.join(sep)
            end
          end
          break
        end

        # 2. Resolve Emscripten SDK (em++, emcc, wasm-opt, node)
        emsdk_roots = [] of Path
        if (em_env = ENV["EMSDK"]?) && !em_env.empty? && Dir.exists?(em_env)
          emsdk_roots << Path.new(em_env).expand
        end
        if Core::Env.windows? && Dir.exists?("C:/SolVinCache/tools/emsdk")
          emsdk_roots << Path.new("C:/SolVinCache/tools/emsdk")
        end
        emsdk_roots << cache_base.join("lapis", "emsdk")
        emsdk_roots << Path.home.join("emsdk")

        empp_bin : String? = nil
        emcc_bin : String? = nil
        wasm_opt_bin : String? = nil
        node_bin : String? = nil
        python_bin : String? = nil
        extra_paths = [] of String
        extra_paths << llvm_dll_dir.not_nil! if llvm_dll_dir

        emsdk_roots.each do |eroot|
          next unless Dir.exists?(eroot)
          em_dir = eroot.join("upstream", "emscripten")
          bin_dir = eroot.join("upstream", "bin")
          next unless Dir.exists?(em_dir)

          cand_empp = Core::Env.windows? ? [em_dir.join("em++.exe"), em_dir.join("em++.bat")] : [em_dir.join("em++")]
          cand_emcc = Core::Env.windows? ? [em_dir.join("emcc.exe"), em_dir.join("emcc.bat")] : [em_dir.join("emcc")]
          if found_pp = cand_empp.find { |p| File.exists?(p) }
            empp_bin = found_pp.to_s
          end
          if found_cc = cand_emcc.find { |p| File.exists?(p) }
            emcc_bin = found_cc.to_s
          end
          cand_wopt = bin_dir.join("wasm-opt#{exe_ext}")
          wasm_opt_bin = cand_wopt.to_s if File.exists?(cand_wopt)

          extra_paths << em_dir.to_s
          extra_paths << bin_dir.to_s if Dir.exists?(bin_dir)

          node_glob = Dir.glob(eroot.join("node").to_s.gsub('\\', '/') + "/**/node#{exe_ext}")
          if nf = node_glob.first?
            node_bin = Path.new(nf).expand.to_s
            extra_paths << Path.new(nf).parent.expand.to_s
          end
          py_glob = Dir.glob(eroot.join("python").to_s.gsub('\\', '/') + "/**/python#{exe_ext}") +
                    Dir.glob(eroot.join("python").to_s.gsub('\\', '/') + "/**/python3")
          if pf = py_glob.first?
            python_bin = Path.new(pf).expand.to_s
            extra_paths << Path.new(pf).parent.expand.to_s
          end
          break if empp_bin
        end

        empp_bin ||= Process.find_executable("em++")
        emcc_bin ||= Process.find_executable("emcc")
        wasm_opt_bin ||= Process.find_executable("wasm-opt")
        if wasm_opt_bin.nil?
          portable_wopt = portable_wasm_opt_path
          if File.exists?(portable_wopt)
            wasm_opt_bin = portable_wopt.expand.to_s
            extra_paths << portable_wopt.parent.expand.to_s
          end
        end
        node_bin ||= Process.find_executable("node")

        emb_lib = if ENV["LAPIS_DISABLE_EMBEDDED_COMPILER"]? == "1"
                    nil
                  else
                    Core::ToolChecker.find_embedded_compiler(project_dir)
                  end

        # 3. Resolve static libgc.a, libpcre2-8.a & crystal_bridge.o directories
        dep_roots = [
          project_dir.join("addons/crystal_integration/rsrc/web"),
          project_dir.join("lib/lapis/rsrc/web"),
          project_dir.join("rsrc/web"),
          root.join("addons/crystal_integration/rsrc/web"),
          root.join("rsrc/web"),
          cache_base.join("lapis", "wasm-deps"),
        ]
        if (env_deps = ENV["LAPIS_WASM_DEPS_DIR"]?) && !env_deps.empty?
          dep_roots.unshift(Path.new(env_deps).expand)
        end
        if (global_lp = Core::Env.global_libgodot_path)
          dep_roots << global_lp.join("rsrc/web")
        end
        if Core::Env.windows? && Dir.exists?("C:/SolVinCache/tools/wasm-deps")
          dep_roots << Path.new("C:/SolVinCache/tools/wasm-deps")
        end

        nt_dir : Path? = nil
        nt_fallback : Path? = nil
        mt_dir : Path? = nil
        mt_fallback : Path? = nil
        dep_roots.each do |dr|
          cand_nt = dr.join("nothreads")
          if File.exists?(cand_nt.join("libgc.a")) && File.exists?(cand_nt.join("libpcre2-8.a"))
            nt_fallback ||= cand_nt.expand
            if nt_dir.nil? && File.exists?(cand_nt.join("crystal_bridge.o"))
              nt_dir = cand_nt.expand
            end
          end
          cand_mt = dr.join("threads")
          if File.exists?(cand_mt.join("libpcre2-8.a"))
            mt_fallback ||= cand_mt.expand
            if mt_dir.nil? && File.exists?(cand_mt.join("crystal_bridge.o"))
              mt_dir = cand_mt.expand
            end
          end
        end
        nt_dir ||= nt_fallback
        mt_dir ||= mt_fallback

        ToolchainInfo.new(
          crystal_bin: resolved_crystal,
          crystal_stdlib_path: resolved_stdlib,
          llvm_dll_dir: llvm_dll_dir,
          empp_bin: empp_bin,
          emcc_bin: emcc_bin,
          wasm_opt_bin: wasm_opt_bin,
          node_bin: node_bin,
          python_bin: python_bin,
          emsdk_env_path: (extra_paths + [ENV["PATH"]? || ""]).reject(&.empty?).join(sep),
          nothreads_deps_dir: nt_dir,
          threads_deps_dir: mt_dir,
          embedded_compiler_lib: emb_lib,
        )
      end
    end

    module WebAudit
      record Finding, file : String, line : Int32, severity : Symbol, pattern : String, hint : String

      RULES = [
        {regex: /^\s*@\[Link\(([^)]+)\)\]/, severity: :error, label: "Native @[Link] FFI library", hint: "Gate desktop native libraries behind `{% unless flag?(:wasm) || flag?(:web) %}` or link a WASM `.a` archive."},
        {regex: /^\s*require\s+"emerald(?:"|\/)/, severity: :error, label: "Desktop LibVLC (`emerald`) import", hint: "Wrap `require \"emerald\"` in `{% unless flag?(:wasm) || flag?(:web) %}` and use Godot `VideoStreamTheora` / `AudioStreamOggVorbis` on Web."},
        {regex: /^\s*require\s+"cradare2(?:"|\/)/, severity: :error, label: "Native radare2 (`cradare2`) import", hint: "Wrap debugger imports in `{% unless flag?(:wasm) || flag?(:web) %}`."},
        {regex: /^\s*require\s+"(?:socket|http\/client|http\/server|openssl)(?:"|\/)/, severity: :warn, label: "POSIX socket / OpenSSL stdlib import", hint: "Browsers forbid raw TCP/UDP sockets; use Godot `HTTPRequest`, `WebSocketPeer`, or `WebRTCPeerConnection` on Web."},
        {regex: /\b(?:TCPSocket|UDPSocket|TCPServer|UNIXSocket|UNIXServer|HTTP::Client)\.(?:new|open|get|post|put|delete|exec)\b/, severity: :warn, label: "Direct POSIX socket / HTTP::Client call", hint: "Browsers block raw sockets and synchronous HTTP; use Godot `HTTPRequest`, `WebSocketPeer`, or `WebRTCPeerConnection` on Web."},
        {regex: /\bProcess\.(?:run|new|fork|exec)\b/, severity: :warn, label: "OS subprocess spawn (`Process.*`)", hint: "Browsers cannot spawn OS child processes; guard behind `unless Lapis.web?`."},
        {regex: /\bcreate_local_rendering_device\b|\b<\s*(?:Godot::)?CompositorEffect\b/, severity: :warn, label: "RenderingDevice / CompositorEffect usage on Web", hint: "Godot Web exports run on WebGL 2.0 (`gl_compatibility`) where `RenderingDevice` is unavailable; provide a `ScreenQuad` or spatial shader fallback when `Lapis.web?`."},
      ]

      def self.audit_project(project_dir : Path) : Array(Finding)
        findings = [] of Finding
        scan_roots = [project_dir.join("src")]
        addons_dir = project_dir.join("addons")
        if Dir.exists?(addons_dir)
          Dir.each_child(addons_dir) do |child|
            next if child == "crystal_integration"
            addon_src = addons_dir.join(child, "src")
            scan_roots << addon_src if Dir.exists?(addon_src)
          end
        end

        wasm_flag_re = /\bflag\?\(:(?:wasm|web|emscripten|wasm_side_module)\)/
        desktop_os_flag_re = /\bflag\?\(:(?:windows|win32|darwin|macos|linux|bsd|android|ios)\)/
        eval_macro_cond = ->(kw : String, cond : String) : Tuple(Bool, Bool) do
          if cond.matches?(wasm_flag_re)
            negated = cond.includes?("!flag?")
            active_on_web = (kw == "if" || kw == "elsif") ? !negated : negated
            {true, active_on_web}
          elsif cond.matches?(desktop_os_flag_re)
            negated = cond.includes?("!flag?")
            # Desktop OS flags (:windows, :darwin, :linux, etc.) evaluate to false on wasm32-emscripten
            active_on_web = (kw == "if" || kw == "elsif") ? negated : !negated
            {true, active_on_web}
          else
            {false, true}
          end
        end

        is_engine_repo = Core::Env.is_libgodot_repo?(project_dir)
        scan_roots.each do |sroot|
          next unless Dir.exists?(sroot)
          Dir.glob(sroot.to_s.gsub('\\', '/') + "/**/*.cr").sort.each do |file_str|
            rel = Path.new(file_str).relative_to(project_dir).to_s.gsub('\\', '/') rescue file_str
            if is_engine_repo
              next if rel.starts_with?("src/libgodot/debugger/") ||
                      rel.starts_with?("src/libgodot/editor/") ||
                      rel.starts_with?("src/editor/") ||
                      rel == "src/libgodot/c_api.cr" ||
                      rel == "src/libgodot/instance.cr" ||
                      rel == "src/libgodot/crash_handler.cr"
            end
            lines = File.read_lines(file_str) rescue next
            macro_stack = [] of Tuple(Bool, Bool)
            lines.each_with_index do |line, idx|
              stripped = line.strip
              next if stripped.starts_with?("#")

              if stripped.starts_with?("{%")
                if m = stripped.match(/^\{\%-?\s*(if|unless)\b(.*?)\%\}/)
                  macro_stack << eval_macro_cond.call(m[1], m[2])
                elsif m = stripped.match(/^\{\%-?\s*(elsif)\b(.*?)\%\}/)
                  macro_stack.pop unless macro_stack.empty?
                  macro_stack << eval_macro_cond.call("elsif", m[2])
                elsif stripped.matches?(/^\{\%-?\s*else\b/)
                  if !macro_stack.empty?
                    is_wc, act = macro_stack.pop
                    macro_stack << (is_wc ? {true, !act} : {false, true})
                  end
                elsif stripped.matches?(/^\{\%-?\s*(?:for|begin)\b/)
                  macro_stack << {false, true}
                elsif stripped.matches?(/^\{\%-?\s*end\b/)
                  macro_stack.pop unless macro_stack.empty?
                end
              end

              next unless macro_stack.all?(&.[1])
              next if stripped.includes?("wasm_import_module")

              RULES.each do |rule|
                if line =~ rule[:regex]
                  findings << Finding.new(rel, idx + 1, rule[:severity], rule[:label], rule[:hint])
                end
              end
            end
          end
        end

        findings
      end

      def self.run_cli(project_dir : Path, json_mode : Bool = false) : Int32
        unless Dir.exists?(project_dir)
          Core::Logger.error("Project directory not found: #{project_dir}")
          return 1
        end

        findings = audit_project(project_dir)
        errors = findings.count { |f| f.severity == :error }
        warns = findings.count { |f| f.severity == :warn }

        if json_mode
          puts({
            "project"  => project_dir.to_s,
            "errors"   => errors,
            "warnings" => warns,
            "findings" => findings.map { |f|
              {
                "file"     => f.file,
                "line"     => f.line,
                "severity" => f.severity.to_s,
                "pattern"  => f.pattern,
                "hint"     => f.hint,
              }
            },
          }.to_pretty_json)
          return errors > 0 ? 1 : 0
        end

        Core::Logger.step("WebCheck", "Auditing #{project_dir.basename} for WebAssembly / HTML5 compatibility...")
        if findings.empty?
          Core::Logger.success("Web compatibility check PASSED: 0 unguarded native/OS dependencies found.")
          return 0
        end

        findings.each do |f|
          badge = f.severity == :error ? "\e[1;31m[ERROR]\e[0m" : "\e[1;33m[WARN ]\e[0m"
          puts "  #{badge} #{f.file}:#{f.line} — #{f.pattern}"
          puts "          \e[38;5;244mHint: #{f.hint}\e[0m"
        end
        puts

        if errors > 0
          Core::Logger.error("Web check found #{errors} blocking error(s) and #{warns} warning(s).")
          1
        else
          Core::Logger.success("Web check passed with #{warns} advisory warning(s) (0 blocking errors).")
          0
        end
      end
    end

    module WebServer
      MIME_TYPES = {
        ".html"  => "text/html; charset=utf-8",
        ".js"    => "application/javascript; charset=utf-8",
        ".mjs"   => "application/javascript; charset=utf-8",
        ".wasm"  => "application/wasm",
        ".pck"   => "application/octet-stream",
        ".zip"   => "application/zip",
        ".woff2" => "font/woff2",
        ".json"  => "application/json; charset=utf-8",
        ".png"   => "image/png",
        ".svg"   => "image/svg+xml",
        ".ico"   => "image/x-icon",
        ".css"   => "text/css; charset=utf-8",
        ".ogg"   => "audio/ogg",
        ".mp3"   => "audio/mpeg",
        ".wav"   => "audio/wav",
      }

      record CompanionFileEntry,
        path : String,
        size : Int64,
        mtime : Int64

      ROOT_SKIPPED_COMPANION_DIRS = Set{
        ".git", ".github", ".githooks", ".crystal_cache",
        "bin", "dist", "log", "_dev", "docs", "docs_src", "benchmarks", "spec",
      }

      ESSENTIAL_GODOT_METADATA_FILES = [
        ".godot/extension_list.cfg",
        ".godot/global_script_class_cache.cfg",
        ".godot/uid_cache.bin",
      ]

      SKIPPED_SHARD_SUBDIRS = Set{
        "spec", "benchmarks", "demos", "docs", "examples", "test",
      }

      ALLOWED_SHARD_FILE_EXTS = Set{
        ".cr", ".c", ".h", ".yml", ".yaml",
      }

      SKIPPED_BINARY_EXTS = Set{
        ".dll", ".so", ".dylib", ".pdb", ".exe", ".apk", ".aab",
        ".o", ".a", ".bc", ".lib", ".exp", ".ilk",
      }

      def self.detect_lan_ip : String?
        sock = UDPSocket.new(Socket::Family::INET)
        sock.connect("8.8.8.8", 80)
        ip = sock.local_address.address
        sock.close
        ip
      rescue
        nil
      end

      def self.open_browser_url(url : String) : Bool
        return false if url.empty?
        {% if flag?(:windows) %}
          Process.new("cmd.exe", ["/c", "start", "", url],
            input: Process::Redirect::Close,
            output: Process::Redirect::Close,
            error: Process::Redirect::Close
          )
        {% elsif flag?(:darwin) %}
          Process.new("open", [url],
            input: Process::Redirect::Close,
            output: Process::Redirect::Close,
            error: Process::Redirect::Close
          )
        {% else %}
          opener = Process.find_executable("xdg-open") || Process.find_executable("sensible-browser")
          return false unless opener
          Process.new(opener, [url],
            input: Process::Redirect::Close,
            output: Process::Redirect::Close,
            error: Process::Redirect::Close
          )
        {% end %}
        true
      rescue ex
        Core::Logger.debug("Notice: Could not auto-open browser for #{url}: #{ex.message}")
        false
      end

      def self.bind_with_fallback(
        server : HTTP::Server,
        host : String,
        port : Int32,
        allow_fallback : Bool = true,
      ) : Socket::IPAddress
        max_attempts = (allow_fallback && port > 0) ? 10 : 1
        attempt = 0
        while true
          cand_port = port + attempt
          begin
            addr = server.bind_tcp(host, cand_port)
            if attempt > 0
              Core::Logger.info("Port #{port} was busy; bound HTTP server to port #{addr.port} instead.")
            end
            return addr
          rescue ex : Socket::BindError
            attempt += 1
            raise ex if attempt >= max_attempts
          end
        end
      end

      def self.serve(
        web_dir : Path,
        host : String = "0.0.0.0",
        port : Int32 = 8090,
        coop_coep : Bool = false,
        open_browser : Bool = false,
        allow_port_fallback : Bool = true,
      ) : Int32
        unless Dir.exists?(web_dir) && File.exists?(web_dir.join("index.html"))
          Core::Logger.error("Web export bundle not found at #{web_dir}/index.html. Run 'lapis package web' first.")
          return 1
        end

        base_expanded = web_dir.expand.to_s.gsub('\\', '/').rstrip('/')
        server = HTTP::Server.new do |ctx|
          req_path = URI.decode(ctx.request.path)
          req_path = "/index.html" if req_path == "/" || req_path.empty?
          rel = req_path.lstrip('/')
          full = Path.new(base_expanded, rel).expand.to_s.gsub('\\', '/')

          ctx.response.headers["Cache-Control"] = "no-store, no-cache, must-revalidate"
          ctx.response.headers["Access-Control-Allow-Origin"] = "*"
          if coop_coep
            ctx.response.headers["Cross-Origin-Opener-Policy"] = "same-origin"
            ctx.response.headers["Cross-Origin-Embedder-Policy"] = "require-corp"
          end

          if !(full == base_expanded || full.starts_with?(base_expanded + "/")) || !File.file?(full)
            ctx.response.headers["Cache-Control"] = "no-store, no-cache, must-revalidate"
            ctx.response.status = HTTP::Status::NOT_FOUND
            ctx.response.content_type = "text/plain; charset=utf-8"
            ctx.response.print("404 Not Found: #{req_path}")
          else
            ext = Path.new(full).extension.downcase
            info = File.info(full)
            fsize = info.size
            etag = "W/\"#{fsize}-#{info.modification_time.to_unix}\""
            if [".wasm", ".zip", ".woff2", ".png", ".svg", ".ico"].includes?(ext)
              ctx.response.headers["Cache-Control"] = "public, max-age=0, must-revalidate"
              ctx.response.headers["ETag"] = etag
              if ctx.request.headers["If-None-Match"]? == etag
                ctx.response.status = HTTP::Status::NOT_MODIFIED
                next
              end
            else
              ctx.response.headers["Cache-Control"] = "no-store, no-cache, must-revalidate"
            end
            ctx.response.content_type = MIME_TYPES[ext]? || "application/octet-stream"
            ctx.response.content_length = fsize
            if ctx.request.method != "HEAD"
              File.open(full, "rb") do |io|
                IO.copy(io, ctx.response)
              end
            end
          end
        end

        address = bind_with_fallback(server, host, port, allow_fallback: allow_port_fallback)
        local_url = "http://localhost:#{address.port}/"
        Core::Logger.step("WebServer", "Serving HTML5 / WebAssembly build from #{web_dir}")
        puts "  Local URL : \e[1;36m#{local_url}\e[0m"
        if lan = detect_lan_ip
          puts "  LAN URL   : \e[1;32mhttp://#{lan}:#{address.port}/\e[0m"
        end
        puts "  Isolation : #{coop_coep ? "COOP/COEP enabled (SharedArrayBuffer ready)" : "Standard zero-header mode (nothreads)"}"
        puts "  Press Ctrl+C to stop.\n"
        STDOUT.flush
        open_browser_url(local_url) if open_browser
        server.listen
        0
      end

      def self.collect_companion_project_entries(project_dir : Path) : Array(CompanionFileEntry)
        entries = [] of CompanionFileEntry
        root_norm = project_dir.expand.to_s.gsub('\\', '/').rstrip('/')
        return entries unless Dir.exists?(root_norm)

        ESSENTIAL_GODOT_METADATA_FILES.each do |meta_rel|
          meta_full = "#{root_norm}/#{meta_rel}"
          if (info = File.info?(meta_full)) && info.file?
            entries << CompanionFileEntry.new(
              path: meta_rel,
              size: info.size,
              mtime: info.modification_time.to_unix
            )
          end
        end

        walk = uninitialized Proc(String, String, Bool, Nil)
        walk = ->(abs_dir : String, rel_prefix : String, inside_lib : Bool) : Nil do
          return unless Dir.exists?(abs_dir)
          Dir.each_child(abs_dir) do |entry|
            next if entry == "." || entry == ".."
            if rel_prefix.empty?
              next if entry == ".godot" || ROOT_SKIPPED_COMPANION_DIRS.includes?(entry)
            else
              next if entry == ".git" || entry == ".godot" || entry == ".crystal_cache"
            end

            full_p = "#{abs_dir}/#{entry}"
            rel_p = rel_prefix.empty? ? entry : "#{rel_prefix}/#{entry}"

            # Skip duplicate Lapis/CLI SDK trees anywhere (already bundled in /lapis_sdk inside Worker)
            if rel_p == "lib/lapis" || rel_p == "lib/cradare2" || rel_p == "lib/opal" ||
               rel_p.ends_with?("/lib/lapis") || rel_p.ends_with?("/lib/cradare2") || rel_p.ends_with?("/lib/opal")
              next
            end

            # Skip desktop/android native binaries & bulky embedded archives when seeding Web Editor IDBFS
            if rel_p.starts_with?("addons/crystal_integration/bin/")
              if rel_p != "addons/crystal_integration/bin/web" && !rel_p.starts_with?("addons/crystal_integration/bin/web/")
                next
              end
              if entry == "libplugin.wasm" || entry.starts_with?("lapis_compiler.")
                next
              end
            elsif rel_p == "addons/crystal_integration/rsrc"
              next
            elsif rel_p.matches?(%r{^addons/[^/]+/bin(?:/|$)})
              if !rel_p.matches?(%r{^addons/[^/]+/bin$}) && !rel_p.matches?(%r{^addons/[^/]+/bin/web(?:/|$)})
                next
              end
            end

            info = File.info?(full_p)
            next unless info

            if info.directory?
              in_lib_tree = inside_lib || rel_p == "lib" || rel_p.starts_with?("lib/") || rel_p.matches?(%r{^addons/[^/]+/lib(?:/|$)})
              if in_lib_tree && SKIPPED_SHARD_SUBDIRS.includes?(entry)
                next
              end
              # Honor .gdignore on non-addon, non-shard directories (e.g. custom scratch/raw-asset folders)
              if !in_lib_tree && rel_p != "addons" && !rel_p.starts_with?("addons/") && File.exists?("#{full_p}/.gdignore")
                next
              end
              walk.call(full_p, rel_p, in_lib_tree)
            elsif info.file?
              ext = Path.new(entry).extension.downcase
              next if SKIPPED_BINARY_EXTS.includes?(ext)
              if inside_lib && !ALLOWED_SHARD_FILE_EXTS.includes?(ext)
                next
              end
              # Skip non-wasm files directly inside addons/<slug>/bin/
              if rel_p.matches?(%r{^addons/[^/]+/bin/[^/]+$}) && ext != ".wasm"
                next
              end
              entries << CompanionFileEntry.new(
                path: rel_p,
                size: info.size,
                mtime: info.modification_time.to_unix
              )
            end
          end
        end

        walk.call(root_norm, "", false)
        entries.sort_by!(&.path)
        entries
      end

      def self.collect_companion_project_files(project_dir : Path) : Array(String)
        collect_companion_project_entries(project_dir).map(&.path)
      end

      def self.serve_web_editor(
        editor_dir : Path,
        project_dir : Path? = nil,
        host : String = "0.0.0.0",
        port : Int32 = 8090,
        quit_after : Int32? = nil,
        open_browser : Bool = false,
        allow_port_fallback : Bool = true,
      ) : Int32
        unless Dir.exists?(editor_dir) && File.exists?(editor_dir.join("godot.editor.html"))
          Core::Logger.error("Godot Crystal Web Editor bundle not found at #{editor_dir}/godot.editor.html.")
          return 1
        end

        base_expanded = editor_dir.expand.to_s.gsub('\\', '/').rstrip('/')
        proj_expanded = project_dir.try { |pd| pd.expand.to_s.gsub('\\', '/').rstrip('/') }
        proj_slug = project_dir.try(&.basename) || "project"

        server = HTTP::Server.new do |ctx|
          req_path = URI.decode(ctx.request.path)
          ctx.response.headers["Access-Control-Allow-Origin"] = "*"
          host_hdr = ctx.request.headers["Host"]?.to_s.downcase
          is_secure_or_loopback = host_hdr.starts_with?("localhost") ||
                                  host_hdr.starts_with?("127.0.0.1") ||
                                  host_hdr.starts_with?("[::1]") ||
                                  ctx.request.headers["X-Forwarded-Proto"]?.to_s.downcase == "https"
          if is_secure_or_loopback
            ctx.response.headers["Cross-Origin-Opener-Policy"] = "same-origin"
            ctx.response.headers["Cross-Origin-Embedder-Policy"] = "require-corp"
          end

          if req_path == "/__lapis/project-manifest" && proj_expanded
            ctx.response.headers["Cache-Control"] = "no-store, no-cache, must-revalidate"
            manifest_entries = collect_companion_project_entries(Path.new(proj_expanded))
            ctx.response.content_type = "application/json; charset=utf-8"
            ctx.response.print({
              "slug"    => proj_slug,
              "files"   => manifest_entries.map(&.path),
              "entries" => manifest_entries.map { |e| {"path" => e.path, "size" => e.size, "mtime" => e.mtime} },
            }.to_json)
            next
          elsif req_path == "/__lapis/project-file" && proj_expanded
            ctx.response.headers["Cache-Control"] = "no-store, no-cache, must-revalidate"
            rel_q = ctx.request.query_params["path"]?.to_s.gsub('\\', '/').lstrip('/')
            cand = Path.new(proj_expanded, rel_q).expand.to_s.gsub('\\', '/')
            if rel_q.empty? || rel_q.includes?("..") || !cand.starts_with?(proj_expanded + "/") || !File.file?(cand)
              ctx.response.status = HTTP::Status::NOT_FOUND
              ctx.response.print("Not found")
            else
              ext = Path.new(cand).extension.downcase
              ctx.response.content_type = MIME_TYPES[ext]? || "application/octet-stream"
              ctx.response.content_length = File.size(cand)
              File.open(cand, "rb") { |io| IO.copy(io, ctx.response) }
            end
            next
          elsif req_path == "/__lapis/sync-file" && ctx.request.method == "POST" && proj_expanded
            rel_q = ctx.request.query_params["path"]?.to_s.gsub('\\', '/').lstrip('/')
            cand = Path.new(proj_expanded, rel_q).expand.to_s.gsub('\\', '/')
            if rel_q.empty? || rel_q.includes?("..") || !cand.starts_with?(proj_expanded + "/")
              ctx.response.status = HTTP::Status::BAD_REQUEST
              ctx.response.print("Invalid path")
            else
              FileUtils.mkdir_p(File.dirname(cand))
              max_sync_bytes = 64_i64 * 1024 * 1024
              if (cl = ctx.request.content_length) && cl > max_sync_bytes
                ctx.response.status = HTTP::Status::PAYLOAD_TOO_LARGE
                ctx.response.print("Payload exceeds 64 MB sync limit")
                next
              end
              too_large = false
              if body = ctx.request.body
                limited = IO::Sized.new(body, max_sync_bytes + 1)
                written = 0_i64
                File.open(cand, "wb") do |out_f|
                  written = IO.copy(limited, out_f)
                end
                if written > max_sync_bytes
                  File.delete(cand) rescue nil
                  too_large = true
                end
              end
              if too_large
                ctx.response.status = HTTP::Status::PAYLOAD_TOO_LARGE
                ctx.response.print("Payload exceeds 64 MB sync limit")
              else
                ctx.response.content_type = "application/json; charset=utf-8"
                ctx.response.print(%({"ok":true}))
              end
            end
            next
          end

          req_path = "/godot.editor.html" if req_path == "/" || req_path.empty? || req_path == "/index.html"
          rel = req_path.lstrip('/')
          full = Path.new(base_expanded, rel).expand.to_s.gsub('\\', '/')

          if !(full == base_expanded || full.starts_with?(base_expanded + "/")) || !File.file?(full)
            ctx.response.headers["Cache-Control"] = "no-store, no-cache, must-revalidate"
            ctx.response.status = HTTP::Status::NOT_FOUND
            ctx.response.content_type = "text/plain; charset=utf-8"
            ctx.response.print("404 Not Found: #{req_path}")
          else
            ext = Path.new(full).extension.downcase
            info = File.info(full)
            fsize = info.size
            etag = "W/\"#{fsize}-#{info.modification_time.to_unix}\""
            if [".wasm", ".zip", ".woff2", ".png", ".svg", ".ico"].includes?(ext)
              ctx.response.headers["Cache-Control"] = "public, max-age=0, must-revalidate"
              ctx.response.headers["ETag"] = etag
              if ctx.request.headers["If-None-Match"]? == etag
                ctx.response.status = HTTP::Status::NOT_MODIFIED
                next
              end
            else
              ctx.response.headers["Cache-Control"] = "no-store, no-cache, must-revalidate"
            end
            ctx.response.content_type = MIME_TYPES[ext]? || "application/octet-stream"
            ctx.response.content_length = fsize
            if ctx.request.method != "HEAD"
              File.open(full, "rb") { |io| IO.copy(io, ctx.response) }
            end
          end
        end

        address = bind_with_fallback(server, host, port, allow_fallback: allow_port_fallback)
        query_suffix = proj_expanded ? "?project=#{URI.encode_www_form(proj_slug)}" : ""
        local_url = "http://localhost:#{address.port}/#{query_suffix}"
        Core::Logger.step("WebEditor", "Serving Godot Crystal Web Editor from #{editor_dir}")
        puts "  Editor URL : \e[1;36m#{local_url}\e[0m"
        if lan = detect_lan_ip
          puts "  LAN URL    : \e[1;32mhttp://#{lan}:#{address.port}/#{query_suffix}\e[0m"
        end
        if proj_expanded
          puts "  Project    : #{proj_expanded} (auto-seeded & bidirectional sync enabled)"
        end
        puts "  Isolation  : COOP/COEP enabled (SharedArrayBuffer + In-Browser Crystal Compiler Worker ready)"
        puts "  Press Ctrl+C to stop.\n"
        STDOUT.flush

        open_browser_url(local_url) if open_browser

        if qa = quit_after
          spawn do
            sleep qa.seconds
            server.close rescue nil
          end
        end

        server.listen
        0
      end
    end
  end
end
