param(
  [switch]$Force,
  [switch]$Release
)
$ErrorActionPreference = "Stop"

$RepoRoot = (Resolve-Path "$PSScriptRoot\..").Path
$CrystalRepo = if ($env:LAPIS_CRYSTAL_SRC_REPO) { $env:LAPIS_CRYSTAL_SRC_REPO } else { Join-Path (Split-Path $RepoRoot -Parent) "crystal" }
$LlvmSrc = if ($env:LAPIS_LLVM24_SRC) { $env:LAPIS_LLVM24_SRC } else { "C:\SolVinCache\tools\llvm-24-src" }
$LlvmBuild = if ($env:LAPIS_LLVM24_BUILD) { $env:LAPIS_LLVM24_BUILD } else { "$LlvmSrc\build" }
$HostRuntimeLibs = if ($env:LAPIS_WINDOWS_RUNTIME_LIBS -and (Test-Path $env:LAPIS_WINDOWS_RUNTIME_LIBS)) {
  $env:LAPIS_WINDOWS_RUNTIME_LIBS
} elseif (Test-Path "$RepoRoot\rsrc\windows\libs\gc.lib") {
  "$RepoRoot\rsrc\windows\libs"
} else {
  "C:\SolVinCache\tools\llvm-24-wasm\libs"
}
$BuildDir = "$RepoRoot\.godot\lapis_compiler_build"
$OutDll = "$RepoRoot\addons\crystal_integration\bin\lapis_compiler.dll"

New-Item -ItemType Directory -Force $BuildDir | Out-Null
New-Item -ItemType Directory -Force (Split-Path -Parent $OutDll) | Out-Null
New-Item -ItemType Directory -Force "$RepoRoot\bin" | Out-Null

# Locate host Crystal compiler (prefer custom .build/crystal.exe, fall back to PATH crystal.exe)
$CrystalExe = if (Test-Path "$CrystalRepo\.build\crystal.exe") {
  "$CrystalRepo\.build\crystal.exe"
} elseif (Get-Command crystal -ErrorAction SilentlyContinue) {
  (Get-Command crystal).Source
} else {
  throw "No bootstrap Crystal compiler found to compile lapis_compiler_lib.cr"
}

# Locate MSVC vcvars64.bat across BuildTools, Enterprise, Professional, Community
$VcVarsCandidates = @(
  "C:\Program Files (x86)\Microsoft Visual Studio\2022\BuildTools\VC\Auxiliary\Build\vcvars64.bat",
  "C:\Program Files\Microsoft Visual Studio\2022\Enterprise\VC\Auxiliary\Build\vcvars64.bat",
  "C:\Program Files\Microsoft Visual Studio\2022\Professional\VC\Auxiliary\Build\vcvars64.bat",
  "C:\Program Files\Microsoft Visual Studio\2022\Community\VC\Auxiliary\Build\vcvars64.bat",
  "C:\Program Files\Microsoft Visual Studio\2022\BuildTools\VC\Auxiliary\Build\vcvars64.bat"
)
$VcVars = $VcVarsCandidates | Where-Object { Test-Path $_ } | Select-Object -First 1
if (-not $VcVars) {
  $vswhere = "${env:ProgramFiles(x86)}\Microsoft Visual Studio\Installer\vswhere.exe"
  if (Test-Path $vswhere) {
    $vsInstall = (& $vswhere -latest -products * -requires Microsoft.VisualStudio.Component.VC.Tools.x86.x64 -property installationPath | Select-Object -First 1)
    if ($vsInstall -and (Test-Path "$vsInstall\VC\Auxiliary\Build\vcvars64.bat")) {
      $VcVars = "$vsInstall\VC\Auxiliary\Build\vcvars64.bat"
    }
  }
}
if (-not $VcVars) { throw "Could not find Visual Studio vcvars64.bat" }

# 1. Ensure stdlib_vfs_blob.c is generated and up to date
if (Test-Path "C:\SolVinCache\tools\llvm-24-wasm\dlls") {
  $env:PATH = "C:\SolVinCache\tools\llvm-24-wasm\dlls;$env:PATH"
}
$VfsBlob = "$RepoRoot\src\compiler\stdlib_vfs_blob.c"
$VfsZip = "$RepoRoot\rsrc\compiler\stdlib_vfs.zip"
$NeedVfs = $Force -or (-not (Test-Path $VfsBlob)) -or ((Test-Path $VfsZip) -and ((Get-Item $VfsZip).LastWriteTimeUtc -gt (Get-Item $VfsBlob).LastWriteTimeUtc))
if ($NeedVfs) {
  & $CrystalExe run "$RepoRoot\scripts\pack_stdlib_vfs.cr" -- "$CrystalRepo\src" $VfsZip $VfsBlob
  if ($LASTEXITCODE -ne 0) { throw "pack_stdlib_vfs.cr failed" }
}

