require "option_parser"
require "../core/env"
require "../core/logger"
require "../core/ameba_ext"

module Lapis
  module Commands
    module Lint
      def self.print_help(io : IO = STDOUT)
        io.puts <<-HELP
\e[36m=== Lapis: Static Linter & Security Auditor (Ameba + Ameba-Security) ===\e[0m

Usage:
  lapis lint [options] [file1 file2 ...]
  lapis lint --security [--min-confidence=High|Medium|Low] [paths...]
  lapis lint --fix [paths...]
  lapis lint --init [-p <project_dir>] [--force]

Options:
  --security                 Run only Ameba-Security vulnerability & hardening rules
  --min-confidence=LEVEL     Minimum confidence for Security/* rules: High (default), Medium, Low
  -p, --path=DIR             Project root directory to inspect (default: current directory)
  --fix                      Autocorrect fixable lint & style issues in place
  --init                     Generate a Lapis-tuned .ameba.yml configuration file
  --force                    Overwrite existing .ameba.yml when used with --init
  -c, --config=PATH          Specify an explicit .ameba.yml configuration file
  -f, --format=FORMATTER     Output formatter: progress|todo|flycheck|silent|disabled|json|github-actions
  --json                     Shortcut for --format=json
  --only=RULE1,RULE2,...     Run only the specified rules or groups (e.g. Security,Lint)
  --except=RULE1,RULE2,...   Disable the specified rules or groups
  --all                      Enable all available rules
  --min-severity=SEVERITY    Minimum severity to report: Error|Warning|Convention
  -r, --rules                List all registered Ameba and Security rules
  -d, --describe=RULE        Show detailed documentation and CWE reference for a rule
  -e, --explain=FILE:L:C     Explain an issue at a specific file:line:column location
  --gen-config               Generate a .ameba.yml TODO configuration for existing issues
  --ignore-config            Ignore .ameba.yml and use built-in Lapis defaults
  --no-color                 Disable ANSI terminal colors
  -v, --version              Show embedded Ameba & Ameba-Security versions
  -h, --help                 Show this help screen

Examples:
  lapis lint
  lapis lint src/player.cr --fix
  lapis lint --security
  lapis lint --security --min-confidence=Medium --json
  lapis lint --describe Security/PathTraversal
  lapis lint --init
HELP
      end

      def self.parse_confidence(level : String) : Ameba::Security::Confidence?
        case level.strip.downcase
        when "high"   then Ameba::Security::Confidence::High
        when "medium" then Ameba::Security::Confidence::Medium
        when "low"    then Ameba::Security::Confidence::Low
        else
          nil
        end
      end

      def self.run(args : Array(String), output : IO = STDOUT) : Int32
        if args.includes?("-h") || args.includes?("--help")
          print_help(output)
          return 0
        end

        if args.size == 1 && (args[0] == "-v" || args[0] == "--version")
          output.puts "Ameba v#{Core::AmebaExt::AMEBA_VERSION} (Security rules: #{Core::AmebaExt.security_rule_count}, Total rules: #{Core::AmebaExt.total_rule_count})"
          return 0
        end

        security_only = false
        min_confidence_str : String? = nil
        project_dir : String? = nil
        init_config = false
        force_init = false
        json_shortcut = false
        forwarded = [] of String

        i = 0
        while i < args.size
          arg = args[i]
          case
          when arg == "--security"
            security_only = true
          when arg == "--min-confidence"
            i += 1
            min_confidence_str = args[i]?
          when arg.starts_with?("--min-confidence=")
            min_confidence_str = arg.split("=", 2)[1]?
          when arg == "-p" || arg == "--path"
            i += 1
            project_dir = args[i]?
          when arg.starts_with?("--path=")
            project_dir = arg.split("=", 2)[1]?
          when arg == "--init"
            init_config = true
          when arg == "--force"
            force_init = true
          when arg == "--json"
            json_shortcut = true
          else
            forwarded << arg
          end
          i += 1
        end

        target_root = if pd = project_dir
                        Path.new(pd).expand
                      else
                        Path.new(Dir.current).expand
                      end

        if init_config
          return generate_default_config(target_root, force: force_init, output: output)
        end

        min_conf : Ameba::Security::Confidence? = nil
        if mcs = min_confidence_str
          parsed_conf = parse_confidence(mcs)
          unless parsed_conf
            Core::Logger.error("Invalid --min-confidence '#{mcs}'. Expected: High, Medium, or Low.")
            return 2
          end
          min_conf = parsed_conf
        end

        if json_shortcut && !forwarded.includes?("-f") && !forwarded.includes?("--format") && !forwarded.any?(&.starts_with?("--format="))
          forwarded << "--format" << "json"
        end

        if security_only && !forwarded.includes?("--only") && !forwarded.any?(&.starts_with?("--only="))
          forwarded << "--only" << "Security"
        end

        unless Dir.exists?(target_root)
          Core::Logger.error("Target directory does not exist: #{target_root}")
          return 2
        end

        {% if Fiber.has_constant?(:ExecutionContext) %}
          Fiber::ExecutionContext
            .default
            .resize(Fiber::ExecutionContext.default_workers_count) rescue nil
        {% end %}

        prev_dir = Dir.current
        prev_color = Colorize.enabled?
        begin
          Dir.cd(target_root.to_s) if target_root.to_s != prev_dir
          opts = Ameba::CLI.parse_args(forwarded, output: output)
          Colorize.enabled = opts.colors?

          if (loc = opts.location_to_explain) && opts.autocorrect?
            Core::Logger.error("Invalid usage: Cannot explain an issue and autocorrect at the same time.")
            return 2
          end

          if opts.stdin_filename && opts.autocorrect?
            Core::Logger.error("Invalid usage: Cannot autocorrect from stdin.")
            return 2
          end

          config = build_ameba_config(opts, target_root, min_conf, output)

          if opts.rules?
            Ameba::Presenter::RuleCollectionPresenter.new(output).run(config.rules)
            return 0
          end

          if opts.rule_versions?
            Ameba::Presenter::RuleVersionsPresenter.new(output).run(config.rules)
            return 0
          end

          if describe_name = opts.describe_rule
            unless rule = config.rules.find(&.name.==(describe_name))
              Core::Logger.error("Rule `#{describe_name}` does not exist.")
              return 2
            end
            Ameba::Presenter::RulePresenter.new(output).run(rule)
            return 0
          end

          if !opts.ignore_unmatched_paths? && !opts.stdin_filename
            opts.globs.try &.each do |glob|
              if Ameba::GlobUtils.expand({glob}).empty?
                rel_label = Path[glob].relative_to(Dir.current) rescue glob
                Core::Logger.error("No files found matching `#{rel_label}`")
                return 2
              end
            end
          end

          runner = Ameba.run(config)

          if loc = opts.location_to_explain
            runner.explain(loc, output)
            return 0
          end

          runner.success? ? 0 : 1
        rescue ex
          if ex.class.name.ends_with?("ExitException")
            return 0
          end
          Core::Logger.error("Lint error: #{ex.message}")
          2
        ensure
          Colorize.enabled = prev_color
          Dir.cd(prev_dir) if Dir.current != prev_dir rescue nil
        end
      end

      private def self.generate_default_config(target_root : Path, force : Bool, output : IO = STDOUT) : Int32
        FileUtils.mkdir_p(target_root) unless Dir.exists?(target_root)
        dest = target_root.join(".ameba.yml")
        if File.exists?(dest) && !force
          Core::Logger.info("#{dest} already exists (use --force to overwrite).")
          return 0
        end
        is_addon = !File.exists?(target_root.join("project.godot")) && File.exists?(target_root.join("shard.yml"))
        File.write(dest, Core::AmebaExt.default_project_ameba_yml(addon: is_addon))
        Core::Logger.success("Generated Lapis Ameba configuration at #{dest}")
        0
      end

      private def self.build_ameba_config(
        opts,
        target_root : Path,
        min_conf : Ameba::Security::Confidence?,
        output : IO = STDOUT
      ) : Ameba::Config
        root_for_cfg = opts.root
        config = Ameba::Config.load(
          root: root_for_cfg,
          path: opts.config,
          skip_reading_config: opts.skip_reading_config?,
        )
        config.autocorrect = opts.autocorrect?
        config.stdin_filename = opts.stdin_filename

        if ver = opts.version
          config.version = ver
        end
        if globs = opts.globs
          config.globs = globs
        end
        if excluded = opts.excluded
          config.excluded += excluded
        end
        if sev = opts.severity
          config.severity = sev
        end

        if fmt = opts.formatter
          if fmt.is_a?(String) && fmt.downcase == "text"
            config.formatter = :progress
          else
            config.formatter = fmt
          end
        end
        if !output.same?(STDOUT) && !config.formatter.is_a?(Ameba::Formatter::TODOFormatter) && !config.formatter.is_a?(Ameba::Formatter::DisabledFormatter)
          case config.formatter
          when Ameba::Formatter::JSONFormatter
            config.formatter = Ameba::Formatter::JSONFormatter.new(output)
          when Ameba::Formatter::FlycheckFormatter
            config.formatter = Ameba::Formatter::FlycheckFormatter.new(output)
          when Ameba::Formatter::GitHubActionsFormatter
            config.formatter = Ameba::Formatter::GitHubActionsFormatter.new(output)
          when Ameba::Formatter::DotFormatter
            config.formatter = Ameba::Formatter::DotFormatter.new(output)
          when Ameba::Formatter::BaseFormatter
            config.formatter = Ameba::Formatter::BaseFormatter.new(output)
          end
        end
        config.formatter.config[:without_affected_code] = opts.without_affected_code?

        case
        when only = opts.only
          config.rules.each(&.enabled = false)
          config.update_rules(only, enabled: true)
          config.version = nil
        when opts.all?
          config.rules.each(&.enabled = true)
        end
        if except = opts.except
          config.update_rules(except, enabled: false)
        end

        if mc = min_conf
          config.rules.each do |rule|
            if rule.is_a?(Ameba::Rule::Security::Base)
              rule.min_confidence = mc
            end
          end
        end

        config
      end
    end
  end
end
