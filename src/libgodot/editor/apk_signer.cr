# =============================================================================
# Lapis Pure-Crystal 16KB ZIP Aligner & APK Signature Scheme v2 Signer
# =============================================================================
# Zero external dependencies: no Java, no `apksigner`, no `zipalign`, no OpenSSL,
# no `libgmp`, and no OS subprocesses (`execve`).
#
# Designed for:
#   1. On-device Godot Android Editor APK packaging (`SELinux` blocks `execve`
#      and Android ships without OpenSSL / JDK).
#   2. Desktop/CI fallback when Java `apksigner` or Android SDK `zipalign` is
#      not installed.
#
# Implements:
#   - Android 15/16 16KB (`16384`-byte) uncompressed `.so` Local File Header
#     alignment + 4-byte alignment for other uncompressed `STORE` entries using
#     the AOSP `0xD935` alignment extra field.
#   - Android APK Signature Scheme v2 (`APK Sig Block 42`, ID `0x7109871a`,
#     `VERITY_PADDING_BLOCK_ID = 0x42726577` 4096-byte block alignment) with
#     1 MB chunked `SHA-256` (`0xa5` / `0x5a` Merkle framing) and `0x0103`
#     (`RSASSA-PKCS1-v1_5` with `SHA2-256`) 2048-bit limb modular arithmetic
#     plus runtime public-key self-verification (`s^65537 mod n == EM`).
# =============================================================================

require "base64"

