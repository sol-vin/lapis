---
name: cradare2-debugger
description: Native debugger, PDB/DWARF symbol & variable engine, hardware watchpoint & tracepoint variable tracer, decompiler, crash forensics, and multiplayer lockstep debugging engine for Lapis and Godot using cradare2 and radare2.
---

# `cradare2` & radare2 Native Debugger, Decompiler & Forensics Guide

This skill is the operational manual for native debugging, PDB/DWARF variable inspection, hardware watchpoint & non-stopping tracepoint variable tracing, Ghidra/r2 decompilation, memory forensics, and multiplayer synchronization in Crystal and Godot using **[`cradare2`](https://github.com/sol-vin/cradare2)** and **radare2**.

---

## Table of Contents
<table>
  <thead>
    <tr>
      <th align="left">Section</th>
      <th align="left">Description</th>
      <th align="center">Lines</th>
    </tr>
  </thead>
  <tbody>
    <tr>
      <td><a href="#1-process-attachment-pre-ready-handshake"><strong>1. Process Attachment & Pre-`_ready` Handshake</strong></a></td>
      <td>### Launching Under radare2 via Lapis CLI</td>
      <td align="center"><code>L62–L86</code></td>
    </tr>
    <tr>
      <td><a href="#2-native-decompiler-mapping-pdc-pdf"><strong>2. Native Decompiler Mapping (`pdc` / `pdf`)</strong></a></td>
      <td>Lapis integrates radare2's native disassembly engine and pseudo-C decompiler via cradare2.</td>
      <td align="center"><code>L87–L111</code></td>
    </tr>
    <tr>
      <td><a href="#3-in-editor-crystal-radare2-debugger-dock-7-sub-tabs"><strong>3. In-Editor `Crystal radare2` Debugger Dock & 7 Sub-Tabs</strong></a></td>
      <td>Each active Godot debug session embeds a CrystalRadareSessionTab inside Godot's bottom Debugger dock (Left:...</td>
      <td align="center"><code>L112–L164</code></td>
    </tr>
    <tr>
      <td><a href="#4-relocated-breakpoints-variable-tracing-dbw-tracepoints"><strong>4. Relocated Breakpoints & Variable Tracing (`dbw` & Tracepoints)</strong></a></td>
      <td>### Relocated Source-Line Breakpoints (SymbolEngine)</td>
      <td align="center"><code>L165–L176</code></td>
    </tr>
    <tr>
      <td><a href="#5-automated-crash-forensics-dead-pointer-analysis"><strong>5. Automated Crash Forensics & Dead-Pointer Analysis</strong></a></td>
      <td>Whenever an unhandled EXCEPTION_ACCESS_VIOLATION (0xC0000005) or SIGSEGV occurs:</td>
      <td align="center"><code>L177–L195</code></td>
    </tr>
    <tr>
      <td><a href="#6-multiplayer-lockstep-debugging"><strong>6. Multiplayer Lockstep Debugging</strong></a></td>
      <td>The debugger supports concurrent multi-process debugging across a dedicated Server and multiple Clients:</td>
      <td align="center"><code>L196–L204</code></td>
    </tr>
    <tr>
      <td><a href="#7-windowed-editor-ui-automation-export-debug-packaging"><strong>7. Windowed Editor UI Automation & Export Debug Packaging</strong></a></td>
      <td>### Automated Live & Windowed UI Testing (ActionDriver + DriverServer)</td>
      <td align="center"><code>L205–L218</code></td>
    </tr>
  </tbody>
</table>

---

## 1. Process Attachment & Pre-`_ready` Handshake

### Launching Under radare2 via Lapis CLI
```bash
lapis run -d                       # Run game with radare2 attached
lapis editor -d                    # Open Godot Editor under radare2
lapis editor -r -d                 # Launch editor with debug attachment and log monitoring
lapis analyze bin/game.dll --chart # Interactive binary metrics chart
lapis analyze bin/game.dll --tui   # Full TUI binary inspector
```

### Attaching to an Active Process via PID
Pass the target PID as the positional target argument (do **not** pass `-p <PID>`, which selects a radare2 project name):
```bash
r2 -d -w -q0 <PID>
# In radare2 prompt:
[0x00007ff812345678]> dc           # Continue execution
```

### Zero-Overhead Pre-`_ready` Editor Handshake & Thread-Safe Pipe Transport
- **`NativePipeTransport`** (`src/libgodot/debugger/native_pipe_transport.cr`): Wraps `r2 -d -w -q0 <PID>` over synchronous raw OS pipes (`CreatePipe`/`ReadFile`/`WriteFile` on Windows; blocking `read`/`write`/`poll` on POSIX) protected by `::Thread::Mutex`, allowing `RadareDriver` worker threads (`::Thread.new`) to block inside `dc` without touching Crystal's fiber `ExecutionContext` or IOCP `EventLoop`.
- **Pre-`_ready` Startup Handshake** (`Agent.initialize_agent` + `CrystalDebuggerPlugin`): When launching a scene from the Godot Editor with `Auto-Attach` enabled, the Editor writes `.godot/crystal_debugger_session.json`. Once `game.dll` is mapped into the child process, `Lapis::Debugger::Agent` writes `.godot/crystal_debugger_ready_<pid>.json` and waits up to 3.0s for `.godot/crystal_debugger_ack_<pid>` while `CrystalDebuggerPlugin` attaches `radare2`, relocates and arms all `.cr` breakpoints, and auto-continues past Windows' injected `ntdll!DbgBreakPoint` thread—guaranteeing breakpoints inside `_ready` stop reliably on frame 0 with zero overhead in standalone or headless runs.

---

## 2. Native Decompiler Mapping (`pdc` / `pdf`)

Lapis integrates radare2's native disassembly engine and pseudo-C decompiler via `cradare2`.

### CLI Decompiler Commands
```bash
# Decompile a function to pseudo-C
lapis decompile bin/game.dll sym.Player#_physics_process

# Side-by-side disassembly (pdf) and pseudo-C (pdc)
lapis decompile bin/game.dll sym.Player#take_damage --side-by-side

# Filter symbols dynamically
lapis decompile bin/game.dll --filter="Player"
```

### radare2 Decompiler Primitives
- `pdf`: Disassemble function (assembly instructions, register assignments, branching jumps).
- `pdc`: Decompile function to C pseudo-code.
- `pdca`: Decompile function with annotated variable types and offsets.
- `af`: Analyze function at current seek offset.
- `afl`: List all analyzed functions in binary.

---

## 3. In-Editor `Crystal radare2` Debugger Dock & 7 Sub-Tabs

Each active Godot debug session embeds a `CrystalRadareSessionTab` inside Godot's bottom **Debugger** dock (`Left: CallStackTree + BreakpointsTree`, `Center: DebuggerSubTabs`, `Right: RegistersTree` with `*` delta markers):

<table>
  <thead>
    <tr>
      <th align="left">Sub-Tab</th>
      <th align="left">Key Controls</th>
      <th align="left">Function &amp; Native Backend</th>
    </tr>
  </thead>
  <tbody>
    <tr>
      <td><strong>Variables</strong></td>
      <td><code>VariablesTree</code>, <code>WatchVarInput</code>, <code>TraceWriteWatchButton</code></td>
      <td>Scoped parameters, local variables, and expanded <code>self.@ivar</code> fields + <code>[Godot Object] [ALIVE] ObjectID=...</code> decoded via <code>SymbolEngine</code> (dynamic <code>DbgHelp.dll</code> PDB TPI / DWARF)</td>
    </tr>
    <tr>
      <td><strong>Variable Trace</strong></td>
      <td><code>ActiveWatchesTree</code>, <code>TraceHistoryTree</code>, <code>AddTracepointButton</code></td>
      <td>Live hardware read/write watchpoints (<code>dbw &lt;addr&gt; w|rw</code>) and non-stopping line tracepoints logging <code>old_value -&gt; new_value</code> transitions</td>
    </tr>
    <tr>
      <td><strong>Source</strong></td>
      <td><code>SourceContextLog</code></td>
      <td>Crystal <code>.cr</code> source window around the active instruction pointer with <code>=&gt;</code> line cursor</td>
    </tr>
    <tr>
      <td><strong>Decompiler (pdc)</strong></td>
      <td><code>DecompilerLog</code></td>
      <td>Live pseudo-C decompilation of the selected stack frame via <code>pdc</code></td>
    </tr>
    <tr>
      <td><strong>Disassembly (pdf)</strong></td>
      <td><code>DisassemblyLog</code></td>
      <td>Live native disassembly around the selected stack frame via <code>pdf</code> / <code>pd</code></td>
    </tr>
    <tr>
      <td><strong>Memory (px)</strong></td>
      <td><code>MemoryAddressInput</code>, <code>MemoryReadButton</code>, <code>MemoryHexLog</code></td>
      <td>Interactive hex + ASCII memory dump (<code>px 128 @ &lt;addr|reg&gt;</code>)</td>
    </tr>
    <tr>
      <td><strong>Console</strong></td>
      <td><code>ConsoleLog</code>, <code>CommandInput</code>, <code>ExecuteCommandButton</code></td>
      <td>Direct interactive radare2 command execution (<code>drj</code>, <code>dbj</code>, <code>pdc</code>, <code>px</code>)</td>
    </tr>
  </tbody>
</table>

---

## 4. Relocated Breakpoints & Variable Tracing (`dbw` & Tracepoints)

### Relocated Source-Line Breakpoints (`SymbolEngine`)
Desktop debug builds emit full `Crystal::Debug::All` (`LineNumbers | Variables`) symbols. `Lapis::Debugger::SymbolEngine` (`src/libgodot/debugger/pdb_symbol_engine.cr`) loads each module's PDB (via dynamic `LoadLibraryA("dbghelp.dll")`) or DWARF `CLj` table at its live ASLR base address (`mod.base_address + rva`), skips function prologue entries so stack arguments are spilled, arms `db 0x<addr>`, and verifies resolution via `dbj`.

### Hardware Read/Write Watchpoints & Non-Stopping Tracepoints (`VariableTracer`)
`Lapis::Debugger::VariableTracer` (`src/libgodot/debugger/variable_tracer.cr`) supports two complementary tracing modes:
1. **Hardware Watchpoints (`WatchMode::Write` / `ReadWrite` / `Read`)**: Resolves any local variable, `self.@ivar` heap field (`obj_ptr + field_offset`), or `0x...` address and arms `dbw 0x<addr> w` (or `rw`/`r`), pausing execution with `StopReason::Watchpoint` at the exact CPU instruction mutating the field and recording `VariableTraceEvent` (`old_value -> new_value`).
2. **Non-Stopping Line Tracepoints (`add_line_tracepoint`)**: Samples target variables whenever `(file, line)` executes, pushes `VariableTraceEvent` entries to `TraceHistoryTree`, steps past the trap, and immediately continues execution without freezing gameplay.

---

## 5. Automated Crash Forensics & Dead-Pointer Analysis

Whenever an unhandled `EXCEPTION_ACCESS_VIOLATION` (`0xC0000005`) or `SIGSEGV` occurs:

```text
[CrashForensics] Analyzing crash state at RIP=0x7ffb2a14e210...
  Faulting Address : 0x0000000000000018 (Read Access Violation)
  Faulting Module  : game.dll (Offset: 0x4e210)
  RCX Register     : 0x0000000000000000 (Null Pointer Dereference)
  Classification   : Dead-Pointer Call on Freed Godot Node!
```

### Forensics Protocol
1. **Inspect `RCX` and `RDI`**: Godot passes the native `this` / instance pointer in `RCX` (Windows x64) or `RDI` (Linux/macOS SysV x64).
2. **Instance ID Verification**: Verify whether the monotonic 64-bit instance ID in `ObjectDB` still matches the object wrapper (`[Godot Object]` row in `VariablesTree`).
3. **Remedy**: Ensure the caller checks `#alive?` before dispatch, or call `check_alive!` before invoking engine methods.

---

## 6. Multiplayer Lockstep Debugging

The debugger supports concurrent multi-process debugging across a dedicated Server and multiple Clients:
- **Server Session Tab**: Attached to the host game instance (`--server`).
- **Client Session Tabs**: Attached to client instances (`--client-1`, `--client-2`).
- **Cooperative Lockstep (`LockstepCheck`)**: When any peer hits a breakpoint or hardware watchpoint, `CrystalDebuggerPlugin` automatically interrupts sibling sessions to prevent multiplayer heartbeat timeouts and resumes them together on Continue.

---

## 7. Windowed Editor UI Automation & Export Debug Packaging

### Automated Live & Windowed UI Testing (`ActionDriver` + `DriverServer`)
- **Live Debugger Engine Spec**: `crystal spec spec/radare_live_debugger_spec.cr`
- **Windowed Godot Editor UI Spec**: `crystal spec spec/editor_window_debugger_ui_spec.cr` (launches a real visible Godot Editor + Game window via `EditorDriver.run_windowed_debugger_ui_tests`, operates ScriptEditor gutter breakpoints and `CrystalRadareSessionTab` buttons/trees over `DriverServer` JSON-RPC actions `set_breakpoint`, `play_main_scene`, `debugger_snapshot`, `debugger_click`, `debugger_watch_var`, and saves PNG screenshots + AI Vision manifests to `reports/debugger_ui/`).

### Export Debug Packaging
```bash
lapis package --debug
# or via Makefile
make package-game DEBUG=1
```
Bundles full debug binaries with PDB/DWARF data, portable `r2`, and an automated diagnostic launcher that captures registers, backtraces, `pd 20`, and `pdc` into `crash_reports/crash_report_<timestamp>.zip`.
