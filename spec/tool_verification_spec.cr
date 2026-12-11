# spec/tool_verification_spec.cr
# Verifies ToolChecker functionality, semver parsing & comparison,
# shard.yml crystal version embedding, and tool discovery (crystal, make).

require "../tools/lapis/src/core/tool_checker"
require "../tools/lapis/src/core/env"

puts "=== Running Tool Verification Specifications ==="

# -------------------------------------------------------------
# [Spec 1] Embedded Compile-Time Crystal Versions Macro
# -------------------------------------------------------------
puts "[Spec 1] Verifying compile-time crystal version macros..."
target_ver = Lapis::Core::ToolChecker::TARGET_CRYSTAL_VERSION
min_ver = Lapis::Core::ToolChecker::MIN_CRYSTAL_VERSION

if target_ver != "1.22.3"
  abort "ERROR: Expected TARGET_CRYSTAL_VERSION '1.22.3', got '#{target_ver}'"
end
if min_ver != "1.22.3"
  abort "ERROR: Expected MIN_CRYSTAL_VERSION '1.22.3', got '#{min_ver}'"
end

puts "  ✓ TARGET_CRYSTAL_VERSION: '#{target_ver}'"
puts "  ✓ MIN_CRYSTAL_VERSION: '#{min_ver}'"

# -------------------------------------------------------------
# [Spec 2] SemVer Parsing Logic
# -------------------------------------------------------------
puts "[Spec 2] Verifying parse_semver..."
test_cases = [
  {"1.22.3", {1, 22, 3}},
  {"1.23.0-dev", {1, 23, 0}},
  {"Crystal 1.22.3 [3462c07] (2026-11-13)", {1, 22, 3}},
  {"2.0", {2, 0, 0}},
  {"invalid", {0, 0, 0}},
]

test_cases.each do |input, expected|
  parsed = Lapis::Core::ToolChecker.parse_semver(input)
  if parsed != expected
    abort "ERROR: parse_semver('#{input}') expected #{expected}, got #{parsed}"
  end
end
puts "  ✓ parse_semver parsed all test cases correctly"

# -------------------------------------------------------------
# [Spec 3] SemVer Comparison Logic
# -------------------------------------------------------------
puts "[Spec 3] Verifying compare_semver..."
if Lapis::Core::ToolChecker.compare_semver("1.21.0", "1.20.0") <= 0
  abort "ERROR: Expected 1.21.0 > 1.20.0"
end
if Lapis::Core::ToolChecker.compare_semver("1.20.0", "1.20.0") != 0
  abort "ERROR: Expected 1.20.0 == 1.20.0"
end
if Lapis::Core::ToolChecker.compare_semver("1.19.0", "1.20.0") >= 0
  abort "ERROR: Expected 1.19.0 < 1.20.0"
end
if Lapis::Core::ToolChecker.compare_semver("2.0.0", "1.99.99") <= 0
  abort "ERROR: Expected 2.0.0 > 1.99.99"
end
puts "  ✓ compare_semver correctly orders versions"

# -------------------------------------------------------------
# [Spec 4] Crystal Version Support Checking
# -------------------------------------------------------------
puts "[Spec 4] Verifying crystal_version_supported?..."
unless Lapis::Core::ToolChecker.crystal_version_supported?("1.22.3", "1.22.3")
  abort "ERROR: Expected 1.22.3 to be supported against min 1.22.3"
end
unless Lapis::Core::ToolChecker.crystal_version_supported?("1.23.0-dev", "1.22.3")
  abort "ERROR: Expected 1.23.0-dev to be supported against min 1.22.3"
end
if Lapis::Core::ToolChecker.crystal_version_supported?("1.21.1", "1.22.3")
  abort "ERROR: Expected 1.21.1 NOT to be supported against min 1.22.3"
end
puts "  ✓ crystal_version_supported? enforces minimum thresholds"

