require "./env"
require "./process_runner"
require "./logger"

module Lapis
  module Core
    module GodotFinder
      EMBEDDED_GODOT_VERSION = {{
                                 read_file("#{__DIR__}/../../../../godot-version.yml").split("\n").find(&.includes?("version:")).split(":")[1].gsub(/["'\r\n]/, "").strip
                               }}

      # Determines the expected Godot version by checking project-local godot-version.yml,
      # repository root godot-version.yml, or falling back to compile-time EMBEDDED_GODOT_VERSION.
      def self.expected_version(project_dir : String? = nil) : String
        if project_dir
          p_yml = File.join(project_dir, "godot-version.yml")
          if File.exists?(p_yml)
            if v = read_version_file(p_yml)
              return v
            end
          end
        end

        root_yml = Env::ROOT_DIR.join("godot-version.yml").to_s
        if File.exists?(root_yml)
          if v = read_version_file(root_yml)
            return v
          end
        end

        EMBEDDED_GODOT_VERSION
      end

      # Reads the version string from a godot-version.yml file
      def self.read_version_file(path : String) : String?
        File.read_lines(path).each do |line|
          if line.includes?("version:")
            parts = line.split(":", 2)
            if parts.size == 2
              return parts[1].gsub(/["'\r\n]/, "").strip
            end
          end
        end
        nil
      rescue
        nil
      end

      # Queries the Godot binary using --version and returns the output string
      def self.get_version(binary_path : String) : String?
        return nil unless File.exists?(binary_path)
        res = ProcessRunner.capture(binary_path, ["--version"])
        if res[:status].success?
          ver = res[:output].strip
          ver = res[:error].strip if ver.empty?
          ver.empty? ? nil : ver
        else
          nil
        end
      rescue
        nil
      end

      # Tokenizes version strings (e.g. "4.8-dev7" -> ["4", "8", "dev7"])
      # and verifies that all expected components exist in the detected string.
      # Supports all official Godot release stages: dev, alpha, beta, rc, and stable.
      def self.version_matches?(detected : String, expected : String) : Bool
        exp_tokens = expected.split(/[\.-]/).map(&.strip.downcase).reject(&.empty?)
        det_tokens = detected.split(/[\.-]/).map(&.strip.downcase).reject(&.empty?)
        return false if exp_tokens.empty?

        stages = ["dev", "alpha", "beta", "rc"]

        exp_tokens.all? do |tok|
          det_tokens.includes?(tok) ||
            stages.any? do |stage|
              tok.starts_with?(stage) && (det_tokens.includes?(stage) || det_tokens.includes?(tok))
            end
        end
      end

      private def self.version_token_byte?(b : UInt8) : Bool
        (b >= '0'.ord.to_u8 && b <= '9'.ord.to_u8) ||
          (b >= 'A'.ord.to_u8 && b <= 'Z'.ord.to_u8) ||
          (b >= 'a'.ord.to_u8 && b <= 'z'.ord.to_u8) ||
          b == '.'.ord.to_u8 ||
          b == '-'.ord.to_u8 ||
          b == '_'.ord.to_u8
      end

      # Verifies that a compiled GDExtension binary (crystal_bridge or plugin) embeds the exact
      # target Godot engine version (e.g. "4.8-stable") as a standalone token, rejecting placeholder
      # stubs (<4 KB) and stale binaries compiled for older milestones (e.g. "4.8-beta5").
      def self.binary_matches_godot_version?(binary_path : Path | String, expected : String) : Bool
        target = expected.strip
        return true if target.empty?

        path_str = binary_path.to_s
        return false unless File.exists?(path_str) && !Dir.exists?(path_str)

        info = File.info?(path_str)
        return false unless info && info.size >= 4096

        needle = target.to_slice
        n_len = needle.size
        total_size = info.size
        return false if n_len == 0 || total_size < n_len

        first_byte = needle[0]
        chunk_cap = Math.max(65_536, n_len * 4)
        overlap_cap = n_len + 2
        buf = Bytes.new(chunk_cap + overlap_cap)
        carry = 0
        file_offset = 0_i64

        File.open(path_str, "rb") do |f|
          loop do
            read_slice = buf[carry, chunk_cap]
            n_read = f.read(read_slice)
            break if n_read <= 0

            window_len = carry + n_read
            is_eof = (file_offset + window_len) >= total_size
            limit = window_len - n_len
            # Avoid matching at the very last byte before non-EOF so `next_idx` token boundary is always inspectable
            search_limit = is_eof ? limit : (limit - 1)
            start_i = (file_offset == 0) ? 0 : 1

            i = start_i
            while i <= search_limit
              if buf[i] == first_byte && buf[i, n_len] == needle
                prev_ok = (file_offset == 0 && i == 0) || !version_token_byte?(buf[i - 1])
                next_idx = i + n_len
                next_ok = (is_eof && next_idx == window_len) || (next_idx < window_len && !version_token_byte?(buf[next_idx]))
                return true if prev_ok && next_ok
              end
              i += 1
            end

            break if is_eof
            keep = Math.min(overlap_cap, window_len)
            buf.copy_from(buf[window_len - keep, keep])
            file_offset += (window_len - keep)
            carry = keep
          end
        end

        false
      rescue
        false
      end

      # Extracts an embedded null-delimited Godot milestone token (e.g. "4.8-stable")
      # directly from raw binary bytes without UTF-8 String validation or PCRE2 Regex.
      def self.detect_embedded_godot_version(binary_path : Path | String) : String?
        path_str = binary_path.to_s
        return nil unless File.exists?(path_str) && !Dir.exists?(path_str)

        chunk_cap = 65_536
        overlap_cap = 40
        buf = Bytes.new(chunk_cap + overlap_cap)
        carry = 0

        File.open(path_str, "rb") do |f|
          loop do
            n_read = f.read(buf[carry, chunk_cap])
            break if n_read <= 0
            window_len = carry + n_read

            i = 0
            while i + 4 < window_len
              if buf[i] == 0_u8 && buf[i + 1] == '4'.ord.to_u8 && buf[i + 2] == '.'.ord.to_u8 &&
                 buf[i + 3] >= '0'.ord.to_u8 && buf[i + 3] <= '9'.ord.to_u8
                j = i + 4
                while j < window_len && j - i < 36 && buf[j] >= '0'.ord.to_u8 && buf[j] <= '9'.ord.to_u8
                  j += 1
                end
                if j < window_len && buf[j] == '-'.ord.to_u8
                  k = j + 1
                  while k < window_len && k - i < 36 &&
                        ((buf[k] >= 'a'.ord.to_u8 && buf[k] <= 'z'.ord.to_u8) ||
                        (buf[k] >= 'A'.ord.to_u8 && buf[k] <= 'Z'.ord.to_u8) ||
                        (buf[k] >= '0'.ord.to_u8 && buf[k] <= '9'.ord.to_u8) ||
                        buf[k] == '.'.ord.to_u8 || buf[k] == '_'.ord.to_u8)
                    k += 1
                  end
                  if k > j + 1 && k < window_len && buf[k] == 0_u8
                    return String.new(buf[i + 1, k - (i + 1)])
                  end
                elsif j < window_len && buf[j] == 0_u8
                  return String.new(buf[i + 1, j - (i + 1)])
                end
              end
              i += 1
            end

            keep = Math.min(overlap_cap, window_len)
            buf.copy_from(buf[window_len - keep, keep])
            carry = keep
          end
        end
        nil
      rescue
        nil
      end

      # Validates a Godot binary against the expected version.
      # Returns true if matched, false otherwise.
      def self.verify_version(binary_path : String, expected : String, strict : Bool = false) : Bool
        detected = get_version(binary_path)
        unless detected
          if strict
            Logger.error("Could not query Godot version from: #{binary_path}")
            return false
          else
            Logger.warn("Could not query Godot version from: #{binary_path}")
            return true
          end
        end

        if version_matches?(detected, expected)
          Logger.debug("Godot binary #{binary_path} matches target version #{expected} (detected: #{detected})")
          true
        else
          msg = "Godot engine version mismatch! Expected: #{expected}, but found: #{detected} at #{binary_path}"
          if strict
            Logger.error(msg)
            false
          else
            Logger.warn(msg)
            false
          end
        end
      end

      # Discovers the Godot executable. If custom_path is provided, it takes precedence.
      # When filter_version is true, candidates are checked against the expected version,
      # returning the candidate that matches.
      def self.resolve(custom_path : String? = nil, project_dir : String? = nil, filter_version : Bool = true) : String?
        target_version = expected_version(project_dir)

        if custom_path && !custom_path.empty?
          return File.expand_path(custom_path) if File.exists?(custom_path)
          return nil
        end

        exe_ext = Env.exe_ext

        p_candidates = [] of String
        if project_dir && !project_dir.empty?
          p_path = Path.new(project_dir)
          p_candidates << p_path.join("godot#{exe_ext}").to_s
          p_candidates << p_path.join("godot.exe").to_s
          p_candidates << p_path.join("godot").to_s
          p_candidates << p_path.join("..", "godot#{exe_ext}").to_s
          p_candidates << p_path.join("..", "godot.exe").to_s
          p_candidates << p_path.join("..", "godot").to_s
        end

        candidates = [] of String?
        candidates << ENV["GODOT"]?
        candidates << ENV["GODOT4"]?
        candidates << ENV["GODOT_BIN"]?
        candidates << ENV["GODOT4_BIN"]?
        p_candidates.each { |p| candidates << p }
        candidates << Env::ROOT_DIR.join("godot#{exe_ext}").to_s
        candidates << Env::ROOT_DIR.join("godot.exe").to_s
        candidates << Env::ROOT_DIR.join("godot").to_s
        candidates << Env::ROOT_DIR.join("..", "godot#{exe_ext}").to_s
        candidates << Env::ROOT_DIR.join("..", "godot.exe").to_s
        candidates << Env::ROOT_DIR.join("..", "godot").to_s
        if (global_root = Env.global_libgodot_path)
          candidates << global_root.join("godot#{exe_ext}").to_s
          candidates << global_root.join("godot.exe").to_s
          candidates << global_root.join("godot").to_s
        end
        if Env.windows?
          if (local_app = ENV["LOCALAPPDATA"]?) && !local_app.empty?
            candidates << Path.new(local_app).join("Programs", "Lapis", "godot", target_version, "godot.exe").to_s
            candidates << Path.new(local_app).join("Programs", "Lapis", "bin", "godot.exe").to_s
          end
        else
          candidates << Path.home.join(".cache", "lapis", "godot", target_version, "godot#{exe_ext}").to_s
        end
        candidates << ProcessRunner.find_executable("godot")
        candidates << ProcessRunner.find_executable("godot4")
        candidates << ProcessRunner.find_executable("godot.exe")

        valid_candidates = [] of String
        candidates.compact.each do |c|
          next if c.empty?
          # On Windows, normalize MSYS/Git-Bash paths like /d/a/... to d:/a/...
          if Env.windows? && c =~ %r{\A/([a-zA-Z])/(.*)\z}
            c = "#{$1}:/#{$2}"
          end
          # On Windows, if candidate is a console wrapper, check for companion GUI binary first
          if Env.windows? && (c.ends_with?("_console.exe") || c.ends_with?(".console.exe"))
            gui_c = c.sub(/(_console|\.console)\.exe$/i, ".exe")
            if File.exists?(gui_c) && !Dir.exists?(gui_c)
              exp_gui = File.expand_path(gui_c)
              valid_candidates << exp_gui unless valid_candidates.includes?(exp_gui)
            end
          end
          if File.exists?(c) && !Dir.exists?(c)
            exp = File.expand_path(c)
            valid_candidates << exp unless valid_candidates.includes?(exp)
          end
        end

        return nil if valid_candidates.empty?

        # On Windows, prioritize real Godot engine binaries (>5MB) over console wrappers (<5MB)
        if Env.windows?
          valid_candidates.sort_by! do |cand|
            is_wrapper = cand.ends_with?("_console.exe") || cand.ends_with?(".console.exe") || (File.size(cand) rescue 0_i64) < 5_000_000
            is_wrapper ? 1 : 0
          end
        end

        if filter_version
          # Prefer candidate that matches target_version
          valid_candidates.each do |cand|
            if det = get_version(cand)
              if version_matches?(det, target_version)
                return cand
              end
            end
          end
        end

        # Fallback to the first existing candidate
        valid_candidates.first
      end
    end
  end
end
