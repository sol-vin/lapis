param(
  [string]$NdkDir = $(if ($env:ANDROID_NDK_HOME) { $env:ANDROID_NDK_HOME } elseif ($env:ANDROID_NDK_ROOT) { $env:ANDROID_NDK_ROOT } else { "" }),
  [string]$WorkDir = "C:\SolVinCache\tools\android-deps",
  [string]$SharedSrcDir = "C:\SolVinCache\tools\wasm-deps\src",
  [string]$BdwgcRef = "v8.2.8",
  [string]$Pcre2Ref = "pcre2-10.44"
)

$ErrorActionPreference = 'Stop'
$repoRoot = Split-Path -Parent $PSScriptRoot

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

Write-Output "[AndroidDeps] Using Android NDK: $NdkDir"

$vsCmakeDir = "C:\Program Files (x86)\Microsoft Visual Studio\2022\BuildTools\Common7\IDE\CommonExtensions\Microsoft\CMake\CMake\bin"
$vsNinjaDir = "C:\Program Files (x86)\Microsoft Visual Studio\2022\BuildTools\Common7\IDE\CommonExtensions\Microsoft\CMake\Ninja"
if (Test-Path $vsCmakeDir) { $env:PATH = "$vsCmakeDir;$vsNinjaDir;$env:PATH" }

$toolchainFile = Join-Path $NdkDir "build\cmake\android.toolchain.cmake"
$llvmPrebuilt = Join-Path $NdkDir "toolchains\llvm\prebuilt\windows-x86_64"
$clangxx = Join-Path $llvmPrebuilt "bin\clang++.exe"
$sysrootLibRoot = Join-Path $llvmPrebuilt "sysroot\usr\lib"

$srcDir = if (Test-Path $SharedSrcDir) { $SharedSrcDir } else { Join-Path $WorkDir "src" }
$buildRoot = Join-Path $WorkDir "build"
New-Item -ItemType Directory -Force -Path $srcDir | Out-Null
New-Item -ItemType Directory -Force -Path $buildRoot | Out-Null

$bdwgcSrc = Join-Path $srcDir "bdwgc"
if (-not (Test-Path $bdwgcSrc)) {
  git clone --depth 1 --branch $BdwgcRef https://github.com/ivmai/bdwgc.git $bdwgcSrc
  if ($LASTEXITCODE -ne 0) { throw "Failed to clone bdwgc" }
}

$pcre2Src = Join-Path $srcDir "pcre2"
if (-not (Test-Path $pcre2Src)) {
  git clone --depth 1 --branch $Pcre2Ref https://github.com/PCRE2Project/pcre2.git $pcre2Src
  if ($LASTEXITCODE -ne 0) { throw "Failed to clone pcre2" }
}

$abis = @(
  @{ Abi = "arm64-v8a"; Triple = "aarch64-linux-android"; ApiTriple = "aarch64-linux-android29"; ClangArch = "aarch64" },
  @{ Abi = "x86_64";    Triple = "x86_64-linux-android";  ApiTriple = "x86_64-linux-android29";  ClangArch = "x86_64"  }
)