# -------------------------------------------------------------
# [Spec 5] Crystal Compiler Discovery (Host or Embedded liblapis_compiler)
# -------------------------------------------------------------
puts "[Spec 5] Verifying check_crystal on host (and without external crystal when embedded compiler is present)..."
crystal_status = Lapis::Core::ToolChecker.check_crystal
puts "  - Found Crystal: #{crystal_status.installed} (path: #{crystal_status.path}, ver: #{crystal_status.version})"
unless crystal_status.installed
  abort "ERROR: Crystal is not installed or found on host!"
end
unless crystal_status.supported
  abort "ERROR: Host crystal #{crystal_status.version} is not supported!"
end

if emb = Lapis::Core::ToolChecker.find_embedded_compiler
  orig_path = ENV["PATH"]?
  begin
    ENV["PATH"] = Lapis::Core::Env.windows? ? "C:\\Windows\\System32" : "/bin"
    emb_status = Lapis::Core::ToolChecker.check_crystal
    unless emb_status.installed && emb_status.supported && !emb_status.required
      abort "ERROR: Expected embedded compiler fallback in check_crystal to report installed=true, supported=true, required=false when external crystal is absent!"
    end
    puts "  ✓ Embedded compiler (#{emb}) satisfies check_crystal with external crystal stripped from PATH"
  ensure
    if orig_path
      ENV["PATH"] = orig_path
    else
      ENV.delete("PATH")
    end
  end
end
puts "  ✓ check_crystal passed"

# -------------------------------------------------------------
# [Spec 6] Optional Make Discovery on Current System
# -------------------------------------------------------------
puts "[Spec 6] Verifying check_make is strictly optional..."
make_status = Lapis::Core::ToolChecker.check_make
puts "  - Found Make (optional): #{make_status.installed} (required: #{make_status.required}, path: #{make_status.path})"
if make_status.required
  abort "ERROR: GNU Make must NOT be marked as required (required=false expected)!"
end
puts "  ✓ check_make verified as optional (required=false)"

# -------------------------------------------------------------
# [Spec 7] Built-in Lapis Ameba & Security LSP Discovery
# -------------------------------------------------------------
puts "[Spec 7] Verifying check_lsp..."
lsp_status = Lapis::Core::ToolChecker.check_lsp
puts "  - Found Lapis LSP: #{lsp_status.installed} (path: #{lsp_status.path}, ver: #{lsp_status.version})"
unless lsp_status.installed && lsp_status.supported && !lsp_status.version.nil?
  abort "ERROR: Expected check_lsp to report installed=true, supported=true, and non-nil version!"
end
puts "  ✓ check_lsp passed"

# -------------------------------------------------------------
# [Spec 8] radare2 Debugger Discovery
# -------------------------------------------------------------
puts "[Spec 8] Verifying check_radare2..."
r2_status = Lapis::Core::ToolChecker.check_radare2
puts "  - Found radare2: #{r2_status.installed} (path: #{r2_status.path}, ver: #{r2_status.version})"
if r2_status.installed && r2_status.path.nil?
  abort "ERROR: radare2 is installed but path was nil!"
end
puts "  ✓ check_radare2 passed"

# -------------------------------------------------------------
# [Spec 9] Git Version Control Discovery
# -------------------------------------------------------------
puts "[Spec 9] Verifying check_git..."
git_status = Lapis::Core::ToolChecker.check_git
puts "  - Found Git: #{git_status.installed} (path: #{git_status.path}, ver: #{git_status.version})"
unless git_status.installed
  abort "ERROR: Git is not installed or found on host!"
end
puts "  ✓ check_git passed"

# -------------------------------------------------------------
# [Spec 10] verify_all Overall Runner
# -------------------------------------------------------------
puts "[Spec 10] Verifying verify_all..."
all_ok = Lapis::Core::ToolChecker.verify_all(strict: false)
unless all_ok
  abort "ERROR: verify_all returned false on host environment!"
end
puts "  ✓ verify_all successfully verified all required tools"

puts "\n>>> All Tool Verification Specifications Passed! <<<"

