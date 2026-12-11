# Packs Lapis's lean engine library (`lib/lapis`) + runtime shard dependencies
# (`lib/cradare2`, `lib/opal`) into `addons/crystal_integration/rsrc/sdk/lapis_sdk.zip`
# so projects created or opened directly inside the Godot Android Editor can
# bootstrap `lib/` 100% offline without a desktop PC or `lapis` CLI binary.

require "compress/zip"
require "digest/sha256"
require "file_utils"

repo_root = Path.new(ARGV[0]? || File.expand_path("..", __DIR__)).expand
out_zip = Path.new(ARGV[1]? || repo_root.join("addons/crystal_integration/rsrc/sdk/lapis_sdk.zip").to_s).expand

unless File.exists?(repo_root.join("src/lapis.cr"))
  STDERR.puts "Error: Lapis repo root not found at #{repo_root}"
  exit 1
end

FileUtils.mkdir_p(out_zip.parent)
rsrc_root = out_zip.parent.parent
File.write(rsrc_root.join(".gdignore"), "") unless File.exists?(rsrc_root.join(".gdignore"))

entries = [] of Tuple(String, String) # {zip_path, disk_path}

add_glob = ->(pattern : String, zip_prefix : String, base_dir : Path) do
  Dir.glob(base_dir.join(pattern).to_s.gsub('\\', '/'), follow_symlinks: true).sort.each do |f|
    next if File.directory?(f)
    norm = f.gsub('\\', '/')
    next if norm.includes?("/src/libgodot/docs/") || norm.ends_with?("/src/main.cr")
    next if norm.ends_with?(".uid") || norm.ends_with?(".import") || norm.ends_with?(".log") ||
            norm.ends_with?(".dll") || norm.ends_with?(".pdb") || norm.ends_with?(".exe") ||
            norm.ends_with?(".so") || norm.ends_with?(".dylib") || norm.ends_with?(".a") || norm.ends_with?(".o")
    rel = Path.new(f).relative_to(base_dir).to_s.gsub('\\', '/')
    zip_path = zip_prefix.empty? ? rel : "#{zip_prefix}/#{rel}"
    entries << {zip_path, f}
  end
end

# 1. Core Lapis engine library -> extracts into `lib/lapis/...`
["src/libgodot.cr", "src/lapis.cr", "rsrc/gdextension_interface.h", "shard.yml", "godot-version.yml"].each do |single|
  disk = repo_root.join(single)
  entries << {"lapis/#{single}", disk.to_s} if File.file?(disk)
end
add_glob.call("src/libgodot/**/*.cr", "lapis", repo_root)
add_glob.call("src/lapis/**/*.cr", "lapis", repo_root)
add_glob.call("src/editor/**/*.cr", "lapis", repo_root)
add_glob.call("src/bridge/**/*", "lapis", repo_root)

# 2. Companion embedded shards -> extract into `lib/cradare2/...` and `lib/opal/...`
["cradare2", "opal"].each do |dep|
  dep_root = repo_root.join("lib", dep)
  next unless Dir.exists?(dep_root)
  shard_f = dep_root.join("shard.yml")
  entries << {"#{dep}/shard.yml", shard_f.to_s} if File.file?(shard_f)
  add_glob.call("src/**/*.cr", dep, dep_root)
end

entries.uniq! { |(zp, _)| zp }
entries.sort_by! { |(zp, _)| zp }

File.open(out_zip, "wb") do |io|
  Compress::Zip::Writer.open(io) do |zip|
    entries.each do |(zip_path, disk_path)|
      File.open(disk_path, "rb") do |in_io|
        zip.add(zip_path, in_io)
      end
    end
  end
end

sha = Digest::SHA256.hexdigest(File.open(out_zip, "rb") { |f| m = IO::Memory.new; IO.copy(f, m); m.to_slice })[0, 16]
File.write(out_zip.parent.join("lapis_sdk.sha256"), sha)

sz_kb = (File.size(out_zip) / 1024.0).round(1)
puts "Packed #{entries.size} Lapis SDK files into #{out_zip} (#{sz_kb} KB, sha256_16=#{sha})"
