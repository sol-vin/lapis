param(
  [string]$WasmCrystal = $(if ($env:CRYSTAL_WASM_BIN) { $env:CRYSTAL_WASM_BIN } else { Join-Path (Resolve-Path "$PSScriptRoot\..\..").Path "crystal\.build\crystal.exe" }),
  [string]$WasmCrystalSrc = $(if ($env:CRYSTAL_WASM_PATH) { $env:CRYSTAL_WASM_PATH } else { $crRoot = Join-Path (Resolve-Path "$PSScriptRoot\..\..").Path "crystal"; "$crRoot\src;$crRoot\lib" }),
  [string]$EmsdkDir = $(if ($env:EMSDK) { $env:EMSDK } else { "C:\SolVinCache\tools\emsdk" }),
  [string]$LlvmDllDir = "C:\SolVinCache\tools\llvm-24-wasm\dlls"
)

$ErrorActionPreference = 'Stop'
$repoRoot = Split-Path -Parent $PSScriptRoot
$workDir = Join-Path $env:TEMP "lapis_wasm32_abi_verify"
if (Test-Path $workDir) { Remove-Item $workDir -Recurse -Force }
New-Item -ItemType Directory -Force -Path $workDir | Out-Null

$nodeExe = (Get-ChildItem -Path "$EmsdkDir\node" -Recurse -Filter "node.exe" | Select-Object -First 1).FullName
$nodeDir = Split-Path $nodeExe
$pyExe = (Get-ChildItem -Path "$EmsdkDir\python" -Recurse -Filter "python.exe" | Select-Object -First 1).FullName
$pyDir = Split-Path $pyExe
$env:EMSDK_PYTHON = $pyExe
$env:PATH = "$EmsdkDir\upstream\emscripten;$EmsdkDir\upstream\bin;$nodeDir;$pyDir;$LlvmDllDir;C:\SolVinCache\tools\crystal;C:\SolVinCache\tools\crystal\lib;$env:PATH"

$empp = if (Test-Path "$EmsdkDir\upstream\emscripten\em++.bat") { "$EmsdkDir\upstream\emscripten\em++.bat" } else { "$EmsdkDir\upstream\emscripten\em++.exe" }
$wasmOpt = "$EmsdkDir\upstream\bin\wasm-opt.exe"

# 1. C++ vs Crystal 32-bit wasm32 struct layout parity test
$cppProbe = Join-Path $workDir "abi_probe.cpp"
@"
#include <cstddef>
#include <cstdint>
#include "bridge_types.hpp"
#include "dispatch_signals.hpp"
#include "classdb_registry.hpp"

extern "C" {
  size_t cpp_sizeof_variant_arg() { return sizeof(VariantArg); }
  size_t cpp_offsetof_variant_ptr() { return offsetof(VariantArg, ptr_val); }
  size_t cpp_offsetof_variant_iid() { return offsetof(VariantArg, instance_id); }
  size_t cpp_sizeof_buffer_payload() { return sizeof(BridgeBufferPayload); }
  size_t cpp_offsetof_payload_count() { return offsetof(BridgeBufferPayload, count); }
  size_t cpp_sizeof_class_desc() { return sizeof(CrystalClassDesc); }
  size_t cpp_sizeof_bridge_api() { return sizeof(BridgeAPI); }
  size_t cpp_sizeof_gc_funcs() { return sizeof(BridgeGCFunctions); }
}
"@ | Set-Content -Path $cppProbe -Encoding ASCII

$cppObj = Join-Path $workDir "abi_probe.o"
& $empp -c $cppProbe -std=c++17 -O2 -fwasm-exceptions -I"$repoRoot\src\bridge" -I"$repoRoot\rsrc" -o $cppObj
if ($LASTEXITCODE -ne 0) { throw "abi_probe.cpp compile failed" }

$crProbe = Join-Path $workDir "abi_probe.cr"
@"
require "lapis"

lib LibAbiProbe
  fun cpp_sizeof_variant_arg : LibC::SizeT
  fun cpp_offsetof_variant_ptr : LibC::SizeT
  fun cpp_offsetof_variant_iid : LibC::SizeT
  fun cpp_sizeof_buffer_payload : LibC::SizeT
  fun cpp_offsetof_payload_count : LibC::SizeT
  fun cpp_sizeof_class_desc : LibC::SizeT
  fun cpp_sizeof_bridge_api : LibC::SizeT
  fun cpp_sizeof_gc_funcs : LibC::SizeT
