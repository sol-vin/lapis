# Deterministic generator for rsrc/windows/installer_manifest.res
# Produces a standard Windows binary .res file containing:
#   1. RT_MANIFEST (ID 1): Common Controls v6.0.0.0 + PerMonitorV2 DPI + UTF-8 + asInvoker
#   2. RT_ICON (ID 1) + RT_GROUP_ICON (ID 101): Clean 32x32 32-bpp ARGB Lapis Setup Gem Icon
# Can be linked directly by lld-link with zero external rc.exe, mt.exe, or libxml2.

require "file_utils"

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

def write_res_entry(io : IO, type_id : UInt16, name_id : UInt16, lang_id : UInt16, data : Bytes) : Nil
  data_size = data.size.to_u32
  header_size = 32_u32
  io.write_bytes(data_size, IO::ByteFormat::LittleEndian)
  io.write_bytes(header_size, IO::ByteFormat::LittleEndian)
  # Ordinal Type: 0xFFFF followed by type_id
  io.write_bytes(0xFFFF_u16, IO::ByteFormat::LittleEndian)
  io.write_bytes(type_id, IO::ByteFormat::LittleEndian)
  # Ordinal Name: 0xFFFF followed by name_id
  io.write_bytes(0xFFFF_u16, IO::ByteFormat::LittleEndian)
  io.write_bytes(name_id, IO::ByteFormat::LittleEndian)
  # DataVersion (4), MemoryFlags (2), LanguageId (2), Version (4), Characteristics (4)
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

# Build a crisp 32x32 32-bit DIB icon (Lapis deep ultramarine crystal facet gem)
def build_32x32_icon_dib : Bytes
  w = 32
  h = 32
  io = IO::Memory.new
  # BITMAPINFOHEADER (40 bytes); biHeight = h * 2 (XOR + AND masks)
  io.write_bytes(40_u32, IO::ByteFormat::LittleEndian)         # biSize
  io.write_bytes(w.to_i32, IO::ByteFormat::LittleEndian)       # biWidth
  io.write_bytes((h * 2).to_i32, IO::ByteFormat::LittleEndian) # biHeight
  io.write_bytes(1_u16, IO::ByteFormat::LittleEndian)          # biPlanes
  io.write_bytes(32_u16, IO::ByteFormat::LittleEndian)         # biBitCount
  io.write_bytes(0_u32, IO::ByteFormat::LittleEndian)          # biCompression (BI_RGB)
  io.write_bytes((w * h * 4 + h * 4).to_u32, IO::ByteFormat::LittleEndian) # biSizeImage
  io.write_bytes(0_i32, IO::ByteFormat::LittleEndian)          # biXPelsPerMeter
  io.write_bytes(0_i32, IO::ByteFormat::LittleEndian)          # biYPelsPerMeter
  io.write_bytes(0_u32, IO::ByteFormat::LittleEndian)          # biClrUsed
  io.write_bytes(0_u32, IO::ByteFormat::LittleEndian)          # biClrImportant

  # Bottom-up BGRA pixels (y = 31 down to 0 in screen coords -> row 0 is bottom y=31)
  (0...h).each do |row|
    sy = (h - 1) - row
    (0...w).each do |sx|
      # Normalized center distance for faceted hexagonal Lapis gem
      dx = (sx.to_f - 15.5).abs
      dy = (sy.to_f - 15.5).abs
      dist = dx * 0.85 + dy * 0.65
      if dist <= 12.8 && dx <= 13.5 && dy <= 14.5
        edge_alpha = ((13.2 - dist) * 255.0).clamp(64.0, 255.0).to_u8
        # Facet shading: top-left highlight, rich Lapis Lazuli blue core, gold fleck accent
        shade = (1.0 - (sx + sy).to_f / 62.0)
        if dx + dy < 6.5
          # Bright azure inner table
          r = (45.0 + 75.0 * shade).clamp(0.0, 255.0).to_u8
          g = (120.0 + 95.0 * shade).clamp(0.0, 255.0).to_u8
          b = (235.0 + 20.0 * shade).clamp(0.0, 255.0).to_u8
        elsif sx < 16 && sy < 16
          # Top-left sunlit facet
          r = (35.0 + 60.0 * shade).clamp(0.0, 255.0).to_u8
          g = (95.0 + 85.0 * shade).clamp(0.0, 255.0).to_u8
          b = (215.0 + 35.0 * shade).clamp(0.0, 255.0).to_u8
        else
          # Deep ultramarine lower-right facet
          r = (18.0 + 30.0 * shade).clamp(0.0, 255.0).to_u8
          g = (52.0 + 48.0 * shade).clamp(0.0, 255.0).to_u8
          b = (158.0 + 45.0 * shade).clamp(0.0, 255.0).to_u8
        end
        io.write_byte(b)
        io.write_byte(g)
        io.write_byte(r)
        io.write_byte(edge_alpha)
      else
        io.write_bytes(0_u32, IO::ByteFormat::LittleEndian)
      end
    end
  end

  # 1-bpp AND mask (32 bits = 4 bytes per row, 0 = opaque/alpha-channel controlled)
  (h * 4).times { io.write_byte(0_u8) }
  io.to_slice
