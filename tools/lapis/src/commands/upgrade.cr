require "../core/env"
require "../core/logger"
require "../core/process_runner"
require "../core/baked_file_system"
require "../core/godot_finder"
require "../core/workspace_relocator"
require "./sync"
require "./deps"
require "./clean"
require "./build"
require "./shard_manager"
require "file_utils"
require "option_parser"

module Lapis
  module Commands
    module Upgrade
      def self.print_help
        puts <<-HELP
\e[35m=== Lapis: Project & Addon Upgrade Manager ===\e[0m

Usage:
  lapis upgrade [options]

Upgrades an existing Godot + Crystal game project or addon to the latest Lapis version.
Refreshes embedded engine bindings, backfills Android (arm64-v8a & x86_64 + Android Editor)
and WebAssembly (wasm32) GDExtension & export targets, updates Makefiles, and optionally
synchronizes multiplatform CI/Release GitHub Actions workflows.

Options:
  -p, --path=PATH         Target Godot project or addon directory (default: current directory)
  --full                  One-shot upgrade (--keep-remote-shard --pull --shards --clean --build)
  --pull / --no-pull      Normalize CRLF-only diffs and run 'git pull --ff-only' before upgrading
  --shards / --no-shards  Run 'shards update' and purge recursive Windows junctions
  --clean                 Clean stale build artifacts and nested addon lib/lapis before re-syncing
  --build                 Compile all Crystal addons and game library after upgrading
  --targets-only          Only backfill .gdextension, export_presets.cfg, and Makefile Web/Android targets
  --keep-remote-shard     Keep 'github: sol-vin/lapis' (updated to branch: 4.8-stable) in shard.yml
  --workflows             Refresh .github/workflows/{ci,release}.yml with WebAssembly & Android CI jobs
  -f, --force             Force overwrite of existing template/workflow files
  --dry-run               Display upgrade actions without modifying files
  -v, --verbose           Enable verbose logging
  -h, --help              Show this help screen

Examples:
  lapis upgrade
  lapis upgrade --full
  lapis upgrade -p path/to/my_game
  lapis upgrade --keep-remote-shard --workflows
  lapis upgrade --targets-only
HELP
      end

      # Idempotently ensures a `.gdextension` manifest contains Android (arm64-v8a & x86_64,
      # plus `android.editor.*`) and WebAssembly (`wasm32`, single & threads) library entries.
      def self.ensure_gdextension_targets!(gdext_path : Path) : Bool
        return false unless File.exists?(gdext_path)
        content = File.read(gdext_path)
        return false unless content.includes?("[libraries]")

        # Infer `res://addons/<name>/bin` prefix from existing `[libraries]` lines or file path
        bin_prefix = if m = content.match(%r{"(res://[^"]+/bin)/crystal_bridge\.(?:dll|so|dylib)"})
                       m[1]
                     elsif gdext_path.parent.parent.basename == "addons"
                       "res://addons/#{gdext_path.parent.basename}/bin"
                     else
                       stem = gdext_path.stem
                       "res://addons/#{stem}/bin"
                     end
        is_crystal_integration = bin_prefix.ends_with?("/addons/crystal_integration/bin")

        editor_so_name = is_crystal_integration ? "libcrystal_bridge.so" : "libgame.so"
        desired = [
          {"android.editor.arm64", "#{bin_prefix}/android/arm64-v8a/#{editor_so_name}"},
          {"android.editor.x86_64", "#{bin_prefix}/android/x86_64/#{editor_so_name}"},
          {"android.debug.arm64", "#{bin_prefix}/android/arm64-v8a/libgame.so"},
          {"android.release.arm64", "#{bin_prefix}/android/arm64-v8a/libgame.so"},
          {"android.debug.x86_64", "#{bin_prefix}/android/x86_64/libgame.so"},
          {"android.release.x86_64", "#{bin_prefix}/android/x86_64/libgame.so"},
          {"web.debug.wasm32", "#{bin_prefix}/web/game.wasm"},
          {"web.release.wasm32", "#{bin_prefix}/web/game.wasm"},
          {"web.debug.threads.wasm32", "#{bin_prefix}/web/game.wasm"},
          {"web.release.threads.wasm32", "#{bin_prefix}/web/game.wasm"},
        ]

        missing_lines = [] of String
        desired.each do |key, val|
          unless content.matches?(/^\s*#{Regex.escape(key)}\s*=/m)
            missing_lines << "#{key} = \"#{val}\""
          end
        end
        return false if missing_lines.empty?

        # Insert at the end of the `[libraries]` section (before the next `[section]` or EOF)
        lines = content.gsub("\r\n", "\n").split("\n")
        lib_idx = lines.index { |l| l.strip == "[libraries]" }
        return false unless lib_idx

        insert_at = lines.size
        ((lib_idx + 1)...lines.size).each do |idx|
          if lines[idx].strip.starts_with?("[") && lines[idx].strip.ends_with?("]")
            insert_at = idx
            break
          end
        end

        # Trim trailing blank lines right before the next section so insertion looks clean
        while insert_at > lib_idx + 1 && lines[insert_at - 1].strip.empty?
          insert_at -= 1
        end

        new_lines = lines[0...insert_at] + missing_lines + lines[insert_at..]
        updated_content = new_lines.join("\n")
        updated_content += "\n" unless updated_content.ends_with?("\n")
        File.write(gdext_path, updated_content)
        true
      end

      # Idempotently ensures `export_presets.cfg` contains Godot 4.8 `Android` (arm64-v8a + x86_64)
      # and `Web` (`extensions_support=true`) presets without modifying existing presets.
      def self.ensure_export_presets!(target_dir : Path, slug : String? = nil) : Bool
        presets_path = target_dir.join("export_presets.cfg")
        raw_slug = (slug || target_dir.basename).gsub(/[^a-zA-Z0-9_]/, "_").downcase
        pkg_slug = raw_slug.gsub("_", "")
        pkg_slug = "crystalgame" if pkg_slug.empty?

        existing = File.exists?(presets_path) ? File.read(presets_path).gsub("\r\n", "\n") : ""
        has_android = existing.matches?(/^\s*platform="Android"\s*$/m)
        has_web = existing.matches?(/^\s*platform="Web"\s*$/m)
        return false if has_android && has_web && File.exists?(presets_path)

        max_idx = -1
        existing.scan(/^\[preset\.(\d+)\]\s*$/m) do |m|
          idx = m[1].to_i? || -1
          max_idx = idx if idx > max_idx
        end
        next_idx = max_idx + 1

        blocks = [] of String
        unless has_android
          blocks << <<-CFG
[preset.#{next_idx}]

name="Android"
platform="Android"
runnable=true
dedicated_server=false
custom_features=""
export_filter="all_resources"
include_filter="*.gdextension,*.cfg"
exclude_filter=""
export_path="bin/#{raw_slug}.apk"
encryption_include_filters=""
encryption_exclude_filters=""
encrypt_pck=false
encrypt_directory=false

[preset.#{next_idx}.options]

custom_template/debug=""
custom_template/release=""
gradle_build/use_gradle_build=false
architectures/arm64-v8a=true
architectures/armeabi-v7a=false
architectures/x86_64=true
architectures/x86=false
package/unique_name="vin.sol.#{pkg_slug}"
package/name=""
package/signed=true
package/app_category=3
package/retain_data_on_uninstall=false
package/exclude_from_recents=false
package/show_in_android_tv=false
package/show_in_app_library=true
package/show_as_launcher_app=true
version/code=1
version/name="1.0.0"
CFG
          next_idx += 1
        end

        unless has_web
          blocks << <<-CFG
[preset.#{next_idx}]

name="Web"
platform="Web"
runnable=true
dedicated_server=false
custom_features=""
export_filter="all_resources"
include_filter="*.gdextension,*.cfg,*.map,*.pal,*.fgd"
exclude_filter=""
export_path="dist/web/index.html"
encryption_include_filters=""
encryption_exclude_filters=""
encrypt_pck=false
encrypt_directory=false

[preset.#{next_idx}.options]

custom_template/debug=""
custom_template/release=""
variant/extensions_support=true
variant/thread_support=false
vram_texture_compression/for_desktop=true
vram_texture_compression/for_mobile=true
html/export_icon=true
html/custom_html_shell=""
html/head_include=""
html/canvas_resize_policy=2
html/focus_canvas_on_start=true
html/experimental_virtual_keyboard=false
progressive_web_app/enabled=false
CFG
        end

        combined = existing.rstrip
        combined = combined.empty? ? blocks.join("\n\n") + "\n" : combined + "\n\n" + blocks.join("\n\n") + "\n"
        File.write(presets_path, combined)
        true
      end

      # Idempotently ensures an existing `Makefile` exposes `web`/`package-web` and `android`/`package-android` targets.
      def self.ensure_makefile_targets!(makefile_path : Path, is_addon : Bool = false, addon_name : String = "crystal_addon") : Bool
        return false unless File.exists?(makefile_path)
        content = File.read(makefile_path).gsub("\r\n", "\n")
        has_web = content.matches?(/^(?:web|wasm|build-web)(?:\s|:)/m)
        has_android = content.matches?(/^(?:android|build-android)(?:\s|:)/m)
        return false if has_web && has_android

        snippets = [] of String
        unless content.matches?(/^\s*LAPIS\s*\??=/m)
          snippets << "LAPIS ?= lapis$(EXE_EXT)"
        end

        unless has_web
          if is_addon
            snippets << <<-MAKE
.PHONY: web wasm build-web package_web package-web
web wasm build-web:
\t@$(LAPIS) build web -p . $(if $(filter 1,$(RELEASE)),-r,) $(if $(filter 1,$(FORCE)),-F,) $(if $(filter 1,$(THREADS)),--threads,)

package_web package-web: web
\t@$(LAPIS) package addon -p . -n #{addon_name} --platform web $(if $(TARGET_DIR),-t "$(TARGET_DIR)",)
MAKE
          else
            snippets << <<-MAKE
.PHONY: web wasm build-web package_web package-web run_web run-web
web wasm build-web:
\t@$(LAPIS) build web -p . $(if $(filter 1,$(RELEASE)),-r,) $(if $(filter 1,$(FORCE)),-F,) $(if $(filter 1,$(THREADS)),--threads,)

package_web package-web:
\t@$(LAPIS) package web -p . $(if $(NAME),-n "$(NAME)",) $(if $(filter 0,$(RELEASE)),,-r) $(if $(filter 1,$(FORCE)),-f,) $(if $(filter 1,$(THREADS)),--threads,)

run_web run-web:
\t@$(LAPIS) run --web -p . $(if $(PORT),--port $(PORT),)
MAKE
          end
        end

        unless has_android
          if is_addon
            snippets << <<-MAKE
.PHONY: android build-android package_android package-android
android build-android:
\t@$(LAPIS) build android -p . --abi="$(or $(ABI),arm64-v8a,x86_64)" $(if $(filter 0,$(RELEASE)),,-r) $(if $(filter 1,$(FORCE)),-F,)

package_android package-android: android
\t@$(LAPIS) package addon -p . -n #{addon_name} --platform android $(if $(TARGET_DIR),-t "$(TARGET_DIR)",)
MAKE
          else
            snippets << <<-MAKE
.PHONY: android build-android package_android package-android run_android run-android
android build-android:
\t@$(LAPIS) build android -p . --abi="$(or $(ABI),arm64-v8a,x86_64)" $(if $(filter 0,$(RELEASE)),,-r) $(if $(filter 1,$(FORCE)),-F,)

package_android package-android:
\t@$(LAPIS) package android -p . --abi="$(or $(ABI),arm64-v8a,x86_64)" $(if $(NAME),-n "$(NAME)",) $(if $(filter 0,$(RELEASE)),,-r) $(if $(filter 1,$(FORCE)),-f,)

run_android run-android:
\t@$(LAPIS) run --android -p . $(if $(DEVICE),--device "$(DEVICE)",) $(if $(ABI),--abi "$(ABI)",)
MAKE
          end
        end

        updated = content.rstrip + "\n\n# --- Lapis WebAssembly & Android Targets ---\n" + snippets.join("\n\n") + "\n"
        File.write(makefile_path, updated)
        true
      end

      # Syncs canonical WebAssembly + Android CI/Release workflows from `template` or `template-addon`.
      def self.ensure_ci_workflows!(target_dir : Path, is_addon : Bool = false) : Int32
        root = Core::Env::ROOT_DIR
        tpl_prefix = is_addon ? "template-addon/.github/workflows" : "template/.github/workflows"
        wf_dir = target_dir.join(".github/workflows")
        FileUtils.mkdir_p(wf_dir) unless Dir.exists?(wf_dir)
        updated = 0

        ["ci.yml", "release.yml"].each do |wf_name|
          dest = wf_dir.join(wf_name)
          src_disk = root.join(tpl_prefix, wf_name)
          if File.exists?(src_disk)
            FileUtils.cp(src_disk.to_s, dest.to_s)
            updated += 1
          elsif Core::BakedFileSystem.has_file?("#{tpl_prefix}/#{wf_name}")
            Core::BakedFileSystem.extract_file("#{tpl_prefix}/#{wf_name}", dest)
            updated += 1
          end
        end
        updated
      end

      # Scoped migration of ONLY the `lapis` (or legacy `libgodot`) entry under `dependencies:` in `shard.yml`
      # so sibling dependencies (e.g. `diorite`, `crshader`) and `addons:` keep their `branch:`, `tag:`, and `path:` fields intact.
      def self.migrate_shard_lapis_dependency(
        shard_content : String,
        keep_remote_shard : Bool,
        target_branch : String = Core::GodotFinder::EMBEDDED_GODOT_VERSION,
      ) : NamedTuple(content: String, modified: Bool)
        uses_crlf = shard_content.includes?("\r\n")
        had_trailing_newline = shard_content.ends_with?("\n")
        lines = shard_content.gsub("\r\n", "\n").split("\n")
        lines.pop if had_trailing_newline && !lines.empty? && lines.last.empty?

        sec_idx = lines.index { |l| !!(l =~ /^dependencies:\s*(?:#.*)?$/) }
        return {content: shard_content, modified: false} unless sec_idx

        end_idx = lines.size
        ((sec_idx + 1)...lines.size).each do |idx|
          if lines[idx] =~ /^[A-Za-z0-9_-]+:\s*(?:#.*)?$/
            end_idx = idx
            break
          end
        end

        item_start : Int32? = nil
        dep_indent = "  "
        ((sec_idx + 1)...end_idx).each do |idx|
          if m = lines[idx].match(/^([ \t]+)(lapis|libgodot):\s*(?:#.*)?$/)
            item_start = idx
            dep_indent = m[1]
            break
          end
        end
        return {content: shard_content, modified: false} unless start_i = item_start

        item_end = end_idx
        ((start_i + 1)...end_idx).each do |idx|
          line = lines[idx]
          stripped = line.strip
          next if stripped.empty? || stripped.starts_with?("#")
          lead = line[/^[ \t]*/]? || ""
          if lead.size <= dep_indent.size
            item_end = idx
            break
          end
        end

        # Keep trailing blank lines and top-of-next-item comments attached to the following entry/section
        body_end = item_end
        while body_end > start_i + 1
          prev_strip = lines[body_end - 1].strip
          if prev_strip.empty? || prev_strip.starts_with?("#")
            body_end -= 1
          else
            break
          end
        end

        block_lines = lines[start_i...body_end]
        block_str = block_lines.join("\n")
        references_remote_lapis = !!(block_str =~ /sol-vin\/(?:lapis|libgodot)/)
        return {content: shard_content, modified: false} unless references_remote_lapis

        prop_indent = "#{dep_indent}  "
        replacement_lines = if keep_remote_shard
                              new_block = ["#{dep_indent}lapis:"]
                              wrote_branch = false
                              block_lines[1..].each do |bl|
                                if bl =~ /^[ \t]*github:\s*sol-vin\/(?:lapis|libgodot)/
                                  new_block << "#{prop_indent}github: sol-vin/lapis"
                                elsif bl =~ /^[ \t]*(?:branch|tag|version):\s*/
                                  unless wrote_branch
                                    new_block << "#{prop_indent}branch: #{target_branch}"
                                    wrote_branch = true
                                  end
                                else
                                  new_block << bl
                                end
                              end
                              new_block << "#{prop_indent}branch: #{target_branch}" unless wrote_branch
                              new_block
                            else
                              [
                                "#{dep_indent}lapis:",
                                "#{prop_indent}path: lib/lapis",
                              ]
                            end

        return {content: shard_content, modified: false} if replacement_lines == block_lines

        updated_lines = lines[0...start_i] + replacement_lines + lines[body_end..]
        sep = uses_crlf ? "\r\n" : "\n"
        out = updated_lines.join(sep)
        out += sep if had_trailing_newline && !out.ends_with?(sep)
        {content: out, modified: out != shard_content}
      end

      # Safely extracts or upgrades `lib/lapis` (+ `lib/cradare2`, `lib/opal`), unlinking symlinks/reparse points
      # first and preventing accidental downgrades unless `force` is true.
      def self.extract_or_upgrade_engine_lib!(target_dir : Path, force : Bool = false) : Symbol
        lib_root = target_dir.join("lib")
        if Core::WorkspaceRelocator.reparse_point_or_symlink?(lib_root)
          Core::WorkspaceRelocator.unlink_reparse_point!(lib_root)
        end

        lapis_dir = lib_root.join("lapis")
        cradare2_dir = lib_root.join("cradare2")
        opal_dir = lib_root.join("opal")

        was_lapis_link = Core::WorkspaceRelocator.reparse_point_or_symlink?(lapis_dir)
        [lapis_dir, cradare2_dir, opal_dir].each do |d|
          if Core::WorkspaceRelocator.reparse_point_or_symlink?(d)
            Core::WorkspaceRelocator.unlink_reparse_point!(d)
          end
        end

        if !was_lapis_link && !force && File.exists?(lapis_dir.join("shard.yml"))
          disk_shard = File.read(lapis_dir.join("shard.yml")) rescue ""
          if (disk_ver = disk_shard[/^version:\s*["']?([^\s"']+)["']?/m, 1]?) &&
             Core::BakedFileSystem.version_older?(Lapis::VERSION, disk_ver)
            Core::Logger.info("Existing lib/lapis (v#{disk_ver}) is newer than CLI (v#{Lapis::VERSION}); skipping downgrade (use --force to overwrite).")
            return :skipped_newer
          end
        end

        Core::Logger.step("Upgrade", "Extracting Lapis engine library (v#{Lapis::VERSION}) into lib/lapis...")
        Core::BakedFileSystem.extract_engine_lib(lapis_dir, overwrite: true) ? :extracted : :unavailable
      end

      def self.detect_standalone_addon(target_dir : Path) : String?
        addons_dir = target_dir.join("addons")
        return nil unless Dir.exists?(addons_dir)

        # 1. Match shard.yml `name:` or folder basename (`succ-cr` -> `succ_cr`) against `addons/<slug>/*.gdextension`
        candidate_slugs = [target_dir.basename, target_dir.basename.tr("-", "_")]
        shard_p = target_dir.join("shard.yml")
        is_explicit_addon_target = false
        if File.exists?(shard_p)
          shard_txt = File.read(shard_p) rescue ""
          if m = shard_txt.match(/^\s*name:\s*["']?([A-Za-z0-9_-]+)["']?/m)
            candidate_slugs.unshift(m[1].tr("-", "_"))
            candidate_slugs.unshift(m[1])
          end
          is_explicit_addon_target = !!(shard_txt =~ /targets:\s*\r?\n\s*addon:/)
        end
        Dir.glob(target_dir.join("*.gdextension").to_s.gsub('\\', '/')).each do |gf|
          candidate_slugs << Path.new(gf).stem
        end

        candidate_slugs.uniq.each do |slug|
          next if slug == "crystal_integration" || slug.empty?
          sub_dir = addons_dir.join(slug)
          if Dir.exists?(sub_dir) && !Dir.glob(sub_dir.join("*.gdextension").to_s.gsub('\\', '/')).empty?
            return slug
          end
        end

        # 2. Fallback: if no `addons/crystal_integration` (or `targets: addon:` is set), pick first non-integration addon
        return nil if Dir.exists?(addons_dir.join("crystal_integration")) && !is_explicit_addon_target

        Dir.children(addons_dir).sort.each do |sub|
          next if sub == "crystal_integration"
          sub_dir = addons_dir.join(sub)
          next unless Dir.exists?(sub_dir)
          if !Dir.glob(sub_dir.join("*.gdextension").to_s.gsub('\\', '/')).empty?
            return sub
          end
        end
        nil
      end

      # Aligns any nested `addons/<name>/shard.yml` Lapis branch reference to `EMBEDDED_GODOT_VERSION`
      # and removes redundant/stale `addons/<name>/lib/lapis` copies (never touching `addons/crystal_integration`).
      def self.upgrade_nested_addons!(target_dir : Path) : Int32
        addons_root = target_dir.join("addons")
        return 0 unless Dir.exists?(addons_root)

        updated_count = 0
        Dir.children(addons_root).sort.each do |sub_name|
          next if sub_name == "crystal_integration"
          sub_dir = addons_root.join(sub_name)
          next unless Dir.exists?(sub_dir)
          sub_shard = sub_dir.join("shard.yml")
          next unless File.exists?(sub_shard)

          touched = false
          sub_content = File.read(sub_shard) rescue ""
          sub_mig = migrate_shard_lapis_dependency(sub_content, keep_remote_shard: true)
          if sub_mig[:modified]
            File.write(sub_shard, sub_mig[:content])
            Core::Logger.step("Upgrade", "Aligned addons/#{sub_name}/shard.yml sol-vin/lapis branch to #{Core::GodotFinder::EMBEDDED_GODOT_VERSION}")
            touched = true
          end

          nested_lapis = sub_dir.join("lib/lapis")
          if Dir.exists?(nested_lapis) || Core::WorkspaceRelocator.reparse_point_or_symlink?(nested_lapis)
            Commands::Clean.safe_remove_dir_or_link!(nested_lapis)
            Core::Logger.step("Upgrade", "Removed stale nested addons/#{sub_name}/lib/lapis")
            touched = true
          end

          nested_lib = sub_dir.join("lib")
          if Dir.exists?(nested_lib) && !Core::WorkspaceRelocator.reparse_point_or_symlink?(nested_lib)
            Sync.purge_recursive_shard_symlinks(sub_dir)
            rem = (Dir.children(nested_lib) rescue ["_"]).reject { |c| c == ".gdignore" || c == ".shards.info" }
            Commands::Clean.safe_remove_dir_or_link!(nested_lib) if rem.empty?
          end

          nested_lock = sub_dir.join("shard.lock")
          if File.exists?(nested_lock)
            File.delete(nested_lock) rescue nil
            touched = true
          end

          updated_count += 1 if touched
        end

        updated_count
      end

      # Normalizes CRLF/LF-only tracked noise (common on Windows `.import` / `project.godot` files)
      # without clobbering real user edits, then executes `git pull --ff-only` when a remote exists.
      def self.pull_git_cleanly!(target_dir : Path) : Bool
        has_git_meta = Dir.exists?(target_dir.join(".git")) || File.exists?(target_dir.join(".git"))
        unless has_git_meta
          Core::Logger.info("Skipping git pull: '#{target_dir.basename}' is not a git repository.")
          return true
        end

        unless Process.find_executable("git")
          Core::Logger.warn("Cannot run --pull: 'git' executable not found in PATH.")
          return false
        end

        remotes_res = Core::ProcessRunner.capture("git", ["remote"], chdir: target_dir.to_s)
        if !remotes_res[:status].success? || remotes_res[:output].strip.empty?
          Core::Logger.info("Skipping git pull: no git remote configured in '#{target_dir.basename}'.")
          return true
        end

        status_res = Core::ProcessRunner.capture("git", ["status", "--porcelain", "--untracked-files=no"], chdir: target_dir.to_s)
        if status_res[:status].success? && !status_res[:output].strip.empty?
          staged_res = Core::ProcessRunner.capture("git", ["diff", "--cached", "--quiet"], chdir: target_dir.to_s)
          eol_diff_res = Core::ProcessRunner.capture("git", ["diff", "--ignore-space-at-eol", "--quiet"], chdir: target_dir.to_s)
          if staged_res[:status].success? && eol_diff_res[:status].success?
            Core::Logger.step("Git", "Normalizing CRLF/LF line-ending-only changes in #{target_dir.basename}...")
            Core::ProcessRunner.capture("git", ["checkout", "--", "."], chdir: target_dir.to_s)
          else
            Core::Logger.warn("Local uncommitted edits detected in #{target_dir.basename}; skipping 'git checkout -- .' to preserve local work.")
          end
        end

        Core::Logger.step("Git", "Pulling latest upstream changes in #{target_dir.basename} (git pull --ff-only)...")
        pull_res = Core::ProcessRunner.capture("git", ["pull", "--ff-only"], chdir: target_dir.to_s)
        if pull_res[:status].success?
          summary = pull_res[:output].lines.last?.try(&.strip)
          summary = "up to date" if summary.nil? || summary.empty?
          Core::Logger.success("Git pull completed (#{summary}).")
          true
        else
          err_msg = (pull_res[:error] + "\n" + pull_res[:output]).strip
          first_err = err_msg.lines.first?.try(&.strip) || "fast-forward not possible"
          Core::Logger.warn("Git pull --ff-only aborted: #{first_err}. Commit or stash local changes and re-run.")
          false
        end
      end

      def self.run(args : Array(String)) : Int32
        if args.includes?("-h") || args.includes?("--help")
          print_help
          return 0
        end

        proj_path : String? = nil
        force = false
        dry_run = false
        targets_only = false
        keep_remote_shard = false
        sync_workflows = false
        full_mode = false
        pull_opt : Bool? = nil
        shards_opt : Bool? = nil
        run_clean = false
        run_build = false

        OptionParser.parse(args) do |parser|
          parser.banner = "Usage: lapis upgrade [options]"
          parser.on("-p PATH", "--path=PATH", "Target Godot project directory") { |p| proj_path = p }
          parser.on("--full", "One-shot full upgrade (--keep-remote-shard --pull --shards --clean --build)") { full_mode = true }
          parser.on("--pull", "Normalize CRLF-only diffs and run 'git pull --ff-only' before upgrading") { pull_opt = true }
          parser.on("--no-pull", "Skip git pull even when --full is specified") { pull_opt = false }
          parser.on("--shards", "Run 'shards update' and clean recursive junctions") { shards_opt = true }
          parser.on("--no-shards", "Skip running 'shards update'") { shards_opt = false }
          parser.on("--clean", "Run clean & sync across project before staging runtime binaries") { run_clean = true }
          parser.on("--build", "Compile Crystal addons and game binary after upgrading") { run_build = true }
          parser.on("--targets-only", "Only backfill .gdextension, export_presets.cfg, and Makefile targets") { targets_only = true }
          parser.on("--keep-remote-shard", "Keep github: sol-vin/lapis (branch: 4.8-stable) in shard.yml") { keep_remote_shard = true }
          parser.on("--workflows", "Refresh .github/workflows/{ci,release}.yml with Web & Android jobs") { sync_workflows = true }
          parser.on("-f", "--force", "Force overwrite of existing files") { force = true }
          parser.on("--dry-run", "Preview upgrade steps without applying them") { dry_run = true }
          parser.on("-v", "--verbose", "Enable verbose logging") { Core::Logger.verbose = true }
          parser.on("-h", "--help", "Show help") { print_help; exit 0 }
          parser.unknown_args do |unparsed|
            if !unparsed.empty? && proj_path.nil? && !unparsed.first.starts_with?("-")
              proj_path = unparsed.first
            end
          end
        end

        target_path_str = (pp = proj_path) ? pp : "."
        target_dir = Path.new(target_path_str).expand
        godot_proj = target_dir.join("project.godot")
        shard_path = target_dir.join("shard.yml")

        unless File.exists?(godot_proj) || File.exists?(shard_path)
          Core::Logger.error("No Godot project found at '#{target_dir}'.")
          Core::Logger.info("Please run 'lapis upgrade' from a project root or pass -p <path>.")
          return 1
        end

        if full_mode
          keep_remote_shard = true
          run_clean = true
          run_build = true
        end

        pull_git = if !(po = pull_opt).nil?
                     po
                   elsif full_mode
                     (Dir.exists?(target_dir.join(".git")) || File.exists?(target_dir.join(".git"))) && ENV["LAPIS_OFFLINE"]? != "1"
                   else
                     false
                   end

        has_remote_deps = File.exists?(shard_path) && ShardManager.read_dependencies(shard_path).any? { |d| d.source_type != "path" }
        update_shards = if !(so = shards_opt).nil?
                          so
                        elsif full_mode
                          ENV["LAPIS_OFFLINE"]? != "1" && has_remote_deps
                        elsif keep_remote_shard
                          ENV["LAPIS_OFFLINE"]? != "1" && has_remote_deps &&
                            (File.exists?(target_dir.join("shard.lock")) || Dir.exists?(target_dir.join("lib")))
                        else
                          false
                        end

        addon_name = detect_standalone_addon(target_dir)
        is_addon = !addon_name.nil?

        Core::Logger.step("Upgrade", "Upgrading #{is_addon ? "addon '#{addon_name}'" : "project '#{target_dir.basename}'"} to Lapis v#{Lapis::VERSION}...")

        if dry_run
          Core::Logger.info("[Dry Run] Would normalize CRLF-only git diffs and run 'git pull --ff-only'") if pull_git
          Core::Logger.info("[Dry Run] Would backfill Android & WebAssembly targets in .gdextension, export_presets.cfg, and Makefile")
          unless targets_only
            Core::Logger.info("[Dry Run] Would upgrade engine bindings in #{target_dir.join("lib/lapis")}") unless keep_remote_shard
            Core::Logger.info("[Dry Run] Would update shard.yml dependencies and prune stale nested addons/*/lib/lapis")
            Core::Logger.info("[Dry Run] Would run 'shards update' and heal Windows junctions") if update_shards
            Core::Logger.info("[Dry Run] Would clean stale build artifacts across #{target_dir}") if run_clean
            Core::Logger.info("[Dry Run] Would synchronize version-matched crystal_bridge & plugin runtime binaries")
          end
          Core::Logger.info("[Dry Run] Would sync .github/workflows/{ci,release}.yml") if sync_workflows
          Core::Logger.info("[Dry Run] Would compile Crystal addons and project binary") if run_build && !targets_only
          return 0
        end

        if pull_git
          return 1 unless pull_git_cleanly!(target_dir)
        end

        unless targets_only
          # 1. Update/Extract embedded engine library source into lib/lapis (unless keeping remote shard)
          if !keep_remote_shard && Core::BakedFileSystem.files_with_prefix("src").size > 0
            extract_or_upgrade_engine_lib!(target_dir, force: force)
          end

          # 2. Update shard.yml (and optional shard.release.yml) dependencies strictly within the `lapis:` block
          if File.exists?(shard_path)
            shard_content = File.read(shard_path)
            mig = migrate_shard_lapis_dependency(shard_content, keep_remote_shard: keep_remote_shard)
            if mig[:modified]
              File.write(shard_path, mig[:content])
              if keep_remote_shard
                Core::Logger.success("Updated shard.yml sol-vin/lapis dependency to branch: #{Core::GodotFinder::EMBEDDED_GODOT_VERSION}")
              else
                Core::Logger.success("Migrated shard.yml dependency to local embedded 'path: lib/lapis'")
              end
            end
          end

          rel_shard = target_dir.join("shard.release.yml")
          if File.exists?(rel_shard)
            rel_content = File.read(rel_shard)
            rel_mig = migrate_shard_lapis_dependency(rel_content, keep_remote_shard: keep_remote_shard)
            File.write(rel_shard, rel_mig[:content]) if rel_mig[:modified]
          end

          # 2b. Align nested addons/*/shard.yml branches and purge stale nested addons/*/lib/lapis copies
          unless Core::Env.is_libgodot_repo?(target_dir)
            upgrade_nested_addons!(target_dir)
          end

          # 2c. Update remote Crystal shard dependencies when enabled
          if update_shards && File.exists?(shard_path)
            shards_ok = ShardManager.run_shards_update(target_dir)
            if !shards_ok && shards_opt == true
              return 1
            end
          end

          # 3. Refresh crystal_integration GDExtension addon files (for game projects or projects already using crystal_integration)
          addon_dir = target_dir.join("addons/crystal_integration")
          if !is_addon || Dir.exists?(addon_dir)
            FileUtils.mkdir_p(addon_dir) unless Dir.exists?(addon_dir)
            if Core::BakedFileSystem.files_with_prefix("addons/crystal_integration").size > 0
              Core::Logger.step("Upgrade", "Refreshing crystal_integration GDExtension addon files...")
              Core::BakedFileSystem.extract_folder("addons/crystal_integration", addon_dir)
            end
          end

          # 4. Refresh godot-version.yml and ensure extension_list.cfg
          ver_dest = target_dir.join("godot-version.yml")
          if Core::BakedFileSystem.has_file?("godot-version.yml")
            Core::BakedFileSystem.extract_file("godot-version.yml", ver_dest)
          elsif File.exists?(Core::Env::ROOT_DIR.join("godot-version.yml"))
            FileUtils.cp(Core::Env::ROOT_DIR.join("godot-version.yml").to_s, ver_dest.to_s)
          end
          Sync.ensure_extension_list(target_dir) if File.exists?(godot_proj)

          # 5a. Optional workspace clean prior to re-staging fresh runtime & editor plugin binaries
          if run_clean && !Core::Env.is_libgodot_repo?(target_dir)
            Commands::Clean.run(["-p", target_dir.to_s])
          end

          # 5b. Always synchronize gitignored runtime & editor plugin binaries directly onto target_dir
          bin_dir = target_dir.join("bin")
          FileUtils.mkdir_p(bin_dir) unless Dir.exists?(bin_dir)
          File.write(bin_dir.join(".gdignore"), "") unless File.exists?(bin_dir.join(".gdignore"))

          need_editor_plugin = !is_addon || Dir.exists?(addon_dir)
          Deps.ensure_bridge_and_plugin(target_dir, need_plugin: need_editor_plugin, force: true)
          deps_bin_args = ["-t", bin_dir.to_s]
          deps_bin_args << "--skip-engine-extract" if keep_remote_shard
          Deps.run(deps_bin_args)

          if need_editor_plugin
            addon_bin = addon_dir.join("bin")
            FileUtils.mkdir_p(addon_bin) unless Dir.exists?(addon_bin)
            Deps.run(["-t", addon_bin.to_s, "--addon"])
          end

          if is_addon && (aname = addon_name)
            standalone_addon_dir = target_dir.join("addons", aname)
            if Dir.exists?(standalone_addon_dir)
              standalone_addon_bin = standalone_addon_dir.join("bin")
              FileUtils.mkdir_p(standalone_addon_bin) unless Dir.exists?(standalone_addon_bin)
              Deps.run(["-t", standalone_addon_bin.to_s, "--addon"])
            end
          end

          unless Core::Env.is_libgodot_repo?(target_dir)
            Sync.purge_stray_monorepo_dirs(target_dir)
            Sync.purge_recursive_shard_symlinks(target_dir)
            Core::WorkspaceRelocator.heal!(target_dir)
            if run_clean
              Sync.run(["-p", target_dir.to_s, "--bins-only"])
            end
          end

          # 6. Verify pre-commit hook if .githooks directory exists
          hooks_dir = target_dir.join(".githooks")
          if Dir.exists?(hooks_dir) && Core::BakedFileSystem.has_file?("template/.githooks/pre-commit")
            Core::BakedFileSystem.extract_file("template/.githooks/pre-commit", hooks_dir.join("pre-commit"))
          end
        end

        # 7. Backfill Android (arm64-v8a & x86_64 + Editor) & WebAssembly (wasm32) targets across all project .gdextension files
        gdext_updated = 0
        Dir.glob(target_dir.join("*.gdextension").to_s.gsub('\\', '/')).each do |gf|
          gdext_updated += 1 if ensure_gdextension_targets!(Path.new(gf))
        end
        Dir.glob(target_dir.join("addons/*/*.gdextension").to_s.gsub('\\', '/')).each do |gf|
          gdext_updated += 1 if ensure_gdextension_targets!(Path.new(gf))
        end
        if gdext_updated > 0
          Core::Logger.success("Backfilled Android & WebAssembly entries in #{gdext_updated} .gdextension manifest(s)")
        end

        # 8. Ensure export_presets.cfg has Android & Web presets when project.godot exists
        if File.exists?(godot_proj)
          if ensure_export_presets!(target_dir, addon_name || target_dir.basename)
            Core::Logger.success("Added missing Android / Web export presets to export_presets.cfg")
          end
        end

        # 9. Ensure Makefile exposes web & android targets if Makefile exists
        makefile_p = target_dir.join("Makefile")
        if File.exists?(makefile_p)
          if ensure_makefile_targets!(makefile_p, is_addon: is_addon, addon_name: addon_name || target_dir.basename)
            Core::Logger.success("Added WebAssembly & Android build/package targets to Makefile")
          end
        end

        # 10. Optional CI/Release workflow synchronization
        if sync_workflows
          wf_count = ensure_ci_workflows!(target_dir, is_addon: is_addon)
          Core::Logger.success("Synchronized #{wf_count} multiplatform GitHub Actions workflow(s) in .github/workflows/") if wf_count > 0
        end

        # 11. Optional post-upgrade compilation of addons and game binary
        if run_build && !targets_only
          build_code = if File.exists?(target_dir.join("src/main.cr"))
                         Commands::Build.build_game(["-p", target_dir.to_s])
                       elsif Dir.exists?(target_dir.join("addons"))
                         Commands::Build.build_addons(["-p", target_dir.to_s])
                       else
                         0
                       end
          if build_code != 0
            Core::Logger.error("Post-upgrade build failed with exit code #{build_code}.")
            return build_code
          end
        end

        puts
        puts "\e[32m========================================================================\e[0m"
        puts "\e[32m  '#{target_dir.basename}' successfully upgraded to Lapis v#{Lapis::VERSION}!\e[0m"
        puts "\e[32m========================================================================\e[0m"
        0
      end
    end
  end
end
