param(
  [string]$EmsdkDir = $(if ($env:EMSDK) { $env:EMSDK } else { "C:\SolVinCache\tools\emsdk" }),
  [string]$LlvmSrc = $(if ($env:LAPIS_LLVM24_SRC) { $env:LAPIS_LLVM24_SRC } else { "C:\SolVinCache\tools\llvm-24-src" }),
  [string]$LlvmEmscriptenBuild = $(if ($env:LAPIS_LLVM_EMSCRIPTEN_BUILD) { $env:LAPIS_LLVM_EMSCRIPTEN_BUILD } elseif (Test-Path "C:\SolVinCache\tools") { "C:\SolVinCache\tools\llvm-24-emscripten" } else { Join-Path $env:LOCALAPPDATA "lapis\llvm-24-emscripten" }),
  [string]$CrystalRepo = $(if ($env:LAPIS_CRYSTAL_SRC_REPO) { $env:LAPIS_CRYSTAL_SRC_REPO } else { Join-Path (Resolve-Path "$PSScriptRoot\..\..").Path "crystal" }),
  [switch]$BuildCompilerWasm,
  [switch]$SkipPluginWasm,
  [switch]$DebugCompiler,
  [switch]$Force,
  [int]$Jobs = 8
)

$ErrorActionPreference = "Stop"
$RepoRoot = (Resolve-Path "$PSScriptRoot\..").Path
$LlvmWasmDir = "C:\SolVinCache\tools\llvm-24-wasm"

if (-not (Test-Path $EmsdkDir)) {
  throw "Emscripten SDK not found at $EmsdkDir. Run 'lapis setup web' or pass -EmsdkDir <path>."
}

$PyExe = (Get-ChildItem -Path "$EmsdkDir\python" -Recurse -Filter "python.exe" | Select-Object -First 1).FullName
$NodeExe = (Get-ChildItem -Path "$EmsdkDir\node" -Recurse -Filter "node.exe" | Select-Object -First 1).FullName
if (-not $PyExe -or -not $NodeExe) {
  throw "Emscripten python/node not found under $EmsdkDir"
}

$CrystalBin = if ($env:CRYSTAL_WASM_BIN -and (Test-Path $env:CRYSTAL_WASM_BIN)) {
  $env:CRYSTAL_WASM_BIN
} elseif (Test-Path (Join-Path $CrystalRepo ".build\crystal.exe")) {
  Join-Path $CrystalRepo ".build\crystal.exe"
} else {
  throw "WASM-capable Crystal compiler not found at $CrystalRepo\.build\crystal.exe"
}

$VsCmakeDir = "C:\Program Files (x86)\Microsoft Visual Studio\2022\BuildTools\Common7\IDE\CommonExtensions\Microsoft\CMake\CMake\bin"
$VsNinjaDir = "C:\Program Files (x86)\Microsoft Visual Studio\2022\BuildTools\Common7\IDE\CommonExtensions\Microsoft\CMake\Ninja"

$env:EMSDK = $EmsdkDir
$env:EMSDK_PYTHON = $PyExe
$PathParts = @(
  "$EmsdkDir\upstream\emscripten",
  "$EmsdkDir\upstream\bin",
  (Split-Path $NodeExe),
  (Split-Path $PyExe),
  "$(Split-Path $PyExe)\Scripts"
)
if (Test-Path $VsCmakeDir) { $PathParts += $VsCmakeDir }
if (Test-Path $VsNinjaDir) { $PathParts += $VsNinjaDir }
if (Test-Path "$LlvmWasmDir\dlls") { $PathParts += "$LlvmWasmDir\dlls" }
$env:PATH = ($PathParts -join ";") + ";$env:PATH"

$Emcc = if (Test-Path "$EmsdkDir\upstream\emscripten\emcc.bat") { "$EmsdkDir\upstream\emscripten\emcc.bat" } else { "emcc" }
$Empp = if (Test-Path "$EmsdkDir\upstream\emscripten\em++.bat") { "$EmsdkDir\upstream\emscripten\em++.bat" } else { "em++" }
$Emcmake = if (Test-Path "$EmsdkDir\upstream\emscripten\emcmake.bat") { "$EmsdkDir\upstream\emscripten\emcmake.bat" } else { "emcmake" }
$WasmOpt = Join-Path $EmsdkDir "upstream\bin\wasm-opt.exe"

