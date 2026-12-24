param(
  [string]$NdkDir = $(if ($env:ANDROID_NDK_HOME) { $env:ANDROID_NDK_HOME } elseif ($env:ANDROID_NDK_ROOT) { $env:ANDROID_NDK_ROOT } else { "" }),
  [string]$Abis = "arm64-v8a,x86_64",
  [switch]$BuildCompilerSo,
  [switch]$Force,
  [switch]$ReleaseCompiler,
  [string]$LlvmSrc = $(if ($env:LAPIS_LLVM24_SRC) { $env:LAPIS_LLVM24_SRC } else { "C:\SolVinCache\tools\llvm-24-src" }),
  [string]$CrystalRepo = $(if ($env:LAPIS_CRYSTAL_SRC_REPO) { $env:LAPIS_CRYSTAL_SRC_REPO } else { Join-Path (Resolve-Path "$PSScriptRoot\..\..").Path "crystal" })
)

$ErrorActionPreference = "Stop"
$RepoRoot = (Resolve-Path "$PSScriptRoot\..").Path
$LlvmWasmDir = "C:\SolVinCache\tools\llvm-24-wasm"

if (-not $NdkDir -or -not (Test-Path $NdkDir)) {
  $sdkCandidates = @(
    "$env:LOCALAPPDATA\Android\Sdk\ndk",
    "$env:ANDROID_HOME\ndk",
    "C:\SolVinCache\tools\android-sdk\ndk"
  )
  foreach ($cand in $sdkCandidates) {
    if ($cand -and (Test-Path $cand)) {
      $latest = Get-ChildItem -Path $cand -Directory | Sort-Object Name -Descending | Select-Object -First 1
      if ($latest) {
        $NdkDir = $latest.FullName
        break
      }
    }
  }
}

if (-not $NdkDir -or -not (Test-Path (Join-Path $NdkDir "build\cmake\android.toolchain.cmake"))) {
  throw "Android NDK not found. Run 'lapis setup android' or pass -NdkDir <path>."
}

$ToolchainFile = Join-Path $NdkDir "build\cmake\android.toolchain.cmake"
$LlvmPrebuilt = Join-Path $NdkDir "toolchains\llvm\prebuilt\windows-x86_64"
$Clang = Join-Path $LlvmPrebuilt "bin\clang.exe"
$Clangxx = Join-Path $LlvmPrebuilt "bin\clang++.exe"
$LdLld = Join-Path $LlvmPrebuilt "bin\ld.lld.exe"
$CrystalBin = Join-Path $CrystalRepo ".build\crystal.exe"

$VsCmakeDir = "C:\Program Files (x86)\Microsoft Visual Studio\2022\BuildTools\Common7\IDE\CommonExtensions\Microsoft\CMake\CMake\bin"
$VsNinjaDir = "C:\Program Files (x86)\Microsoft Visual Studio\2022\BuildTools\Common7\IDE\CommonExtensions\Microsoft\CMake\Ninja"
if (Test-Path $VsCmakeDir) { $env:PATH = "$VsCmakeDir;$VsNinjaDir;$LlvmWasmDir\dlls;$env:PATH" }

$AbiMap = @{
  "arm64-v8a" = @{ ApiTriple = "aarch64-linux-android29"; ElfEmul = "aarch64linux"; LlvmArch = "AArch64" }
  "x86_64"    = @{ ApiTriple = "x86_64-linux-android29";  ElfEmul = "elf_x86_64";   LlvmArch = "X86"     }
}

$TargetAbis = $Abis.Split(",") | ForEach-Object { $_.Trim() } | Where-Object { $_ -ne "" }