# 2. Compile C/C++ shims (stdlib_vfs_blob.c + lld_bridge.cpp) inside VS2022 x64 environment
$IncludeFlags = @()
foreach ($inc in @("$LlvmSrc\llvm\include", "$LlvmSrc\lld\include", "$LlvmBuild\include", "$LlvmBuild\tools\lld\include", "$LlvmSrc\include")) {
  if (Test-Path $inc) { $IncludeFlags += "-I`"$inc`"" }
}
$IncludeStr = $IncludeFlags -join " "
$CompileShimsBat = "$BuildDir\compile_shims.bat"
@"
@echo off
call "$VcVars"
if errorlevel 1 exit /b 1
cl.exe /nologo /O2 /MD /DNDEBUG /c "$RepoRoot\src\compiler\stdlib_vfs_blob.c" /Fo"$BuildDir\stdlib_vfs_blob.obj"
if errorlevel 1 exit /b 1
cl.exe /nologo /TP /O2 /Ob2 /Oi /Gw /MD /DNDEBUG /bigobj /Zc:inline /Zc:preprocessor /Zc:__cplusplus /permissive- -std:c++17 /EHs-c- /GR- -D_HAS_EXCEPTIONS=0 -DUNICODE -D_UNICODE -D__STDC_CONSTANT_MACROS -D__STDC_FORMAT_MACROS -D__STDC_LIMIT_MACROS $IncludeStr /c "$RepoRoot\src\compiler\lld_bridge.cpp" /Fo"$BuildDir\lld_bridge.obj"
if errorlevel 1 exit /b 1
"@ | Set-Content -Path $CompileShimsBat -Encoding ASCII

Write-Host "[LapisCompiler] Compiling C/C++ stdlib VFS & in-process LLD shims..."
& cmd.exe /c $CompileShimsBat
if ($LASTEXITCODE -ne 0) { throw "C/C++ shim compilation failed" }

# 3. Emit lapis_compiler_lib.obj if missing, outdated, or -Force passed
$ObjPath = "$BuildDir\lapis_compiler_lib.obj"
$SrcPath = "$RepoRoot\src\compiler\lapis_compiler_lib.cr"
$NeedEmit = $Force -or (-not (Test-Path $ObjPath)) -or ((Get-Item $SrcPath).LastWriteTimeUtc -gt (Get-Item $ObjPath).LastWriteTimeUtc)
if ($NeedEmit) {
  Write-Host "[LapisCompiler] Compiling Crystal compiler library object (LLVM 24: X86, AArch64, WebAssembly)..."
  $OptFlag = if ($Release) { "--release --no-debug" } else { "--no-debug" }
  $ExtraPath = if (Test-Path "C:\SolVinCache\tools\llvm-24-wasm\dlls") { "C:\SolVinCache\tools\llvm-24-wasm\dlls;" } else { "" }
  $CrystalLibPathParts = @($CrystalRepo)
  if (Test-Path "$CrystalRepo\lib") { $CrystalLibPathParts = @("$CrystalRepo\lib", "$CrystalRepo\src") } else { $CrystalLibPathParts = @("$CrystalRepo\src") }
  $CrystalPathVal = $CrystalLibPathParts -join ";"
  $EmitCrystalBat = "$BuildDir\emit_compiler_obj.bat"
  @"
@echo off
call "$VcVars"
if errorlevel 1 exit /b 1
set PATH=$ExtraPath%PATH%
set CRYSTAL_HAS_WRAPPER=true
set CRYSTAL_PATH=$CrystalPathVal
set CRYSTAL_LIBRARY_PATH=$HostRuntimeLibs
set LLVM_CONFIG=llvm-config-static
set LLVM_VERSION=24.0.0git
set LLVM_TARGETS=X86 AArch64 WebAssembly
set LLVM_LDFLAGS=psapi.lib shell32.lib ole32.lib uuid.lib advapi32.lib ws2_32.lib ntdll.lib
"$CrystalExe" build --cross-compile --target=x86_64-pc-windows-msvc $OptFlag -Dwithout_mt -D strict_multi_assign -D preview_overload_order -D i_know_what_im_doing -Dwithout_interpreter -Dwithout_libxml2 -Dwithout_openssl -Dwithout_zlib -Dstatic -o "$BuildDir\lapis_compiler_lib.obj" "$RepoRoot\src\compiler\lapis_compiler_lib.cr"
if errorlevel 1 exit /b 1
"@ | Set-Content -Path $EmitCrystalBat -Encoding ASCII

  & cmd.exe /c $EmitCrystalBat
  if ($LASTEXITCODE -ne 0) { throw "Crystal object emission for lapis_compiler_lib.cr failed" }
} else {
  Write-Host "[LapisCompiler] Reusing up-to-date $ObjPath"
}

# 4. Link self-contained lapis_compiler.dll statically against LLVM 24 + LLD + BoehmGC + PCRE2 + Zlib
Write-Host "[LapisCompiler] Linking self-contained $OutDll..."
$LlvmLibs = Get-ChildItem "$LlvmBuild\lib\LLVM*.lib", "$LlvmBuild\lib\lld*.lib" | Where-Object { $_.Name -ne "LLVM-C.lib" -and $_.Name -ne "lld.lib" } | ForEach-Object { "`"$($_.FullName)`"" }
$ExtraLlvmObjs = @()
foreach ($extraObj in @(
  "$LlvmBuild\tools\llvm-shlib\CMakeFiles\LLVM-C.dir\libllvm.cpp.obj",
  "$LlvmBuild\lib\CodeGen\CMakeFiles\LLVMCodeGen.dir\cmake_pch.cxx.obj",
  "$LlvmBuild\extra_objs\libllvm.cpp.obj",
  "$LlvmBuild\extra_objs\cmake_pch.cxx.obj"
)) {
  if (Test-Path $extraObj) { $ExtraLlvmObjs += "`"$extraObj`"" }
}
$RspFile = "$BuildDir\link_lapis_compiler.rsp"
$RspLines = @(
  "/NOLOGO",
  "/DLL",
  "/MACHINE:X64",
  "/INCREMENTAL:NO",
  "/NODEFAULTLIB:libcmt.lib",
  "/OPT:REF",
  "/OPT:ICF",
  "/EXPORT:lapis_compiler_version",
  "/EXPORT:lapis_compiler_init",
  "/EXPORT:lapis_compiler_build",
  "/EXPORT:lapis_compiler_cancel",
  "/EXPORT:lapis_compiler_start_build",
  "/EXPORT:lapis_compiler_poll",
  "/EXPORT:lapis_compiler_lld",
  "/OUT:`"$OutDll`"",
  "/IMPLIB:`"$BuildDir\lapis_compiler.lib`"",
  "`"$BuildDir\lapis_compiler_lib.obj`"",
  "`"$BuildDir\lld_bridge.obj`"",
  "`"$BuildDir\stdlib_vfs_blob.obj`""
) + $ExtraLlvmObjs + @(
  "`"$HostRuntimeLibs\gc.lib`"",
  "`"$HostRuntimeLibs\pcre2-8.lib`"",
  "`"$HostRuntimeLibs\iconv.lib`"",
  "`"$HostRuntimeLibs\z.lib`"",
  "legacy_stdio_definitions.lib",
  "msvcrt.lib",
  "vcruntime.lib",
  "ucrt.lib",
  "kernel32.lib",
  "user32.lib",
  "gdi32.lib",
  "advapi32.lib",
  "shell32.lib",
  "ole32.lib",
  "oleaut32.lib",
  "uuid.lib",
  "ws2_32.lib",
  "psapi.lib",
  "ntdll.lib",
  "dbghelp.lib",
  "crypt32.lib",
  "secur32.lib",
  "userenv.lib",
  "iphlpapi.lib",
  "mswsock.lib",
  "netapi32.lib",
  "bcrypt.lib",
  "synchronization.lib"
) + $LlvmLibs

$RspLines -join "`r`n" | Set-Content -Path $RspFile -Encoding ASCII

$LinkBat = "$BuildDir\link_compiler.bat"
@"
@echo off
call "$VcVars"
if errorlevel 1 exit /b 1
link.exe @"$RspFile"
if errorlevel 1 exit /b 1
"@ | Set-Content -Path $LinkBat -Encoding ASCII

& cmd.exe /c $LinkBat
if ($LASTEXITCODE -ne 0) { throw "Linking lapis_compiler.dll failed" }

Copy-Item $OutDll "$RepoRoot\bin\lapis_compiler.dll" -Force
$SizeMb = [math]::Round((Get-Item $OutDll).Length / 1MB, 2)
Write-Host "[LapisCompiler] SUCCESS: Built self-contained lapis_compiler.dll ($SizeMb MB)!"
