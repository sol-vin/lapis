require "../core/env"
require "../core/logger"
require "../core/baked_file_system"
require "../core/ameba_ext"
require "./deps"
require "./sync"
require "./scaffold"
require "../core/godot_finder"
require "file_utils"
require "option_parser"

module Lapis
  module Commands
    module Init
      def self.print_help
        puts <<-HELP
\e[35m=== Lapis: Project Initialization Tool ===\e[0m

Usage:
  lapis init [options] [path]
  lapis init addon <name> [options]

Subcommands:
  addon <name>          Add a new GDExtension addon to the current Godot project
                        (requires a project.godot file in root)

Options:
  -p, --path=PATH       Target project directory (default: current working directory)
  -n, --name=NAME       Custom project/addon name
  -a, --author=NAME     Author name for addon shard.yml
  -d, --desc=TEXT       Description for addon shard.yml
  --no-git, --skip-git  Do not initialize git repository in new addon directory
  --git                 Force git repository initialization in new addon directory
  -f, --force           Overwrite existing configuration files
  -l, --local           Use local relative path for lapis dependency in shard.yml
  -h, --help            Show this help screen

Examples:
  lapis init
  lapis init -p my_existing_game
  lapis init addon my_inventory
  lapis init addon my_inventory --no-git
  lapis init --force
HELP
      end

      def self.run(args : Array(String)) : Int32
        if args.includes?("-h") || args.includes?("--help")
          print_help
          return 0
        end

        # Handle 'lapis init addon <name> [options]'
        if !args.empty? && args[0] == "addon"
          return run_addon_init(args[1..])
        end

        proj_path : String? = nil
        proj_name : String? = nil
        force = false
        local_dep = false

        parser = OptionParser.new do |opts|
          opts.banner = "Usage: lapis init [options] [path]"
          opts.on("-p PATH", "--path=PATH", "Target directory") { |p| proj_path = p }
          opts.on("-n NAME", "--name=NAME", "Project name") { |n| proj_name = n }
          opts.on("-f", "--force", "Overwrite existing files") { force = true }
          opts.on("-l", "--local", "Use local relative path for lapis shard dependency") { local_dep = true }
          opts.on("-h", "--help", "Show help") { print_help; exit 0 }
          opts.unknown_args do |before, after|
            remaining = before + after
            proj_path ||= remaining.first if !remaining.empty?
          end
        end

        parser.parse(args)

        curr = Path.new(Dir.current).expand
        target_dir = if (pp = proj_path) && !pp.empty?
                       Path.new(pp).expand
                     else
                       curr
                     end

        FileUtils.mkdir_p(target_dir) unless Dir.exists?(target_dir)
        root = Core::Env::ROOT_DIR
        raw_name = (proj_name || target_dir.basename.to_s).to_s
        slug = raw_name.downcase.gsub(/[^a-z0-9_]/, "_")

        Core::Logger.step("Init", "Initializing Lapis Crystal integration in #{target_dir}...")

        # 1. Ensure minimal project.godot if missing (never modify an existing project.godot's boot splash!)
        godot_proj = target_dir.join("project.godot")
        unless File.exists?(godot_proj)
          Core::Logger.info("Creating default project.godot...")
          Scaffold.stage_default_boot_splash_logo(target_dir, root, overwrite: false)
          cfg_content = <<-GODOT
; Engine configuration file.
config_version=5

[application]

config/name="#{proj_name || target_dir.basename}"
config/features=PackedStringArray("4.8")
boot_splash/bg_color=Color(1, 1, 1, 1)
boot_splash/image="res://logo.png"
boot_splash/fullsize=false
GODOT
          File.write(godot_proj, cfg_content)
        end

        # 2. Setup shard.yml
        shard_yml = target_dir.join("shard.yml")
        if !File.exists?(shard_yml) || force
          dep_str = if local_dep
                      rel_root = Path.new(root).relative_to(target_dir).to_s.gsub('\\', '/')
                      rel_root = "./#{rel_root}" unless rel_root.starts_with?(".")
                      "  lapis:\n    path: #{rel_root}"
                    else
                      "  lapis:\n    path: lib/lapis"
                    end

          shard_content = <<-YAML
name: #{slug}
version: 0.1.0
authors:
  - Developer <developer@example.com>
license: MIT

dependencies:
#{dep_str}

targets:
  game:
    main: src/main.cr
YAML
          File.write(shard_yml, shard_content)
          Core::Logger.debug("Created shard.yml")
        end

        # 2b. Setup .ameba.yml for Lapis linter & security LSP
        ameba_yml = target_dir.join(".ameba.yml")
        if !File.exists?(ameba_yml) || force
          File.write(ameba_yml, Core::AmebaExt.default_project_ameba_yml(addon: false))
          Core::Logger.debug("Created .ameba.yml")
        end

        # 3. Setup starter src/main.cr
        src_dir = target_dir.join("src")
        FileUtils.mkdir_p(src_dir) unless Dir.exists?(src_dir)
        main_cr = src_dir.join("main.cr")
        if !File.exists?(main_cr) || force
          main_content = <<-CR
require "libgodot"

# Sample Crystal node registered into Godot ClassDB
node GameController < Node3D do
  @[Export]
  property speed : Float32 = 5.0_f32

  signal game_started

  def _ready : Void
    Godot.print("Crystal GameController initialized at #{name}")
    emit(game_started)
  end

  def _process(delta : Float64) : Void
    # Frame logic here
  end
end
CR
          File.write(main_cr, main_content)
          Core::Logger.debug("Created src/main.cr")
        end

        # 4. Copy crystal_integration addon
        addons_dir = target_dir.join("addons/crystal_integration")
        FileUtils.mkdir_p(addons_dir) unless Dir.exists?(addons_dir)
        src_addon_candidates = [
          root.join("addons/crystal_integration"),
          root.join("share/lapis/addons/crystal_integration"),
          Path.new("/usr/share/lapis/addons/crystal_integration"),
        ]
        if exe_p = Process.executable_path
          ep = Path.new(exe_p)
          src_addon_candidates << ep.parent.parent.join("addons/crystal_integration")
          src_addon_candidates << ep.parent.parent.join("share/lapis/addons/crystal_integration")
        end
        if src_addon = src_addon_candidates.find { |p| Dir.exists?(p) }
          Sync.sync_addon_directory(src_addon, addons_dir)
        else
          # Fallback to baked filesystem assets
          Core::BakedFileSystem.extract_folder("addons/crystal_integration", addons_dir)
        end

        # 5. Ensure .godot/extension_list.cfg
        Sync.ensure_extension_list(target_dir)

        # 6. Ensure .gdignore in bin/ and lib/
        bin_dir = target_dir.join("bin")
        FileUtils.mkdir_p(bin_dir) unless Dir.exists?(bin_dir)
        File.write(bin_dir.join(".gdignore"), "") unless File.exists?(bin_dir.join(".gdignore"))

        lib_dir = target_dir.join("lib")
        FileUtils.mkdir_p(lib_dir) unless Dir.exists?(lib_dir)
        File.write(lib_dir.join(".gdignore"), "") unless File.exists?(lib_dir.join(".gdignore"))

        # 6b. Extract embedded Lapis engine library into lib/lapis and runtime dependencies (lib/cradare2, lib/opal)
        target_lib = target_dir.join("lib/lapis")
        if !Core::BakedFileSystem.engine_libs_present?(target_dir) && Core::BakedFileSystem.files_with_prefix("src").size > 0
          Core::BakedFileSystem.extract_engine_lib(target_lib)
        end

        # 7. Sync runtime dependencies
        Deps.run(["-t", bin_dir.to_s])
        Sync.run(["-t", bin_dir.to_s, "--bins-only"])

        puts
        Core::Logger.success("Lapis integration initialized successfully in #{target_dir.basename}!")
        puts <<-NEXT

\e[36mNext steps:\e[0m
  1. Compile your Crystal game library:
     \e[1mlapis build\e[0m

  2. Open your project in the Godot Editor:
     \e[1mlapis editor\e[0m

  3. Add new Crystal nodes in \e[1msrc/\e[0m and press \e[1mF5\e[0m in Godot to live-reload!
NEXT
        0
      end

      def self.run_addon_init(args : Array(String)) : Int32
        addon_name : String? = nil
        proj_path : String? = nil
        author : String? = nil
        desc : String? = nil
        force = false
        local_dep = false
        no_git = false
        force_git = false

        parser = OptionParser.new do |opts|
          opts.banner = "Usage: lapis init addon <name> [options]"
          opts.on("-p PATH", "--path=PATH", "Target Godot project directory") { |p| proj_path = p }
          opts.on("-n NAME", "--name=NAME", "Addon name") { |n| addon_name = n }
          opts.on("-a NAME", "--author=NAME", "Addon author name") { |a| author = a }
          opts.on("-d TEXT", "--desc=TEXT", "Addon description") { |text| desc = text }
          opts.on("--no-git", "--skip-git", "Do not initialize git repository in new addon directory") { no_git = true }
          opts.on("--git", "Force git repository initialization in new addon directory") { force_git = true }
          opts.on("-f", "--force", "Overwrite existing addon files") { force = true }
          opts.on("-l", "--local", "Use local relative path for lapis shard dependency") { local_dep = true }
          opts.on("-h", "--help", "Show help") { print_help; exit 0 }
        end

        remaining = [] of String
        parser.unknown_args { |r| remaining = r }
        parser.parse(args)

        name = addon_name || remaining.first?
        if name.nil? || name.empty?
          Core::Logger.error("Addon name is required: lapis init addon <name>")
          puts
          print_help
          return 1
        end

        curr = Path.new(Dir.current).expand
        target_dir = if (pp = proj_path) && !pp.empty?
                       Path.new(pp).expand
                     else
                       curr
                     end

        godot_proj = target_dir.join("project.godot")
        unless File.exists?(godot_proj)
          Core::Logger.error("No 'project.godot' found in #{target_dir}.")
          Core::Logger.info("'lapis init addon' can only be run inside an existing Godot project.")
          Core::Logger.info("To create a standalone addon project, run: lapis new addon #{name}")
          return 1
        end

        Scaffold.scaffold_addon(
          name,
          target_dir.join("addons", name.underscore),
          author: author,
          desc: desc,
          no_git: no_git,
          force_git: force_git,
          force: force,
          local_dep: local_dep
        )
      end
    end
  end
end
