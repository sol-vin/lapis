param(
  [string]$EmsdkDir = $(if ($env:EMSDK) { $env:EMSDK } else { "C:\SolVinCache\tools\emsdk" }),
  [string]$WorkDir = "C:\SolVinCache\tools\wasm-deps",
  [string]$BdwgcRef = "v8.2.8",
  [string]$Pcre2Ref = "pcre2-10.44"
)

$ErrorActionPreference = 'Stop'
$repoRoot = Split-Path -Parent $PSScriptRoot
$outNoThreads = Join-Path $repoRoot "rsrc\web\nothreads"
$outThreads = Join-Path $repoRoot "rsrc\web\threads"
New-Item -ItemType Directory -Force -Path $outNoThreads | Out-Null
New-Item -ItemType Directory -Force -Path $outThreads | Out-Null

$nodeExe = (Get-ChildItem -Path "$EmsdkDir\node" -Recurse -Filter "node.exe" | Select-Object -First 1).FullName
$nodeDir = Split-Path $nodeExe
$pyDir = (Get-ChildItem -Path "$EmsdkDir\python" -Directory | Select-Object -First 1).FullName
$vsCmakeDir = "C:\Program Files (x86)\Microsoft Visual Studio\2022\BuildTools\Common7\IDE\CommonExtensions\Microsoft\CMake\CMake\bin"
$vsNinjaDir = "C:\Program Files (x86)\Microsoft Visual Studio\2022\BuildTools\Common7\IDE\CommonExtensions\Microsoft\CMake\Ninja"
$env:EMSDK = $EmsdkDir
$env:PATH = "$EmsdkDir\upstream\emscripten;$EmsdkDir\upstream\bin;$nodeDir;$pyDir;$vsCmakeDir;$vsNinjaDir;$env:PATH"

$emcmake = if (Test-Path "$EmsdkDir\upstream\emscripten\emcmake.exe") { "$EmsdkDir\upstream\emscripten\emcmake.exe" } else { "$EmsdkDir\upstream\emscripten\emcmake.bat" }
$srcDir = Join-Path $WorkDir "src"
$buildDir = Join-Path $WorkDir "build"
New-Item -ItemType Directory -Force -Path $srcDir | Out-Null
New-Item -ItemType Directory -Force -Path $buildDir | Out-Null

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