foreach ($Abi in $TargetAbis) {
  if (-not $AbiMap.ContainsKey($Abi)) { throw "Unsupported Android ABI: $Abi" }
  $Info = $AbiMap[$Abi]
  $ApiTriple = $Info.ApiTriple
  $ElfEmul = $Info.ElfEmul

  $OutDir = Join-Path $RepoRoot "addons\crystal_integration\bin\android\$Abi"
  $DepsDir = Join-Path $RepoRoot "rsrc\android\$Abi"
  $Sysroot = Join-Path $DepsDir "sysroot"
  $WorkDir = Join-Path $RepoRoot ".godot\android_editor_build\$Abi"
  New-Item -ItemType Directory -Force $OutDir | Out-Null
  New-Item -ItemType Directory -Force $WorkDir | Out-Null

  # 1. Dynamic libcrystal_bridge.so (WITHOUT -DLAPIS_STATIC_BRIDGE=1 for dlopen hot-reload!)
  $BridgeSo = Join-Path $OutDir "libcrystal_bridge.so"
  Write-Host "[AndroidEditor] Compiling 16KB-aligned dynamic $BridgeSo ($ApiTriple)..."
  & $Clangxx `
    --target=$ApiTriple `
    -shared -fPIC -O3 -std=c++17 `
    -fvisibility=hidden -fvisibility-inlines-hidden `
    -DNDEBUG `
    "-I$RepoRoot\rsrc" `
    "-I$RepoRoot\src\bridge" `
    "-Wl,-z,max-page-size=16384" `
    "-Wl,-z,common-page-size=16384" `
    "-Wl,-z,relro" "-Wl,-z,now" "-Wl,-z,noexecstack" `
    -static-libstdc++ `
    "$RepoRoot\src\bridge\crystal_bridge.cpp" `
    -llog -ldl -lm -lc `
    -o $BridgeSo
  if ($LASTEXITCODE -ne 0) { throw "Failed to build libcrystal_bridge.so for $Abi" }

  # 2. Cross-compile Crystal Editor Plugin (src/editor/plugin.cr -> libplugin.so)
  $PluginObj = Join-Path $WorkDir "plugin.o"
  $PluginSo = Join-Path $OutDir "libplugin.so"
  $NewestSrcTime = (Get-ChildItem -Recurse "$RepoRoot\src\*.cr" | Sort-Object LastWriteTimeUtc -Descending | Select-Object -First 1).LastWriteTimeUtc
  $NeedPluginObj = $Force -or (-not (Test-Path $PluginObj)) -or ($NewestSrcTime -gt (Get-Item $PluginObj).LastWriteTimeUtc)
  if ($NeedPluginObj) {
    Write-Host "[AndroidEditor] Cross-compiling Crystal Editor Plugin -> $PluginSo ($ApiTriple)..."
    $env:CRYSTAL_PATH = "$RepoRoot\lib;$RepoRoot\src;$CrystalRepo\src"
    $env:CRYSTAL_CACHE_DIR = "C:\SolVinCache\crystal_cache_android_editor_$Abi"

    & $CrystalBin build `
      --cross-compile `
      --target=$ApiTriple `
      --single-module `
      --release `
      -Dandroid -Dandroid_gdextension -Deditor -Dno_debugger -Dno_crash_handler `
      -Dwithout_openssl `
      "$RepoRoot\src\editor\plugin.cr" `
      -o "$WorkDir\plugin"
    if ($LASTEXITCODE -ne 0) { throw "Failed to emit plugin.o for $Abi" }
  } else {
    Write-Host "[AndroidEditor] Reusing up-to-date $PluginObj"
  }

  & $LdLld `
    -m $ElfEmul `
    -shared -Bsymbolic `
    --eh-frame-hdr `
    --build-id=sha1 `
    -z max-page-size=16384 `
    -z common-page-size=16384 `
    -z relro -z now -z noexecstack `
    "$Sysroot\crtbegin_so.o" `
    $PluginObj `
    "$DepsDir\libgc.a" `
    "$DepsDir\libpcre2-8.a" `
    "$Sysroot\libunwind.a" `
    "$Sysroot\libclang_rt.builtins.a" `
    "-L$Sysroot" -lz -llog -ldl -lm -lc `
    "$Sysroot\crtend_so.o" `
    -o $PluginSo
  if ($LASTEXITCODE -ne 0) { throw "Failed to link libplugin.so for $Abi" }

  # 3. Optional full on-device LLVM 24 + LLD + sol-vin/crystal cross-build -> liblapis_compiler.so
  if ($BuildCompilerSo) {
    $LlvmAndroidBuild = "C:\SolVinCache\tools\llvm-24-android-$Abi"
    $HostTblgenDir = "$LlvmSrc\build\bin"
    $PyExe = if (Test-Path "C:\SolVinCache\tools\emsdk\python\3.13.3_64bit\python.exe") {
      "C:/SolVinCache/tools/emsdk/python/3.13.3_64bit/python.exe"
    } else {
      "python"
    }
    if (-not ((Test-Path "$LlvmAndroidBuild\lib\libLLVMCore.a") -and (Test-Path "$LlvmAndroidBuild\lib\liblldELF.a"))) {
      Write-Host "[AndroidEditor] Cross-compiling LLVM 24 + LLD static archives for Android ($Abi)..."
      New-Item -ItemType Directory -Force $LlvmAndroidBuild | Out-Null
      cmake -G Ninja -S "$LlvmSrc\llvm" -B $LlvmAndroidBuild `
        "-DCMAKE_TOOLCHAIN_FILE=$ToolchainFile" `
        "-DANDROID_ABI=$Abi" `
        "-DANDROID_PLATFORM=android-29" `
        "-DPython3_EXECUTABLE=$PyExe" `
        -DCMAKE_BUILD_TYPE=Release `
        "-DLLVM_ENABLE_PROJECTS=lld" `
        "-DLLVM_TARGETS_TO_BUILD=AArch64;X86;WebAssembly" `
        "-DLLVM_DEFAULT_TARGET_TRIPLE=$ApiTriple" `
        "-DLLVM_HOST_TRIPLE=$ApiTriple" `
        "-DLLVM_NATIVE_TOOL_DIR=$HostTblgenDir" `
        "-DLLVM_TABLEGEN=$HostTblgenDir\llvm-tblgen.exe" `
        -DLLVM_BUILD_TOOLS=OFF `
        -DLLD_BUILD_TOOLS=OFF `
        -DLLVM_ENABLE_BACKTRACES=OFF `
        -DLLVM_ENABLE_TERMINFO=OFF `
        -DLLVM_ENABLE_ZSTD=OFF `
        -DLLVM_ENABLE_ZLIB=ON `
        -DLLVM_ENABLE_LIBXML2=OFF `
        -DLLVM_ENABLE_EH=OFF `
        -DLLVM_ENABLE_RTTI=OFF `
        -DLLVM_INCLUDE_BENCHMARKS=OFF `
        -DLLVM_INCLUDE_EXAMPLES=OFF `
        -DLLVM_INCLUDE_TESTS=OFF `
        -DLLVM_INCLUDE_DOCS=OFF `
        -DCMAKE_POSITION_INDEPENDENT_CODE=ON `
        "-DCMAKE_C_FLAGS=-fPIC -ffunction-sections -fdata-sections -Os" `
        "-DCMAKE_CXX_FLAGS=-fPIC -ffunction-sections -fdata-sections -Os"
      if ($LASTEXITCODE -ne 0) { throw "CMake configure for Android LLVM 24 ($Abi) failed" }
      cmake --build $LlvmAndroidBuild --config Release -j 10
      if ($LASTEXITCODE -ne 0) { throw "Ninja build for Android LLVM 24 ($Abi) failed" }
    }

    if (-not (Test-Path "$RepoRoot\src\compiler\stdlib_vfs_blob.c")) {
      & $CrystalBin run "$RepoRoot\scripts\pack_stdlib_vfs.cr" -- "$CrystalRepo\src" "$RepoRoot\rsrc\compiler\stdlib_vfs.zip" "$RepoRoot\src\compiler\stdlib_vfs_blob.c"
      if ($LASTEXITCODE -ne 0) { throw "pack_stdlib_vfs.cr failed" }
    }

    & $Clang --target=$ApiTriple -Os -fPIC -ffunction-sections -fdata-sections -c "$RepoRoot\src\compiler\stdlib_vfs_blob.c" -o "$WorkDir\stdlib_vfs_blob.o"
    if ($LASTEXITCODE -ne 0) { throw "stdlib_vfs_blob.o ($Abi) failed" }

    & $Clangxx --target=$ApiTriple -Os -fPIC -ffunction-sections -fdata-sections -std=c++17 -fno-exceptions -fno-rtti `
      -D__STDC_CONSTANT_MACROS -D__STDC_FORMAT_MACROS -D__STDC_LIMIT_MACROS `
      "-I$LlvmSrc\llvm\include" "-I$LlvmSrc\lld\include" `
      "-I$LlvmAndroidBuild\include" "-I$LlvmAndroidBuild\tools\lld\include" `
      -c "$RepoRoot\src\compiler\lld_bridge.cpp" -o "$WorkDir\lld_bridge.o"
    if ($LASTEXITCODE -ne 0) { throw "lld_bridge.o ($Abi) failed" }

    $CompilerObj = Join-Path $WorkDir "lapis_compiler_lib.o"
    $CompilerSrc = Join-Path $RepoRoot "src\compiler\lapis_compiler_lib.cr"
    $NeedCompilerObj = $Force -or (-not (Test-Path $CompilerObj)) -or ((Get-Item $CompilerSrc).LastWriteTimeUtc -gt (Get-Item $CompilerObj).LastWriteTimeUtc)
    if ($NeedCompilerObj) {
      $env:CRYSTAL_HAS_WRAPPER = "true"
      $env:CRYSTAL_PATH = "$CrystalRepo\lib;$CrystalRepo\src"
      $env:CRYSTAL_CONFIG_TARGET = $ApiTriple
      $env:CRYSTAL_CACHE_DIR = "C:\SolVinCache\crystal_cache_android_compiler_$Abi"
      $env:LLVM_VERSION = "24.0.0git"
      $env:LLVM_TARGETS = "X86 AArch64 WebAssembly"
      [string[]]$CompilerOptArgs = if ($ReleaseCompiler) { @("--single-module", "--release", "--no-debug") } else { @("--single-module", "--no-debug") }
      Write-Host "[AndroidEditor] Emitting $CompilerObj ($ApiTriple)..."
      & $CrystalBin build --cross-compile --target=$ApiTriple @CompilerOptArgs `
        -Dandroid -Dandroid_gdextension -Dwithout_mt `
        -Dstrict_multi_assign -Dpreview_overload_order -Di_know_what_im_doing `
        -Dwithout_interpreter -Dwithout_libxml2 -Dwithout_openssl -Dwithout_iconv `
        "$CompilerSrc" -o "$WorkDir\lapis_compiler_lib"
      if ($LASTEXITCODE -ne 0) { throw "lapis_compiler_lib.o ($Abi) failed" }
      Remove-Item Env:CRYSTAL_CONFIG_TARGET -ErrorAction SilentlyContinue
    } else {
      Write-Host "[AndroidEditor] Reusing up-to-date $CompilerObj"
    }

    $ExportsMap = Join-Path $WorkDir "exports.map"
    @"
{
  global:
    lapis_compiler_version;
    lapis_compiler_init;
    lapis_compiler_build;
    lapis_compiler_cancel;
    lapis_compiler_start_build;
    lapis_compiler_poll;
    lapis_compiler_lld;
  local:
    *;
};
"@ | Set-Content -Path $ExportsMap -Encoding ASCII

    $LlvmStaticArchives = Get-ChildItem "$LlvmAndroidBuild\lib\libLLVM*.a", "$LlvmAndroidBuild\lib\liblld*.a" |
      Where-Object { $_.Name -notmatch "WindowsManifest|WindowsDriver|LibDriver|DlltoolDriver|lldCOFF|lldMinGW|Exegesis" } |
      ForEach-Object { "`"$($_.FullName.Replace('\', '/'))`"" }
    $CompilerSo = Join-Path $OutDir "liblapis_compiler.so"
    $LinkRsp = Join-Path $WorkDir "link_compiler.rsp"
    $ExportsMapFwd = $ExportsMap.Replace('\', '/')
    $CompilerObjFwd = $CompilerObj.Replace('\', '/')
    $LldBridgeObjFwd = "$WorkDir\lld_bridge.o".Replace('\', '/')
    $StdlibVfsObjFwd = "$WorkDir\stdlib_vfs_blob.o".Replace('\', '/')
    $LibGcFwd = "$DepsDir\libgc.a".Replace('\', '/')
    $LibPcreFwd = "$DepsDir\libpcre2-8.a".Replace('\', '/')
    $CompilerSoFwd = $CompilerSo.Replace('\', '/')
    $RspItems = @(
      "--target=$ApiTriple",
      "-shared",
      "-fPIC",
      "-fuse-ld=lld",
      "-Wl,-Bsymbolic",
      "-Wl,--version-script=`"$ExportsMapFwd`"",
      "-Wl,--exclude-libs,ALL",
      "-Wl,--gc-sections",
      "-Wl,--icf=all",
      "-Wl,-s",
      "-Wl,--no-undefined",
      "-Wl,-z,max-page-size=16384",
      "-Wl,-z,common-page-size=16384",
      "-Wl,-z,relro",
      "-Wl,-z,now",
      "-Wl,-z,noexecstack",
      "-static-libstdc++",
      "`"$CompilerObjFwd`"",
      "`"$LldBridgeObjFwd`"",
      "`"$StdlibVfsObjFwd`"",
      "-Wl,--start-group"
    ) + $LlvmStaticArchives + @(
      "-Wl,--end-group",
      "`"$LibGcFwd`"",
      "`"$LibPcreFwd`"",
      "-lz", "-llog", "-ldl", "-lm", "-lc",
      "-o", "`"$CompilerSoFwd`""
    )
    ($RspItems -join "`n") | Set-Content -Path $LinkRsp -Encoding ASCII

    & $Clangxx "@$LinkRsp"
    if ($LASTEXITCODE -ne 0) { throw "Linking liblapis_compiler.so ($Abi) failed" }
    $SoMb = [Math]::Round((Get-Item $CompilerSo).Length / 1MB, 2)
    Write-Host "[AndroidEditor] Linked 16KB-aligned $CompilerSo ($SoMb MB)!"
  }

  Write-Host "[AndroidEditor] SUCCESS ($Abi): Built libcrystal_bridge.so & libplugin.so!"
}

# Stage self-contained Android link kits & compressed Lapis SDK into addons/crystal_integration/rsrc
Write-Host "[AndroidEditor] Staging Android link kit & Lapis SDK into addons/crystal_integration/rsrc..."
& $CrystalBin run "$RepoRoot\scripts\pack_lapis_sdk.cr" -- "$RepoRoot" "$RepoRoot\addons\crystal_integration\rsrc\sdk\lapis_sdk.zip"
if ($LASTEXITCODE -ne 0) { throw "pack_lapis_sdk.cr failed" }
$AddonAndroidRsrc = Join-Path $RepoRoot "addons\crystal_integration\rsrc\android"
New-Item -ItemType Directory -Force $AddonAndroidRsrc | Out-Null
Copy-Item -Recurse -Force "$RepoRoot\rsrc\android\*" $AddonAndroidRsrc
Write-Host "[AndroidEditor] All Android Editor binaries & offline SDK staged cleanly!"
