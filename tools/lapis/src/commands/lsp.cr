require "option_parser"
require "../version"
require "../core/ameba_ext"

module Lapis
  module Commands
    module Lsp
      def self.print_help(io : IO = STDOUT)
        io.puts <<-HELP
\e[35m=== Lapis: Built-in Ameba & Security Language Server (LSP) ===\e[0m

Usage:
  lapis lsp [--stdio] [options]

Starts the embedded Crystal static-analysis and security Language Server Protocol
(LSP) daemon over JSON-RPC stdio, providing real-time Ameba lint diagnostics,
30 Ameba-Security vulnerability rules, and instant Quick-Fix / Ignore code actions
for Godot Editor, VS Code, Cursor, Zed, and Neovim.

Options:
  --stdio        Communicate over JSON-RPC standard input/output (default)
  -v, --version  Display embedded Ameba-LS, Ameba, and Lapis versions
  -h, --help     Show this help screen

Environment Variables:
  LOG_LEVEL      Server diagnostic verbosity forwarded to client (warn, info, debug)
HELP
      end

      def self.version_banner : String
        "Lapis LSP (ameba-ls v#{Core::AmebaExt::AMEBA_LS_VERSION}, ameba v#{Core::AmebaExt::AMEBA_VERSION}, security rules: #{Core::AmebaExt.security_rule_count}, lapis v#{Lapis::VERSION})"
      end

      def self.run(args : Array(String), input : IO = STDIN, output : IO = STDOUT) : Int32
        show_help = false
        show_ver = false
        invalid_opt : String? = nil

        OptionParser.parse(args.dup) do |parser|
          parser.banner = "Usage: lapis lsp [--stdio] [options]"
          parser.on("--stdio", "Communicate over stdio (default)") { }
          parser.on("-v", "--version", "Show version") { show_ver = true }
          parser.on("-h", "--help", "Show help") { show_help = true }
          parser.invalid_option do |flag|
            invalid_opt = flag
          end
        end

        if bad = invalid_opt
          STDERR.puts "ERROR: #{bad} is not a valid option for 'lapis lsp'."
          print_help(STDERR)
          return 1
        end

        if show_help
          print_help(output)
          return 0
        end

        if show_ver
          output.puts version_banner
          return 0
        end

        serve(input, output)
      end

      def self.serve(input : IO = STDIN, output : IO = STDOUT) : Int32
        {% if Fiber.has_constant?(:ExecutionContext) %}
          Fiber::ExecutionContext
            .default
            .resize(Fiber::ExecutionContext.default_workers_count) rescue nil
        {% end %}

        server = Larimar::Server.new(input, output)
        backend = Larimar::LogBackend.new(
          server,
          formatter: Larimar::LogFormatter,
        )
        ::Log.setup_from_env(backend: backend, default_level: :warn)

        controller = Larimar::ProviderController.new
        controller.register_provider(AmebaLS::Provider.new)

        server.start(controller)
        0
      end
    end
  end
end
