# Changelog

All notable changes to the Lapis for Crystal framework are documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.0.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [4.8-stable] - 2026-12-25

### Fixed

#### Win32 `UInt64::MAX` `dij`/`dbtj` `JSON::PullParser` & Process-vs-Thread (`dp` vs `tid`) Fix (`v0.7.30`)
- **Overflow-Safe `dij` & `dbtj` Parsing (`src/libgodot/debugger/radare_driver.cr`, `spec/debugger_breakpoints_spec.cr`)**:
  - Replaced `JSON.parse` on `dij` and `dbtj` outputs with `JSON::PullParser` (`RadareDriver.parse_dij_stop_event` and `RadareDriver.parse_dbtj_caller_pc`), tolerating `radare2` stdout `(pid) loading library...` prefixes and unsigned 64-bit JSON fields exceeding `Int64::MAX` (such as Win32 `"uid": 18446744073709551615, "gid": 18446744073709551615`).
  - Guarded `dp=<tid>` in `sync_stopped_thread_and_registers` with `{% unless flag?(:win32) %}` so Win32 thread IDs never overwrite `radare2`'s target process ID (`dbg->pid`), where `w32_dbg_wait` already selects `dbg->tid` automatically. Verified 16/16 live `radare2` breakpoint, generic specialization, signal, closure, hardware watchpoint, tracepoint, and pre-`_ready` scenarios pass unpatched on Windows x64.

#### `~/.radare2rc` Architecture Override Isolation, Win32 Non-Breakpoint Debug Event Filtering, Fast-Attach `step_out` & Editor Play-Build Crash Fix (`v0.7.29`)
- **`radare2` `-N` Startup Isolation (`src/libgodot/debugger/native_pipe_transport.cr`, `src/libgodot/debugger/radare_driver.cr`)**:
  - Prepended `-N` (`Do not load ~/.radare2rc`) across `NativePipeTransport` (`DEFAULT_WIN32_ATTACH_FLAGS`, `DEFAULT_POSIX_ATTACH_FLAGS`, and `NativePipeTransport#initialize`) and `RadareDriver.can_attach_live_process?`, and upgraded `cradare2` to `v0.2.37`. Prevents user `~/.radare2rc` architecture/bitness overrides (e.g., 32-bit MIPS PS2 configs) from replacing x86_64 1-byte `0xCC` breakpoints with 4-byte trap instructions or truncating 64-bit `rip`.
- **Win32 Transient Debug-Event Auto-Continue & Fast-Attach `step_out` (`src/libgodot/debugger/radare_driver.cr`)**:
  - Parsed `inbp` and `signum` directly from `dij` in `sync_stopped_thread_and_registers` (`DebugStopEvent#has_inbp?`, `#inbp`, `#signum`) and updated `transient_system_break?` on Win32 to auto-continue non-breakpoint / non-watchpoint / non-crash OS thread & DLL debug events (`inbp == 0 && signum == 0`) regardless of which module `RIP` happens to execute in.
  - Updated `RadareDriver#step_out` to resolve caller frame `#1`'s return address via `dbtj` and run to a temporary return breakpoint (skipping transient OS events while honoring user breakpoints and crash faults), fixing `step_out` under `-n` fast-attach where `dsf` lacks pre-analyzed function bounds.
- **Editor `F5`/`F6` Play-Build Crash Fix & 2-Space `.cr` Indentation Guard (`src/libgodot/editor.cr`, `src/editor/compile_progress_dialog.cr`)**:
  - Launched deferred `PlayMainScene` / `PlayCurrentScene` child processes directly after compilation in `start_editor_build_session` without reloading a duplicate shadow `game.dll` into the Editor's shared Boehm GC heap or colliding `EditorFileSystem::scan_sources` (`ProgressDialog::add_task`) with Play startup.
  - Cleared `exclusive` and `transient` flags before hiding `CompileProgressDialog` and deferred freeing via `call_deferred("free")` during normal live editor frames instead of synchronous `remove_child` + `memdelete` mid-`_process`.
  - Configured `.cr` `CodeEdit` tabs in `ScriptEditor` (`set_indent_use_spaces(true)`, `set_indent_size(2)`) so opening Crystal scripts in Godot never rewrites 2-space files with tabs or triggers spurious Play rebuilds.

#### Reliable In-Editor Breakpoints, Multi-Specialization PDB Resolution, Live Mid-Run Sync & Execution-Line Highlighting (`v0.7.28`)
- **Typed `ScriptEditor` Breakpoint Sync, Pre-Play Flush & Handshake Race Fix (`src/editor/debugger/crystal_debugger_plugin.cr`, `src/libgodot/editor.cr`, `src/libgodot/editor/action_driver.cr`, `src/libgodot/debugger/agent.cr`)**:
  - Replaced dead `call("get_open_script_editors").is_a?(Array(Godot::Variant))` checks and broken `ScriptEditorBase#get_edited_resource` pairing with typed `Godot::ScriptEditor` ptrcall bindings (`get_breakpoints`, `get_current_script?`, `get_current_editor?`, `get_open_scripts`, `get_open_script_editors`).
  - Wired `CrystalIntegrationPlugin.on_before_play` so breakpoints and `.godot/crystal_debugger_session.json` flush synchronously right before Play; ran `sync_editor_breakpoints` *before* checking `should_auto_attach_now?` in `handle_capture`; separated `@attaching_handshake_pids` from `@handled_handshake_pids` so `poll_handshake_ready_files` never writes `crystal_debugger_ack_<pid>` before `attach_async` finishes arming breakpoints; replaced frame-counter polling with wall-clock `Time.instant` intervals immune to Godot Editor Low-Processor Mode; added `editor_pid` liveness checks and 6 s handshake wait in `Agent`.
- **Multi-Specialization PDB Breakpoints & Live Mid-Run Breakpoint Sync (`src/libgodot/debugger/pdb_symbol_engine.cr`, `src/libgodot/debugger/radare_driver.cr`)**:
  - Added `SymbolEngine#resolve_line_to_addresses` grouping line entries per enclosing function (`SymFromAddr` base on Windows / gap clustering on POSIX) so monomorphized/overloaded Crystal methods arm breakpoints across every specialization (displayed as `0x7ffb... (+N)` in `BreakpointsTree`).
  - Added transparent live mid-run breakpoint arming/removal (`request_live_breakpoint_sync!` via `DebugBreakProcess` -> flush adds/removals -> resume) and `try_late_auto_attach_running_sessions!` when setting a breakpoint after launching the game; tagged `@dc_wakeups` with `@attach_generation` and reset breakpoint resolution state cleanly on `detach`.
- **Exact Executing-Line Highlighting & Debugger Dock Polish (`src/editor/debugger/session_controller.cr`, `src/editor/debugger/debugger_session_tab.cr`, `spec/editor_debugger_plugin_hooks_spec.cr`)**:
  - Passed 1-based `frame.line` to `EditorInterface#edit_script`, highlighted paused lines with `CodeEdit#set_line_as_executing` (cleared on continue/detach/exit), widened the left Call Stack / Breakpoints split to `340px` with balanced column ratios, and surfaced the Editor window (`DisplayServer#window_move_to_foreground`) on breakpoint hit.

#### Non-Blocking Async `radare2` Attach, On-Demand Win32 PDB Indexing & Large-Project Editor Stability (`v0.7.27`)
- **On-Demand Win32 `DbgHelp` PDB Resolution (`src/libgodot/debugger/pdb_symbol_engine.cr`)**:
  - Replaced eager unfiltered `SymEnumLines(NULL, NULL)` full-PDB scans (which indexed 888,909+ stdlib/binding entries and pinned 444+ MB on the Editor Boehm GC heap for 47 MB+ game PDBs) with `SymLoadModuleEx` header loading (~34 ms, 0 MB line heap) plus lazy file-filtered `SymEnumLines` per requested `.cr` file (~15–30 ms) with miss caching per loaded-module version.
  - Guarded `CLj` / `CL.` DWARF fallbacks with `{% unless flag?(:win32) %}` so unresolved files or non-PDB engine frames on Windows never trigger 20s+ / infinite `radare2` stalls.
- **Fast `NativePipeTransport` Attach & Stderr Pipe Drain (`src/libgodot/debugger/native_pipe_transport.cr`)**:
  - Enabled lightweight Windows attach flags (`-n`, `bin.dbginfo=false`, `bin.relocs.apply=false`, `bin.demangle=false`, `bin.strings=false`, `dbg.exitkills=false`), cutting attach latency ~14× (5.6–7.0 s → ~400 ms) and `r2` RAM ~6× (181 MB → ~30 MB) without killing the target process on detach.
  - Added `cmd_with_timeout` (15 s safety timeout for inspection commands, unlimited for worker `dc`) and a background OS-thread stderr pipe drain into a bounded 16 KB buffer to prevent 4 KB Win32 anonymous pipe deadlocks.
- **Async Background Attach, `dij` Stop-Event Parsing & `.cr`-Only Breakpoint Hygiene (`src/libgodot/debugger/radare_driver.cr`, `src/editor/debugger/session_controller.cr`, `src/editor/debugger/crystal_debugger_plugin.cr`, `src/libgodot/editor.cr`)**:
  - Added `RadareDriver#attach_async` and `DebuggerSessionController#attach_async` so attaching `radare2` never blocks the Godot Editor main loop; deduplicated PID handshakes across TCP capture and file polling; replaced broken `c.cmd("d?")` help-text checks with parsed `dij` JSON `DebugStopEvent` inspection; filtered editor breakpoints strictly to `.cr` files; gated Auto-Attach to active `.cr` breakpoints/watches by default (with `LAPIS_DEBUGGER_AUTO_ATTACH=always` override); throttled SMB handshake/cache polling and removed redundant `dbg.call("poll")`.

#### Native `radare2` Debugger Attach, PDB/DWARF `SymbolEngine`, Live `VariableTracer` & Windowed Editor UI Verification (`v0.7.26`)
- **Thread-Safe `NativePipeTransport`, Desktop `Crystal::Debug::All` & Multi-Threaded Stop Sync (`src/libgodot/debugger/native_pipe_transport.cr`, `src/libgodot/debugger/radare_driver.cr`, `src/compiler/lapis_compiler_lib.cr`)**:
  - Added `NativePipeTransport` over raw blocking Win32/POSIX pipes with `::Thread::Mutex` and `ExecutionContext`-free `@dc_wakeups` polling in `RadareDriver`, auto-continuing past transient Windows `ntdll!DbgBreakPoint` attach breaks and synchronizing stopped thread registers via `dij` -> `dp=<tid>` + `.dr*`.
  - Enabled `Crystal::Debug::All` (`LineNumbers | Variables`) on native desktop debug targets in `LapisEmbeddedCompiler` while preserving `Crystal::Debug::Default` on WebAssembly/Android and `Crystal::Debug::None` on release builds.
