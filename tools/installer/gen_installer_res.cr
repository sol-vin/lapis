# Deterministic generator for rsrc/windows/installer_manifest.res and rsrc/windows/lapis_icon.res
# Renders the official Lapis octagon emblem directly from the exact Inkscape vector geometry in logo.svg:
#   - Outer octagon (#4876bb): path837
#   - Inner white octagon (#ffffff): path839
# Produces multi-resolution 32-bpp ARGB icons (16x16, 24x24, 32x32, 48x48, 64x64 DIB + 256x256 PNG)
# plus Common Controls v6.0.0.0 + PerMonitorV2 DPI + UTF-8 manifest for lld-link.

require "file_utils"
require "compress/zlib"
require "digest/crc32"

MANIFEST_XML = <<-XML
<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<assembly xmlns="urn:schemas-microsoft-com:asm.v1" manifestVersion="1.0" xmlns:asmv3="urn:schemas-microsoft-com:asm.v3">
  <assemblyIdentity version="1.0.0.0" processorArchitecture="amd64" name="Lapis.Windows.Installer" type="win32"/>
  <description>Lapis Setup Wizard</description>
  <dependency>
    <dependentAssembly>
      <assemblyIdentity
        type="win32"
        name="Microsoft.Windows.Common-Controls"
        version="6.0.0.0"
        processorArchitecture="*"
        publicKeyToken="6595b64144ccf1df"
        language="*"
      />
    </dependentAssembly>
  </dependency>
  <trustInfo xmlns="urn:schemas-microsoft-com:asm.v3">
    <security>
      <requestedPrivileges>
        <requestedExecutionLevel level="asInvoker" uiAccess="false"/>
      </requestedPrivileges>
    </security>
  </trustInfo>
  <asmv3:application>
    <asmv3:windowsSettings>
      <dpiAware xmlns="http://schemas.microsoft.com/SMI/2005/WindowsSettings">true/pm</dpiAware>
      <dpiAwareness xmlns="http://schemas.microsoft.com/SMI/2016/WindowsSettings">PerMonitorV2, PerMonitor</dpiAwareness>
      <activeCodePage xmlns="http://schemas.microsoft.com/SMI/2019/WindowsSettings">UTF-8</activeCodePage>
    </asmv3:windowsSettings>
  </asmv3:application>
</assembly>
XML

# Exact vector vertices from logo.svg (path837 outer #4876bb octagon & path839 inner #ffffff octagon)
OUTER_OCTAGON = [
  {123.151770, 141.106870},
  {79.659717, 146.832700},
  {44.857413, 120.127950},
  {39.131578, 76.635898},
  {65.836327, 41.833594},
  {109.328380, 36.107759},
  {144.130690, 62.812508},
  {149.856520, 106.304560},
]

INNER_OCTAGON = [
  {90.279295, 85.954047},
  {75.738237, 87.868413},
  {64.102494, 78.939993},
  {62.188128, 64.398935},
  {71.116548, 52.763192},
  {85.657607, 50.848826},
  {97.293349, 59.777246},
  {99.207715, 74.318305},
]

LOGO_CENTER_X = 94.494049
LOGO_CENTER_Y = 91.470230
LOGO_SPAN     = 110.724942 / 0.92 # 4% clean padding around outer octagon

LAPIS_BLUE_R =  72 # 0x48
LAPIS_BLUE_G = 118 # 0x76
LAPIS_BLUE_B = 187 # 0xBB

def point_in_polygon?(px : Float64, py : Float64, poly : Array(Tuple(Float64, Float64))) : Bool
  inside = false
  j = poly.size - 1
  poly.size.times do |i|
    xi, yi = poly[i]
    xj, yj = poly[j]
    if ((yi > py) != (yj > py)) && (px < (xj - xi) * (py - yi) / (yj - yi) + xi)
      inside = !inside
    end
    j = i
  end
  inside
end

