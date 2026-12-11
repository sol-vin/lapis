# spec/godot_version_verification_spec.cr
# Verifies Godot version extraction, embedding macros, C++ header generation,
# and version matching logic across Lapis and LibGodot.

require "../tools/lapis/src/core/godot_finder"
require "../tools/lapis/src/core/env"

puts "=== Running Godot Engine Version Verification Specifications ==="

# -------------------------------------------------------------
# Read single source of truth for target Godot version
# -------------------------------------------------------------
expected_target_ver = File.read(File.expand_path("../godot-version.yml", __DIR__))
  .split("\n")
  .find(&.includes?("version:"))
  .not_nil!
  .split(":")[1]
  .gsub(/["'\r\n]/, "")
  .strip

# -------------------------------------------------------------
# [Spec 1] Embedded Compile-Time Godot Version Macro
# -------------------------------------------------------------
puts "[Spec 1] Verifying compile-time EMBEDDED_GODOT_VERSION macro..."
embedded = Lapis::Core::GodotFinder::EMBEDDED_GODOT_VERSION
if embedded.empty?
  abort "ERROR: EMBEDDED_GODOT_VERSION is empty!"
end
if embedded != expected_target_ver
  abort "ERROR: EMBEDDED_GODOT_VERSION expected '#{expected_target_ver}', got '#{embedded}'"
end
puts "  ✓ EMBEDDED_GODOT_VERSION is '#{embedded}'"

# -------------------------------------------------------------
# [Spec 2] Expected Version Resolution
# -------------------------------------------------------------
puts "[Spec 2] Verifying GodotFinder.expected_version resolution..."
root_expected = Lapis::Core::GodotFinder.expected_version
if root_expected != expected_target_ver
  abort "ERROR: Expected root version '#{expected_target_ver}', got '#{root_expected}'"
end

test_expected = Lapis::Core::GodotFinder.expected_version(File.expand_path("../test", __DIR__))
if test_expected != expected_target_ver
  abort "ERROR: Expected test project version '#{expected_target_ver}', got '#{test_expected}'"
end
puts "  ✓ expected_version correctly resolves '#{expected_target_ver}'"

# -------------------------------------------------------------
# [Spec 3] Version Matching Logic (version_matches?)
# -------------------------------------------------------------
puts "[Spec 3] Verifying version_matches? token matching..."

# Matching cases
matches = [
  {"4.8-dev7", "4.8-dev7"},
  {"4.8.dev7", "4.8-dev7"},
  {"4.8.dev7.official.c971f93e7", "4.8-dev7"},
  {"4.8.dev7.custom_build", "4.8-dev7"},
  {"4.8.dev.gh.c971f93e7", "4.8-dev7"},
  {"4.8.dev7.official.c971f93e7", "4.8.dev7"},
  {"4.3.stable.official", "4.3-stable"},
  # Alpha stage matching
  {"4.8.alpha1.official", "4.8-alpha1"},
  {"4.8.alpha.gh.c971f93e7", "4.8-alpha1"},
  # Beta stage matching
  {"4.8-beta1", "4.8-beta1"},
  {"4.8.beta1", "4.8-beta1"},
  {"4.8.beta1.official", "4.8-beta1"},
  {"4.8.beta.gh.c971f93e7", "4.8-beta1"},
  {"4.8.beta2.official", "4.8-beta2"},
  {"4.8.beta.custom_build", "4.8-beta2"},
  {"4.8.beta3.official", "4.8-beta3"},
  {"4.8.beta3.official.c51ff06e8", "4.8-beta3"},
  {"4.8.beta.custom_build", "4.8-beta3"},
  {"4.8.beta4.official", "4.8-beta4"},
  {"4.8.beta4.official.b070e63b1", "4.8-beta4"},
  {"4.8.beta.custom_build", "4.8-beta4"},
  {"4.8.beta5.official", "4.8-beta5"},
  {"4.8.beta5.official.a661dfdbc", "4.8-beta5"},
  {"4.8.beta.custom_build", "4.8-beta5"},
  # RC stage matching
  {"4.8-rc1", "4.8-rc1"},
  {"4.8.rc1", "4.8-rc1"},
  {"4.8.rc1.official", "4.8-rc1"},
  {"4.8.rc1.official.7c97c2977", "4.8-rc1"},
  {"4.8.rc.custom_build", "4.8-rc1"},
  # Stable stage matching
  {"4.8-stable", "4.8-stable"},
  {"4.8.stable", "4.8-stable"},
  {"4.8.stable.official", "4.8-stable"},
  {"4.8.stable.official.6b1d9928d", "4.8-stable"},
  {"4.8.0.stable", "4.8.0-stable"},
]

matches.each do |detected, expected|
  unless Lapis::Core::GodotFinder.version_matches?(detected, expected)
    abort "ERROR: Expected '#{detected}' to match '#{expected}', but version_matches? returned false!"
  end
end
puts "  ✓ Valid version combinations successfully match across all stages (dev, alpha, beta, rc, stable)"

# Non-matching cases
mismatches = [
  {"4.8.dev6.official.8898c2b3d", "4.8-dev7"},
  {"4.8.dev5.official.8898c2b3d", "4.8-dev7"},
  {"4.8.dev7.official.c971f93e7", "4.8-beta1"},
  {"4.4.stable.official", "4.8-beta1"},
  {"4.8.beta1.official", "4.8-dev7"},
  {"3.5.3.stable", "4.8-beta1"},
  {"4.8.rc1.official", "4.8-beta1"},
  # Cross-stage and mismatching numbers
  {"4.8.alpha1.official", "4.8-alpha2"},
  {"4.8.beta1.official", "4.8-beta2"},
  {"4.8.beta2.official", "4.8-beta3"},
  {"4.8.beta3.official", "4.8-beta4"},
  {"4.8.beta4.official", "4.8-beta5"},
  {"4.8.beta5.official", "4.8-rc1"},
  {"4.8.rc1.official", "4.8-rc2"},
  {"4.8.alpha1.official", "4.8-beta1"},
  {"4.8.beta1.official", "4.8-rc1"},
  {"4.8.rc1.official", "4.8-stable"},
]

mismatches.each do |detected, expected|
  if Lapis::Core::GodotFinder.version_matches?(detected, expected)
    abort "ERROR: Expected '#{detected}' to NOT match '#{expected}', but version_matches? returned true!"
  end
end
puts "  ✓ Incompatible version combinations successfully rejected across all stages"

# -------------------------------------------------------------
# [Spec 4] C++ Bridge Header Generation (src/bridge/godot_version.h)
# -------------------------------------------------------------
puts "[Spec 4] Verifying src/bridge/godot_version.h..."
header_path = File.expand_path("../src/bridge/godot_version.h", __DIR__)
if !File.exists?(header_path)
  abort "ERROR: Header #{header_path} does not exist!"
end

header_content = File.read(header_path)
unless header_content.includes?("#define LIBGODOT_TARGET_VERSION \"#{expected_target_ver}\"")
  abort "ERROR: Header does not contain correct LIBGODOT_TARGET_VERSION definition!\n#{header_content}"
end
puts "  ✓ src/bridge/godot_version.h contains target definition: '#{expected_target_ver}'"

# -------------------------------------------------------------
# [Spec 5] Real Engine Binary Verification (if present)
# -------------------------------------------------------------
puts "[Spec 5] Verifying workspace Godot binary..."
godot_bin = Lapis::Core::GodotFinder.resolve
if godot_bin && File.exists?(godot_bin)
  detected_ver = Lapis::Core::GodotFinder.get_version(godot_bin)
  if detected_ver
    puts "  ✓ Detected active Godot engine: #{godot_bin} (version: #{detected_ver})"
    unless Lapis::Core::GodotFinder.version_matches?(detected_ver, expected_target_ver)
      abort "ERROR: Local Godot binary #{godot_bin} (#{detected_ver}) does not match target '#{expected_target_ver}'!"
    end
    puts "  ✓ Local Godot binary matches target version"
  else
    puts "  - Active Godot binary version query skipped"
  end
else
  puts "  - No local Godot binary found to query directly"
end

# -------------------------------------------------------------
# [Spec 6] Lapis Milestone Version & Branch Commit Parity
# -------------------------------------------------------------
puts "[Spec 6] Verifying Lapis shard.yml version and milestone minor bump..."
repo_root = File.expand_path("..", __DIR__)
root_shard_ver = File.read(File.join(repo_root, "shard.yml"))[/^version:\s*["']?(\d+\.\d+\.\d+)["']?/m, 1]
cli_shard_ver = File.read(File.join(repo_root, "tools/lapis/shard.yml"))[/^version:\s*["']?(\d+\.\d+\.\d+)["']?/m, 1]
if root_shard_ver != cli_shard_ver
  abort "ERROR: Root shard.yml (#{root_shard_ver}) and tools/lapis/shard.yml (#{cli_shard_ver}) versions do not match!"
end

readme_content = File.read(File.join(repo_root, "README.md"))
unless readme_content.includes?("badge/Lapis-#{root_shard_ver}-blueviolet.svg")
  abort "ERROR: README.md Lapis badge does not match shard.yml version '#{root_shard_ver}'!"
end

ver_parts = root_shard_ver.split(".").map(&.to_i)
curr_maj, curr_min, curr_cmt = ver_parts[0], ver_parts[1], ver_parts[2]

master_godot_out = IO::Memory.new
if Process.run("git", ["-C", repo_root, "show", "master:godot-version.yml"], output: master_godot_out, error: Process::Redirect::Close).success?
  master_godot_ver = master_godot_out.to_s[/version:\s*["']?([^"'\r\n]+)["']?/, 1]?.try(&.strip) || ""
  master_shard_out = IO::Memory.new
  if Process.run("git", ["-C", repo_root, "show", "master:shard.yml"], output: master_shard_out, error: Process::Redirect::Close).success?
    if m_ver = master_shard_out.to_s[/^version:\s*["']?(\d+\.\d+\.\d+)["']?/m, 1]?
      m_parts = m_ver.split(".").map(&.to_i)
      m_maj, m_min = m_parts[0], m_parts[1]
      if expected_target_ver != master_godot_ver
        if {curr_maj, curr_min} <= {m_maj, m_min}
          abort "ERROR: Godot version upgraded (#{master_godot_ver} -> #{expected_target_ver}) but Lapis version (#{root_shard_ver}) did not bump minor version above master (#{m_ver})!"
        end
        cnt_out = IO::Memory.new
        if Process.run("git", ["-C", repo_root, "rev-list", "--count", "master..HEAD"], output: cnt_out, error: Process::Redirect::Close).success?
          branch_commits = cnt_out.to_s.strip.to_i? || 0
          if branch_commits > 0 && curr_cmt < branch_commits
            abort "ERROR: Lapis version (#{root_shard_ver}) commit number (#{curr_cmt}) is less than branch commit count (#{branch_commits})!"
          end
        end
      else
        if {curr_maj, curr_min} < {m_maj, m_min}
          abort "ERROR: Lapis version (#{root_shard_ver}) is older than master (#{m_ver})!"
        end
        cnt_out = IO::Memory.new
        if Process.run("git", ["-C", repo_root, "rev-list", "--count", "master..HEAD"], output: cnt_out, error: Process::Redirect::Close).success?
          branch_commits = cnt_out.to_s.strip.to_i? || 0
          if branch_commits > 0 && curr_cmt < branch_commits
            abort "ERROR: Lapis version (#{root_shard_ver}) commit number (#{curr_cmt}) is less than branch commit count (#{branch_commits})!"
          end
        end
      end
    end
  end
end
puts "  ✓ Lapis version '#{root_shard_ver}' is synchronized and milestone-aligned"

# -------------------------------------------------------------
# [Spec 7] Compiled Bridge & Plugin Binary Version Verification
# -------------------------------------------------------------
puts "[Spec 7] Verifying compiled GDExtension binary target-version enforcement..."
tmp_bin_dir = File.join(Dir.tempdir, "lapis_bin_ver_spec_#{Process.pid}")
Dir.mkdir_p(tmp_bin_dir)
begin
  rc1_bridge = File.join(tmp_bin_dir, "bridge_rc1.dll")
  beta5_bridge = File.join(tmp_bin_dir, "bridge_beta5.dll")
  tiny_stub = File.join(tmp_bin_dir, "bridge_stub.dll")

  pad = "\x00" * 4200
  File.write(rc1_bridge, "#{pad}\x00#{expected_target_ver}\x00Bridge compiled for : #{expected_target_ver}\n")
  File.write(beta5_bridge, "#{pad}\x004.8-beta5\x00Bridge compiled for : 4.8-beta5\n")
  File.write(tiny_stub, "\x00#{expected_target_ver}\x00")

  unless Lapis::Core::GodotFinder.binary_matches_godot_version?(rc1_bridge, expected_target_ver)
    abort "ERROR: Expected bridge compiled for '#{expected_target_ver}' to pass binary_matches_godot_version?!"
  end
  if Lapis::Core::GodotFinder.binary_matches_godot_version?(beta5_bridge, expected_target_ver)
    abort "ERROR: Stale 4.8-beta5 bridge binary must be rejected when expecting '#{expected_target_ver}'!"
  end
  if Lapis::Core::GodotFinder.binary_matches_godot_version?(tiny_stub, expected_target_ver)
    abort "ERROR: Placeholder stub (<4 KB) must be rejected by binary_matches_godot_version?!"
  end
ensure
  FileUtils.rm_rf(tmp_bin_dir) if Dir.exists?(tmp_bin_dir)
end
puts "  ✓ Compiled GDExtension bridge/plugin target-version checks verified"

puts "=== All Godot Engine Version Verification Specifications Passed! ==="