foreach ($entry in $abis) {
  $abi = $entry.Abi
  $triple = $entry.Triple
  $apiTriple = $entry.ApiTriple
  $clangArch = $entry.ClangArch

  Write-Output "=== Building Android ($abi / $apiTriple) Runtime Libraries ==="
  $outDir = Join-Path $repoRoot "rsrc\android\$abi"
  $outSysroot = Join-Path $outDir "sysroot"
  New-Item -ItemType Directory -Force -Path $outDir | Out-Null
  New-Item -ItemType Directory -Force -Path $outSysroot | Out-Null

  # 1. bdwgc (threaded Bionic PIC static archive)
  $gcBuild = Join-Path $buildRoot "bdwgc-$abi"
  if (-not (Test-Path (Join-Path $gcBuild "libgc.a"))) {
    New-Item -ItemType Directory -Force -Path $gcBuild | Out-Null
    cmake -G Ninja -S $bdwgcSrc -B $gcBuild `
      "-DCMAKE_TOOLCHAIN_FILE=$toolchainFile" `
      "-DANDROID_ABI=$abi" `
      "-DANDROID_PLATFORM=android-29" `
      -DCMAKE_BUILD_TYPE=Release `
      -DBUILD_SHARED_LIBS=OFF `
      -Denable_threads=ON `
      -Denable_mmap=ON `
      -Denable_munmap=ON `
      -Denable_dynamic_loading=ON `
      -DCMAKE_POSITION_INDEPENDENT_CODE=ON `
      "-DCMAKE_C_FLAGS=-fPIC -O3 -DGC_THREADS=1"
    if ($LASTEXITCODE -ne 0) { throw "bdwgc ($abi) configure failed" }
    cmake --build $gcBuild --config Release --target gc -j 8
    if ($LASTEXITCODE -ne 0) { throw "bdwgc ($abi) build failed" }
  }
  Copy-Item -Force (Join-Path $gcBuild "libgc.a") (Join-Path $outDir "libgc.a")

  # 2. pcre2-8 (PIC static archive)
  $pcreBuild = Join-Path $buildRoot "pcre2-$abi"
  $pcreLib = Get-ChildItem -Path $pcreBuild -Recurse -Filter "libpcre2-8.a" -ErrorAction SilentlyContinue | Select-Object -First 1
  if (-not $pcreLib) {
    New-Item -ItemType Directory -Force -Path $pcreBuild | Out-Null
    cmake -G Ninja -S $pcre2Src -B $pcreBuild `
      "-DCMAKE_TOOLCHAIN_FILE=$toolchainFile" `
      "-DANDROID_ABI=$abi" `
      "-DANDROID_PLATFORM=android-29" `
      -DCMAKE_BUILD_TYPE=Release `
      -DBUILD_SHARED_LIBS=OFF `
      -DPCRE2_BUILD_PCRE2_8=ON `
      -DPCRE2_BUILD_PCRE2_16=OFF `
      -DPCRE2_BUILD_PCRE2_32=OFF `
      -DPCRE2_BUILD_PCRE2GREP=OFF `
      -DPCRE2_BUILD_TESTS=OFF `
      -DPCRE2_SUPPORT_JIT=OFF `
      -DCMAKE_POSITION_INDEPENDENT_CODE=ON `
      "-DCMAKE_C_FLAGS=-fPIC -O3"
    if ($LASTEXITCODE -ne 0) { throw "pcre2 ($abi) configure failed" }
    cmake --build $pcreBuild --config Release --target pcre2-8-static -j 8
    if ($LASTEXITCODE -ne 0) { throw "pcre2 ($abi) build failed" }
    $pcreLib = Get-ChildItem -Path $pcreBuild -Recurse -Filter "libpcre2-8.a" | Select-Object -First 1
  }
  Copy-Item -Force $pcreLib.FullName (Join-Path $outDir "libpcre2-8.a")

  # 3. Precompile static C++ GDExtension bridge (crystal_bridge.o) for zero-NDK game linking
  $bridgeSrc = Join-Path $repoRoot "src\bridge\crystal_bridge.cpp"
  $bridgeObj = Join-Path $outDir "crystal_bridge.o"
  & $clangxx `
    --target=$apiTriple `
    -c $bridgeSrc `
    -std=c++17 -O3 -fPIC `
    -fvisibility=hidden -fvisibility-inlines-hidden `
    -DLAPIS_STATIC_BRIDGE=1 -DLIBGODOT_RELEASE=1 -DNDEBUG `
    "-I$(Join-Path $repoRoot 'rsrc')" `
    "-I$(Join-Path $repoRoot 'src\bridge')" `
    -o $bridgeObj
  if ($LASTEXITCODE -ne 0) { throw "crystal_bridge.o ($abi) compilation failed" }

  # 4. Stage minimal API-29 Bionic linker stubs + compiler-rt builtins + libunwind for zero-NDK ld.lld linking
  $apiLibDir = Join-Path $sysrootLibRoot "$triple\29"
  foreach ($stub in @("libc.so", "libm.so", "libdl.so", "liblog.so", "libz.so", "crtbegin_so.o", "crtend_so.o")) {
    $srcStub = Join-Path $apiLibDir $stub
    if (-not (Test-Path $srcStub)) { throw "Missing NDK stub: $srcStub" }
    Copy-Item -Force $srcStub (Join-Path $outSysroot $stub)
  }

  $clangResRoot = Join-Path $llvmPrebuilt "lib\clang"
  $unwindFile = Get-ChildItem -Path $clangResRoot -Recurse -Filter "libunwind.a" | Where-Object { $_.FullName -match "[\\/]($clangArch)[\\/]" -or $_.FullName -match "linux[\\/]$clangArch" } | Select-Object -First 1
  if (-not $unwindFile) {
    $unwindFile = Get-ChildItem -Path (Join-Path $sysrootLibRoot $triple) -Filter "libunwind.a" -ErrorAction SilentlyContinue | Select-Object -First 1
  }
  if ($unwindFile) {
    Copy-Item -Force $unwindFile.FullName (Join-Path $outSysroot "libunwind.a")
  }

  $builtinsFile = Get-ChildItem -Path $clangResRoot -Recurse -Filter "libclang_rt.builtins-$clangArch-android.a" | Select-Object -First 1
  if ($builtinsFile) {
    Copy-Item -Force $builtinsFile.FullName (Join-Path $outSysroot "libclang_rt.builtins.a")
  }

  # Also stage minimal C++ runtime static archive (libc++_static.a + libc++abi.a) for crystal_bridge.o C++ STL symbols
  $triLibDir = Join-Path $sysrootLibRoot $triple
  foreach ($cxxLib in @("libc++_static.a", "libc++abi.a")) {
    $srcCxx = Join-Path $triLibDir $cxxLib
    if (Test-Path $srcCxx) {
      Copy-Item -Force $srcCxx (Join-Path $outSysroot $cxxLib)
    }
  }
}

Get-ChildItem -Path (Join-Path $repoRoot "rsrc\android") -Recurse -File | Select-Object FullName, Length
Write-Output "=== Android Static Runtime Libraries & Bionic Link Stubs Staged Successfully ==="