module Lapis
  module ApkSigner
    ZIP_LFH_SIG  = 0x04034b50_u32
    ZIP_CDH_SIG  = 0x02014b50_u32
    ZIP_EOCD_SIG = 0x06054b50_u32

    ANDROID_ALIGN_EXTRA_ID  =     0xD935_u16
    APK_SIG_SCHEME_V2_ID    = 0x7109871a_u32
    VERITY_PADDING_BLOCK_ID = 0x42726577_u32
    SIG_RSA_PKCS1_V15_SHA256 =    0x0103_u32
    APK_SIG_BLOCK_MAGIC     = "APK Sig Block 42"
    CHUNK_SIZE              = 1_048_576 # 1 MB (1 << 20)

    # ASN.1 DER DigestInfo prefix for SHA-256 (RFC 8017 Section 9.2)
    SHA256_DIGEST_INFO_PREFIX = Bytes[
      0x30, 0x31, 0x30, 0x0d, 0x06, 0x09, 0x60, 0x86, 0x48, 0x01,
      0x65, 0x03, 0x04, 0x02, 0x01, 0x05, 0x00, 0x04, 0x20,
    ]

    # Built-in 2048-bit RSA Android Debug Keypair & X.509 v3 Certificate
    # Subject: CN=Android Debug, O=Android, C=US
    DEFAULT_DEBUG_MOD_HEX = "cc3b26b6e7e7762fa791d57e15a5446eb7ea7235c623573e21a669748a8f2402cdd20b1b2e903758203622359f7c08cc357dea9ca8cd6ac6e87627913e1f90851faf84cf127abc2c98563332118f7715ccae876a2bfe344269db37994371b6254042c94ccd1f8579cf917bfe7c47632ac9c7e5f5497d1d389488986aa3a35a69d05d1bd040fe0069cd6ee1f49e8655fa95b8625f7098bb47aeb01e9c4d3d9c2e078f3c097c02f938ac02271b0d79b35d7e81b37a820a3d0aa878c8e071eb81e39652a942fdc0436bd96ead1bf9a9198af493d1253b6e9fdac7a5869d7ee3093dccf6b8b96781ad19faa99db10d2976f47e631bb044b4a888015521b1c31f43cd"
    DEFAULT_DEBUG_D_HEX   = "2811ddf36a760f09e4087898fb91b8a6b97669f0937ea916135f9556ac7dcf9cae39acfca90ada14f402f2fccedcf4d3ee15d5a3657a221e430b3591a95ce38bbeeefeb16b08822584c0fadbf2b69170893f5fe9ac967c35e0938669cf61fed0f9b5f0cd5cfc778172007311b7dc00c0ab24c98131e93683bc9ebd3ac4fede94c4df181d9f0616bb73488fa90c9a58798532e006b4103a809bbfeedd0722a797e4a1b581d8ec59befcb2bea4d0e6f13bc61ecb2a3a6840c634b8503ae7643ebec51aa0ed1a8faf2ef63266c1454261b15de2fcc4d6a4470b117cf19d3688a870bba5ded8e724e302eeb8ff5be448caadf4ea2119514fda89f88e973a630b62b1"
    DEFAULT_DEBUG_SPKI_B64 = "MIIBIjANBgkqhkiG9w0BAQEFAAOCAQ8AMIIBCgKCAQEAzDsmtufndi+nkdV+FaVEbrfqcjXGI1c+IaZpdIqPJALN0gsbLpA3WCA2IjWffAjMNX3qnKjNasbodieRPh+QhR+vhM8SerwsmFYzMhGPdxXMrodqK/40QmnbN5lDcbYlQELJTM0fhXnPkXv+fEdjKsnH5fVJfR04lIiYaqOjWmnQXRvQQP4Aac1u4fSehlX6lbhiX3CYu0eusB6cTT2cLgePPAl8Avk4rAInGw15s11+gbN6ggo9Cqh4yOBx64HjllKpQv3AQ2vZbq0b+akZivST0SU7bp/ax6WGnX7jCT3M9ri5Z4GtGfqpnbENKXb0fmMbsES0qIgBVSGxwx9DzQIDAQAB"
    DEFAULT_DEBUG_CERT_B64 = "MIIDEzCCAfugAwIBAgIIYSgGbvEmf8kwDQYJKoZIhvcNAQELBQAwNzELMAkGA1UEBhMCVVMxEDAOBgNVBAoTB0FuZHJvaWQxFjAUBgNVBAMTDUFuZHJvaWQgRGVidWcwIBcNMjYxMTMwMjMzOTA4WhgPMjA1NjExMjIyMzM5MDhaMDcxCzAJBgNVBAYTAlVTMRAwDgYDVQQKEwdBbmRyb2lkMRYwFAYDVQQDEw1BbmRyb2lkIERlYnVnMIIBIjANBgkqhkiG9w0BAQEFAAOCAQ8AMIIBCgKCAQEAzDsmtufndi+nkdV+FaVEbrfqcjXGI1c+IaZpdIqPJALN0gsbLpA3WCA2IjWffAjMNX3qnKjNasbodieRPh+QhR+vhM8SerwsmFYzMhGPdxXMrodqK/40QmnbN5lDcbYlQELJTM0fhXnPkXv+fEdjKsnH5fVJfR04lIiYaqOjWmnQXRvQQP4Aac1u4fSehlX6lbhiX3CYu0eusB6cTT2cLgePPAl8Avk4rAInGw15s11+gbN6ggo9Cqh4yOBx64HjllKpQv3AQ2vZbq0b+akZivST0SU7bp/ax6WGnX7jCT3M9ri5Z4GtGfqpnbENKXb0fmMbsES0qIgBVSGxwx9DzQIDAQABoyEwHzAdBgNVHQ4EFgQUhPg41jAkXH7tErlXCV5IoZPCkdwwDQYJKoZIhvcNAQELBQADggEBABOyz20yVK5/8n07DcUp3ZwnQRa+6SGWaW+OnDxQwkB1C0GzUfsctRON5o79Z0czLoyjexwPlOYDaD9tAVa47t3jHEBMxWMq8hjMApac8lppcoG2+xFZGh9vrlJ5Zvbpt8jPt8KwU17Yf1iAKBACTaWIJ/5TAoaln4XxT7AbHsbcwQLRMYfDkvk4K9ERdUqxBd9LQVnWzE78PccBU9rpBD5ThVlQnk/pYR3/bw4+sPxfmFu5U3Xv0dOh+sQr2TKO6nYhEAwgw6Mv7jJWePnuw3PgrR4j3W6+cYQU7wjHT984Mi+3h9Xj7pf6F2XLAL/TIWBcgIc1RxXlSSgRK8vH9TA="

    struct SigningCredentials
      getter modulus_be : Bytes
      getter private_exp_be : Bytes
      getter spki_der : Bytes
      getter cert_der : Bytes

      def initialize(@modulus_be : Bytes, @private_exp_be : Bytes, @spki_der : Bytes, @cert_der : Bytes)
      end

      def self.default_debug : SigningCredentials
        new(
          DEFAULT_DEBUG_MOD_HEX.hexbytes,
          DEFAULT_DEBUG_D_HEX.hexbytes,
          Base64.decode(DEFAULT_DEBUG_SPKI_B64),
          Base64.decode(DEFAULT_DEBUG_CERT_B64)
        )
      end
    end

    private record CdEntry,
      version_made_by : UInt16,
      version_needed : UInt16,
      gp_flags : UInt16,
      method : UInt16,
      mod_time : UInt16,
      mod_date : UInt16,
      crc32 : UInt32,
      comp_size : UInt32,
      uncomp_size : UInt32,
      disk_start : UInt16,
      int_attrs : UInt16,
      ext_attrs : UInt32,
      lfh_offset : UInt32,
      name_bytes : Bytes,
      cd_extra : Bytes,
      comment : Bytes

    # Aligns uncompressed `.so` entries to 16KB (`16384` bytes) and all other
    # uncompressed (`STORE`) entries to 4 bytes, strips any legacy JAR `META-INF/*.SF|*.RSA|*.DSA`
    # v1 signature files if requested, and signs the APK with APK Signature Scheme v2.
    def self.align_and_sign_apk(
      input_apk : String | Path,
      output_apk : String | Path,
      credentials : SigningCredentials = SigningCredentials.default_debug,
      so_page_align : UInt32 = 16384_u32,
    ) : Nil
      raw = File.open(input_apk.to_s, "rb") { |f| f.getb_to_end }
      aligned = align_zip_bytes(raw, so_page_align: so_page_align, strip_v1_sigs: true)
      signed = sign_aligned_zip_v2(aligned, credentials)
      tmp_out = "#{output_apk}.tmp_sign"
      File.open(tmp_out, "wb") { |f| f.write(signed) }
      File.rename(tmp_out, output_apk.to_s)
    end

    # Pure-Crystal `zipalign -P 16 4` implementation over an in-memory ZIP buffer.
    def self.align_zip_bytes(
      zip_bytes : Bytes,
      so_page_align : UInt32 = 16384_u32,
      strip_v1_sigs : Bool = false,
    ) : Bytes
      eocd_off = find_eocd_offset(zip_bytes)
      total_entries = read_u16_le(zip_bytes, eocd_off + 10)
      cd_size = read_u32_le(zip_bytes, eocd_off + 12)
      cd_off = read_u32_le(zip_bytes, eocd_off + 16)

      entries = Array(CdEntry).new(total_entries.to_i)
      pos = cd_off.to_i
      cd_end = pos + cd_size.to_i
      while pos < cd_end && entries.size < total_entries
        sig = read_u32_le(zip_bytes, pos)
        raise "Invalid ZIP Central Directory header signature at #{pos}" unless sig == ZIP_CDH_SIG

        v_made = read_u16_le(zip_bytes, pos + 4)
        v_need = read_u16_le(zip_bytes, pos + 6)
        gp = read_u16_le(zip_bytes, pos + 8)
        meth = read_u16_le(zip_bytes, pos + 10)
        mtime = read_u16_le(zip_bytes, pos + 12)
        mdate = read_u16_le(zip_bytes, pos + 14)
        crc = read_u32_le(zip_bytes, pos + 16)
        csz = read_u32_le(zip_bytes, pos + 20)
        usz = read_u32_le(zip_bytes, pos + 24)
        nlen = read_u16_le(zip_bytes, pos + 28).to_i
        xlen = read_u16_le(zip_bytes, pos + 30).to_i
        clen = read_u16_le(zip_bytes, pos + 32).to_i
        dsk = read_u16_le(zip_bytes, pos + 34)
        iattr = read_u16_le(zip_bytes, pos + 36)
        eattr = read_u32_le(zip_bytes, pos + 38)
        loff = read_u32_le(zip_bytes, pos + 42)

        hdr_end = pos + 46
        name_b = zip_bytes[hdr_end, nlen]
        extra_b = zip_bytes[hdr_end + nlen, xlen]
        comm_b = zip_bytes[hdr_end + nlen + xlen, clen]
        pos = hdr_end + nlen + xlen + clen

        if strip_v1_sigs
          name_str = String.new(name_b)
          if name_str.starts_with?("META-INF/") &&
             (name_str.ends_with?(".SF") || name_str.ends_with?(".RSA") || name_str.ends_with?(".DSA") || name_str.ends_with?(".EC") || name_str == "META-INF/MANIFEST.MF")
            next
          end
        end

        entries << CdEntry.new(
          v_made, v_need, gp, meth, mtime, mdate, crc, csz, usz,
          dsk, iattr, eattr, loff, name_b, extra_b, comm_b
        )
      end

      # Sort by original local header offset to preserve archive layout order
      entries.sort_by!(&.lfh_offset)

      out_io = IO::Memory.new(zip_bytes.size + 65536)
      new_offsets = Array(UInt32).new(entries.size, 0_u32)
      cleaned_gp_flags = Array(UInt16).new(entries.size, 0_u16)

      entries.each_with_index do |ent, idx|
        lfh_pos = ent.lfh_offset.to_i
        lfh_sig = read_u32_le(zip_bytes, lfh_pos)
        raise "Invalid ZIP Local File Header signature at #{lfh_pos}" unless lfh_sig == ZIP_LFH_SIG

        lfh_nlen = read_u16_le(zip_bytes, lfh_pos + 26).to_i
        lfh_xlen = read_u16_le(zip_bytes, lfh_pos + 28).to_i
        orig_lfh_extra = zip_bytes[lfh_pos + 30 + lfh_nlen, lfh_xlen]
        data_pos = lfh_pos + 30 + lfh_nlen + lfh_xlen
        file_data = zip_bytes[data_pos, ent.comp_size.to_i]

        clean_extra = strip_align_extra_field(orig_lfh_extra)
        new_lfh_off = out_io.pos.to_u32
        new_offsets[idx] = new_lfh_off

        # Clear data-descriptor bit (bit 3) since authoritative CRC & sizes are written directly in LFH
        clean_gp = ent.gp_flags & (~0x0008_u16)
        cleaned_gp_flags[idx] = clean_gp

        final_extra = if ent.method == 0_u16
                        name_s = String.new(ent.name_bytes)
                        align = name_s.ends_with?(".so") ? so_page_align.to_u64 : 4_u64
                        unpadded_data_start = new_lfh_off.to_u64 + 30_u64 + ent.name_bytes.size.to_u64 + clean_extra.size.to_u64
                        rem = unpadded_data_start % align
                        if rem == 0_u64
                          clean_extra
                        else
                          pad = (align - rem).to_i32
                          while pad < 6
                            pad += align.to_i32
                          end
                          build_aligned_extra(clean_extra, pad, align.to_u16)
                        end
                      else
                        clean_extra
                      end

        write_u32_le(out_io, ZIP_LFH_SIG)
        write_u16_le(out_io, ent.version_needed)
        write_u16_le(out_io, clean_gp)
        write_u16_le(out_io, ent.method)
        write_u16_le(out_io, ent.mod_time)
        write_u16_le(out_io, ent.mod_date)
        write_u32_le(out_io, ent.crc32)
        write_u32_le(out_io, ent.comp_size)
        write_u32_le(out_io, ent.uncomp_size)
        write_u16_le(out_io, ent.name_bytes.size.to_u16)
        write_u16_le(out_io, final_extra.size.to_u16)
        out_io.write(ent.name_bytes)
        out_io.write(final_extra)
        out_io.write(file_data)
      end

      new_cd_off = out_io.pos.to_u32
      entries.each_with_index do |ent, idx|
        write_u32_le(out_io, ZIP_CDH_SIG)
        write_u16_le(out_io, ent.version_made_by)
        write_u16_le(out_io, ent.version_needed)
        write_u16_le(out_io, cleaned_gp_flags[idx])
        write_u16_le(out_io, ent.method)
        write_u16_le(out_io, ent.mod_time)
        write_u16_le(out_io, ent.mod_date)
        write_u32_le(out_io, ent.crc32)
        write_u32_le(out_io, ent.comp_size)
        write_u32_le(out_io, ent.uncomp_size)
        write_u16_le(out_io, ent.name_bytes.size.to_u16)
        write_u16_le(out_io, ent.cd_extra.size.to_u16)
        write_u16_le(out_io, ent.comment.size.to_u16)
        write_u16_le(out_io, ent.disk_start)
        write_u16_le(out_io, ent.int_attrs)
        write_u32_le(out_io, ent.ext_attrs)
        write_u32_le(out_io, new_offsets[idx])
        out_io.write(ent.name_bytes)
        out_io.write(ent.cd_extra)
        out_io.write(ent.comment)
      end
      new_cd_size = out_io.pos.to_u32 - new_cd_off

      # Write clean 22-byte EOCD (comment length = 0)
      write_u32_le(out_io, ZIP_EOCD_SIG)
      write_u16_le(out_io, 0_u16)
      write_u16_le(out_io, 0_u16)
      write_u16_le(out_io, entries.size.to_u16)
      write_u16_le(out_io, entries.size.to_u16)
      write_u32_le(out_io, new_cd_size)
      write_u32_le(out_io, new_cd_off)
      write_u16_le(out_io, 0_u16)

      out_io.to_slice
    end

    # Signs an aligned ZIP buffer using APK Signature Scheme v2 (`0x7109871a`).
    def self.sign_aligned_zip_v2(
      aligned_zip : Bytes,
      credentials : SigningCredentials = SigningCredentials.default_debug,
    ) : Bytes
      eocd_off = find_eocd_offset(aligned_zip)
      cd_size = read_u32_le(aligned_zip, eocd_off + 12).to_i
      cd_off = read_u32_le(aligned_zip, eocd_off + 16).to_i
      raise "Unexpected ZIP layout: Central Directory does not immediately precede EOCD" unless cd_off + cd_size == eocd_off

      section_entries = aligned_zip[0, cd_off]
      section_cd = aligned_zip[cd_off, cd_size]
      section_eocd_for_digest = Bytes.new(aligned_zip.size - eocd_off)
      section_eocd_for_digest.copy_from(aligned_zip[eocd_off, aligned_zip.size - eocd_off])
      # Ensure EOCD CD offset equals APK Signing Block offset (`cd_off`) during digest calculation
      put_u32_le(section_eocd_for_digest, 16, cd_off.to_u32)

      top_digest = compute_apk_v2_chunked_sha256({section_entries, section_cd, section_eocd_for_digest})

      # Build v2 `signed_data`: lp(digests) || lp(certificates) || lp(additional_attributes)
      digest_entry = build_bytes do |io|
        write_u32_le(io, SIG_RSA_PKCS1_V15_SHA256)
        write_lp_bytes(io, top_digest)
      end
      digests_seq = build_bytes { |io| write_lp_bytes(io, digest_entry) }
      certs_seq = build_bytes { |io| write_lp_bytes(io, credentials.cert_der) }
      empty_attrs = Bytes.empty

      signed_data = build_bytes do |io|
        write_lp_bytes(io, digests_seq)
        write_lp_bytes(io, certs_seq)
        write_lp_bytes(io, empty_attrs)
      end

      # Sign `signed_data` with RSASSA-PKCS1-v1_5 SHA-256 (`0x0103`)
      sig_bytes = rsa_sign_pkcs1_v15_sha256(signed_data, credentials.modulus_be, credentials.private_exp_be)

      sig_entry = build_bytes do |io|
        write_u32_le(io, SIG_RSA_PKCS1_V15_SHA256)
        write_lp_bytes(io, sig_bytes)
      end
      sigs_seq = build_bytes { |io| write_lp_bytes(io, sig_entry) }

      signer = build_bytes do |io|
        write_lp_bytes(io, signed_data)
        write_lp_bytes(io, sigs_seq)
        write_lp_bytes(io, credentials.spki_der)
      end
      signers_seq = build_bytes { |io| write_lp_bytes(io, signer) }
      v2_block_value = build_bytes { |io| write_lp_bytes(io, signers_seq) }

      # Assemble APK Signing Block padded to a multiple of 4096 bytes via VERITY_PADDING_BLOCK_ID
      signing_block = build_apk_signing_block_4k(APK_SIG_SCHEME_V2_ID, v2_block_value)

      new_cd_off = (cd_off + signing_block.size).to_u32
      final_eocd = Bytes.new(section_eocd_for_digest.size)
      final_eocd.copy_from(section_eocd_for_digest)
      put_u32_le(final_eocd, 16, new_cd_off)

      out = IO::Memory.new(section_entries.size + signing_block.size + section_cd.size + final_eocd.size)
      out.write(section_entries)
      out.write(signing_block)
      out.write(section_cd)
      out.write(final_eocd)
      out.to_slice
    end

    # Computes the APK Signature Scheme v2/v3 1 MB Merkle-style SHA-256 digest.
    def self.compute_apk_v2_chunked_sha256(sections : Tuple(Bytes, Bytes, Bytes)) : Bytes
      chunk_digests = IO::Memory.new
      chunk_count = 0_u32
      hdr5 = Bytes.new(5)
      hdr5[0] = 0xa5_u8

      sections.each do |sec|
        offset = 0
        while offset < sec.size
          len = Math.min(CHUNK_SIZE, sec.size - offset)
          put_u32_le(hdr5, 1, len.to_u32)
          d = PureSHA256.new
          d.update(hdr5)
          d.update(sec[offset, len])
          chunk_digests.write(d.final)
          chunk_count += 1_u32
          offset += len
        end
      end

      top_hdr = Bytes.new(5)
      top_hdr[0] = 0x5a_u8
      put_u32_le(top_hdr, 1, chunk_count)
      top = PureSHA256.new
      top.update(top_hdr)
      top.update(chunk_digests.to_slice)
      top.final
    end

    # Pure-Crystal RSASSA-PKCS1-v1_5 with SHA-256 (`0x0103`) signer + runtime public-key verifier.
    def self.rsa_sign_pkcs1_v15_sha256(message : Bytes, modulus_be : Bytes, private_exp_be : Bytes) : Bytes
      k = modulus_be.size
      raise "RSA modulus too short (#{k} bytes)" if k < 64

      msg_hash = PureSHA256.digest(message)
      t_len = SHA256_DIGEST_INFO_PREFIX.size + msg_hash.size # 19 + 32 = 51 bytes
      ps_len = k - t_len - 3
      raise "Invalid PKCS#1 v1.5 padding length" if ps_len < 8

      em = Bytes.new(k, 0xff_u8)
      em[0] = 0x00_u8
      em[1] = 0x01_u8
      em[2 + ps_len] = 0x00_u8
      em[3 + ps_len, SHA256_DIGEST_INFO_PREFIX.size].copy_from(SHA256_DIGEST_INFO_PREFIX)
      em[3 + ps_len + SHA256_DIGEST_INFO_PREFIX.size, msg_hash.size].copy_from(msg_hash)

      sig = BigUIntLimbs.mod_pow_be(em, private_exp_be, modulus_be, k)

      # Mathematical self-verification: sig^65537 mod n MUST equal EM!
      e_be = Bytes[0x01, 0x00, 0x01] # 65537
      recovered = BigUIntLimbs.mod_pow_be(sig, e_be, modulus_be, k)
      raise "RSA PKCS#1 v1.5 self-verification failed!" unless recovered == em

      sig
    end

    private def self.build_apk_signing_block_4k(scheme_id : UInt32, scheme_val : Bytes) : Bytes
      # Pair 1: uint64_le(4 + val.size) || uint32_le(scheme_id) || scheme_val
      pair1_len = 8 + 4 + scheme_val.size
      # Overhead outside pairs: 8 (leading size) + 8 (trailing size) + 16 (magic) = 32 bytes
      base_total = 32 + pair1_len
      rem = base_total % 4096
      pad_pair_bytes = if rem == 0
                         Bytes.empty
                       else
                         need = 4096 - rem
                         # A padding pair needs at least 12 bytes (8-byte len + 4-byte ID)
                         need += 4096 if need < 12
                         pad_val_len = need - 12
                         build_bytes do |io|
                           write_u64_le(io, (4 + pad_val_len).to_u64)
                           write_u32_le(io, VERITY_PADDING_BLOCK_ID)
                           io.write(Bytes.new(pad_val_len, 0_u8))
                         end
                       end

      # size_of_block excludes the first 8-byte size field
      size_of_block = (pair1_len + pad_pair_bytes.size + 8 + 16).to_u64
      build_bytes do |io|
        write_u64_le(io, size_of_block)
        write_u64_le(io, (4 + scheme_val.size).to_u64)
        write_u32_le(io, scheme_id)
        io.write(scheme_val)
        io.write(pad_pair_bytes) unless pad_pair_bytes.empty?
        write_u64_le(io, size_of_block)
        io.write(APK_SIG_BLOCK_MAGIC.to_slice)
      end
    end

    private def self.strip_align_extra_field(extra : Bytes) : Bytes
      return extra if extra.empty?
      buf = IO::Memory.new(extra.size)
      pos = 0
      while pos + 4 <= extra.size
        hdr_id = read_u16_le(extra, pos)
        data_sz = read_u16_le(extra, pos + 2).to_i
        if pos + 4 + data_sz > extra.size
          # Preserve trailing unstructured bytes if any
          buf.write(extra[pos, extra.size - pos])
          break
        end
        if hdr_id != ANDROID_ALIGN_EXTRA_ID
          buf.write(extra[pos, 4 + data_sz])
        end
        pos += 4 + data_sz
      end
      buf.to_slice
    end

    private def self.build_aligned_extra(clean_extra : Bytes, pad_total : Int32, align : UInt16) : Bytes
      buf = IO::Memory.new(clean_extra.size + pad_total)
      buf.write(clean_extra) unless clean_extra.empty?
      write_u16_le(buf, ANDROID_ALIGN_EXTRA_ID)
      write_u16_le(buf, (pad_total - 4).to_u16)
      write_u16_le(buf, align)
      zeros = pad_total - 6
      buf.write(Bytes.new(zeros, 0_u8)) if zeros > 0
      buf.to_slice
    end

    private def self.find_eocd_offset(buf : Bytes) : Int32
      raise "ZIP buffer too small (#{buf.size} bytes)" if buf.size < 22
      min_off = Math.max(0, buf.size - 65557)
      pos = buf.size - 22
      while pos >= min_off
        if read_u32_le(buf, pos) == ZIP_EOCD_SIG
          comment_len = read_u16_le(buf, pos + 20).to_i
          if pos + 22 + comment_len == buf.size
            return pos
          end
        end
        pos -= 1
      end
      raise "ZIP End of Central Directory (EOCD) record not found"
    end

    private def self.build_bytes(& : IO::Memory ->) : Bytes
      io = IO::Memory.new
      yield io
      io.to_slice
    end

    private def self.write_lp_bytes(io : IO, slice : Bytes) : Nil
      write_u32_le(io, slice.size.to_u32)
      io.write(slice) unless slice.empty?
    end

    @[AlwaysInline]
    private def self.read_u16_le(b : Bytes, off : Int) : UInt16
      b[off].to_u16 | (b[off + 1].to_u16 << 8)
    end

    @[AlwaysInline]
    private def self.read_u32_le(b : Bytes, off : Int) : UInt32
      b[off].to_u32 | (b[off + 1].to_u32 << 8) | (b[off + 2].to_u32 << 16) | (b[off + 3].to_u32 << 24)
    end

    @[AlwaysInline]
    private def self.put_u32_le(b : Bytes, off : Int, v : UInt32) : Nil
      b[off] = (v & 0xff_u32).to_u8
      b[off + 1] = ((v >> 8) & 0xff_u32).to_u8
      b[off + 2] = ((v >> 16) & 0xff_u32).to_u8
      b[off + 3] = ((v >> 24) & 0xff_u32).to_u8
    end

    @[AlwaysInline]
    private def self.write_u16_le(io : IO, v : UInt16) : Nil
      io.write_byte((v & 0xff_u16).to_u8)
      io.write_byte(((v >> 8) & 0xff_u16).to_u8)
    end

    @[AlwaysInline]
    private def self.write_u32_le(io : IO, v : UInt32) : Nil
      io.write_byte((v & 0xff_u32).to_u8)
      io.write_byte(((v >> 8) & 0xff_u32).to_u8)
      io.write_byte(((v >> 16) & 0xff_u32).to_u8)
      io.write_byte(((v >> 24) & 0xff_u32).to_u8)
    end

    @[AlwaysInline]
    private def self.write_u64_le(io : IO, v : UInt64) : Nil
      write_u32_le(io, (v & 0xffff_ffff_u64).to_u32)
      write_u32_le(io, ((v >> 32) & 0xffff_ffff_u64).to_u32)
    end

    # Self-contained FIPS 180-4 SHA-256 implementation (zero OpenSSL / LibCrypto dependency)
    class PureSHA256
      K256 = StaticArray[
        0x428a2f98_u32, 0x71374491_u32, 0xb5c0fbcf_u32, 0xe9b5dba5_u32,
        0x3956c25b_u32, 0x59f111f1_u32, 0x923f82a4_u32, 0xab1c5ed5_u32,
        0xd807aa98_u32, 0x12835b01_u32, 0x243185be_u32, 0x550c7dc3_u32,
        0x72be5d74_u32, 0x80deb1fe_u32, 0x9bdc06a7_u32, 0xc19bf174_u32,
        0xe49b69c1_u32, 0xefbe4786_u32, 0x0fc19dc6_u32, 0x240ca1cc_u32,
        0x2de92c6f_u32, 0x4a7484aa_u32, 0x5cb0a9dc_u32, 0x76f988da_u32,
        0x983e5152_u32, 0xa831c66d_u32, 0xb00327c8_u32, 0xbf597fc7_u32,
        0xc6e00bf3_u32, 0xd5a79147_u32, 0x06ca6351_u32, 0x14292967_u32,
        0x27b70a85_u32, 0x2e1b2138_u32, 0x4d2c6dfc_u32, 0x53380d13_u32,
        0x650a7354_u32, 0x766a0abb_u32, 0x81c2c92e_u32, 0x92722c85_u32,
        0xa2bfe8a1_u32, 0xa81a664b_u32, 0xc24b8b70_u32, 0xc76c51a3_u32,
        0xd192e819_u32, 0xd6990624_u32, 0xf40e3585_u32, 0x106aa070_u32,
        0x19a4c116_u32, 0x1e376c08_u32, 0x2748774c_u32, 0x34b0bcb5_u32,
        0x391c0cb3_u32, 0x4ed8aa4a_u32, 0x5b9cca4f_u32, 0x682e6ff3_u32,
        0x748f82ee_u32, 0x78a5636f_u32, 0x84c87814_u32, 0x8cc70208_u32,
        0x90befffa_u32, 0xa4506ceb_u32, 0xbef9a3f7_u32, 0xc67178f2_u32,
      ]

      @h : StaticArray(UInt32, 8) = StaticArray[
        0x6a09e667_u32, 0xbb67ae85_u32, 0x3c6ef372_u32, 0xa54ff53a_u32,
        0x510e527f_u32, 0x9b05688c_u32, 0x1f83d9ab_u32, 0x5be0cd19_u32,
      ]
      @buf : StaticArray(UInt8, 64) = StaticArray(UInt8, 64).new(0_u8)
      @buf_len : Int32 = 0
      @total_bytes : UInt64 = 0_u64

      def self.digest(data : Bytes) : Bytes
        d = new
        d.update(data)
        d.final
      end

      def update(data : Bytes) : Nil
        return if data.empty?
        @total_bytes &+= data.size.to_u64
        pos = 0
        rem = data.size

        if @buf_len > 0
          take = Math.min(64 - @buf_len, rem)
          (@buf.to_unsafe + @buf_len).copy_from(data.to_unsafe, take)
          @buf_len += take
          pos += take
          rem -= take
          if @buf_len == 64
            compress_block(@buf.to_unsafe)
            @buf_len = 0
          end
        end

        while rem >= 64
          compress_block(data.to_unsafe + pos)
          pos += 64
          rem -= 64
        end

        if rem > 0
          @buf.to_unsafe.copy_from(data.to_unsafe + pos, rem)
          @buf_len = rem
        end
      end

      def final : Bytes
        bit_len = @total_bytes &* 8_u64
        @buf[@buf_len] = 0x80_u8
        @buf_len += 1

        if @buf_len > 56
          (@buf_len...64).each { |i| @buf[i] = 0_u8 }
          compress_block(@buf.to_unsafe)
          @buf_len = 0
        end

        (@buf_len...56).each { |i| @buf[i] = 0_u8 }
        8.times do |i|
          @buf[56 + i] = ((bit_len >> (56 - i * 8)) & 0xff_u64).to_u8
        end
        compress_block(@buf.to_unsafe)

        digest_out = Bytes.new(32)
        8.times do |i|
          v = @h[i]
          base = i * 4
          digest_out[base] = ((v >> 24) & 0xff_u32).to_u8
          digest_out[base + 1] = ((v >> 16) & 0xff_u32).to_u8
          digest_out[base + 2] = ((v >> 8) & 0xff_u32).to_u8
          digest_out[base + 3] = (v & 0xff_u32).to_u8
        end
        digest_out
      end

      @[AlwaysInline]
      private def rotr(x : UInt32, n : Int32) : UInt32
        (x >> n) | (x << (32 - n))
      end

      private def compress_block(blk : UInt8*) : Nil
        w = uninitialized StaticArray(UInt32, 64)
        16.times do |i|
          off = i * 4
          w[i] = (blk[off].to_u32 << 24) | (blk[off + 1].to_u32 << 16) | (blk[off + 2].to_u32 << 8) | blk[off + 3].to_u32
        end
        16.upto(63) do |i|
          s0 = rotr(w[i - 15], 7) ^ rotr(w[i - 15], 18) ^ (w[i - 15] >> 3)
          s1 = rotr(w[i - 2], 17) ^ rotr(w[i - 2], 19) ^ (w[i - 2] >> 10)
          w[i] = w[i - 16] &+ s0 &+ w[i - 7] &+ s1
        end

        a = @h[0]
        b = @h[1]
        c = @h[2]
        d = @h[3]
        e = @h[4]
        f = @h[5]
        g = @h[6]
        h = @h[7]

        64.times do |i|
          s1 = rotr(e, 6) ^ rotr(e, 11) ^ rotr(e, 25)
          ch = (e & f) ^ ((~e) & g)
          temp1 = h &+ s1 &+ ch &+ K256[i] &+ w[i]
          s0 = rotr(a, 2) ^ rotr(a, 13) ^ rotr(a, 22)
          maj = (a & b) ^ (a & c) ^ (b & c)
          temp2 = s0 &+ maj

          h = g
          g = f
          f = e
          e = d &+ temp1
          d = c
          c = b
          b = a
          a = temp1 &+ temp2
        end

        @h[0] &+= a
        @h[1] &+= b
        @h[2] &+= c
        @h[3] &+= d
        @h[4] &+= e
        @h[5] &+= f
        @h[6] &+= g
        @h[7] &+= h
      end
    end

    # Self-contained base-2^32 limb modular exponentiation (zero libgmp / OpenSSL dependency)
    module BigUIntLimbs
      def self.mod_pow_be(base_be : Bytes, exp_be : Bytes, mod_be : Bytes, out_len : Int32) : Bytes
        m = from_be(mod_be)
        raise "Zero modulus" if m.empty?
        b = mod_reduce!(from_be(base_be), m)
        result = [1_u32]

        # Left-to-right binary exponentiation over big-endian exponent bytes
        started = false
        exp_be.each do |byte|
          7.downto(0) do |bit_idx|
            bit = (byte >> bit_idx) & 1_u8
            if !started
              next if bit == 0_u8
              started = true
              result = b.dup
            else
              result = mod_reduce!(mul(result, result), m)
              if bit == 1_u8
                result = mod_reduce!(mul(result, b), m)
              end
            end
          end
        end

        to_be(result, out_len)
      end

      def self.from_be(bytes : Bytes) : Array(UInt32)
        limbs = Array(UInt32).new((bytes.size + 3) // 4)
        idx = bytes.size
        while idx > 0
          lo = Math.max(0, idx - 4)
          val = 0_u32
          (lo...idx).each do |k|
            val = (val << 8) | bytes[k].to_u32
          end
          limbs << val
          idx = lo
        end
        trim!(limbs)
        limbs
      end

      def self.to_be(limbs : Array(UInt32), out_len : Int32) : Bytes
        out = Bytes.new(out_len, 0_u8)
        limbs.each_with_index do |limb, i|
          base = out_len - 1 - (i * 4)
          break if base < 0
          out[base] = (limb & 0xff_u32).to_u8
          out[base - 1] = ((limb >> 8) & 0xff_u32).to_u8 if base - 1 >= 0
          out[base - 2] = ((limb >> 16) & 0xff_u32).to_u8 if base - 2 >= 0
          out[base - 3] = ((limb >> 24) & 0xff_u32).to_u8 if base - 3 >= 0
        end
        out
      end

      def self.mul(a : Array(UInt32), b : Array(UInt32)) : Array(UInt32)
        return [] of UInt32 if a.empty? || b.empty?
        res = Array(UInt32).new(a.size + b.size, 0_u32)
        a.size.times do |i|
          ai = a[i].to_u64
          carry = 0_u64
          b.size.times do |j|
            prod = ai * b[j].to_u64 + res[i + j].to_u64 + carry
            res[i + j] = (prod & 0xffff_ffff_u64).to_u32
            carry = prod >> 32
          end
          res[i + b.size] = (res[i + b.size].to_u64 + carry).to_u32
        end
        trim!(res)
        res
      end

      def self.mod_reduce!(r : Array(UInt32), m : Array(UInt32)) : Array(UInt32)
        trim!(r)
        return r if cmp(r, m) < 0

        m_bits = bit_length(m)
        loop do
          r_bits = bit_length(r)
          break if r_bits < m_bits
          if r_bits == m_bits
            sub_shifted!(r, m, 0) if cmp(r, m) >= 0
            break
          end
          shift = r_bits - m_bits
          shift -= 1 if cmp_shifted(r, m, shift) < 0
          sub_shifted!(r, m, shift)
        end
        r
      end

      @[AlwaysInline]
      private def self.trim!(a : Array(UInt32)) : Nil
        while !a.empty? && a.last == 0_u32
          a.pop
        end
      end

      @[AlwaysInline]
      private def self.bit_length(a : Array(UInt32)) : Int32
        return 0 if a.empty?
        top = a.last
        (a.size - 1) * 32 + (32 - top.leading_zeros_count.to_i32)
      end

      private def self.cmp(a : Array(UInt32), b : Array(UInt32)) : Int32
        return a.size <=> b.size if a.size != b.size
        (a.size - 1).downto(0) do |i|
          return a[i] <=> b[i] if a[i] != b[i]
        end
        0
      end

      # Compares `a` against `(b << shift)` without allocating
      private def self.cmp_shifted(a : Array(UInt32), b : Array(UInt32), shift : Int32) : Int32
        word_shift = shift >> 5
        bit_shift = shift & 31
        b_top_extra = bit_shift > 0 && ((b.last.to_u64 >> (32 - bit_shift)) != 0_u64) ? 1 : 0
        shifted_len = b.size + word_shift + b_top_extra
        return a.size <=> shifted_len if a.size != shifted_len

        (shifted_len - 1).downto(0) do |idx|
          av = a[idx]
          bv = shifted_limb(b, idx, word_shift, bit_shift)
          return av <=> bv if av != bv
        end
        0
      end

      @[AlwaysInline]
      private def self.shifted_limb(b : Array(UInt32), idx : Int32, word_shift : Int32, bit_shift : Int32) : UInt32
        bi = idx - word_shift
        return 0_u32 if bi < 0
        if bit_shift == 0
          bi < b.size ? b[bi] : 0_u32
        else
          hi = bi < b.size ? (b[bi].to_u64 << bit_shift) : 0_u64
          lo = (bi - 1 >= 0 && bi - 1 < b.size) ? (b[bi - 1].to_u64 >> (32 - bit_shift)) : 0_u64
          ((hi | lo) & 0xffff_ffff_u64).to_u32
        end
      end

      # Subtracts `(b << shift)` from `a` in place (`a >= (b << shift)` must hold)
      private def self.sub_shifted!(a : Array(UInt32), b : Array(UInt32), shift : Int32) : Nil
        word_shift = shift >> 5
        bit_shift = shift & 31
        b_top_extra = bit_shift > 0 && ((b.last.to_u64 >> (32 - bit_shift)) != 0_u64) ? 1 : 0
        limit = b.size + word_shift + b_top_extra

        borrow = 0_i64
        word_shift.upto(limit - 1) do |idx|
          bv = shifted_limb(b, idx, word_shift, bit_shift).to_i64
          diff = a[idx].to_i64 - bv - borrow
          if diff < 0
            a[idx] = (diff + 0x1_0000_0000_i64).to_u32
            borrow = 1_i64
          else
            a[idx] = diff.to_u32
            borrow = 0_i64
          end
        end
        idx = limit
        while borrow > 0 && idx < a.size
          diff = a[idx].to_i64 - borrow
          if diff < 0
            a[idx] = (diff + 0x1_0000_0000_i64).to_u32
            borrow = 1_i64
          else
            a[idx] = diff.to_u32
            borrow = 0_i64
          end
          idx += 1
        end
        trim!(a)
      end
    end
  end
end