# 1. bdwgc (nothreads, -fPIC -fwasm-exceptions -DPLATFORM_GETMEM)
$bdwgcBuild = Join-Path $buildDir "bdwgc-nothreads"
if (-not (Test-Path (Join-Path $bdwgcBuild "libgc.a"))) {
  New-Item -ItemType Directory -Force -Path $bdwgcBuild | Out-Null
  & $emcmake cmake -S $bdwgcSrc -B $bdwgcBuild `
    -DCMAKE_BUILD_TYPE=Release `
    -DBUILD_SHARED_LIBS=OFF `
    -Denable_threads=OFF `
    -Denable_emscripten_asyncify=OFF `
    -Denable_mmap=OFF `
    -DCMAKE_POSITION_INDEPENDENT_CODE=ON `
    "-DCMAKE_C_FLAGS=-fPIC -fwasm-exceptions -DPLATFORM_GETMEM -DALWAYS_SMALL_CLEAR_STACK -DNO_CLOCK"
  if ($LASTEXITCODE -ne 0) { throw "bdwgc configure failed" }
  cmake --build $bdwgcBuild --config Release --target gc -j 8
  if ($LASTEXITCODE -ne 0) { throw "bdwgc build failed" }
}
Copy-Item -Force (Join-Path $bdwgcBuild "libgc.a") (Join-Path $outNoThreads "libgc.a")

# 2. pcre2-8 (nothreads, -fPIC -fwasm-exceptions)
$pcreBuild = Join-Path $buildDir "pcre2-nothreads"
$pcreLib = Get-ChildItem -Path $pcreBuild -Recurse -Filter "libpcre2-8.a" -ErrorAction SilentlyContinue | Select-Object -First 1
if (-not $pcreLib) {
  New-Item -ItemType Directory -Force -Path $pcreBuild | Out-Null
  & $emcmake cmake -S $pcre2Src -B $pcreBuild `
    -DCMAKE_BUILD_TYPE=Release `
    -DBUILD_SHARED_LIBS=OFF `
    -DPCRE2_BUILD_PCRE2_8=ON `
    -DPCRE2_BUILD_PCRE2_16=OFF `
    -DPCRE2_BUILD_PCRE2_32=OFF `
    -DPCRE2_BUILD_PCRE2GREP=OFF `
    -DPCRE2_BUILD_TESTS=OFF `
    -DPCRE2_SUPPORT_JIT=OFF `
    -DCMAKE_POSITION_INDEPENDENT_CODE=ON `
    "-DCMAKE_C_FLAGS=-fPIC -fwasm-exceptions"
  if ($LASTEXITCODE -ne 0) { throw "pcre2 (nothreads) configure failed" }
  cmake --build $pcreBuild --config Release --target pcre2-8-static -j 8
  if ($LASTEXITCODE -ne 0) { throw "pcre2 (nothreads) build failed" }
  $pcreLib = Get-ChildItem -Path $pcreBuild -Recurse -Filter "libpcre2-8.a" | Select-Object -First 1
}
Copy-Item -Force $pcreLib.FullName (Join-Path $outNoThreads "libpcre2-8.a")

# 3. pcre2-8 (threads, -fPIC -fwasm-exceptions -pthread)
$pcreMtBuild = Join-Path $buildDir "pcre2-threads"
$pcreMtLib = Get-ChildItem -Path $pcreMtBuild -Recurse -Filter "libpcre2-8.a" -ErrorAction SilentlyContinue | Select-Object -First 1
if (-not $pcreMtLib) {
  New-Item -ItemType Directory -Force -Path $pcreMtBuild | Out-Null
  & $emcmake cmake -S $pcre2Src -B $pcreMtBuild `
    -DCMAKE_BUILD_TYPE=Release `
    -DBUILD_SHARED_LIBS=OFF `
    -DPCRE2_BUILD_PCRE2_8=ON `
    -DPCRE2_BUILD_PCRE2_16=OFF `
    -DPCRE2_BUILD_PCRE2_32=OFF `
    -DPCRE2_BUILD_PCRE2GREP=OFF `
    -DPCRE2_BUILD_TESTS=OFF `
    -DPCRE2_SUPPORT_JIT=OFF `
    -DCMAKE_POSITION_INDEPENDENT_CODE=ON `
    "-DCMAKE_C_FLAGS=-fPIC -fwasm-exceptions -pthread"
  if ($LASTEXITCODE -ne 0) { throw "pcre2 (threads) configure failed" }
  cmake --build $pcreMtBuild --config Release --target pcre2-8-static -j 8
  if ($LASTEXITCODE -ne 0) { throw "pcre2 (threads) build failed" }
  $pcreMtLib = Get-ChildItem -Path $pcreMtBuild -Recurse -Filter "libpcre2-8.a" | Select-Object -First 1
}
Copy-Item -Force $pcreMtLib.FullName (Join-Path $outThreads "libpcre2-8.a")

# 4. zlib (-fPIC via embuilder)
$pyExe = (Get-ChildItem -Path "$EmsdkDir\python" -Recurse -Filter "python.exe" | Select-Object -First 1).FullName
$embuilder = Join-Path $EmsdkDir "upstream\emscripten\embuilder.py"
& $pyExe $embuilder build zlib --pic
if ($LASTEXITCODE -ne 0) { throw "embuilder zlib --pic failed" }
$zlibPic = Join-Path $EmsdkDir "upstream\emscripten\cache\sysroot\lib\wasm32-emscripten\pic\libz.a"
Copy-Item -Force $zlibPic (Join-Path $outNoThreads "libz.a")
Copy-Item -Force $zlibPic (Join-Path $outThreads "libz.a")

# 5. Precompiled static GDExtension bridge (crystal_bridge.o) & pthread TLS crtbegin-mt.o
$empp = if (Test-Path "$EmsdkDir\upstream\emscripten\em++.exe") { "$EmsdkDir\upstream\emscripten\em++.exe" } else { "$EmsdkDir\upstream\emscripten\em++.bat" }
$bridgeCpp = Join-Path $repoRoot "src\bridge\crystal_bridge.cpp"
if (Test-Path $bridgeCpp) {
  & $empp -c $bridgeCpp -std=c++17 -O3 -fPIC -fvisibility=hidden -fvisibility-inlines-hidden -fwasm-exceptions -DLAPIS_STATIC_BRIDGE=1 "-I$repoRoot\rsrc" "-I$repoRoot\src\bridge" -o (Join-Path $outNoThreads "crystal_bridge.o")
  if ($LASTEXITCODE -ne 0) { throw "em++ crystal_bridge.o (nothreads) failed" }
  & $empp -c $bridgeCpp -std=c++17 -O3 -fPIC -pthread -fvisibility=hidden -fvisibility-inlines-hidden -fwasm-exceptions -DLAPIS_STATIC_BRIDGE=1 "-I$repoRoot\rsrc" "-I$repoRoot\src\bridge" -o (Join-Path $outThreads "crystal_bridge.o")
  if ($LASTEXITCODE -ne 0) { throw "em++ crystal_bridge.o (threads) failed" }
}
$crtMt = Join-Path $EmsdkDir "upstream\emscripten\cache\sysroot\lib\wasm32-emscripten\pic\crtbegin-mt.o"
if (Test-Path $crtMt) {
  Copy-Item -Force $crtMt (Join-Path $outThreads "crtbegin-mt.o")
}

Get-ChildItem $outNoThreads, $outThreads | Select-Object FullName, Length
Write-Output "=== WebAssembly Static Runtime Libraries Staged Successfully ==="