# Rasterizes the official Lapis octagon logo at `size x size` with 8x8 supersampled anti-aliasing.
# Returns top-down RGBA bytes (size * size * 4).
def rasterize_lapis_logo_rgba(size : Int32) : Bytes
  rgba = Bytes.new(size * size * 4)
  samples = 8
  inv_samples = 1.0 / samples.to_f
  inv_size = 1.0 / size.to_f
  total_sub = samples * samples

  (0...size).each do |py|
    row_off = py * size * 4
    (0...size).each do |px|
      cov = 0
      sum_r = 0
      sum_g = 0
      sum_b = 0

      (0...samples).each do |sy|
        ny = (py.to_f + (sy.to_f + 0.5) * inv_samples) * inv_size
        svg_y = LOGO_CENTER_Y + (ny - 0.5) * LOGO_SPAN
        (0...samples).each do |sx|
          nx = (px.to_f + (sx.to_f + 0.5) * inv_samples) * inv_size
          svg_x = LOGO_CENTER_X + (nx - 0.5) * LOGO_SPAN
          if point_in_polygon?(svg_x, svg_y, OUTER_OCTAGON)
            cov += 1
            if point_in_polygon?(svg_x, svg_y, INNER_OCTAGON)
              sum_r += 255
              sum_g += 255
              sum_b += 255
            else
              sum_r += LAPIS_BLUE_R
              sum_g += LAPIS_BLUE_G
              sum_b += LAPIS_BLUE_B
            end
          end
        end
      end

      off = row_off + px * 4
      if cov > 0
        alpha = ((cov * 255 + total_sub // 2) // total_sub).clamp(0, 255).to_u8
        rgba[off] = ((sum_r + cov // 2) // cov).clamp(0, 255).to_u8
        rgba[off + 1] = ((sum_g + cov // 2) // cov).clamp(0, 255).to_u8
        rgba[off + 2] = ((sum_b + cov // 2) // cov).clamp(0, 255).to_u8
        rgba[off + 3] = alpha
      end
    end
  end
  rgba
end

# Encodes top-down RGBA bytes as a Win32 32-bpp ARGB DIB + 1-bpp AND mask for RT_ICON.
def build_icon_dib(size : Int32, rgba : Bytes) : Bytes
  and_stride = ((size + 31) // 32) * 4
  xor_bytes = size * size * 4
  and_bytes = and_stride * size

  io = IO::Memory.new(40 + xor_bytes + and_bytes)
  io.write_bytes(40_u32, IO::ByteFormat::LittleEndian)
  io.write_bytes(size.to_i32, IO::ByteFormat::LittleEndian)
  io.write_bytes((size * 2).to_i32, IO::ByteFormat::LittleEndian)
  io.write_bytes(1_u16, IO::ByteFormat::LittleEndian)
  io.write_bytes(32_u16, IO::ByteFormat::LittleEndian)
  io.write_bytes(0_u32, IO::ByteFormat::LittleEndian)
  io.write_bytes((xor_bytes + and_bytes).to_u32, IO::ByteFormat::LittleEndian)
  io.write_bytes(0_i32, IO::ByteFormat::LittleEndian)
  io.write_bytes(0_i32, IO::ByteFormat::LittleEndian)
  io.write_bytes(0_u32, IO::ByteFormat::LittleEndian)
  io.write_bytes(0_u32, IO::ByteFormat::LittleEndian)

  # Bottom-up BGRA XOR mask
  (0...size).each do |row|
    sy = (size - 1) - row
    src_row = sy * size * 4
    (0...size).each do |sx|
      off = src_row + sx * 4
      r = rgba[off]
      g = rgba[off + 1]
      b = rgba[off + 2]
      a = rgba[off + 3]
      io.write_byte(b)
      io.write_byte(g)
      io.write_byte(r)
      io.write_byte(a)
    end
  end

  # Bottom-up 1-bpp AND mask (1 = transparent where alpha == 0, 0 = alpha-blended pixel)
  and_row = Bytes.new(and_stride)
  (0...size).each do |row|
    and_row.fill(0_u8)
    sy = (size - 1) - row
    src_row = sy * size * 4
    (0...size).each do |sx|
      if rgba[src_row + sx * 4 + 3] == 0_u8
        byte_idx = sx >> 3
        bit_mask = (0x80_u8 >> (sx & 7))
        and_row[byte_idx] |= bit_mask
      end
    end
    io.write(and_row)
  end

  io.to_slice
end

def write_png_chunk(io : IO, tag : String, payload : Bytes) : Nil
  io.write_bytes(payload.size.to_u32, IO::ByteFormat::BigEndian)
  tag_slice = tag.to_slice
  io.write(tag_slice)
  io.write(payload)
  crc_buf = IO::Memory.new(4 + payload.size)
  crc_buf.write(tag_slice)
  crc_buf.write(payload)
  io.write_bytes(Digest::CRC32.checksum(crc_buf.to_slice), IO::ByteFormat::BigEndian)
end

# Encodes top-down RGBA bytes as a standard 32-bit RGBA PNG (used for 256x256 Vista+/Win11 RT_ICON).
def encode_rgba_png(size : Int32, rgba : Bytes) : Bytes
  io = IO::Memory.new
  io.write(Bytes[137_u8, 80_u8, 78_u8, 71_u8, 13_u8, 10_u8, 26_u8, 10_u8])

  ihdr = IO::Memory.new(13)
  ihdr.write_bytes(size.to_u32, IO::ByteFormat::BigEndian)
  ihdr.write_bytes(size.to_u32, IO::ByteFormat::BigEndian)
  ihdr.write_byte(8_u8) # bit depth
  ihdr.write_byte(6_u8) # color type: RGBA
  ihdr.write_byte(0_u8) # deflate
  ihdr.write_byte(0_u8) # standard filtering
  ihdr.write_byte(0_u8) # no interlace
  write_png_chunk(io, "IHDR", ihdr.to_slice)

  compressed = IO::Memory.new
  Compress::Zlib::Writer.open(compressed) do |zlib|
    (0...size).each do |y|
      zlib.write_byte(0_u8) # filter: None
      zlib.write(rgba[y * size * 4, size * 4])
    end
  end
  write_png_chunk(io, "IDAT", compressed.to_slice)
  write_png_chunk(io, "IEND", Bytes.empty)
  io.to_slice
end

def write_res_entry(io : IO, type_id : UInt16, name_id : UInt16, lang_id : UInt16, data : Bytes) : Nil
  data_size = data.size.to_u32
  header_size = 32_u32
  io.write_bytes(data_size, IO::ByteFormat::LittleEndian)
  io.write_bytes(header_size, IO::ByteFormat::LittleEndian)
  io.write_bytes(0xFFFF_u16, IO::ByteFormat::LittleEndian)
  io.write_bytes(type_id, IO::ByteFormat::LittleEndian)
  io.write_bytes(0xFFFF_u16, IO::ByteFormat::LittleEndian)
  io.write_bytes(name_id, IO::ByteFormat::LittleEndian)
  io.write_bytes(0_u32, IO::ByteFormat::LittleEndian)
  io.write_bytes(0x1030_u16, IO::ByteFormat::LittleEndian)
  io.write_bytes(lang_id, IO::ByteFormat::LittleEndian)
  io.write_bytes(0_u32, IO::ByteFormat::LittleEndian)
  io.write_bytes(0_u32, IO::ByteFormat::LittleEndian)

  io.write(data)
  rem = data.size % 4
  if rem != 0
    (4 - rem).times { io.write_byte(0_u8) }
  end
end

def build_group_icon_dir(entries : Array(Tuple(Int32, Bytes, UInt16))) : Bytes
  io = IO::Memory.new
  io.write_bytes(0_u16, IO::ByteFormat::LittleEndian)
  io.write_bytes(1_u16, IO::ByteFormat::LittleEndian)
  io.write_bytes(entries.size.to_u16, IO::ByteFormat::LittleEndian)
  entries.each do |sz, payload, res_id|
    wh_byte = sz >= 256 ? 0_u8 : sz.to_u8
    io.write_byte(wh_byte)
    io.write_byte(wh_byte)
    io.write_byte(0_u8)
    io.write_byte(0_u8)
    io.write_bytes(1_u16, IO::ByteFormat::LittleEndian)
    io.write_bytes(32_u16, IO::ByteFormat::LittleEndian)
    io.write_bytes(payload.size.to_u32, IO::ByteFormat::LittleEndian)
    io.write_bytes(res_id, IO::ByteFormat::LittleEndian)
  end
  io.to_slice
end

def write_res_file(out_path : String, icon_entries : Array(Tuple(Int32, Bytes, UInt16)), grp_icon : Bytes, include_manifest : Bool) : Nil
  FileUtils.mkdir_p(File.dirname(out_path))
  File.open(out_path, "wb") do |f|
    # Canonical 32-byte null resource header
    f.write_bytes(0_u32, IO::ByteFormat::LittleEndian)
    f.write_bytes(32_u32, IO::ByteFormat::LittleEndian)
    f.write_bytes(0xFFFF_u16, IO::ByteFormat::LittleEndian)
    f.write_bytes(0_u16, IO::ByteFormat::LittleEndian)
    f.write_bytes(0xFFFF_u16, IO::ByteFormat::LittleEndian)
    f.write_bytes(0_u16, IO::ByteFormat::LittleEndian)
    16.times { f.write_byte(0_u8) }

    # RT_ICON = 3
    icon_entries.each do |_sz, payload, res_id|
      write_res_entry(f, 3_u16, res_id, 0x0409_u16, payload)
    end

    # RT_GROUP_ICON = 14, ID = 101
    write_res_entry(f, 14_u16, 101_u16, 0x0409_u16, grp_icon)

    # Optional RT_MANIFEST = 24, ID = 1
    if include_manifest
      write_res_entry(f, 24_u16, 1_u16, 0x0409_u16, MANIFEST_XML.to_slice)
    end
  end
  puts "Generated #{out_path} (#{File.size(out_path)} bytes)"
end

icon_sizes = [16, 24, 32, 48, 64, 256]
icon_entries = [] of Tuple(Int32, Bytes, UInt16)
png_256 : Bytes = Bytes.empty

icon_sizes.each_with_index do |sz, idx|
  rgba = rasterize_lapis_logo_rgba(sz)
  payload = if sz == 256
              png_256 = encode_rgba_png(sz, rgba)
              png_256
            else
              build_icon_dib(sz, rgba)
            end
  icon_entries << {sz, payload, (idx + 1).to_u16}
end

grp_icon = build_group_icon_dir(icon_entries)

installer_res_path = File.expand_path("../../rsrc/windows/installer_manifest.res", __DIR__)
cli_icon_res_path = File.expand_path("../../rsrc/windows/lapis_icon.res", __DIR__)
preview_png_path : String? = nil

i = 0
while i < ARGV.size
  if ARGV[i] == "--preview-png" && i + 1 < ARGV.size
    i += 1
    preview_png_path = ARGV[i]
  elsif !ARGV[i].starts_with?("-")
    installer_res_path = ARGV[i]
  end
  i += 1
end

write_res_file(installer_res_path, icon_entries, grp_icon, include_manifest: true)
write_res_file(cli_icon_res_path, icon_entries, grp_icon, include_manifest: false)

if preview = preview_png_path
  FileUtils.mkdir_p(File.dirname(preview))
  File.write(preview, png_256)
  puts "Wrote preview PNG: #{preview} (#{png_256.size} bytes)"
end
