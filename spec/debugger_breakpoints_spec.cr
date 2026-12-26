require "spec"
require "../src/libgodot/debugger/radare_driver"

describe "Debugger Breakpoints Management" do
  it "manages breakpoint collections and lookups cleanly" do
    driver = Godot::Debugger::RadareDriver.new
    driver.breakpoints.size.should eq(0)

    # Simulated breakpoint tracking
    file1 = "src/player.cr"
    file2 = "src/weapon.cr"

    bp1 = Godot::Debugger::BreakpointInfo.new(1, file1, 42)
    bp2 = Godot::Debugger::BreakpointInfo.new(2, file2, 15)

    driver.breakpoints[1] = bp1
    driver.breakpoints[2] = bp2

    driver.breakpoints.size.should eq(2)
    driver.breakpoints[1].line.should eq(42)
    driver.breakpoints[2].file.should eq(file2)

    driver.breakpoints.delete(1)
    driver.breakpoints.size.should eq(1)
    driver.breakpoints[2].line.should eq(15)
  end

  it "normalizes Windows vs Unix path separators in breakpoint files" do
    clean1 = "C:\\Users\\Game\\src\\player.cr".gsub('\\', '/')
    clean2 = "C:/Users/Game/src/player.cr".gsub('\\', '/')
    clean1.should eq(clean2)
    File.basename(clean1).should eq("player.cr")
  end

  it "translates Godot 0-based gutter line indices to radare2 1-based line numbers" do
    # In Godot's Script Editor gutter, line 0 is the first line of the file.
    # radare2 source breakpoint dbl requires 1-based line numbers.
    godot_gutter_line_first = 0
    godot_gutter_line_player = 41

    r2_line_first = godot_gutter_line_first + 1
    r2_line_player = godot_gutter_line_player + 1

    r2_line_first.should eq(1)
    r2_line_player.should eq(42)
  end

  it "generates correct radare2 breakpoint commands from normalized paths" do
    file = "res://src/combat/sword.cr"
    global_file = "C:/Projects/Game/src/combat/sword.cr"
    line = 85

    base = File.basename(global_file)
    base.should eq("sword.cr")
    expected_cmd = "dbl sword.cr:85"
    actual_cmd = "dbl #{File.basename(global_file)}:#{line}"
    actual_cmd.should eq(expected_cmd)
  end

  it "prevents duplicate breakpoints for same file and line" do
    driver = Godot::Debugger::RadareDriver.new
    bp1 = driver.set_breakpoint("C:\\game\\src\\main.cr", 22)
    bp2 = driver.set_breakpoint("C:/game/src/main.cr", 22)

    driver.breakpoints.size.should eq(1)
    bp1.id.should eq(bp2.id)
    bp1.line.should eq(22)
  end

  it "removes breakpoints by file and line" do
    driver = Godot::Debugger::RadareDriver.new
    driver.set_breakpoint("C:\\game\\src\\main.cr", 22)
    driver.set_breakpoint("C:\\game\\src\\player.cr", 50)
    driver.breakpoints.size.should eq(2)

    removed = driver.remove_breakpoint("C:/game/src/main.cr", 22)
    removed.should be_true
    driver.breakpoints.size.should eq(1)
    driver.breakpoints.values.first.line.should eq(50)
  end

  it "parses ScriptEditor breakpoint string into file and 1-based line" do
    raw = "[res://src/main.cr:22, res://src/player.cr:15]"
    clean = raw.strip.lchop('[').rchop(']')
    bps = [] of Tuple(String, Int32)
    clean.split(',').each do |item|
      token = item.strip.strip('"').strip('\'')
      if r_idx = token.rindex(':')
        path = token[0...r_idx].strip
        if l = token[(r_idx + 1)..-1].to_i?
          bps << {path, l}
        end
      end
    end

    bps.size.should eq(2)
    bps[0].should eq({"res://src/main.cr", 22})
    bps[1].should eq({"res://src/player.cr", 15})
  end

  it "suppresses debugger injection artifacts like DbgBreakPoint" do
    driver = Godot::Debugger::RadareDriver.new
    stopped_called = false
    driver.on_stop = ->(_info : Godot::Debugger::StopInfo) {
      stopped_called = true
    }

    driver.process_line("    frame #0: 0x00007ff812345678 ntdll.dll`DbgBreakPoint")
    stopped_called.should be_false
  end

  it "parses crystal_debugger:ready message protocol accurately" do
    msg = "crystal_debugger:ready:12345:Server:0"
    parts = msg.split(':')
    parts.size.should eq(5)
    parts[0].should eq("crystal_debugger")
    parts[1].should eq("ready")
    pid = parts[2]?.try(&.to_i64?) || 0_i64
    role = parts[3]? || ""
    peer_id = parts[4]?.try(&.to_i32?) || -1

    pid.should eq(12345_i64)
    role.should eq("Server")
    peer_id.should eq(0)
  end

  it "parses crystal_debugger:role message protocol accurately" do
    msg = "crystal_debugger:role:67890:Client 2:2"
    parts = msg.split(':')
    parts.size.should eq(5)
    parts[0].should eq("crystal_debugger")
    parts[1].should eq("role")
    pid = parts[2]?.try(&.to_i64?) || 0_i64
    role = parts[3]? || ""
    peer_id = parts[4]?.try(&.to_i32?) || -1

    pid.should eq(67890_i64)
    role.should eq("Client 2")
    peer_id.should eq(2)
  end

  it "isolates breakpoints across distinct multiplayer session drivers" do
    server_driver = Godot::Debugger::RadareDriver.new
    client1_driver = Godot::Debugger::RadareDriver.new
    client2_driver = Godot::Debugger::RadareDriver.new

    server_driver.set_breakpoint("src/server/authoritative.cr", 45)
    client1_driver.set_breakpoint("src/client/prediction.cr", 102)
    client2_driver.set_breakpoint("src/client/interpolation.cr", 67)

    server_driver.breakpoints.size.should eq(1)
    client1_driver.breakpoints.size.should eq(1)
    client2_driver.breakpoints.size.should eq(1)

    server_driver.breakpoints.values.first.file.should eq("src/server/authoritative.cr")
    client1_driver.breakpoints.values.first.file.should eq("src/client/prediction.cr")
    client2_driver.breakpoints.values.first.file.should eq("src/client/interpolation.cr")
  end

  it "routes lockstep pause and resume signals strictly to non-origin peer sessions" do
    sessions = [0, 1, 2, 3] # Session 0: Server, Sessions 1-3: Clients
    paused_peers = Hash(Int32, Array(Int32)).new { |h, k| h[k] = Array(Int32).new }
    resumed_peers = Hash(Int32, Array(Int32)).new { |h, k| h[k] = Array(Int32).new }

    signal_router = ->(origin_id : Int32, is_paused : Bool) {
      sessions.each do |sid|
        next if sid == origin_id
        if is_paused
          paused_peers[origin_id] << sid
        else
          resumed_peers[origin_id] << sid
        end
      end
    }

    # Client 2 (id: 2) hits a breakpoint
    signal_router.call(2, true)
    paused_peers[2].should eq([0, 1, 3])
    paused_peers[2].includes?(2).should be_false

    # Client 2 resumes execution
    signal_router.call(2, false)
    resumed_peers[2].should eq([0, 1, 3])
    resumed_peers[2].includes?(2).should be_false
  end

  it "includes -N in NativePipeTransport attach flags to isolate from ~/.radare2rc" do
    Lapis::Debugger::NativePipeTransport::DEFAULT_WIN32_ATTACH_FLAGS.includes?("-N").should be_true
    Lapis::Debugger::NativePipeTransport::DEFAULT_POSIX_ATTACH_FLAGS.includes?("-N").should be_true

    r2_bin = Process.find_executable("r2") || Process.find_executable("radare2")
    exe_path = Process.executable_path
    if r2_bin && exe_path && File.exists?(exe_path)
      tr = Lapis::Debugger::NativePipeTransport.new(exe_path, flags: ["-n"])
      begin
        tr.cmd("e asm.bits").strip.to_i?.should eq(sizeof(Pointer(Void)) * 8)
        {% if flag?(:x86_64) %}
          tr.cmd("e asm.arch").strip.should eq("x86")
        {% elsif flag?(:aarch64) %}
          tr.cmd("e asm.arch").strip.should eq("arm")
        {% end %}
      ensure
        tr.close
      end
    end
  end

  it "tracks dij inbp and signum fields on DebugStopEvent" do
    ev_default = Lapis::Debugger::DebugStopEvent.new
    ev_default.has_inbp?.should be_false
    ev_default.inbp.should eq(0_u64)
    ev_default.signum.should eq(0)
    ev_default.crash_fault?.should be_false

    ev_transient = Lapis::Debugger::DebugStopEvent.new(tid: 42_i64, inbp: 0_u64, signum: 0, has_inbp: true)
    ev_transient.has_inbp?.should be_true
    ev_transient.inbp.should eq(0_u64)
    ev_transient.signum.should eq(0)
    ev_transient.crash_fault?.should be_false

    ev_bp = Lapis::Debugger::DebugStopEvent.new(tid: 42_i64, inbp: 1_u64, signum: 0, has_inbp: true)
    ev_bp.has_inbp?.should be_true
    ev_bp.inbp.should eq(1_u64)
  end

  it "parses Win32 dij JSON with UInt64::MAX uid/gid and stdout DLL-load prefixes without overflow" do
    raw_win32_dij = "(19332) loading library at 0x00007FFD38690000 (C:\\Windows\\System32\\ntdll.dll) ntdll.dll\n" \
                    "{\"stopreason\":\"unknown\",\"type\":\"unknown\",\"signal\":\"none\",\"signum\":0,\"sigstr\":\"unhandled\"," \
                    "\"sigpid\":19332,\"addr\":0,\"inbp\":0,\"baddr\":140695772266496,\"stopaddr\":0,\"pid\":19332,\"tid\":23456," \
                    "\"uid\":18446744073709551615,\"gid\":18446744073709551615}"
    ev = Lapis::Debugger::RadareDriver.parse_dij_stop_event(raw_win32_dij)
    ev.tid.should eq(23456_i64)
    ev.stopreason.should eq("unknown")
    ev.has_inbp?.should be_true
    ev.inbp.should eq(0_u64)
    ev.signum.should eq(0)
    ev.crash_fault?.should be_false

    raw_bt = "[{\"pc\":140723151494244,\"sp\":18446744073709551615},{\"pc\":140723151263871,\"sp\":987654321}]"
    Lapis::Debugger::RadareDriver.parse_dbtj_caller_pc(raw_bt).should eq(140723151263871_u64)
  end
end