- **Dynamic `DbgHelp` PDB / DWARF `SymbolEngine` & Hardware Watchpoint `VariableTracer` (`src/libgodot/debugger/pdb_symbol_engine.cr`, `src/libgodot/debugger/variable_tracer.cr`)**:
  - Added runtime-loaded `DbgHelp` PDB and DWARF source-line relocation (`select_post_prologue_entry`), typed local/parameter decoding, `self.@ivar` heap dereferencing, Godot `ObjectDB` `ObjectID` liveness tagging, hardware watchpoints (`dbw 0x<addr> w|rw|r`), and non-stopping line tracepoints.
- **Pre-`_ready` Handshake, Godot 4.8 `EditorDock` Session UI & Live Windowed UI Testing (`src/libgodot/debugger/agent.cr`, `src/editor/debugger/`, `src/libgodot/editor/action_driver.cr`, `spec/radare_live_debugger_spec.cr`, `spec/editor_window_debugger_ui_spec.cr`)**:
  - Added zero-race `.godot/crystal_debugger_ready_<pid>.json` pre-`_ready` attachment, decoupled child window embedding during native `radare2` debugging, upgraded the 7-sub-tab `CrystalRadareSessionTab` UI, fixed `src/lapis.cr` `LAPIS_CORE_LOADED` include-guard ordering, and added automated live `radare2` and visible Windowed Godot Editor UI test suites.

#### Crystal `1.23-dev` Upstream Sync (`cc6bf35dc`), Cross-Module `@[AlwaysInline]`, Wasm32 `AttributeRef` ABI & RFC 0014 `select` Timers (`v0.7.25`)
- **Upstream `crystal-lang/crystal` Sync (`b2a582595` → `cc6bf35dc`) & Embedded Stdlib VFS (`rsrc/compiler/stdlib_vfs.zip`, `src/compiler/lapis_compiler_lib.cr`)**:
  - Synchronized `sol-vin/crystal` (`wasm32-emscripten`) and Lapis's embedded `stdlib_vfs.zip` with 28 upstream Crystal `1.23-dev` commits, including `Crystal::ABI::ArgType` `LibLLVM::AttributeRef` attributes (preserving Clang-aligned Wasm32 `sret`/`byval` and single-scalar aggregate unwrapping), RFC 0014 `Channel.select` timeout unification (`EventLoop::Emscripten#timeout`), cross-module `@[AlwaysInline]` inlining, `io_uring`/polling timer lifetime fixes, and parser/lexer AST location fixes.
  - Updated `LapisEmbeddedCompiler`'s `Crystal::CodeGenVisitor#target_def_fun` (`*, direct_call = false`) and WebAssembly iterative worklist (`#codegen_fun(..., available_externally = false)` and `DeferredFunBody`) to propagate `context.proc_literal_counts` and `LLVM::Linkage::AvailableExternally` across multi-module `-O3` builds.
  - Aligned `Ameba::Security::Flow::DiskFiles#collect` override in `tools/lapis/src/core/ameba_ext.cr` (`found = Array(String).new`, `: Array(String)`) with upstream `ameba-security` under Crystal `1.23-dev` `-Dpreview_overload_order`.

#### `StaticSignalTable` Tombstone Recycling, 70% Load-Factor Rehashing & `TypedSignal` Fallback (`v0.7.24`)
- **Open-Addressed Slot Tombstone Recycling & Load-Factor Rehashing (`src/lapis/core/static_signal_table.cr`)**:
  - Marked emptied signal slots (`active_count == 0` in `deactivate_record` and `clear_slot_at`) as tombstones (`occupied = true`, `emitter_id = 0_u64`), decrementing `@active_slots` while tracking `@occupied_slots` separately for probe-chain occupancy (`StaticSignalTableStats#occupied_slots`).
  - Updated `find_or_create_slot` to reuse the first tombstone encountered along a probe chain and trigger `rehash_slots!` at `>= 70%` probe load (`@occupied_slots * 10 >= @slot_capacity * 7`), compacting tombstones in-place at the current capacity when `<= 50%` live or doubling `@slot_capacity` when `> 50%` live while synchronizing `SignalListenerRecord#slot_index` and re-entrant emission state—keeping the `emit` hot path 100% zero-allocation.
- **Graceful `TypedSignal` Fast-Path Fallback (`src/libgodot/signals/typed_signal.cr`)**:
  - Guarded `sub.typed_fast_path = (token != 0_u64)` after `StaticSignalTable.global.bind_by_hash(...)` in both `TypedSignal#connect` and `TypedSignal#bind` so any failed fast-path bind (`token == 0_u64`) cleanly falls back to `Godot.notify_untyped_signal` instead of silently dropping signal emissions.

#### WebAssembly LLVM Root Spilling (`Crystal::WasmGC`), Asyncify + WASM EH Dominance & Embedded Compiler Isolation (`v0.7.23`)
- **LLVM-Level WebAssembly Boehm GC Root Spilling & `--spill-pointers` Removal (`tools/lapis/src/commands/build.cr`, `scripts/build_web_editor_compiler.*`, `rsrc/compiler/stdlib_vfs.zip`)**:
  - Synced with `sol-vin/crystal` (`wasm32-emscripten`) `Crystal::WasmGC` LLVM IR root spilling (covering raw pointers, pointer-carrier structs, and mixed scalar/pointer Crystal unions with entry zero-initialization and lifetime kills) and refreshed `rsrc/compiler/stdlib_vfs.zip` (`src/gc/boehm.cr` `wasm32` fork/pthread guards).
  - Removed redundant Binaryen `--spill-pointers` passes across `lapis build web`, `libplugin.wasm`, `lapis_compiler.wasm`, and `scripts/verify_wasm32_abi.ps1`, eliminating dead-root retention leaks and C++/LLVM false-positive stack spilling while shrinking compiled `.wasm` modules.
  - Updated `Lapis::Core::CrystalToolchain.probe_capabilities` (`wasm32_emscripten_fibers`) to require `compiler/crystal/wasm_gc.cr` so stale pre-`WasmGC` cached toolchains are automatically flagged by `lapis doctor --crystal-readiness`.
- **WebAssembly Exception Handling + Binaryen Asyncify Fiber Yields (`tools/lapis/src/commands/build.cr`)**:
  - Integrated the `sol-vin/crystal` WASM EH `catchpad` dominance fix allowing cooperative fiber yields (`Fiber.yield`, `Godot.await`) inside `rescue` and exceptional `ensure` blocks under `-O0` through `-O3` (`--release`), and paired `-fwasm-exceptions` with explicit `-sWASM_LEGACY_EXCEPTIONS=1` across Emscripten `SIDE_MODULE=2` and Web Worker compiler link pipelines.
- **Embedded Compiler Cross-Target `cl::opt` Reset & Windows `DbgHelp` Pre-Initialization (`src/compiler/lld_bridge.cpp`, `src/libgodot/editor/embedded_compiler_client.cr`)**:
  - Added `llvm::cl::ResetAllOptionOccurrences()` after each in-process LLD invocation in `lapis_lld_link` so `wasm-ld`'s `-mllvm -exception-model=wasm` options never leak into subsequent native `x86_64`/`aarch64` compilations on the persistent compiler thread.
  - Pre-initialized host `Exception::CallStack` (`SymInitializeW`) on Windows before `LoadLibraryW` maps `lapis_compiler.dll`, preventing `DbgHelp` symbol-invasion stack overflows on the first post-compile exception unwind.

#### Parked-Fiber Boehm GC Root Scanning & Crystal `1.22.x` vs. `1.23+` Runtime Bootstrap Parity ([`#12`](https://github.com/sol-vin/lapis/issues/12))
- **Idempotent Per-Module `GC.init` & Unified `Crystal.lapis_init_runtime` (`src/libgodot/gc_safety.cr`, `src/libgodot/bridge.cr`, `src/compiler/lapis_compiler_lib.cr`)**:
  - Resolved a severe use-after-free regression introduced in `0.6.50` / `0.7.9` where GDExtension shared libraries (`game.so`/`.dll`/`.dylib`, `plugin.*`, and CI-built addons) compiled with official Crystal `<= 1.22.3` booted via `crystal_godot_init` without invoking `GC.init` (because upstream Crystal `1.23-dev` / `stdlib_vfs` moved `GC.init` inside `Crystal.init_runtime`, whereas Crystal `<= 1.22.3` only invoked `GC.init` inside `Crystal.main`).
  - Without `GC.init`, `GC.before_collect` (`GC_set_push_other_roots` / `Fiber#push_gc_roots`) and `LibGC.set_start_callback { GC.lock_write }` were never registered (and were dead-code eliminated), causing Boehm GC collections triggered on the host fiber (`_process`, signals, timers) to skip parked `Fiber` `mmap` stacks and prematurely free live stack-local objects.
  - Made `GC.init` strictly idempotent per shared-library module across all Boehm GC targets (native multi-threaded, `-Dwithout_mt`, Android, and WebAssembly) with self-callback chaining protection and post-init runtime verification (`GC.lapis_initialized?` and `GC.lapis_fiber_roots_active?`, installing a fallback fiber-root scanner if `GC_get_push_other_roots` is ever null).
  - Added `Crystal.lapis_init_runtime` (invoked from `crystal_godot_init`) to uniformly initialize closed POSIX stdio descriptors (`init_stdio_closed` on Crystal `<= 1.22.x`), `Crystal::Tracing.init`, `GC.init`, and `Crystal.init_runtime` across both Crystal `1.22.x` and `1.23+`, and applied matching idempotent `GC.init` guards to `LapisEmbeddedCompiler` (`run_engine_loop` and `ensure_wasm_runtime!`).
- **Automatic Native Main-Loop Pumping for Cooperative Fibers (`src/libgodot/bridge.cr`, `src/libgodot/signals/subscription.cr`)**:
  - Updated `Godot::Bridge.on_main_loop_frame` on native targets to flush `Godot::ThreadSafety.flush_main_thread_queue!` and `Godot.pump_awaiting_fibers_once_per_frame!` (matching WebAssembly parity), and tracked active waiters across `Godot.spawn`, `Godot.await(seconds)` / `Godot.delay`, `Godot.next_frame`, and `Godot.physics_frame` so spawned cooperative fibers never starve when no node manually calls `Fiber.yield` in `_process`.

