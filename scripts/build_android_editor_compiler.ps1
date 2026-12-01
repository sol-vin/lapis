param(
  [string]$NdkDir = $(if ($env:ANDROID_NDK_HOME) { $env:ANDROID_NDK_HOME } elseif ($env:ANDROID_NDK_ROOT) { $env:ANDROID_NDK_ROOT } else { "" }),
  [string]$Abis = "arm64-v8a,x86_64",
  [switch]$BuildCompilerSo,
  [string]$LlvmSrc = $(if ($env:LAPIS_LLVM24_SRC) { $env:LAPIS_LLVM24_SRC } else { "C:\SolVinCache\tools\llvm-24-src" }),
  [string]$CrystalRepo = $(if ($env:LAPIS_CRYSTAL_SRC_REPO) { $env:LAPIS_CRYSTAL_SRC_REPO } else { "C:\Users\sol.vin\github\crystal" })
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
  Write-Host "[AndroidEditor] Cross-compiling Crystal Editor Plugin -> $PluginSo ($ApiTriple)..."
  $env:CRYSTAL_PATH = "$RepoRoot\lib;$RepoRoot\src;$CrystalRepo\src"
  $env:CRYSTAL_CACHE_DIR = "C:\SolVinCache\crystal_cache_android_editor_$Abi"

  & $CrystalBin build `
    --cross-compile `
    --target=$ApiTriple `
    --single-module `
    --release `
    -Dandroid -Dandroid_gdextension -Deditor -Dno_debugger -Dno_crash_handler `
    -Dwithout_iconv -Dwithout_openssl -Dwithout_zlib `
    "$RepoRoot\src\editor\plugin.cr" `
    -o "$WorkDir\plugin"
  if ($LASTEXITCODE -ne 0) { throw "Failed to emit plugin.o for $Abi" }

  & $LdLld `
    -m $ElfEmul `
    -shared -Bsymbolic `
    -z max-page-size=16384 `
    -z common-page-size=16384 `
    -z relro -z now -z noexecstack `
    "$Sysroot\crtbegin_so.o" `
    $PluginObj `
    "$DepsDir\libgc.a" `
    "$DepsDir\libpcre2-8.a" `
    "$Sysroot\libunwind.a" `
    "$Sysroot\libclang_rt.builtins.a" `
    "-L$Sysroot" -llog -ldl -lm -lc `
    "$Sysroot\crtend_so.o" `
    -o $PluginSo
  if ($LASTEXITCODE -ne 0) { throw "Failed to link libplugin.so for $Abi" }

  # 3. Optional full on-device LLVM 24 + LLD + sol-vin/crystal cross-build -> liblapis_compiler.so
  if ($BuildCompilerSo) {
    $LlvmAndroidBuild = "C:\SolVinCache\tools\llvm-24-android-$Abi"
    $HostTblgenDir = "$LlvmSrc\build\bin"
    if (-not (Test-Path "$LlvmAndroidBuild\lib\libLLVMCore.a")) {
      Write-Host "[AndroidEditor] Cross-compiling LLVM 24 + LLD static archives for Android ($Abi)..."
      New-Item -ItemType Directory -Force $LlvmAndroidBuild | Out-Null
      cmake -G Ninja -S "$LlvmSrc\llvm" -B $LlvmAndroidBuild `
        "-DCMAKE_TOOLCHAIN_FILE=$ToolchainFile" `
        "-DANDROID_ABI=$Abi" `
        "-DANDROID_PLATFORM=android-29" `
        -DCMAKE_BUILD_TYPE=Release `
        "-DLLVM_ENABLE_PROJECTS=lld" `
        "-DLLVM_TARGETS_TO_BUILD=AArch64;X86;WebAssembly" `
        "-DLLVM_NATIVE_TOOL_DIR=$HostTblgenDir" `
        -DLLVM_ENABLE_TERMINFO=OFF `
        -DLLVM_ENABLE_ZSTD=OFF `
        -DLLVM_ENABLE_ZLIB=ON `
        -DLLVM_ENABLE_LIBXML2=OFF `
        -DLLVM_INCLUDE_BENCHMARKS=OFF `
        -DLLVM_INCLUDE_EXAMPLES=OFF `
        -DLLVM_INCLUDE_TESTS=OFF `
        -DCMAKE_POSITION_INDEPENDENT_CODE=ON
      if ($LASTEXITCODE -ne 0) { throw "CMake configure for Android LLVM 24 ($Abi) failed" }
      cmake --build $LlvmAndroidBuild --config Release -j 8
      if ($LASTEXITCODE -ne 0) { throw "Ninja build for Android LLVM 24 ($Abi) failed" }
    }

    & $Clang --target=$ApiTriple -O2 -fPIC -c "$RepoRoot\src\compiler\stdlib_vfs_blob.c" -o "$WorkDir\stdlib_vfs_blob.o"
    if ($LASTEXITCODE -ne 0) { throw "stdlib_vfs_blob.o ($Abi) failed" }

    & $Clangxx --target=$ApiTriple -O2 -fPIC -std=c++17 -fno-exceptions -fno-rtti `
      -D__STDC_CONSTANT_MACROS -D__STDC_FORMAT_MACROS -D__STDC_LIMIT_MACROS `
      "-I$LlvmSrc\llvm\include" "-I$LlvmSrc\lld\include" `
      "-I$LlvmAndroidBuild\include" "-I$LlvmAndroidBuild\tools\lld\include" `
      -c "$RepoRoot\src\compiler\lld_bridge.cpp" -o "$WorkDir\lld_bridge.o"
    if ($LASTEXITCODE -ne 0) { throw "lld_bridge.o ($Abi) failed" }

    $env:CRYSTAL_HAS_WRAPPER = "true"
    $env:CRYSTAL_PATH = "$CrystalRepo\lib;$CrystalRepo\src"
    $env:LLVM_VERSION = "24.0.0git"
    $env:LLVM_TARGETS = "X86 AArch64 WebAssembly"
    & $CrystalBin build --cross-compile --target=$ApiTriple --single-module --release `
      -Dandroid -Dandroid_gdextension `
      -Dstrict_multi_assign -Dpreview_overload_order -Di_know_what_im_doing `
      -Dwithout_interpreter -Dwithout_libxml2 -Dwithout_openssl -Dwithout_iconv `
      "$RepoRoot\src\compiler\lapis_compiler_lib.cr" -o "$WorkDir\lapis_compiler_lib"
    if ($LASTEXITCODE -ne 0) { throw "lapis_compiler_lib.o ($Abi) failed" }

    $LlvmStaticArchives = Get-ChildItem "$LlvmAndroidBuild\lib\libLLVM*.a", "$LlvmAndroidBuild\lib\liblld*.a" | ForEach-Object { $_.FullName }
    $CompilerSo = Join-Path $OutDir "liblapis_compiler.so"
    & $Clangxx --target=$ApiTriple -shared -fPIC `
      "-Wl,-Bsymbolic" `
      "-Wl,-z,max-page-size=16384" `
      "-Wl,-z,common-page-size=16384" `
      "-Wl,-z,relro" "-Wl,-z,now" "-Wl,-z,noexecstack" `
      "-Wl,--exclude-libs,ALL" `
      -static-libstdc++ `
      "$WorkDir\lapis_compiler_lib.o" `
      "$WorkDir\lld_bridge.o" `
      "$WorkDir\stdlib_vfs_blob.o" `
      $LlvmStaticArchives `
      "$DepsDir\libgc.a" `
      "$DepsDir\libpcre2-8.a" `
      -lz -llog -ldl -lm -lc `
      -o $CompilerSo
    if ($LASTEXITCODE -ne 0) { throw "Linking liblapis_compiler.so ($Abi) failed" }
  }

  Write-Host "[AndroidEditor] SUCCESS ($Abi): Built libcrystal_bridge.so & libplugin.so!"
}