$OutWebBin = Join-Path $RepoRoot "addons\crystal_integration\bin\web"
$OutWebKitDir = Join-Path $RepoRoot "addons\crystal_integration\rsrc\web"
$OutSdkDir = Join-Path $RepoRoot "addons\crystal_integration\rsrc\sdk"
$WorkDir = Join-Path $RepoRoot ".godot\web_editor_build"
New-Item -ItemType Directory -Force -Path $OutWebBin, $OutWebKitDir, $OutSdkDir, $WorkDir | Out-Null

# Ensure static runtime libraries (libgc.a, libpcre2-8.a, libz.a) exist
if (-not (Test-Path (Join-Path $RepoRoot "rsrc\web\nothreads\libgc.a"))) {
  Write-Host "[WebEditorCompiler] Building WebAssembly static runtime dependencies..."
  & powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $RepoRoot "scripts\build_wasm_deps.ps1") -EmsdkDir $EmsdkDir
  if ($LASTEXITCODE -ne 0) { throw "build_wasm_deps.ps1 failed" }
}

function Invoke-NativeChecked([scriptblock]$Cmd, [string]$ErrMsg) {
  $prev = $ErrorActionPreference
  $ErrorActionPreference = "Continue"
  try {
    & $Cmd
    if ($LASTEXITCODE -ne 0) {
      throw "$ErrMsg (exit $LASTEXITCODE)"
    }
  } finally {
    $ErrorActionPreference = $prev
  }
}

# 1. Precompile static C++ GDExtension bridge (`crystal_bridge.o`) & package `web_link_kit.zip` + `lapis_sdk.zip`
foreach ($Flavor in @("nothreads", "threads")) {
  $FlavorDir = Join-Path $RepoRoot "rsrc\web\$Flavor"
  New-Item -ItemType Directory -Force -Path $FlavorDir | Out-Null
  $BridgeObj = Join-Path $FlavorDir "crystal_bridge.o"
  $NewestBridgeTime = (Get-ChildItem "$RepoRoot\src\bridge\*.cpp", "$RepoRoot\src\bridge\*.hpp" | Sort-Object LastWriteTimeUtc -Descending | Select-Object -First 1).LastWriteTimeUtc
  $NeedBridge = $Force -or (-not (Test-Path $BridgeObj)) -or ($NewestBridgeTime -gt (Get-Item $BridgeObj).LastWriteTimeUtc)
  if ($NeedBridge) {
    Write-Host "[WebEditorCompiler] Precompiling static crystal_bridge.o ($Flavor)..."
    $BridgeArgs = @(
      "-c", "$RepoRoot\src\bridge\crystal_bridge.cpp",
      "-std=c++17", "-O3", "-fPIC",
      "-fvisibility=hidden", "-fvisibility-inlines-hidden",
      "-fwasm-exceptions",
      "-DLAPIS_STATIC_BRIDGE=1",
      "-I$RepoRoot\rsrc",
      "-I$RepoRoot\src\bridge",
      "-o", $BridgeObj
    )
    if ($Flavor -eq "threads") { $BridgeArgs += "-pthread" }
    Invoke-NativeChecked { & $Empp @BridgeArgs } "Failed to compile crystal_bridge.o ($Flavor)"
  }
}

$KitStage = Join-Path $WorkDir "web_link_kit_stage"
if (Test-Path $KitStage) { Remove-Item -Recurse -Force $KitStage }
New-Item -ItemType Directory -Force -Path "$KitStage\nothreads", "$KitStage\threads" | Out-Null
foreach ($f in @("crystal_bridge.o", "libgc.a", "libpcre2-8.a", "libz.a")) {
  $src = Join-Path $RepoRoot "rsrc\web\nothreads\$f"
  if (Test-Path $src) { Copy-Item -Force $src "$KitStage\nothreads\$f" }
}
foreach ($f in @("crystal_bridge.o", "libpcre2-8.a", "libz.a")) {
  $src = Join-Path $RepoRoot "rsrc\web\threads\$f"
  if (Test-Path $src) { Copy-Item -Force $src "$KitStage\threads\$f" }
}
$WebLinkKitZip = Join-Path $OutWebKitDir "web_link_kit.zip"
if (Test-Path $WebLinkKitZip) { Remove-Item -Force $WebLinkKitZip }
Add-Type -AssemblyName System.IO.Compression.FileSystem
[System.IO.Compression.ZipFile]::CreateFromDirectory($KitStage, $WebLinkKitZip, [System.IO.Compression.CompressionLevel]::Optimal, $false)
$KitKb = [Math]::Round((Get-Item $WebLinkKitZip).Length / 1KB, 1)
Write-Host "[WebEditorCompiler] Packaged $WebLinkKitZip ($KitKb KB)"

