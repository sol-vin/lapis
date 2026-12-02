require "../core/env"
require "../core/logger"
require "../core/process_runner"
require "../core/crystal_toolchain"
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
        threads_deps_dir : Path?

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
        node_bin ||= Process.find_executable("node")

        # 3. Resolve static libgc.a & libpcre2-8.a directories
        dep_roots = [
          project_dir.join("lib/lapis/rsrc/web"),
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
        mt_dir : Path? = nil
        dep_roots.each do |dr|
          cand_nt = dr.join("nothreads")
          if nt_dir.nil? && File.exists?(cand_nt.join("libgc.a")) && File.exists?(cand_nt.join("libpcre2-8.a"))
            nt_dir = cand_nt.expand
          end
          cand_mt = dr.join("threads")
          if mt_dir.nil? && File.exists?(cand_mt.join("libpcre2-8.a"))
            mt_dir = cand_mt.expand
          end
        end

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
        ".html" => "text/html; charset=utf-8",
        ".js"   => "application/javascript; charset=utf-8",
        ".mjs"  => "application/javascript; charset=utf-8",
        ".wasm" => "application/wasm",
        ".pck"  => "application/octet-stream",
        ".json" => "application/json; charset=utf-8",
        ".png"  => "image/png",
        ".svg"  => "image/svg+xml",
        ".ico"  => "image/x-icon",
        ".css"  => "text/css; charset=utf-8",
        ".ogg"  => "audio/ogg",
        ".mp3"  => "audio/mpeg",
        ".wav"  => "audio/wav",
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

      def self.serve(
        web_dir : Path,
        host : String = "0.0.0.0",
        port : Int32 = 8090,
        coop_coep : Bool = false,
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

          if !full.starts_with?(base_expanded) || !File.file?(full)
            ctx.response.status = HTTP::Status::NOT_FOUND
            ctx.response.content_type = "text/plain; charset=utf-8"
            ctx.response.print("404 Not Found: #{req_path}")
          else
            ext = Path.new(full).extension.downcase
            ctx.response.content_type = MIME_TYPES[ext]? || "application/octet-stream"
            ctx.response.content_length = File.size(full)
            if ctx.request.method != "HEAD"
              File.open(full, "rb") do |io|
                IO.copy(io, ctx.response)
              end
            end
          end
        end

        address = server.bind_tcp(host, port)
        Core::Logger.step("WebServer", "Serving HTML5 / WebAssembly build from #{web_dir}")
        puts "  Local URL : \e[1;36mhttp://localhost:#{address.port}/\e[0m"
        if lan = detect_lan_ip
          puts "  LAN URL   : \e[1;32mhttp://#{lan}:#{address.port}/\e[0m"
        end
        puts "  Isolation : #{coop_coep ? "COOP/COEP enabled (SharedArrayBuffer ready)" : "Standard zero-header mode (nothreads)"}"
        puts "  Press Ctrl+C to stop.\n"
        STDOUT.flush
        server.listen
        0
      end
    end
  end
end