end

macro assert_eq(label, actual, expected)
  a = ({{actual}}).to_u64
  e = ({{expected}}).to_u64
  if a != e
    STDERR.puts "ABI MISMATCH [{{label.id}}]: crystal=#{a} vs cpp=#{e}"
    exit 1
  end
  puts "  [OK] {{label.id}} = #{a} bytes"
end

puts "=== Verifying 32-bit wasm32 C++ <-> Crystal Bridge ABI Parity ==="
assert_eq("sizeof(Void*)", sizeof(Void*), 4)
assert_eq("sizeof(VariantArg)", sizeof(Godot::LibBridge::VariantArg), LibAbiProbe.cpp_sizeof_variant_arg)
assert_eq("offsetof(VariantArg, ptr_val)", offsetof(Godot::LibBridge::VariantArg, @ptr_val), LibAbiProbe.cpp_offsetof_variant_ptr)
assert_eq("offsetof(VariantArg, instance_id)", offsetof(Godot::LibBridge::VariantArg, @instance_id), LibAbiProbe.cpp_offsetof_variant_iid)
assert_eq("sizeof(BridgeBufferPayload)", sizeof(Godot::LibBridge::BridgeBufferPayload), LibAbiProbe.cpp_sizeof_buffer_payload)
assert_eq("offsetof(BridgeBufferPayload, count)", offsetof(Godot::LibBridge::BridgeBufferPayload, @count), LibAbiProbe.cpp_offsetof_payload_count)
assert_eq("sizeof(CrystalClassDesc)", sizeof(Godot::LibBridge::CrystalClassDesc), LibAbiProbe.cpp_sizeof_class_desc)
assert_eq("sizeof(BridgeAPI)", sizeof(Godot::LibBridge::BridgeAPI), LibAbiProbe.cpp_sizeof_bridge_api)
assert_eq("sizeof(BridgeGCFunctions)", sizeof(Godot::LibBridge::BridgeGCFunctions), LibAbiProbe.cpp_sizeof_gc_funcs)
puts "=== All 32-bit wasm32 ABI Layouts Match Byte-for-Byte! ==="
"@ | Set-Content -Path $crProbe -Encoding ASCII