$SdkZip = Join-Path $OutSdkDir "lapis_sdk.zip"
if ($Force -or (-not (Test-Path $SdkZip))) {
  Write-Host "[WebEditorCompiler] Packing Lapis SDK into $SdkZip..."
  $env:CRYSTAL_PATH = "$CrystalRepo\src"
  Invoke-NativeChecked { & $CrystalBin run "$RepoRoot\scripts\pack_lapis_sdk.cr" -- "$RepoRoot" "$SdkZip" } "pack_lapis_sdk.cr failed"
}

# 2. Cross-compile Crystal Web Editor Plugin (`src/editor/plugin.cr` -> `addons/crystal_integration/bin/web/libplugin.wasm`)
if (-not $SkipPluginWasm) {
  $PluginObj = Join-Path $WorkDir "plugin.o"
  $PluginRawWasm = Join-Path $WorkDir "libplugin.raw.wasm"
  $PluginWasm = Join-Path $OutWebBin "libplugin.wasm"
  $NewestSrcTime = (Get-ChildItem -Recurse "$RepoRoot\src\*.cr" | Sort-Object LastWriteTimeUtc -Descending | Select-Object -First 1).LastWriteTimeUtc
  $NeedPlugin = $Force -or (-not (Test-Path $PluginWasm)) -or ($NewestSrcTime -gt (Get-Item $PluginWasm).LastWriteTimeUtc)
  if ($NeedPlugin) {
    Write-Host "[WebEditorCompiler] Cross-compiling Crystal Editor Plugin -> libplugin.wasm (SIDE_MODULE=2)..."
    $env:CRYSTAL_PATH = "$RepoRoot\lib;$RepoRoot\src;$CrystalRepo\src"
    $env:CRYSTAL_CACHE_DIR = "C:\SolVinCache\crystal_cache_web_editor_plugin"
    Invoke-NativeChecked {
      & $CrystalBin build `
        "$RepoRoot\src\editor\plugin.cr" `
        --cross-compile `
        --target wasm32-unknown-emscripten `
        "--mattr=+mutable-globals,+bulk-memory,+sign-ext,+nontrapping-fptoint" `
        --single-module `
        --release `
        -Dweb -Dweb_editor -Dwasm_side_module -Deditor -Dlibgodot_addon `
        -Dno_debugger -Dno_crash_handler -Dno_testing -Dno_wasm_fibers -Dno_thread_safety `
        -Dwithout_iconv -Dwithout_openssl -Dwithout_zlib `
        -o "$WorkDir\plugin"
    } "Failed to emit plugin.o for Web Editor"

    $NoThreadsDir = Join-Path $RepoRoot "rsrc\web\nothreads"
    Invoke-NativeChecked {
      & $Empp `
        -sSIDE_MODULE=2 `
        --profiling-funcs `
        -fwasm-exceptions `
        -sWASM_LEGACY_EXCEPTIONS=1 `
        -fvisibility=hidden `
        "-Wl,--gc-sections" `
        "-Wl,-Bsymbolic" `
        "-sEXPORTED_FUNCTIONS=_crystal_library_init,_crystal_godot_init,_lapis_web_load_game_dylib" `
        "$NoThreadsDir\crystal_bridge.o" `
        "$PluginObj" `
        "$NoThreadsDir\libgc.a" `
        "$NoThreadsDir\libpcre2-8.a" `
        -o "$PluginRawWasm"
    } "Failed to link libplugin.raw.wasm"

    Invoke-NativeChecked {
      & $WasmOpt `
        "$PluginRawWasm" `
        --no-validation `
        --enable-exception-handling `
        --enable-bulk-memory `
        --enable-sign-ext `
        --enable-mutable-globals `
        --enable-nontrapping-float-to-int `
        --enable-reference-types `
        --enable-multivalue `
        --asyncify `
        --pass-arg=asyncify-ignore-imports `
        --pass-arg=asyncify-onlylist@*__crystal_wasm_fiber_swap* `
        --dce --remove-unused-brs --vacuum --remove-unused-module-elements `
        -O2 --strip-debug --strip-producers `
        -o "$PluginWasm"
    } "wasm-opt failed on libplugin.wasm"

    $PluginMb = [Math]::Round((Get-Item $PluginWasm).Length / 1MB, 2)
    Write-Host "[WebEditorCompiler] Built $PluginWasm ($PluginMb MB)"
  } else {
    Write-Host "[WebEditorCompiler] Reusing up-to-date $PluginWasm"
  }
}