end

def build_group_icon_dir(icon_dib_size : UInt32, icon_res_id : UInt16) : Bytes
  io = IO::Memory.new
  # GRPICONDIR (6 bytes)
  io.write_bytes(0_u16, IO::ByteFormat::LittleEndian) # idReserved
  io.write_bytes(1_u16, IO::ByteFormat::LittleEndian) # idType = 1 (Icon)
  io.write_bytes(1_u16, IO::ByteFormat::LittleEndian) # idCount = 1
  # GRPICONDIRENTRY (14 bytes)
  io.write_byte(32_u8)                                           # bWidth
  io.write_byte(32_u8)                                           # bHeight
  io.write_byte(0_u8)                                            # bColorCount
  io.write_byte(0_u8)                                            # bReserved
  io.write_bytes(1_u16, IO::ByteFormat::LittleEndian)            # wPlanes
  io.write_bytes(32_u16, IO::ByteFormat::LittleEndian)           # wBitCount
  io.write_bytes(icon_dib_size, IO::ByteFormat::LittleEndian)    # dwBytesInRes
  io.write_bytes(icon_res_id, IO::ByteFormat::LittleEndian)      # nID
  io.to_slice
end

out_path = ARGV[0]? || File.expand_path("../../rsrc/windows/installer_manifest.res", __DIR__)
FileUtils.mkdir_p(File.dirname(out_path))

File.open(out_path, "wb") do |f|
  # Canonical 32-byte null resource header:
  # DataSize=0, HeaderSize=32, Type=0xFFFF,0x0000, Name=0xFFFF,0x0000, rest=0
  f.write_bytes(0_u32, IO::ByteFormat::LittleEndian)
  f.write_bytes(32_u32, IO::ByteFormat::LittleEndian)
  f.write_bytes(0xFFFF_u16, IO::ByteFormat::LittleEndian)
  f.write_bytes(0_u16, IO::ByteFormat::LittleEndian)
  f.write_bytes(0xFFFF_u16, IO::ByteFormat::LittleEndian)
  f.write_bytes(0_u16, IO::ByteFormat::LittleEndian)
  16.times { f.write_byte(0_u8) }

  # 1. RT_ICON = 3, ID = 1
  icon_dib = build_32x32_icon_dib
  write_res_entry(f, 3_u16, 1_u16, 0x0409_u16, icon_dib)

  # 2. RT_GROUP_ICON = 14, ID = 101
  grp_icon = build_group_icon_dir(icon_dib.size.to_u32, 1_u16)
  write_res_entry(f, 14_u16, 101_u16, 0x0409_u16, grp_icon)

  # 3. RT_MANIFEST = 24, CREATEPROCESS_MANIFEST_RESOURCE_ID = 1
  write_res_entry(f, 24_u16, 1_u16, 0x0409_u16, MANIFEST_XML.to_slice)
end

puts "Generated #{out_path} (#{File.size(out_path)} bytes)"