### Added

#### Frame-Stepped `Godot::Coroutine` (`Lapis::Coroutine`) & Boehm GC Fiber-Root Guardrails
- **Pooled Frame-Stepped Coroutines (`src/libgodot/coroutine.cr`, `src/lapis.cr`, `docs_src/04_concurrency/01_fibers_and_cooperative_await.yml`)**:
  - Added `Godot::Coroutine` (aliased as `Lapis::Coroutine` and constructors `Godot.coroutine` / `Lapis.coroutine`) for deterministic per-frame blocking game loops, nested pause/modal menus, cutscenes, and turn-based state machines (`#step(delta)`, `Coroutine.yield_frame`, `Coroutine.yield_frames`, `Coroutine.wait_seconds`, `#cancel!`).
  - Uses `.bss`-rooted per-thread worker `Fiber` pools (avoiding Windows dynamic `LoadLibrary` TLS GC blind spots, Android Bionic ELF TLS alignment limits, and `ExecutionContext::Parallel` work-stealing of Godot's `main_fiber`) so normal coroutine completion, `#cancel!` stack unwinding (executing nested `ensure` blocks), and unhandled exceptions (routed to `Godot.print_error` and `#error`) return cleanly to `#step` without ever parking Godot's main thread.
- **Static Binary Analyzer, `lapis doctor`, CI Addon Symbol Gates, & Dual-Compiler Parity Specs**:
  - Extended `Lapis::Debugger::BinaryAnalyzer#audit_gc_safety` (`lapis analyze`) and `spec/r2_gc_safety_spec.cr` with `has_fiber_root_scanner` and `has_start_callback`, flagging any Boehm-GC Crystal GDExtension binary missing `GC_set_push_other_roots` or `GC_push_all_eager`.
  - Added a `GDExtension GC & Fiber Roots` diagnostic check (with automatic `lapis doctor autofix` rebuild remediation) in `tools/lapis/src/commands/doctor.cr` to detect stale `0.6.50` / `0.7.9` binaries lacking `GC_set_push_other_roots`.
  - Hardened `.github/actions/build-lapis-addon/action.yml` and `template-addon/.github/workflows/ci.yml` to fail CI builds if `crystal_library_init`, `crystal_godot_init`, `GC_set_push_other_roots`, or `GC_push_all_eager` are missing from compiled binaries, and wired `spec/coroutine_spec.cr` and cross-platform `spec/r2_gc_safety_spec.cr` into CI (`test.yml` and `release.yml`).
  - Added `spec/coroutine_spec.cr`, `spec/suites/test_fiber_gc_parked_roots.cr`, and `tools/lapis/spec/gc_fiber_compiler_parity_spec.cr` verifying `Godot::Coroutine` lifecycle/pooling, parked-fiber stack-only heap root retention, and headless Godot execution under both external Crystal (`LAPIS_DISABLE_EMBEDDED_COMPILER=1`) and embedded `liblapis_compiler`.

### Changed

#### Godot Engine 4.8-stable Official Production Release Upgrade (`v0.7.0`)
- **Godot 4.8-stable (`v4.8.stable.official.6b1d9928d`)**:
  - Upgraded target Godot Engine version to official `4.8-stable` and bumped Lapis milestone version to `0.7.0` across `godot-version.yml`, `shard.yml`, `tools/lapis/shard.yml`, `src/bridge/godot_version.h`, `src/lapis.cr`, `Dockerfile.test`, Android precompiled `crystal_bridge.o` objects, documentation, CI/CD workflows, and starter templates.
  - Dumped `extension_api.json` and `gdextension_interface` definitions from Godot `4.8-stable` and regenerated all typed Crystal classes, global enums, and singletons in `src/libgodot/generated/`.

### Added

#### Embedded Ameba Linter, Security Scanner & In-Process LSP, `godot_initialize`, & Context-Aware Instantiation
- **Embedded Ameba Toolchain (`lapis lint` & `lapis lsp`)**:
  - Embedded `ameba`, `ameba-security` (`Security/ShellCommand`, `Security/FileAccess`, `Security/InsecureCrypto`, `Security/UnsafeDeserialization`), and in-process `ameba-ls` JSON-RPC 2.0 Language Server directly into `lapis`, removing external `crystalline` binary dependencies.
- **Ergonomic `godot_initialize` Constructor Macro & Context-Aware Instantiation**:
  - Added `godot_initialize` across `node`, `resource`, `resource_card`, `gdclass`, `gmodule`, and `Godot::Object` subclasses with live `godot_ptr` binding in `create_proc`.
  - Added `Godot::Bridge.ready?`, `Godot.engine_ready?`, `Godot::Object#engine_backed?` / `#detached?` / `#headless?`, polymorphic `Godot.create(klass, for: owner)` / `Klass.create(for: owner)`, and context-aware `Node#add_child(T.class)` / `add_sibling(T.class)` / `spawn(T.class)`.

## [4.8-rc1] - 2026-11-27

### Changed

#### Godot Engine 4.8-rc1 Release Candidate Upgrade (`v0.6.0`) & Unified Release Workflow
- **Godot 4.8-rc1 (`v4.8.rc1.official.7c97c2977`)**:
  - Upgraded target Godot Engine version to `4.8-rc1` and bumped Lapis version to `0.6.0` across `godot-version.yml`, `shard.yml`, `tools/lapis/shard.yml`, `src/bridge/godot_version.h`, `src/lapis.cr`, `Dockerfile.test`, documentation, CI/CD workflows, and starter templates.
  - Dumped `extension_api.json` (`rsrc/extension_api.json`) from Godot `4.8-rc1` and regenerated all 1,069 typed Crystal classes, global enums, and singletons in `src/libgodot/generated/`.
- **Single-Release Clobber & Remake CI Workflow (`.github/workflows/release.yml`)**:
  - Consolidated GitHub Releases onto `Release 4.8-rc1` (`make_latest: true`, `prerelease: false`), removing the redundant duplicate floating `latest` release/tag while preserving `/releases/latest/download/...` installer URLs.
  - Configured release publishing on `master` and active `4.8-rc*` milestone branches to cleanly clobber and remake `Release <tag>` (`target_commitish: ${{ github.sha }}`) on every verified push, and re-initialized GitHub Pages documentation starting cleanly from `4.8-rc1`.

## [4.8-beta1] - 2026-10-26

### Added

#### `await` Object Disposal Flags (`AwaitState::Freed`, `AwaitStatus#freed?`), `DisposedObjectError` Propagation, & Immediate Fiber Unblocking
- **`AwaitState::Freed` & `AwaitStatus(T)` Disposal Predicates**:
  - Added `Freed` state to `Godot::AwaitState` (`#freed?`, `#disposed?`) and extended `Godot::AwaitStatus(T)` with `instance_id : UInt64`, `#freed? : Bool`, `#disposed? : Bool`, `AwaitStatus.freed(instance_id)`, `AwaitStatus.disposed(instance_id)`, and symbol comparison (`status == :freed` / `status == :disposed`).
  - Updated `AwaitStatus(T)#value!` to raise `Godot::DisposedObjectError` when called on a freed status, and exported `DisposedObjectError` in `Lapis` and at top-level (`src/lapis.cr`).
- **Consistent Disposal Semantics Across `await`, `await!`, and `await?`**:
  - `await`: Returns `AwaitStatus(T).freed(target_id)` (`status.freed? == true`, `status.ok? == false`, `status.timed_out? == false`) without raising when the target object or `SceneTreeTimer` is already disposed or freed mid-wait.
  - `await!`: Raises `Godot::DisposedObjectError` when the target object or `SceneTreeTimer` is already disposed or becomes disposed during the wait.
  - `await?`: Returns `nil` when the target object or `SceneTreeTimer` is disposed (including 0-arg `TypedSignal#await?` and `SceneTreeTimer` `await?`, which return `Bool?`: `true` on emission, `false` on timeout, `nil` on disposal).
- **Immediate (ASAP) Fiber Unblocking on Object Disposal**:
  - Hooked `Object#destroy`, `Node#queue_free`, and the GDExtension C++ `free_fn` destructor to mark active awaiting `SignalSubscription` instances as `freed` and immediately wake waiting fibers on the Main Thread (`Godot.wake_freed_awaiters!`) or at the start of the next frame tick (`Godot.pump_awaiting_fibers_once_per_frame!`), returning control to awaiting nodes without frame starvation.

#### Variadic `Proc(*U, R)` Signal Piping (`>>` and `>`) on `TypedSignal` & `BoundSignal`
- **Fast-Path `TypedSignal#>>` & Strict `TypedSignal#>` Proc Piping (`src/lapis/extras/operators.cr`)**:
  - Replaced fixed-arity `0..4`-argument `Proc` overloads on `BoundSignal` with a single variadic `def >>(proc : Proc(*U, R)) : SignalSubscription forall U, R` supporting arbitrary `0..N` argument arities with automatic arity trimming, polymorphic downcasting (`as_a?`), and numeric coercion.
  - Added variadic `TypedSignal(*T)#>>(proc : Proc(*U, R))` and strict `TypedSignal(*T)#>(proc : Proc(*T, R))` overloads that bind directly to `Lapis::Core::StaticSignalTable` via `bind(proc)` on exact signature matches and keep adaptive/trimmed pipes on the `StaticSignalTable` fast path (`typed_fast_path? == true`).

#### `Object` / `Resource` `@[Export]` Marshalling, Rich Signal Arguments, & `suffix:` Export Support
- **Typed `Object`, `Resource`, and `Node` Exports & Signal Marshalling**:
  - Unboxed and boxed `Object`, `Resource`, and `Node` (including nilable `T?`) properties in `_godot_set_property` and `_godot_get_property` across `node`, `gmodule`, and `Object.inherited` macros, guarding null `GDExtensionObjectPtr` pointers in `bridge_variant_from_type`.
  - Added `Enum`, `Vector2`, `Vector3`, `Color`, and `Object` type support across `SignalArgInfo`, `Bridge.emit_signal`, `Bridge.object_call`, `Bridge.pack_args`, `Variant`, and `TypedSignal`.
  - Added `suffix:` keyword argument support on `@[Export]` and `@[ExportRange]` annotations and expanded `CrystalScript` validator diagnostics.
- **Ergonomic Polymorphic Downcasting Aliases (`Godot::Object#godot_as?`, `Godot::Object#godot_as`)**:
  - Added `godot_as?(type : T.class) : T?` and `godot_as(type : T.class) : T` on `Godot::Object` delegating to `as_a?` and `as_a` alongside `as_g?` and `as_g`.

### Changed

#### Godot Engine 4.8-beta1 Upgrade & API Binding Regeneration
- **Godot 4.8-beta1 (`v4.8.beta1.official.4d10419ca`)**:
  - Upgraded target Godot Engine version to `4.8-beta1` across `godot-version.yml`, `src/bridge/godot_version.h`, `src/lapis.cr`, `Dockerfile.test`, CI/CD workflows, and starter templates.
  - Regenerated `extension_api.json` (`rsrc/extension_api.json`) and 1,069 typed Crystal classes (`src/libgodot/generated/classes/classes_part1..6.cr`) for Godot 4.8-beta1, including new `SubMenuButton` class, `Performance::Monitor` / `DisplayServer::Feature` / `RenderingServer` enum additions, and updated `AudioServer`, `GraphEdit`, `CodeEdit`, and `WebXRInterface` signatures.
  - Enhanced C++ bridge version matching (`bridge_version_matches` in `src/bridge/crystal_bridge.cpp`) and `Lapis::Commands::ExportTemplates` to support `alpha`, `beta`, and `rc` stage prefixes alongside `dev`.
  - Updated `tools/api_generator/generate_bindings.cr` and `tools/lapis/src/commands/bind/engine.cr` so `Godot::Object#initialize` automatically preserves `LeakTracker.register` and `_godot_bind_static_signals` across binding regenerations.
  - Added re-entrancy guard to `Godot::CrashHandler` on Windows so secondary faults during process teardown exit cleanly.

### Fixed

#### GDExtension Hot-Reload Stability, `uid://a` Collisions, & Standalone CI Workflows
- **Hot-Reload ClassDB Safety & Standalone Template CI**:
  - Resolved GDExtension hot-reload ClassDB re-registration and crash issues across `classdb_registry.hpp`, `extension_instance.hpp`, and `module_loader.hpp`.
  - Fixed `uid://a` scene resource UID collisions and improved standalone project sync isolation in `lapis sync`, `lapis build`, and `lapis clean`.
  - Updated `lapis setup` and GitHub Actions CI workflows (`test.yml`, `release.yml`, `build-lapis-game`, `build-lapis-addon`, and `template`/`template-addon` workflows) to support Godot `4.8-beta1` macOS split archives and `shard.override.yml` local path resolution.
- **GDExtension Pointer Safety, Busy-Parent `add_child` Deferral, & `lapis bind project` Keyword Sanitization**:
  - **`Bridge.find_alive_instance` Fast-Path Lookup (`src/libgodot/bridge.cr`)**: Checked `@@alive_instances_by_ptr[godot_obj]?` before calling `is_object_valid(godot_obj)`, preventing `ObjectDB::get_instance` (`Condition "slot >= slot_max" is true`) errors on unboxed/stack pointers and eliminating redundant FFI calls for non-Crystal Godot objects.
  - **`CrystalScript` Virtual Callback Unmarshaling (`src/libgodot/script/script.cr`, `src/bridge/dispatch_signals.hpp`)**: Dereferenced `args[0]` (`Object**` on the C++ stack) in `_instance_create` and `_placeholder_instance_create`, returned `null` in game mode (`!Godot.editor_hint?`) for native GDExtension dispatch, and guarded `bridge_placeholder_script_instance_create` against double-dereferencing valid `Object*` pointers.
  - **`ResourceFormatSaverCrystal` `_save` Stack Pointer Guard (`src/libgodot/script/resource_format.cr`)**: Avoided calling `Bridge.is_object_valid(args[0])` on raw `const Ref<Resource>*` stack addresses during resource saving.
  - **Busy-Parent `add_child` / `add_sibling` Deferral & $O(1)$ FFI Dispatch (`src/libgodot/extensions/node.cr`)**: Added `Node#busy_setting_up_children?` to automatically defer `add_child` and `add_sibling` when an ancestor node is locked propagating `_enter_tree` or `_ready`, and guarded standalone `children` array mutations behind `if @pointer.null?` to avoid $O(N)$ `get_children` FFI allocations on in-engine calls.
  - **`lapis bind project` Keyword Sanitization & `addons/` Filtering (`tools/api_generator/`, `tools/lapis/src/commands/bind/`)**: Sanitized all Crystal reserved keywords in GDScript parameter names (`alias` -> `alias_arg`, etc.) and excluded `res://addons/` global GDScript classes by default unless `--include-addons` is specified.

## [0.1.0] - 2026-10-16

### Added

#### Automated Zero-Allocation Assertion Engine & Hot Loop Profiler
- **Core Profiler Engine (`Lapis::Profiler::AllocationProbe`, `AllocationSnapshot`, `AllocationReport`)**:
  - Implemented low-overhead point-in-time GC statistic tracking capturing total allocated bytes, bytes since GC, heap size, and free bytes with zero probe measurement overhead.
  - Added microsecond-precision hot loop profiling with warm-up cycles, GC suppression (`GC.disable`), throughput calculations (ops/sec, B/iter), and diagnostic troubleshooting guidance for CI failures.
- **Two-Tier Declarative DSL (`Lapis::Profiler.audit`, `hot_loop`)**:
  - Introduced fluent audit builder pattern (`Lapis::Profiler::AuditBuilder`) supporting chaining `.iterations`, `.warmup`, `.max_bytes`, and `.assert_zero_allocation`.
  - Added concise one-liner macro `Lapis::Profiler.hot_loop(name, iterations) do ... end`.
- **Integrated Spec Matchers & Test Helpers**:
  - Added `assert_zero_allocation`, `assert_max_allocations`, `assert_bytes_per_iteration`, and `profile_allocations` to `Lapis::Test`.
  - Added custom Spec matchers `allocate_zero_bytes`, `allocate_at_most`, `allocate_bytes_per_iteration`, and alias `expect_zero_allocation` in `Spec::Expectations`.
  - Solved Windows x64 ABI calling convention return-buffer alignment for struct-returning procs via generic `forall T` dispatch.
- **Automated Verification Suite (`spec/zero_allocation_spec.cr`)**:
  - Created 24-example automated spec suite verifying zero allocations across 2D/3D spatial math (`Vector2`, `Vector3`, `Transform2D`, `Transform3D`, `Rect2`, `Basis`, `Quaternion`, `AABB`), color spaces (`Color`, `HSV`), and gameplay math.

## [4.8-dev7] - 2026-10-10

### Added

#### Fast-Path Image Buffer Blitting & Direct PackedByteArray Indexing
- **Zero-Copy Video & Texture Streaming**:
  - Implemented `Image#update_buffer(width, height, format, slice, mipmaps)` and `Image.create_from_buffer(width, height, format, slice, mipmaps)` enabling zero-copy, zero-allocation pixel transfer directly from native decoders (such as LibVLC in `emerald`) into Godot `Image` and `ImageTexture` at 60+ FPS.
  - Added `Image#read_buffer(destination_slice)` and `Image#to_slice` for high-throughput image memory extraction and reading.
  - Added native C++ GDExtension bridge helpers `bridge_image_update_buffer`, `bridge_image_copy_to_buffer`, and `bridge_packed_byte_array_operator_index` in `crystal_bridge.cpp`, binding directly to `godot_packed_byte_array_operator_index` without intermediate variant wrapping or heap copies.
  - Documented architecture and usage in `Docs::I_ARCHITECTURE_AND_EXTENSIONS::B_CPP_BRIDGE_LOADER#topic_02_zero_copy_image_buffers`.

#### Automatic ResourceFormatLoader & Saver Registration & Virtual Dispatch
- **Custom Resource Format Loaders & Savers**:
  - Implemented fast-path C++ GDExtension virtual method dispatch in `extension_instance.hpp` for all `ResourceFormatLoader` methods (`_get_recognized_extensions`, `_handles_type`, `_get_resource_type`, `_get_resource_script_class`, `_get_resource_uid`, `_load`, `_recognize_path`, `_exists`) and `ResourceFormatSaver` methods.
  - Added macro-generated `def self.ensure_registered` and automatic `init_proc` dispatch during `crystal_godot_init` so custom loader and saver nodes (such as `emerald`'s `ResourceFormatLoaderEmerald` for MP4 video files) are automatically recognized and registered with `ResourceLoader` and `ResourceSaver` upon engine startup and editor scan.

#### Strict Resource Type Property Hinting
- **Type-Safe Inspector Resource Filtering**:
  - In `classdb_registry.hpp`, `src/libgodot/macros.cr`, and `src/libgodot/script/script.cr`, exported typed `Resource` properties (e.g., `property media_resource : EmeraldMediaResource?`) automatically receive `PROPERTY_HINT_RESOURCE_TYPE` (17) and hint string set to the target class name.
  - Limits inspector drop-down pickers, file dialogs, and drag-and-drop targets strictly to the specified resource type instead of accepting all Godot resources.

#### Enhanced Crash Forensics & Panic Diagnostics
- **Context Record Register Inspection**:
  - Enhanced Windows SEH panic handler in `src/libgodot/crash_handler.cr` to print instruction pointer (`fault_ip`) and CPU register state (`RCX`, `RDX`, `RAX`) upon access violations (`0xC0000005`) for immediate crash triage.

#### Dead-Pointer Safe `try?` and `if_alive` Invocations
- **Dead-Pointer Protected Calls**:
  - Implemented `Godot::Object#try? : self?` and `Godot::Object#try?(&block)` providing dead-pointer armor that verifies engine instance survival in Godot's ObjectDB (`alive?`) before dispatching blocks or returning references.
  - Returns `nil` safely if an object has been destroyed or freed via GDScript or engine calls, preventing `Godot::DisposedObjectError` or native segmentation faults.
  - Added `Object#try?`, `Nil#try?`, and `Nil#if_alive` primitive extensions allowing idiomatic calls like `@heal_sfx.try?(&.play)` on nilable union types (`Godot::AudioStreamPlayer?`).

#### Statement-Based Tween Pipeline with Auto Call-Peeling
- **Declarative Tween DSL**:
  - Transformed macro `tween(target) do ... end` to peel apart statement blocks, automatically compiling sequential calls (`animate`, `chain()`, `parallel()`, `ease`, `trans`) into fluent tween pipelines.
  - Enforced compile-time checked property identifiers instead of symbols/strings (e.g., `animate(position, to: 120, in: 4.seconds)`).
  - Added `Godot::Ease` (`Ease.In`, `Ease.Out`, `Ease.InOut`) and `Godot::Trans` (`Trans.Linear`, `Trans.Cubic`, `Trans.Bounce`, etc.) enum aliases for ergonomic tween easing.
  - Added `CanvasItem#alpha` alias for direct modulation alpha tweening.

#### Nilable Wildcard Node Queries
- **Safe Wildcard Result Filtering**:
  - Enhanced subscript queries `self[path, Type]?` and `self[path, Array(Type)]?` to return `nil` instead of empty arrays when wildcard queries match zero nodes, making queries like `hitbox = self["Enemies/*/Hitbox", Area2D]?` cleanly checkable with `try?` or `if`.
#### Starter Template 3D Visual Showcase
- **Redesigned Starter Scene**:
  - Transformed the starter template (`template/scenes/main.tscn`, `template/src/main.cr`) into a focused 3D visual showcase featuring an orbiting `Camera3D` revolving around a textured 3D `MeshInstance3D` cube and a billboarded particle system (`GPUParticles3D`) with Lapis branding.
  - Added configurable exported camera properties: `orbit_speed`, `orbit_radius`, `orbit_height`, and `orbit_enabled`.
  - Implemented dynamic real-time particle color cycling using intermediary HSV color structures.
  - Replaced legacy boilerplate nodes (`PlayerController`, `GameHUD`, `MyCrystalNode`, `MyGDNode`) with modern typed `onready` property references.
  - Updated template test specifications (`template/spec/main_spec.cr` and `template/spec/editor/editor_spec.cr`) for `MainNode` properties and custom `initialized` signal.

#### Advanced Color Space Manipulation & HSV Representation
- **Intermediary HSV Color Struct**:
  - Implemented `Godot::Color::HSV` mutable representation struct with `h`, `s`, `v`, `a` components, `to_color`/`to_rgb` conversions, and immutable with-builder helpers (`with_h`, `with_s`, `with_v`, `with_a`).
  - Added `Godot::Color#hsv`, `to_hsv`, `to_hsva`, and mutable property accessors (`h`, `s`, `v`, `h=`, `s=`, `v=`).
  - Added fluent non-mutating color modifier helpers: `with_h`, `with_s`, `with_v`, `with_hsv`, `with_alpha`, and `luminance` (ITU-R BT.709 relative luminance).
  - Shipped comprehensive color conversion and manipulation library in `src/lapis/color.cr` supporting HSL, CMYK, XYZ, Lab, Oklab, Oklch, color harmonies, gradients, palettes, and WCAG contrast calculations.

#### Object Downcasting & Typed Re-Wrapping
- **Typed Casting Ergonomics**:
  - Added `Godot::Object#as_a(T)` / `as_a?(T)` and aliases (`cast_to`, `cast_to?`, `as_t`, `as_t?`) allowing type-safe re-wrapping or polymorphic downcasting of native Godot engine objects and refcounted instances.
  - Updated `Lapis.match_cast` to leverage `as_a?` for polymorphic downcasting of Godot objects.

#### ClassDB & FileSystem Automatic Reload
- **Centralized GDExtension Reload Helper**:
  - Extracted `CrystalIntegrationPlugin.trigger_extension_reload` to handle safe teardown, reloading, and restoring inspected scene nodes.
  - Automatically triggers `EditorFileSystem#scan` and `EditorFileSystem#scan_sources` to immediately refresh Godot's `CreateDialog` and ClassDB registry so newly authored Crystal nodes show up without restarting the editor.
  - Connected reload and filesystem rescanning to both the "Build" toolbar button and pre-run `_build` (F5 / Play / F6).
- **External DLL Build Watchdog**:
  - Added `check_external_game_dll_update` watchdog in `CrystalIntegrationPlugin#_process(delta)` to detect external builds of `bin/game.dll` (e.g., via CLI `lapis build` or `make all`) and reload GDExtension automatically.

#### Type-Safe Fluent Tween Pipeline DSL
- **Unquoted Property & Sub-Property Identifiers**:
  - Upgraded `tween(target) do ... end` to support unquoted direct property symbols (`modulate`, `scale`, `position`) and real engine sub-properties using dot syntax (`modulate.a` -> `"modulate:a"`, `position.x` -> `"position:x"`).
  - Preserved symbols, strings, and direct block assignments.
- **Compile-Time Static Type Safety**:
  - Injected static type checks in tween pipeline macro expansion, rejecting mismatched assignment types (e.g. passing invalid types to `to:` or `from:`) directly at compile time.
  - Added Vector zero and one convenience constructors (`Vector2.zero`, `Vector2.one`, `Vector3.zero`, `Vector3.one`, etc.).

#### Wildcard & Multi-Node Query Operators (`*`)
- **Operator `*` for Wildcard & Regex Matching**:
  - Untyped queries: `self * "Node/*/Mesh"` -> `Array(Godot::Node)` and `self * /^Enemy_\d+/` -> `Array(Godot::Node)`.
  - Strongly-typed tuple queries: `self * {"Node/*/Mesh", MeshInstance3D}` -> `Array(MeshInstance3D)` and `self * {/^Enemy_\d+/, CharacterBody3D}` -> `Array(CharacterBody3D)`.
  - Chained path traversal: `self / "MyNodes" * "Mesh"` and `self / "MyNodes" * {"Mesh", MeshInstance3D}`.
- **Strict Compile-Time Non-Nillable Type Enforcement**:
  - Multi-node queries reject nillable types (`T?` or `(T | Nil)`) at compile time via macro error, ensuring queries return empty arrays `[]` rather than arrays of nils.

#### Automated Commit Versioning & README Badge Management
- **Lapis Version 0.0.255**:
  - Version aligned across `shard.yml`, `tools/lapis/shard.yml`, and `README.md`.
- **Automated README Badge Management**:
  - Integrated `badges.yml` source of truth rendered directly into `README.md` via `<!-- carbon:badges -->`.
  - Configured badges: Crystal constraint, dynamic Lapis release version, Godot engine version, Tests CI status, Release CI status, API Documentation, Benchmarks report, Slides tour, and MIT License.

#### Fluent DSL Helpers, Ancestor Navigation & Group Query DSL
- **Upward Ancestor Search via `<<` Operator**:
  - `hitbox << Player` and `hitbox << Player?`: Symmetrical with the typed scene pipeline (`scene > Type`), searches upward through parent hierarchy for the nearest ancestor matching type `T`.
  - Non-nil type arguments (`hitbox << Player`) return `Player` and raise `Godot::NodeNotFoundError` if not found.
  - Nilable type arguments (`hitbox << Player?`) return `Player?` (`nil` if not found).
  - Programmatic parity: `Node#find_ancestor_as(type : T.class) : T?` and `Node#find_ancestor_as!(type : T.class) : T`.
- **Fluent `group(:name)` DSL via Zero-Allocation `struct GroupQuery`**:
  - `group(:enemies).each(as: Enemy) { |e| e.take_damage(50) }`: typed group iteration.
  - `group(:enemies).to_a(as: Enemy)`: typed array collection (`Array(Enemy)`).
  - `group(:boss).first(as: Boss)` and `group(:boss).first!(as: Boss)`: safe and strict first member access.
  - `group(:enemies).call("alert", player.global_position)`: group method broadcasting.
  - `.size`, `.empty?`, and `.any?`: group metrics and predicates.
  - Exposed consistently across `Godot::Node#group`, `Godot::SceneTree#group`, `Godot.group`, and top-level `group(:name)`.
- **Compile-Time Asset Extension Type Inference (`load` & `preload`)**:
  - Global `load(path, as: type = nil)` and `preload(path, as: type = nil)` macros infer concrete wrapper types from file extensions:
    - `.tscn`, `.scn` -> `Godot::PackedScene`
    - `.png`, `.svg`, `.webp` -> `Godot::Texture2D`
    - `.wav`, `.ogg`, `.mp3` -> `Godot::AudioStream`
    - `.tres`, `.res`, and others -> `Godot::Resource`
  - Pairs seamlessly with the typed scene pipeline: `level = load("res://levels/level_1.tscn") > Level`.
- **Main Thread Dispatch Helper (`Godot.on_main_thread`)**:
  - `Godot.on_main_thread { ... }` and top-level `on_main_thread { ... }`: executes immediately if already on the main thread; thread-safely enqueues to `ThreadSafety` queue if on a worker thread.
- **Customizable `onready` Property Getters & Setters**:
  - Developers can define custom `def prop=(val : Type)` or `def prop : Type` methods in the node body to intercept assignments, attach signal listeners, clamp values, or perform custom logging while `onready` generates the backing field and automatically resolves the node during `_ready`.
- **Authoritative DSL Anti-Patterns & No-Nos Catalog**:
  - Explicitly prohibited bloated patterns: Node input delegation (`node.input_axis`), single-object `if_alive`, global `deferred` macros, and procedural group macros.
- **100% Comprehensive Crystal Editor Plugins Verification Suite**:
  - 8-pillar test suite in `spec/suites/test_editor_plugins_comprehensive.cr` testing `CrystalIntegrationPlugin` ClassDB registration, main screen protocol (`_has_main_screen`, `_get_plugin_name`, `_make_visible`), `EditorSettings` textfile extension safety, `CrystalDebuggerPlugin` breakpoint lifecycle, `CrystalHighlighter` syntax engine tokenization, build hook state transitions, and multi-addon side-by-side coexistence.
  - 6-pillar DSL and onready test suite in `spec/suites/test_dsl_helpers_and_onready.cr`.

#### Next-Gen Scene Pipeline, Tweening & Pattern Matching
- **Scene Pipeline Operator (`>`) & Fluent Mounting**:
  - `"res://scenes/enemy.tscn" > Enemy` and `packed_scene > Enemy`: instantiates and downcasts packed scenes directly to concrete wrapper type `T`.
  - `scene = Godot.load_as(PackedScene, path); companion = scene > Companion`: direct typed pipeline instantiation on loaded scenes.
  - `Node#add_child(node : T) : T forall T`: preserves concrete static type of added child nodes instead of returning `Void`, enabling `enemy = add_child("res://scenes/enemy.tscn" > Enemy)`.
  - Inline block configuration for child mounting: `add_child(scene > Enemy) do |e| ... end`.
  - Fluent configuration via `Object#build(&block)` and `Object#configure(&block)`.
  - Sibling pipeline parity: `add_sibling(scene > Enemy)` and `add_sibling(node : T) : T forall T`.
- **Fluent Chain & Parallel Tween DSL & Multi-Frame Testing**:
  - `tw = tween(item) do animate(...).chain.animate(...).parallel.animate(...) end`: expressive chain and parallel tween orchestration.
  - `macro tween(property_expr, to: value, in: duration)`: pure compile-time type-checked tweening catching typos (e.g. `boss.position.y`) at compile time with zero string allocations.
  - Full `Time::Span` duration support across `animate`, `delay`, and `Tween#tween_property`.
  - Deterministic multi-frame stepping via `tw.pause` + `tw.custom_step(delta)` for reproducible unit tests and game clock pacing.
  - 17-pillar multi-frame deterministic tween test suite in `spec/suites/test_tween_dsl.cr`.
- **Multi-Frame Signal Safety, Receiver Auto-Pruning & Cross-Thread Concurrency**:
  - `SignalSubscription` tracks listener receiver `receiver : Godot::Object?` and 64-bit ObjectDB `receiver_id : UInt64?`.
  - Self-pruning subscriptions: when an emitter OR receiver is destroyed, subscriptions automatically deactivate and skip callback invocations without crashes, leaks, or exceptions.
  - Added `TypedSignal#connect(receiver : Godot::Object, ...)` and `BoundSignal#connect(receiver : Godot::Object, ...)` overloads for explicit receiver tracking.
  - 7-pillar signal safety and dead-object pruning test suite in `spec/suites/test_signal_safety_multiframe.cr`.
  - 7-pillar destruction, cascade deletion, and cross-thread concurrency test suite in `spec/suites/test_destruction_and_threads_multiframe.cr` covering `queue_free()` frame boundaries, 50-node cascades, dynamic reparenting, concurrent OS threads, and channel streaming.
- **Expression-Oriented Pattern Matching (`match`)**:
  - `macro match(target, &block)`: multi-paradigm pattern matching DSL supporting:
    - Polymorphic class downcasting: `is Player do |p| ... end`
    - Variant unboxing: `is Int64 do |i| ... end`, `is String do |s| ... end`, `is Vector2 do |v| ... end`
    - Pattern guards: `is Player, if: p.health < 20 do |p| ... end`
    - Tuple destructuring: `is :jump, true do ... end`
    - Array Rest patterns: `is [first, .., last] do |f, l| ... end` and `is rest(head, _, _, tail) do |h, t| ... end`
    - Partial Dictionary patterns: `is dict(type: "chat", user: u, msg: m) do |_, u, m| ... end`
    - Wildcard patterns: `is _ do ... end` and `default do ... end`
- **Signal Cleanup & First-Class Emission**:
  - Added `TypedSignal#emit(*args : *T)` and `BoundSignal#emit(*args)` for first-class emission on signal accessors.
  - Added `disconnect_all` and `clear` on `TypedSignal`, `BoundSignal`, and `Godot::Object`.

### Fixed

#### ResourceFormatLoader & ResourceFormatSaver Teardown & RefCounted Cleanup
- **Automatic Deinit & ObjectDB Cleanup**:
  - Implemented automatic `deinit_proc` dispatch in `Bridge.deinit` across all registered `ClassRegistry.entries`, invoking macro-generated `def self.unregister` for custom `ResourceFormatLoader` and `ResourceFormatSaver` subclasses upon module deinitialization.
  - Replaced manual `.destroy` calls with `.unreference` for `RefCounted` instances across `ResourceFormatLoaderCrystal`, `ResourceFormatSaverCrystal`, and addon loaders, preventing reference-count underflow, leaked instances, and editor shutdown access violations (`0xC0000005`).

#### Multi-Module GC Safety & Boehm Collector Sweep Protection
- **GC Linked List Null-Guards**:
  - Implemented pointer null-guards on `Fiber.unsafe_each` and `Thread.unsafe_each` (`src/libgodot/gc_safety.cr`) to prevent `0xC0000005` access violations at address `0x8` during Boehm GC collection sweeps when secondary Crystal GDExtension modules (such as Diorite or custom addons) are loaded.

#### Subclass Member & Signal Inheritance in ClassDB
- **ClassDB Duplicate Registration Prevention**:
  - Filtered duplicate property, method, and signal registration on subclasses inheriting from registered Crystal parent classes, ensuring clean inheritance trees across custom nodes.

#### Dynamic Engine Version Resolution for Export Templates & Scaffolding
- **Dynamic Godot Version Alignment**:
  - Updated `lapis export-templates` and `lapis scaffold example` to dynamically determine the target Godot engine version (`4.8-dev7` / `4.8`) from `godot-version.yml` and engine discovery, eliminating legacy hardcoded `4.3.stable` artifacts.

#### Resilient Addon Installation on Windows File Locks
- **File-Lock Diagnostics & Error Recovery**:
  - Added graceful error reporting in `lapis install addon` when target DLLs are locked by active engine processes, prompting clean editor exit rather than unhandled IO crashes.

#### Deferred Autoload Root Mounting & Tree Validation
- **Safe Root Child Attachment**:
  - Deferred autoload mounting via `call_deferred("add_child")` and added `is_class("SceneTree")` guards to prevent startup warnings during early SceneTree initialization.
#### Onready Property AST Expansion & Sync Automation
- **Enhanced `onready` DSL Resolution**:
  - Added automatic child node path resolution from type class names when explicit path strings are omitted (e.g. `onready camera : Camera3D` automatically targets `"Camera3D"`).
  - Supported typed non-nilable and nilable (`Type?`) property accessors, ensuring non-nilable accessors return pure `T` with dead-pointer safety.
  - Auto-prefixed `::Godot::` namespace for engine built-in classes.
  - Removed legacy macro collision in `node_refs.cr`.
- **Consumer Engine Library Sync**:
  - Added `src/lapis/**/*.cr` to baked engine manifests across Windows, Linux, and macOS.
  - Updated `lapis sync` to automatically synchronize live workspace `src/` directly into consumer project dependencies (`template/lib/lapis`, `template-addon/lib/lapis`) or extract with overwrite from `BakedFileSystem`.
#### GDExtension ClassDB Registration & Reload Lifecycle
- **Clean ClassDB Reload Re-registration**:
  - Resolved `Attempt to register extension class signal 'ready_in_editor' for unexisting class 'CrystalIntegrationPlugin'` and resultant `0xC0000005` access violations during in-editor GDExtension reloads.
  - Reset `PersistentClassDesc#is_registered_in_classdb`, `registered_library`, and registered name sets on reload so classes are completely registered with the new extension library handle via `gd_classdb_register_extension_class6`.
  - Cleared `g_classes_registered_in_current_cycle` on module deinitialization.

#### Syntax Highlighter & Script Editor Dead-Pointer Protection
- **Safe Highlighter Lifecycle**:
  - Cleanly unregisters `CrystalLanguage`, `ResourceFormatLoaderCrystal`, `ResourceFormatSaverCrystal`, and `CrystalHighlighter` from engine singletons (`Engine`, `ResourceLoader`, `ResourceSaver`, `ScriptEditor`) prior to triggering GDExtension live reload.
  - Re-registers language, loaders, and syntax highlighter once reload has settled in `reset_toolbar_button`.
  - Added robust dead-pointer guards (`!h.pointer.null? && h.alive? && Bridge.is_object_valid(h.pointer)`) in `ensure_highlighter_registered` and `apply_highlighter_if_needed`, preventing `0xC0000005` crashes when opening `.cr` scripts after an in-editor build.
  - Added negative line and column bounds checks and exception handling in `CrystalHighlighter#_godot_call_virtual_with_data`, `bridge_text_edit_get_line`, and `bridge_highlighter_add_span`.

#### Engine Shutdown Safety
- **Clean Headless & Editor Teardown**:
  - Ensured all extension classes and singletons cleanly deregister from ClassDB on exit, preventing memory access violations upon editor and headless shutdown.
#### ScriptLanguageExtension & Live Reload Stability
- **Preserved Core Subsystems During Extension Reload**:
  - Maintained ClassDB registration for core bridge subsystems (`CrystalLanguage`, `CrystalScript`, `ResourceFormatLoaderCrystal`, `ResourceFormatSaverCrystal`, `CrystalIntegrationPlugin`, `CrystalDebuggerPlugin`) across live reload cycles.
  - Eliminated crashes where Godot's `ScriptServer` held references to unmapped virtual method tables (`ScriptLanguageExtension::_handles_global_class_type` and `_thread_exit`).
  - Updated `do_classdb_register` to update method table pointers in-place for existing ClassDB entries without triggering duplicate registration aborts.
- **Enhanced Global Class Type Matching**:
  - Made `_handles_global_class_type` case-insensitive via `bridge_strcasecmp` and expanded recognized type strings to handle `"CrystalScript"`, `"Crystal"`, and `"Script"`.
- **Deferred Filesystem Rescanning Post-Reload**:
  - Rescheduled `EditorFileSystem#scan` and `EditorFileSystem#scan_sources` from the immediate reload trigger frame to `reset_toolbar_button` after the reload watchdog has settled.
  - Prevents worker thread race conditions when scanning `.cr` files while the game DLL is unmapped.
  - Added `Godot::Bridge.reloading?` guards to `on_compile_button_pressed` and `_build` to prevent concurrent duplicate build or reload requests.
#### Export Property Type Inference
- **Inferred Property Export Types**:
  - Fixed bug where `@[Export] property my_var = 123` or `@[Export] property my_string = "Hello World!"` without explicit type annotations defaulted to `Callable` in the Inspector.
  - Implemented compile-time AST inspection in `node` and `gmodule` macros to accurately resolve `Int32`, `Int64`, `Float32`, `Float64`, `String`, `Bool`, and array/collection types from literals.

#### Engine Console Log Cleanup & Structured Log Routing
- **Silenced Startup & Bridge Spam**:
  - Re-routed noisy bridge instantiation logs (`[create_fn] ENTERED...`, `[create_fn] inst=...`), early component registrations, and syntax loader/saver notices from `Godot.print` to `Godot.log_internal` and `godot_log_verbose`.
  - Re-routed debugger breakpoint syncs and session lifecycle traces to `Godot.log_trace` and `Godot.log_debug`.
  - Preserved the prominent welcome banner in Godot console output while moving diagnostic tool verification, DisplayServer details, and button placement notices to debug levels.

#### Engine Shutdown Safety & Crash Prevention
- **Extension ClassDB Deregistration on Shutdown**:
  - Fixed `0xC0000005` (Access Violation) crash on Godot editor exit caused by Godot's ClassDB holding dead virtual function pointers into unmapped `game.dll` memory.
  - Unregisters all GDExtension classes from Godot's ClassDB on both reload and final engine termination before unloading the DLL.
- **Arithmetic Overflow Fix in Editor Command**:
  - Fixed `Unhandled Error: Arithmetic overflow` in `lapis editor` by converting Windows process exit code `3221225477` (`0xC0000005`) using safe conversion `raw_code.to_u32!`.
### Changed

- **`macro tween` Modernization**:
  - Completely rewritten to directly construct `TweenBuilder` without delegating to `Node#tween_to`. Supports dot-target expressions (`tween(boss.position.y, to: 150.0_f32)`), injects static compile-time type checks on property assignment for `to:` and `from:`, and enforces type-safety.
- **Finite State Machine (`fsm`) Lifecycle Hook Partitioning**:
  - Partitioned state transition hooks into distinct `enter_blocks` (`on_enter`) and `exit_blocks` (`on_exit`). Fixed `_fsm_on_enter` to only invoke `on_enter` handlers and `_fsm_on_exit` to only invoke `on_exit` handlers.
- **Pattern Matching (`match`) Inlined Proc Elimination**:
  - Replaced anonymous `Proc` closure allocations `(->(...) { ... }).call(%cast)` with inlined zero-cost `::Lapis.bind(%cast.as(T)) do |val| ... end`, eliminating heap allocations during Variant and polymorphic downcasting.
- **Directional Vector Accessors**:
  - Added directional convenience accessors to `Vector2` (`up`, `down`, `left`, `right`, `inf`), `Vector2i`, `Vector3` (`up`, `down`, `left`, `right`, `forward`, `back`, `inf`), and `Vector3i`.
- **Thread-Safe Signal Bus**:
  - Added thread-safe synchronization via `::Thread::Mutex` to `SignalBus` singleton access (`SignalBus.instance`) and `reset_bus!`.
- **Node Query Safety & Defensive Checks**:
  - Added compile-time `T.nilable?` rejections to `ancestors`, `siblings`, `nodes_in_group`, and `GroupQuery#to_a`. Added defensive `Bridge.object_is_class(@pointer, "Node")` validation to `Godot::Object#get_nodes` and `first_node?`.

### Removed

- **`Node#tween_to`**:
  - Completely removed `Node#tween_to` and all its overloads in favor of the compile-time type-safe `tween` macro DSL (`tween(target.property, to: val)`).
- **`CanvasItem#fade_*` & `CanvasItem#alpha`**:
  - Removed artificial helpers `CanvasItem#alpha`, `alpha=`, `fade_to`, `fade_in`, `fade_out`, and `flash`. Developers use standard Godot `modulate` / `modulate.a` and the `tween` macro directly.
- **Fake Property Translations**:
  - Removed fake `"alpha"` -> `"modulate:a"` translation hack from `TweenBuilder#animate`.
- **Synthesized Signal Helper Methods**:
  - Purged synthesized `emit_<signal_name>`, `on_<signal_name>`, and `on_<signal_name>_once` from `macro signal` to prevent namespace pollution and method collisions. Replaced with first-class `node.signal_name.emit(...)`, `node.signal_name.connect { ... }`, and `node.signal_name.once { ... }`.
- **`Node#punch_scale`**:
  - Removed `Node#punch_scale` in favor of declarative `tween` and `animate` builders.

---

## [4.8-dev6] - 2026-10-01

### Added

#### Next-Generation Gameplay Usability & Ergonomics
- **Direct Tree Instantiation (`add_child(Class, &block)`, `add_sibling`)**:
  - `Node#add_child(NodeClass, &block)`: instantiates, configures, and adds child nodes in a single call without separate `.new` or boilerplate.
  - `Node#add_child(PackedScene, as: Type, &block)` and `Node#add_child(path, as: Type, &block)`: loads/instantiates packed scenes directly into child hierarchies with typed downcasting.
  - `Node#add_sibling(NodeClass, &block)` and scene overloads: seamlessly mounts sibling nodes under the current node's parent with configuration block and headless standalone fallback.
- **Frictionless Godot Dictionary**:
  - `Dictionary.new(**kwargs)`: initializes Godot dictionaries directly from keyword arguments (`Godot::Dictionary.new(health: 100, speed: 7.5_f32, hero: "Lapis")`).
  - Transparent Symbol key indexing and assignment (`dict[:score] = 500`, `dict[:score]`, `dict.has(:score)`).
  - Generic typed getters with defaults: `dict.get(key, as: Type, default: val)` and nilable safe `dict.get?(key, as: Type)`.
  - Nested dictionary drilling: `dict.dig?(:stats, :attack, :base, as: Int32)`.
  - Seamless conversions: `Hash#to_godot` / `Hash#to_godot_dictionary` and `Array#to_godot`.
- **GodotArray Utilities**:
  - `GodotArray#filter_as(Type)`: downcasts and filters array elements into a concrete `Array(T)`.
  - Bounds-safe utilities: `first?`, `last?`, `sample`, and negative indexing (`arr[-1]`).
- **Positional Type-Filtered Signals & Proc Dispatch**:
  - `on` macro (`on player.equipped, Player, Sword do |p, s| ... end`): declarative signal binding with positional type filtering, automatic downcasting, and wildcard `Any` support.
  - Signal compound assignment (`+=` and `-=`): connects and disconnects typed proc literals (`sig += ->(p : Player, s : Sword) { ... }`, `sig -= handler`).
  - Mass disconnection: `sig.disconnect_all` clearing all active subscribers safely.
- **Direct Space Physics Structures & Queries**:
  - `struct PhysicsHit2D` and `struct PhysicsHit3D`: typed physics raycast hit results with safe downcasting via `hit.collider.as?(Type)` and automatic aliveness validation.
  - `Node2D#raycast_to(target)` and `Node3D#raycast_to(target)`: direct one-line physics space queries without manual query parameter setup.
- **Lifecycle-Safe Cancellable Timers**:
  - `Godot::TimerHandle`: comprehensive timer controller with `cancel`, `pause`, `resume`, `reset`, `advance`, `running?`, and `paused?`.
  - `Godot.after`, `Godot.every`, `Node#after`, `Node#every`: returns a `TimerHandle` and tracks `node.active?` lifecycle to prevent execution on deallocated nodes.
- **Resource & ConfigFile Ergonomics**:
  - `Resource.load(path, as: Type)` and `resource.save!(path)` with `ResourceSaveError`.
  - `ConfigFile#get(section, key, as: Type, default)` and `ConfigFile#get?(section, key, as: Type)`.
- **SceneTree Scene Operations**:
  - `SceneTree#change_scene!(path | scene)`, `reload_scene!`, and `current_scene_as(Type)` with `SceneChangeError`.
- **Optional Standalone Modules**:
  - `require "lapis/math"`: `Number#approach`, `Number#degrees`, `Number#radians`, and randomized directional vectors (`Vector2.random_dir`, `Vector2.random_in_circle`, `Vector3.random_dir`, `Vector3.random_in_sphere`).
  - `require "lapis/fsm"`: zero-allocation compile-time state machine macro DSL (`fsm :name, initial: :state do state ... end`).
- Comprehensive unit specs in `spec/gameplay_ergonomics_spec.cr` (23 examples), `spec/optional_modules_spec.cr` (6 examples), and engine test runner suite in `spec/suites/test_gameplay_ergonomics.cr`.

#### Signal Compound Operators (`+=` and `-=`)
- **C#-Style Compound Assignment for Signals (`+=` and `-=`)**:
  - `node.signal_name += ->handler`: connects a typed proc (`Proc(*T, R)`), 0-argument proc (`Proc(R)`), or method pointer (`->listener.on_event`) to the signal using C#-style compound addition sugar.
  - `node.signal_name -= ->handler`: disconnects the matching subscriber by proc and closure environment identity.
  - `node.signal_name -= subscription`: disconnects an active `SignalSubscription` instance via subtraction operator.
  - Synthesized identity setter `def <signal>=(val : BoundSignal)` across `macro signal` and `macro godot_signal` allowing Crystal's AST lowerer (`p.sig = p.sig + handler`) to work seamlessly on node properties.
  - Thread-safe and dead-pointer safe: subscriptions track 64-bit ObjectDB instance IDs and self-prune when targets are destroyed, avoiding the delegate memory leaks prevalent in C#.
  - Comprehensive unit test suite in `spec/signal_operators_spec.cr` (12 examples) and engine runner test in `spec/suites/test_callable_signals_advanced.cr`.

#### Scene Tree Glob Queries & Ergonomic Traversal (`get_nodes`, `*`, `**`)
- **Wildcard & Recursive Globstar Query Engine (`Node#get_nodes`)**:
  - `Node#get_nodes(pattern)` (`src/libgodot/extensions/query.cr`): queries scene tree hierarchies with single-tier wildcard `*` (e.g. `Enemy*`, `*Mesh`, `WorldNodes/*/Mesh`) and recursive globstars `**` (e.g. `Enemies/**/Hitbox`, `Spawns/**`).
  - `Node#get_nodes(pattern, Type)`: typed query returning `Array(T)` filtered and safely downcasted to type `T` (e.g. `self.get_nodes("NodePath/SomeDir/*/Mesh", MeshInstance3D)`).
  - Streaming iteration: `Node#each_node(pattern, [type], &block)` and `Node#each_descendant([type], &block)` traversing scene subtrees without intermediate allocations.
  - First-match lookups: `Node#first_node?(pattern, [type])` and `Node#first_node(pattern, [type])` raising `NodeNotFoundError` on missing targets.
  - Wildcard subscript routing: `self["Enemies/*/Hitbox"]?` and `self["Enemies/*/Hitbox", Area2D]?` transparently forward wildcard patterns through `first_node?`.
- **Hierarchy & Family Traversal**:
  - Upward ancestry: `ancestor?(type)`, `ancestor(type)`, `ancestor?(pattern, [type])`, `ancestors([type])`, `topmost_parent`, and `scene_root`.
  - Sibling navigation: `siblings([type])`, `previous_sibling?([type])`, and `next_sibling?([type])`.
  - Child bounds: `first_child?([type])` and `last_child?([type])`.
- **Typed Group Helpers**:
  - `Node#nodes_in_group(group, [type])`, `Node#first_node_in_group?(group, [type])`, and `Node#first_node_in_group(group, [type])`.
  - `Godot.get_nodes_in_group(group, [type])` and `Godot.first_node_in_group?(group, [type])`.
  - Multi-group query: `Node#in_group?(*groups)` returning true if node matches any of the specified groups.
- **Batch Collection Operations on `Array(T)` (`src/libgodot/extensions/node_collection.cr`)**:
  - Node lifecycle: `queue_free_all`, `destroy_all`, and `reparent_all(new_parent, keep_global_transform)`.
  - Broadcast messaging & property assignment: `call_all(method, *args)` and `set_all(prop, value)`.
  - Batch visibility: `show_all` and `hide_all` across CanvasItem 2D and Node3D spatial elements.
  - Batch groups: `add_to_group_all(group)` and `remove_from_group_all(group)`.
  - Filtering and downcasting: `filter_as(Type)` returning a typed `Array(U)` of matching elements.
- Comprehensive test suite in `spec/node_query_and_ergonomics_spec.cr` (17 examples) and engine runner test in `spec/suites/test_hierarchy_ergonomics.cr`.

#### Gameplay Usability Macros & Ergonomic DSL
- **Fluent Instantiation & Property Assignment (`create`, `build`, `.new`)**:
  - `create` and `build` macros (`src/libgodot/macros.cr`): instantiate Godot engine nodes and custom Crystal classes with keyword arguments (`create Sprite2D, position: Vector2.new(10, 20)`) and block property assignments (`create Sprite2D do position = Vector2.new(10, 20); add_to_group("sprites") end`).
  - Class-level `SomeClass.create { ... }` and `SomeClass.build { ... }` macros on all `node` classes.
  - Block-enabled `Godot::Object.new(&block)` with `with self yield self` and `Object#configure(&block)` for fluent in-place configuration.
- **Entity Spawning & Scene Tree Attachment (`spawn_node`, `spawn_child`, `create_child`)**:
  - `spawn_node`, `spawn_child`, and `create_child` top-level macros supporting `under:` parameter (`spawn_node Bullet, under: self, position: pos`).
  - `Node#spawn_child` and `Node#create_child` instance methods for clean child node spawning and mounting.
- **Declarative Signal Connection Sugar (`on`)**:
  - `on` macro (`src/libgodot/macros/signals.cr`): connect blocks directly to first-class typed signals (`on button.pressed { do_something }`) or target/name pairs (`on enemy, "died" { |bounty| add_score(bounty) }`).
- **Scene Instantiation Sugar (`instantiate`, `instantiate_child`)**:
  - `instantiate` and `instantiate_child` macros: preloads, instantiates as typed wrapper, configures properties, and optionally attaches to scene tree in a single call.
- **Fluent Tween & Juice Animation DSL (`tween`, `tween_to`, `punch_scale`)**:
  - `Godot::TweenBuilder` and `Node#tween` (`src/libgodot/extensions/tween.cr`): block-based tween construction with automatic Variant wrapping and type-safe transition/easing enums.
  - `Node#tween_to` for single-property tweening and `Node#punch_scale` for instant juice/rebound animations.
- **Non-Blocking Timer Extensions (`after`, `every`)**:
  - `Godot.after` and `Node#after` (`src/libgodot/extensions/timer.cr`) using SceneTreeTimer non-blockingly without thread stalls.
  - `Godot.every` and `Node#every` for clean recurring interval execution.

#### In-Editor Experience & LSP Diagnostics Integration
- **Real-Time Static Syntax Validator (`src/libgodot/script/validator.cr`)**:
  - Sub-millisecond static analyzer (`Lapis::CrystalValidator`) detecting unclosed blocks (`def`, `class`, `module`, `do`, `begin`, `case`), unmatched delimiters, unclosed strings, and modifier clauses.
  - Integrated into Godot `ScriptLanguageExtension::_validate` via native C++ bridge `ret_dictionary_validate_ex` for live red error and yellow warning squiggles in the Godot script editor gutter.
- **Crystalline LSP Diagnostics & Hover Tooltips (`src/libgodot/script/lsp.cr`)**:
  - Asynchronous JSON-RPC notification pump consuming `textDocument/publishDiagnostics` from Crystalline.
  - `request_hover` and `_lookup_code` integration displaying docstrings and type signatures on F1 / hover in the editor.
- **Built-In Script Templates in "Attach Script" Dialog (`src/libgodot/script/language.cr`)**:
  - Implemented `_get_built_in_templates` providing 6 starter templates: Standard Node, 2D Physics Movement, 3D Physics Movement, Tool Script (`@[Tool]`), Custom Resource, and Empty Class.

#### In-Editor Action Driver ("Selenium for Godot Editor")
- **`Lapis::Editor::ActionDriver` (`src/libgodot/editor/action_driver.cr`)**:
  - Implemented comprehensive automation framework for driving Godot editor controls, viewport nodes, and UI trees.
  - CSS & XPath-style selector engines supporting IDs (`#play_button`), classes (`.Button`, `.ItemList`), hierarchical paths (`Panel > VBoxContainer > Button`), property matchers (`[name="Save"]`, `[text="Run"]`), and wildcard searches (`//Button`).
  - Input synthesis engine supporting `click`, `double_click`, `right_click`, `mouse_down`, `mouse_up`, and `mouse_move`.
  - Full keyboard automation with `type_text`, `press_key`, `key_down`, and `key_up`.
  - Multi-step interpolated `drag_and_drop(from, to, steps: 10)` for smooth UI drag operations.
  - Assertions & synchronization helpers: `wait_for(selector, timeout_sec: 5.0)`, `assert_visible`, `assert_text`, `assert_enabled`, and `assert_exists`.
  - Scene tree inspection: `dump_hierarchy` (formatted text tree) and `dump_json` (structured node metadata with class, name, path, global position, size, and visibility).

#### AI Vision Subsystem
- **`Lapis::Editor::ActionDriverVision` (`src/libgodot/editor/action_driver_vision.cr`)**:
  - Native viewport screenshots and sub-region element cropping via `crop_element(node, file_path)`.
  - Set-of-Marks AI Manifest generator via `capture_ai_manifest(output_dir)`.
  - Captures full viewport image (`full_viewport.png`), extracts individual interactive UI elements into cropped PNGs (`element_<ID>_<NAME>.png`), and generates structured `ui_manifest.json` with pixel-exact bounding boxes (`x`, `y`, `width`, `height`), node hierarchy metadata, and control classes for multimodal LLM visual inspection.

#### Remote Automation IPC Server
- **`Lapis::Editor::DriverServer` (`src/libgodot/editor/action_driver_ipc.cr`)**:
  - Localhost TCP JSON-RPC automation server running inside Godot on port 9223.
  - Exposes remote RPC endpoints: `locate`, `click`, `type`, `drag`, `dump_tree`, `capture_manifest`, and `crop`.
  - Seamlessly bridges CLI tools, test scripts, and external agents to the live running Godot editor.

#### CLI & TUI Action Driver Integration
- **`lapis driver` CLI Command (`tools/lapis/src/commands/driver.cr`)**:
  - CLI subcommands for remote editor manipulation:
    - `lapis driver click <selector>`
    - `lapis driver type <selector> <text>`
    - `lapis driver drag <source> <target>`
    - `lapis driver tree [--json]`
    - `lapis driver manifest [--out <dir>]`
    - `lapis driver repl` — interactive automation REPL with live command execution and autocomplete.
- **Double-Buffered Opal TUI Driver View (`tools/lapis/src/tui/driver_view.cr`)**:
  - Dedicated interactive terminal dashboard integrated into Lapis Hub (`[A] Action Driver Controller`).
  - Real-time connection status monitoring, interactive command prompt, and one-key quick actions:
    - `[1]` Dump Tree, `[2]` AI Manifest, `[3]` Click Inspector, `[4]` Focus Viewport, `[5]` Ping Server.
  - Scrollable activity console with ANSI color-coded status responses.

#### String Preload & Load Operators
- **Ergonomic Preload & Load Operators (`src/libgodot/extensions/resource.cr`)**:
  - `>` operator on `String` for compile-time cached preloading: `"res://scenes/player.tscn" > PackedScene`.
  - `>>` operator on `String` for dynamic runtime resource loading: `"res://assets/theme.tres" >> Theme`.
  - `PreloadCache` thread-safe singleton cache with `Godot.preload(path, T)` helper.

#### Cancellable Timer Handles
- **`TimerHandle` Lifecycle Controller (`src/libgodot/timer.cr`)**:
  - `every` and `after` now return a `TimerHandle` for fine-grained lifecycle management:
    - `handle.cancel` / `handle.stop` — immediately aborts the timer and disconnects signals.
    - `handle.pause` and `handle.resume` — temporarily freezes timer accumulation.
    - `handle.reset` — restarts timer duration from zero.
    - `handle.advance(delta)` — manually steps elapsed time forward (ideal for headless deterministic tests).
    - Status inspection: `handle.finished?`, `handle.paused?`, `handle.elapsed`, `handle.time_left`.
  - Protected callback dispatches with `#alive?` validation to eliminate dangling closures on freed nodes.

#### Hot-Reload State Preserver
- **6-Phase Transactional State Protocol (`src/libgodot/editor/state_preserver.cr`)**:
  - `Lapis::Editor::StatePreserver` preserves game/editor node state during live GDExtension DLL reloads:
    1. Pre-flight node tree validation.
    2. Recursive state snapshot serialization into JSON (`StateSnapshot`).
    3. Shadow DLL rebuild and swap.
    4. Schema drift reconciliation (handles added, removed, or altered properties without crashing).
    5. Silent hydration with signals temporarily blocked to prevent cascading event triggers.
    6. Post-reload state integrity verification.
  - Integrated into editor lifecycle via `Lapis::Editor.save_reload_state` and `Lapis::Editor.restore_reload_state`.

#### Core Engine Bindings & Spec Infrastructure
- **`Object#active?` (`src/libgodot/object.cr`)**: Unified alive-state check compatible with both live engine `ObjectDB` pointers and standalone Crystal unit test nodes.
- **`Variant#as_vector2` & `Variant#as_vector3` (`src/libgodot/variant.cr`)**: Added canonical type-conversion aliases for Vector types.
- **Standalone `Node#get_children` (`src/libgodot/extensions/node.cr`)**: Graceful fallback to `@local_children` when running under pure Crystal headless specs with null native engine pointers.
- **Specification Test Suites**:
  - `spec/preload_operator_spec.cr` — verifies `>` and `>>` operators, preload caching, and type assertions.
  - `spec/timer_handle_spec.cr` — verifies `TimerHandle` cancellation, pausing, stepping, and error suppression.
  - `spec/editor_action_driver_spec.cr` — verifies selector parsing, mouse/keyboard synthesis, tree dumping, and JSON-RPC dispatch.
  - `spec/editor_reload_state_preserver_spec.cr` — verifies 6-phase state snapshotting, schema reconciliation, and silent hydration.

