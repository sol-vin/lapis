# Packs sol-vin/crystal's runtime standard library (`src/`, excluding `compiler/` and `llvm/`)
# into a deterministic compressed archive `rsrc/compiler/stdlib_vfs.zip` for embedding inside
# `liblapis_compiler.{dll,so,dylib}`.

require "compress/zip"
require "digest/sha256"
require "file_utils"

crystal_src = Path.new(ARGV[0]? || ENV["LAPIS_CRYSTAL_SRC_REPO"]?.try { |r| File.join(r, "src") } || File.expand_path("../../crystal/src", __DIR__)).expand
out_zip = Path.new(ARGV[1]? || File.expand_path("../rsrc/compiler/stdlib_vfs.zip", __DIR__)).expand

unless Dir.exists?(crystal_src)
  STDERR.puts "Error: Crystal src directory not found at #{crystal_src}"
  exit 1
end

FileUtils.mkdir_p(out_zip.parent)

files = Dir.glob(crystal_src.to_s.gsub('\\', '/') + "/**/*", follow_symlinks: true).select do |f|
  next false if File.directory?(f)
  rel = Path.new(f).relative_to(crystal_src).to_s.gsub('\\', '/')
  if rel.starts_with?("compiler/")
    allowed_syntax = rel == "compiler/crystal/syntax.cr" ||
                     rel.starts_with?("compiler/crystal/syntax/") ||
                     rel == "compiler/crystal/exception.cr" ||
                     rel == "compiler/crystal/warnings.cr" ||
                     rel == "compiler/crystal/util.cr" ||
                     rel == "compiler/crystal/error.cr"
    next false unless allowed_syntax
  end
  rel.ends_with?(".cr") || rel.ends_with?(".c") || rel.ends_with?(".h") || rel == "VERSION"
end.sort!

File.open(out_zip, "wb") do |io|
  Compress::Zip::Writer.open(io) do |zip|
    files.each do |f|
      rel = Path.new(f).relative_to(crystal_src).to_s.gsub('\\', '/')
      File.open(f, "rb") do |in_io|
        zip.add("src/#{rel}", in_io)
      end
    end
  end
end

sha = Digest::SHA256.hexdigest(File.open(out_zip, "rb") { |f| io = IO::Memory.new; IO.copy(f, io); io.to_slice })[0, 16]
File.write(out_zip.parent.join("stdlib_vfs.sha256"), sha)

c_blob_path = Path.new(ARGV[2]? || File.expand_path("../src/compiler/stdlib_vfs_blob.c", __DIR__)).expand
FileUtils.mkdir_p(c_blob_path.parent)
raw_bytes = File.open(out_zip, "rb") { |f| io = IO::Memory.new; IO.copy(f, io); io.to_slice }

File.open(c_blob_path, "wb") do |cf|
  cf << "#include <stddef.h>\n\n"
  cf << "static const unsigned char kLapisStdlibVfsZip[" << raw_bytes.size << "] = {\n  "
  raw_bytes.each_with_index do |b, idx|
    cf << "0x" << b.to_s(16).rjust(2, '0') << ","
    if (idx + 1) % 24 == 0
      cf << "\n  "
    end
  end
  cf << "\n};\n\n"
  cf << "#if defined(_WIN32)\n#define LAPIS_VFS_API __declspec(dllexport)\n#else\n#define LAPIS_VFS_API __attribute__((visibility(\"default\")))\n#endif\n\n"
  cf << "LAPIS_VFS_API const unsigned char *lapis_stdlib_vfs_data(size_t *out_len) {\n"
  cf << "  if (out_len) *out_len = sizeof(kLapisStdlibVfsZip);\n"
  cf << "  return kLapisStdlibVfsZip;\n"
  cf << "}\n\n"
  cf << "LAPIS_VFS_API const char *lapis_stdlib_vfs_sha256(void) {\n"
  cf << "  return \"" << sha << "\";\n"
  cf << "}\n"
end

sz_kb = (File.size(out_zip) / 1024.0).round(1)
puts "Packed #{files.size} Crystal stdlib files into #{out_zip} & #{c_blob_path.basename} (#{sz_kb} KB, sha256_16=#{sha})"