# 3. Cross-compile Embedded Crystal Compiler + LLD (`wasm-ld`) -> `lapis_compiler.js` + `lapis_compiler.wasm`
if ($BuildCompilerWasm) {
  $HostTblgenDir = Join-Path $LlvmSrc "build\bin"
  $HostTblgenExe = Join-Path $HostTblgenDir "llvm-tblgen.exe"
  if (-not (Test-Path $HostTblgenExe)) {
    Write-Host "[WebEditorCompiler] Building host llvm-tblgen.exe..."
    $HostBuildDir = Join-Path $LlvmSrc "build"
    New-Item -ItemType Directory -Force -Path $HostBuildDir | Out-Null
    Invoke-NativeChecked {
      cmake -G Ninja -S "$LlvmSrc\llvm" -B "$HostBuildDir" `
        -DCMAKE_BUILD_TYPE=Release `
        -DLLVM_TARGETS_TO_BUILD=WebAssembly `
        -DLLVM_INCLUDE_BENCHMARKS=OFF -DLLVM_INCLUDE_TESTS=OFF -DLLVM_INCLUDE_EXAMPLES=OFF
    } "Host llvm-tblgen CMake configure failed"
    Invoke-NativeChecked {
      cmake --build "$HostBuildDir" --config Release --target llvm-tblgen llvm-min-tblgen -j $Jobs
    } "Host llvm-tblgen build failed"
  }

  if (-not ((Test-Path "$LlvmEmscriptenBuild\lib\libLLVMCore.a") -and (Test-Path "$LlvmEmscriptenBuild\lib\liblldWasm.a"))) {
    Write-Host "[WebEditorCompiler] Cross-compiling LLVM 24 (WebAssembly) + lldWasm static archives with Emscripten (-j $Jobs)..."
    New-Item -ItemType Directory -Force -Path $LlvmEmscriptenBuild | Out-Null
    $HostTblgenFwd = $HostTblgenDir.Replace('\', '/')
    $HostTblgenExeFwd = $HostTblgenExe.Replace('\', '/')
    $PyExeFwd = $PyExe.Replace('\', '/')
    Invoke-NativeChecked {
      & $Emcmake cmake -G Ninja -S "$LlvmSrc\llvm" -B "$LlvmEmscriptenBuild" `
        "-DPython3_EXECUTABLE=$PyExeFwd" `
        -DCMAKE_BUILD_TYPE=Release `
        "-DLLVM_ENABLE_PROJECTS=lld" `
        "-DLLVM_TARGETS_TO_BUILD=WebAssembly" `
        "-DLLVM_DEFAULT_TARGET_TRIPLE=wasm32-unknown-emscripten" `
        "-DLLVM_HOST_TRIPLE=wasm32-unknown-emscripten" `
        "-DLLVM_NATIVE_TOOL_DIR=$HostTblgenFwd" `
        "-DLLVM_TABLEGEN=$HostTblgenExeFwd" `
        -DLLVM_ENABLE_THREADS=OFF `
        -DLLVM_BUILD_TOOLS=OFF `
        -DLLD_BUILD_TOOLS=OFF `
        -DLLVM_ENABLE_BACKTRACES=OFF `
        -DLLVM_ENABLE_TERMINFO=OFF `
        -DLLVM_ENABLE_ZSTD=OFF `
        -DLLVM_ENABLE_ZLIB=OFF `
        -DLLVM_ENABLE_LIBXML2=OFF `
        -DLLVM_ENABLE_EH=OFF `
        -DLLVM_ENABLE_RTTI=OFF `
        -DLLVM_INCLUDE_BENCHMARKS=OFF `
        -DLLVM_INCLUDE_EXAMPLES=OFF `
        -DLLVM_INCLUDE_TESTS=OFF `
        -DLLVM_INCLUDE_DOCS=OFF `
        -DLLVM_INCLUDE_UTILS=OFF `
        -DLLVM_BUILD_UTILS=OFF `
        "-DCMAKE_C_FLAGS=-Os -ffunction-sections -fdata-sections" `
        "-DCMAKE_CXX_FLAGS=-Os -fno-rtti -ffunction-sections -fdata-sections"
    } "CMake configure for Emscripten LLVM 24 failed"

    Invoke-NativeChecked {
      cmake --build "$LlvmEmscriptenBuild" --config Release --target lldWasm lldCommon LLVMPasses LLVMOptDriver LLVMWebAssemblyCodeGen LLVMWebAssemblyAsmParser LLVMWebAssemblyDesc LLVMWebAssemblyDisassembler LLVMWebAssemblyInfo -j $Jobs
    } "Ninja build for Emscripten LLVM 24 failed"
  } else {
    Write-Host "[WebEditorCompiler] Reusing cached Emscripten LLVM 24 + lldWasm in $LlvmEmscriptenBuild"
  }

  if (-not (Test-Path "$RepoRoot\src\compiler\stdlib_vfs_blob.c")) {
    $env:CRYSTAL_PATH = "$CrystalRepo\src"
    Invoke-NativeChecked {
      & $CrystalBin run "$RepoRoot\scripts\pack_stdlib_vfs.cr" -- "$CrystalRepo\src" "$RepoRoot\rsrc\compiler\stdlib_vfs.zip" "$RepoRoot\src\compiler\stdlib_vfs_blob.c"
    } "pack_stdlib_vfs.cr failed"
  }

  $StdlibObj = Join-Path $WorkDir "stdlib_vfs_blob.o"
  Invoke-NativeChecked {
    & $Emcc -Os -ffunction-sections -fdata-sections -c "$RepoRoot\src\compiler\stdlib_vfs_blob.c" -o "$StdlibObj"
  } "Compiling stdlib_vfs_blob.o failed"

  $LldBridgeObj = Join-Path $WorkDir "lld_bridge.o"
  Invoke-NativeChecked {
    & $Empp -Os -std=c++17 -fno-exceptions -fno-rtti -ffunction-sections -fdata-sections `
      -D__STDC_CONSTANT_MACROS -D__STDC_FORMAT_MACROS -D__STDC_LIMIT_MACROS `
      "-I$LlvmSrc\llvm\include" "-I$LlvmSrc\lld\include" `
      "-I$LlvmEmscriptenBuild\include" "-I$LlvmEmscriptenBuild\tools\lld\include" `
      -c "$RepoRoot\src\compiler\lld_bridge.cpp" -o "$LldBridgeObj"
  } "Compiling lld_bridge.o failed"

  $CompilerObj = Join-Path $WorkDir "lapis_compiler_lib.o"
  $CompilerSrc = Join-Path $RepoRoot "src\compiler\lapis_compiler_lib.cr"
  $NeedCompilerObj = $Force -or (-not (Test-Path $CompilerObj)) -or ((Get-Item $CompilerSrc).LastWriteTimeUtc -gt (Get-Item $CompilerObj).LastWriteTimeUtc)
  if ($NeedCompilerObj) {
    Write-Host "[WebEditorCompiler] Emitting lapis_compiler_lib.o (wasm32-unknown-emscripten)..."
    $env:CRYSTAL_HAS_WRAPPER = "true"
    $env:CRYSTAL_PATH = "$CrystalRepo\lib;$CrystalRepo\src"
    $env:CRYSTAL_CONFIG_TARGET = "wasm32-unknown-emscripten"
    $env:CRYSTAL_CACHE_DIR = "C:\SolVinCache\crystal_cache_web_compiler"
    $env:LLVM_CONFIG = "echo"
    $env:LLVM_VERSION = "24.0.0git"
    $env:LLVM_TARGETS = "WebAssembly"
    $env:LLVM_LDFLAGS = " "
    [string[]]$CompilerOptArgs = if ($DebugCompiler) { @("--single-module", "--no-debug") } else { @("--single-module", "--release", "--no-debug") }
    try {
      Invoke-NativeChecked {
        & $CrystalBin build `
          --cross-compile `
          "--target=wasm32-unknown-emscripten" `
          "--mattr=+mutable-globals,+bulk-memory,+sign-ext,+nontrapping-fptoint" `
          @CompilerOptArgs `
          -Dweb -Dwithout_mt -Dno_wasm_fibers -Dno_crash_handler `
          -Dstrict_multi_assign -Dpreview_overload_order -Di_know_what_im_doing `
          -Dwithout_interpreter -Dwithout_libxml2 -Dwithout_openssl -Dwithout_iconv `
          "$CompilerSrc" -o "$WorkDir\lapis_compiler_lib"
      } "Emitting lapis_compiler_lib.o failed"
    } finally {
      Remove-Item Env:CRYSTAL_CONFIG_TARGET -ErrorAction SilentlyContinue
      Remove-Item Env:LLVM_CONFIG -ErrorAction SilentlyContinue
      Remove-Item Env:LLVM_LDFLAGS -ErrorAction SilentlyContinue
    }
  } else {
    Write-Host "[WebEditorCompiler] Reusing up-to-date $CompilerObj"
  }

  $LlvmStaticArchives = Get-ChildItem "$LlvmEmscriptenBuild\lib\libLLVM*.a", "$LlvmEmscriptenBuild\lib\liblld*.a" |
    Where-Object {
      $_.Name -notmatch "WindowsManifest|WindowsDriver|LibDriver|DlltoolDriver|lldCOFF|lldELF|lldMachO|lldMinGW|Exegesis|ExecutionEngine|Interpreter|MCJIT|Orc|JITLink|XRay"
    } |
    ForEach-Object { "`"$($_.FullName.Replace('\', '/'))`"" }

  $CompilerJs = Join-Path $OutWebBin "lapis_compiler.js"
  $CompilerWasm = Join-Path $OutWebBin "lapis_compiler.wasm"
  $NoThreadsDir = Join-Path $RepoRoot "rsrc\web\nothreads"
  $LinkRsp = Join-Path $WorkDir "link_web_compiler.rsp"

  $RspItems = @(
    "-Os",
    "--profiling-funcs",
    "-fwasm-exceptions",
    "-sWASM_LEGACY_EXCEPTIONS=1",
    "-sENVIRONMENT=worker,node",
    "-sMODULARIZE=1",
    "-sEXPORT_NAME=LapisCompilerModule",
    "-sINVOKE_RUN=0",
    "-sNO_EXIT_RUNTIME=1",
    "-sALLOW_MEMORY_GROWTH=1",
    "-sINITIAL_MEMORY=134217728",
    "-sMAXIMUM_MEMORY=2147483648",
    "-sSTACK_SIZE=16777216",
    "-sFILESYSTEM=1",
    "-sFORCE_FILESYSTEM=1",
    "-sERROR_ON_UNDEFINED_SYMBOLS=0",
    "-sBINARYEN_EXTRA_PASSES=--asyncify,--pass-arg=asyncify-ignore-imports,--pass-arg=asyncify-onlylist@__lapis_no_asyncify_fibers__,-O1,--strip-debug,--strip-producers",
    "-sEXPORTED_FUNCTIONS=_lapis_compiler_wasm_init,_lapis_compiler_wasm_build,_lapis_compiler_lld,_lapis_compiler_version,_malloc,_free",
    "-sEXPORTED_RUNTIME_METHODS=ccall,cwrap,FS,UTF8ToString,stringToUTF8,lengthBytesUTF8",
    "-Wl,--gc-sections",
    "`"$($CompilerObj.Replace('\', '/'))`"",
    "`"$($LldBridgeObj.Replace('\', '/'))`"",
    "`"$($StdlibObj.Replace('\', '/'))`"",
    "`"$("$NoThreadsDir\libgc.a".Replace('\', '/'))`"",
    "`"$("$NoThreadsDir\libpcre2-8.a".Replace('\', '/'))`"",
    "`"$("$NoThreadsDir\libz.a".Replace('\', '/'))`""
  ) + $LlvmStaticArchives + @(
    "-o", "`"$($CompilerJs.Replace('\', '/'))`""
  )
  ($RspItems -join "`n") | Set-Content -Path $LinkRsp -Encoding ASCII

  Write-Host "[WebEditorCompiler] Linking & optimizing $CompilerJs + lapis_compiler.wasm..."
  Invoke-NativeChecked {
    & $Empp "@$LinkRsp"
  } "Linking lapis_compiler.js + lapis_compiler.wasm failed"

  Invoke-NativeChecked {
    & $WasmOpt "$CompilerWasm" `
      --no-validation `
      --enable-exception-handling `
      --enable-bulk-memory `
      --enable-sign-ext `
      --enable-mutable-globals `
      --enable-nontrapping-float-to-int `
      --enable-reference-types `
      --enable-multivalue `
      --strip-debug --strip-producers `
      -o "$CompilerWasm"
  } "Stripping debug names from lapis_compiler.wasm failed"

  $WasmMb = [Math]::Round((Get-Item $CompilerWasm).Length / 1MB, 2)
  Write-Host "[WebEditorCompiler] Built $CompilerWasm ($WasmMb MB)!"
}

Write-Host "[WebEditorCompiler] Done!"