Push-Location $repoRoot
try {
  $env:CRYSTAL_PATH = "$repoRoot\src;$repoRoot\lib;$WasmCrystalSrc"
  $depsSlash = ("$repoRoot\rsrc\web\nothreads") -replace '\\', '/'
  $cppObjSlash = $cppObj -replace '\\', '/'
  $outJs = Join-Path $workDir "abi_probe.js"
  & $WasmCrystal build $crProbe --target wasm32-unknown-emscripten -Dweb -Dno_editor -Dno_debugger -Dno_crash_handler -Dwithout_iconv -Dwithout_openssl -Dwithout_zlib --link-flags="$cppObjSlash -L$depsSlash -lc++ -lc++abi" -o $outJs
  if ($LASTEXITCODE -ne 0) { throw "abi_probe.cr build failed" }

  & $nodeExe $outJs
  if ($LASTEXITCODE -ne 0) { throw "abi_probe.js execution failed" }

  # 2. Cross-compile & link examples/basic_demo as a Godot 4.8 SIDE_MODULE=2 .wasm
  Write-Output "=== Verifying SIDE_MODULE=2 Build of examples/basic_demo ==="
  $demoObjBase = Join-Path $workDir "basic_demo_game"
  $demoObj = "$demoObjBase.o"
  & $WasmCrystal build "$repoRoot\examples\basic_demo\src\main.cr" --cross-compile --release --target wasm32-unknown-emscripten --mattr=+mutable-globals,+bulk-memory,+sign-ext,+nontrapping-fptoint -Dweb -Dwasm_side_module -Dno_editor -Dno_debugger -Dno_crash_handler -Dwithout_iconv -Dwithout_openssl -Dwithout_zlib -o $demoObjBase
  if ($LASTEXITCODE -ne 0) { throw "basic_demo cross-compile failed" }
  if ((-not (Test-Path $demoObj)) -and (Test-Path $demoObjBase)) { Move-Item -Force $demoObjBase $demoObj }

  $bridgeObj = Join-Path $workDir "crystal_bridge.o"
  & $empp -c "$repoRoot\src\bridge\crystal_bridge.cpp" -std=c++17 -O2 -fPIC -fvisibility=hidden -fvisibility-inlines-hidden -fwasm-exceptions -DLAPIS_STATIC_BRIDGE=1 -I"$repoRoot\rsrc" -o $bridgeObj
  if ($LASTEXITCODE -ne 0) { throw "crystal_bridge.cpp compile failed" }

  $rawWasm = Join-Path $workDir "game.raw.wasm"
  & $empp -sSIDE_MODULE=2 -fwasm-exceptions -sWASM_LEGACY_EXCEPTIONS=1 -fvisibility=hidden --profiling-funcs "-Wl,--gc-sections" "-Wl,-Bsymbolic" "-Wl,--export-if-defined=crystal_godot_frame" "-Wl,--export-if-defined=crystal_godot_main_loop_shutdown" "-sEXPORTED_FUNCTIONS=_crystal_library_init,_crystal_godot_init" $bridgeObj $demoObj "$repoRoot\rsrc\web\nothreads\libgc.a" "$repoRoot\rsrc\web\nothreads\libpcre2-8.a" -o $rawWasm
  if ($LASTEXITCODE -ne 0) { throw "SIDE_MODULE=2 link failed" }

  $wasmDis = "$EmsdkDir\upstream\bin\wasm-dis.exe"
  if (Test-Path $wasmDis) {
    $watFile = Join-Path $workDir "game.raw.wat"
    & $wasmDis $rawWasm -o $watFile
    if ($LASTEXITCODE -ne 0) { throw "wasm-dis failed on game.raw.wasm" }
    & $pyExe -c "import pathlib, re, sys; wat = pathlib.Path(sys.argv[1]).read_text(encoding='utf-8'); raw = pathlib.Path(sys.argv[2]).read_bytes(); idx = wat.find('func `$lapis_wasm_register_dso_roots'); body = wat[idx:idx+1200]; assert idx >= 0, 'lapis_wasm_register_dso_roots missing'; assert 'sbrk' not in body, 'sbrk must not be called in lapis_wasm_register_dso_roots'; m = re.findall(r'i32\.const (\d+)', body); assert m, 'no i32.const offset in lapis_wasm_register_dso_roots'; hi_off = max(int(x) for x in m); print(f'  [OK] lapis_wasm_register_dso_roots DSO high offset = {hi_off} bytes (zero sbrk calls)')" $watFile $rawWasm
    if ($LASTEXITCODE -ne 0) { throw "DSO static root bounds verification failed" }
  }

  $finalWasm = Join-Path $workDir "game.wasm"
  & $wasmOpt $rawWasm --enable-exception-handling --enable-bulk-memory --enable-sign-ext --enable-mutable-globals --enable-nontrapping-float-to-int --enable-reference-types --enable-multivalue --asyncify --pass-arg=asyncify-ignore-imports "--pass-arg=asyncify-removelist@__crystal_wasm_fiber_trampoline" "--pass-arg=asyncify-removelist@GC_*" "--pass-arg=asyncify-removelist@platform_get_mem" -O2 -o $finalWasm
  if ($LASTEXITCODE -ne 0) { throw "wasm-opt Asyncify pass failed" }

  & $nodeExe -e "const fs=require('fs'); const b=fs.readFileSync(process.argv[1]); if(!WebAssembly.validate(b)) process.exit(1); const m=new WebAssembly.Module(b); const imps=WebAssembly.Module.imports(m); const exps=WebAssembly.Module.exports(m); console.log('  [OK] V8 WebAssembly.validate passed for SIDE_MODULE=2 game.wasm (' + b.length + ' bytes, ' + imps.length + ' imports, ' + exps.length + ' exports)'); console.log('  Exports:', exps.map(e=>e.name).join(', ')); const cppImps=imps.filter(i=>i.name.startsWith('_Z')); if(cppImps.length) console.log('  C++ ABI imports:', cppImps.map(i=>i.module+'.'+i.name).join(', '));" $finalWasm
  if ($LASTEXITCODE -ne 0) { throw "V8 WebAssembly.validate failed on game.wasm" }
} finally {
  Pop-Location
  Remove-Item $workDir -Recurse -Force -ErrorAction SilentlyContinue
}
