param(
  [string]$GodotVersion = "",
  [string]$EmsdkDir = $(if ($env:EMSDK) { $env:EMSDK } else { "C:\SolVinCache\tools\emsdk" }),
  [string]$CacheRoot = $(if ($env:LAPIS_BUILD_CACHE) { $env:LAPIS_BUILD_CACHE } elseif (Test-Path "C:\SolVinCache\tools") { "C:\SolVinCache\tools" } else { Join-Path $env:LOCALAPPDATA "lapis\build-cache" }),
  [ValidateSet("no", "yes")][string]$Threads = "no",
  [int]$Jobs = 8,
  [string]$OutZip = "",
  [switch]$RepackOnly,
  [switch]$Force
)

$ErrorActionPreference = "Stop"
$RepoRoot = (Resolve-Path "$PSScriptRoot\..").Path

# Resolve Godot version strictly from SSOT (`godot-version.yml`) when not overridden
if (-not $GodotVersion) {
  $VerFile = Join-Path $RepoRoot "godot-version.yml"
  if (-not (Test-Path $VerFile)) {
    throw "Missing SSOT version file: $VerFile"
  }
  $VerMatch = [regex]::Match((Get-Content $VerFile -Raw), 'version:\s*["'']?([^"''\r\n]+)["'']?')
  if (-not $VerMatch.Success) {
    throw "Could not parse version from $VerFile"
  }
  $GodotVersion = $VerMatch.Groups[1].Value.Trim()
}

if (-not $OutZip) {
  $OutZip = Join-Path $RepoRoot "dist\godot-crystal-web-editor-$GodotVersion.zip"
}

$PyExe = (Get-ChildItem -Path "$EmsdkDir\python" -Recurse -Filter "python.exe" | Select-Object -First 1).FullName
$NodeExe = (Get-ChildItem -Path "$EmsdkDir\node" -Recurse -Filter "node.exe" | Select-Object -First 1).FullName
if (-not $PyExe -or -not $NodeExe) {
  throw "Emscripten python/node not found under $EmsdkDir"
}

$env:EMSDK = $EmsdkDir
$env:EMSDK_PYTHON = $PyExe
$env:PATH = "$EmsdkDir\upstream\emscripten;$EmsdkDir\upstream\bin;$(Split-Path $NodeExe);$(Split-Path $PyExe);$(Split-Path $PyExe)\Scripts;$env:PATH"

New-Item -ItemType Directory -Force -Path $CacheRoot | Out-Null
New-Item -ItemType Directory -Force -Path (Split-Path -Parent $OutZip) | Out-Null

$StageDir = Join-Path $RepoRoot ".godot\web_editor_stage_$GodotVersion"
$RawZipCache = Join-Path $CacheRoot "godot-web-editor-dlink-raw-$GodotVersion-threads-$Threads.zip"

# 1. Forward-compatible check: if upstream Godot_v<VER>_web_editor.zip ever ships with dlink_enabled=yes, adopt it!
if (-not $RepackOnly -and (-not (Test-Path $RawZipCache) -or $Force)) {
  $UpstreamZip = Join-Path $CacheRoot "Godot_v${GodotVersion}_web_editor_upstream.zip"
  $UpstreamHasDlink = $false
  try {
    $UpstreamUrl = "https://github.com/godotengine/godot-builds/releases/download/$GodotVersion/Godot_v${GodotVersion}_web_editor.zip"
    if (-not (Test-Path $UpstreamZip)) {
      Write-Host "[WebEditor] Checking upstream $UpstreamUrl for native dlink support..."
      & curl.exe -fSL --retry 2 -o $UpstreamZip $UpstreamUrl 2>$null
    }
    if (Test-Path $UpstreamZip) {
      Add-Type -AssemblyName System.IO.Compression.FileSystem
      $za = [System.IO.Compression.ZipFile]::OpenRead($UpstreamZip)
      $hasSide = ($za.Entries | Where-Object { $_.FullName -like "*.side.wasm" } | Measure-Object).Count -gt 0
      $za.Dispose()
      if ($hasSide) {
        Write-Host "[WebEditor] Upstream Godot_v${GodotVersion}_web_editor.zip already includes dlink! Adopting upstream archive."
        Copy-Item -Force $UpstreamZip $RawZipCache
        $UpstreamHasDlink = $true
      }
    }
  } catch {}

  if (-not $UpstreamHasDlink) {
    $SrcTar = Join-Path $CacheRoot "godot-$GodotVersion.tar.xz"
    $SrcDir = Join-Path $CacheRoot "godot-src-$GodotVersion"
    if (-not (Test-Path $SrcTar)) {
      $TarUrl = "https://github.com/godotengine/godot-builds/releases/download/$GodotVersion/godot-$GodotVersion.tar.xz"
      Write-Host "[WebEditor] Downloading Godot $GodotVersion source archive from $TarUrl..."
      & curl.exe -fSL --retry 3 -o $SrcTar $TarUrl
      if ($LASTEXITCODE -ne 0) { throw "Failed to download $TarUrl" }
    }
    if (-not (Test-Path (Join-Path $SrcDir "SConstruct"))) {
      Write-Host "[WebEditor] Extracting godot-$GodotVersion.tar.xz -> $SrcDir..."
      New-Item -ItemType Directory -Force -Path $SrcDir | Out-Null
      $SysTar = Join-Path $env:SystemRoot "System32\tar.exe"
      $TarExe = if (Test-Path $SysTar) { $SysTar } else { "tar.exe" }
      & $TarExe -xf $SrcTar --strip-components=1 -C $SrcDir
      if ($LASTEXITCODE -ne 0) { throw "Failed to extract $SrcTar" }
    }

    $prevEap = $ErrorActionPreference
    $ErrorActionPreference = "Continue"
    try {
      & $PyExe -c "import importlib.util, sys; sys.exit(0 if (importlib.util.find_spec('SCons') and importlib.util.find_spec('zstandard')) else 1)"
      if ($LASTEXITCODE -ne 0) {
        Write-Host "[WebEditor] Installing scons + zstandard into $PyExe..."
        & $PyExe -m pip install --quiet scons zstandard
        if ($LASTEXITCODE -ne 0) { throw "Failed to install scons + zstandard into $PyExe" }
      }

      & $PyExe (Join-Path $RepoRoot "scripts\patch_godot_web_editor_source.py") $SrcDir
      if ($LASTEXITCODE -ne 0) { throw "patch_godot_web_editor_source.py failed (exit $LASTEXITCODE)" }

      Write-Host "[WebEditor] Building Godot $GodotVersion Web Editor (dlink_enabled=yes, threads=$Threads, -j $Jobs)..."
      Push-Location $SrcDir
      try {
        & $PyExe -m SCons `
          platform=web `
          target=editor `
          dlink_enabled=yes `
          threads=$Threads `
          optimize=size `
          use_assertions=no `
          lto=none `
          use_closure_compiler=no `
          debug_symbols=no `
          initial_memory=64 `
          warnings=no `
          progress=no `
          -j $Jobs
        if ($LASTEXITCODE -ne 0) { throw "Godot Web Editor SCons build failed (exit $LASTEXITCODE)" }
      } finally {
        Pop-Location
      }
    } finally {
      $ErrorActionPreference = $prevEap
    }

    $BuiltZip = Get-ChildItem -Path (Join-Path $SrcDir "bin") -Filter "*editor*dlink*.zip" | Sort-Object LastWriteTimeUtc -Descending | Select-Object -First 1
    if (-not $BuiltZip) {
      throw "Could not find built *editor*dlink*.zip in $SrcDir\bin"
    }
    Copy-Item -Force $BuiltZip.FullName $RawZipCache
  }
}

if (-not (Test-Path $RawZipCache)) {
  throw "Raw Web Editor zip not found at $RawZipCache (run without -RepackOnly first)"
}

if (Test-Path $StageDir) { Remove-Item -Recurse -Force $StageDir }
New-Item -ItemType Directory -Force -Path $StageDir | Out-Null
Expand-Archive -Path $RawZipCache -DestinationPath $StageDir -Force

# Stage Lapis Web Editor JS bridge, Worker, and any compiled Web Editor wasm/kits
Copy-Item -Force (Join-Path $RepoRoot "rsrc\web\lapis_web_editor_bridge.js") (Join-Path $StageDir "lapis_web_editor_bridge.js")
Copy-Item -Force (Join-Path $RepoRoot "rsrc\web\lapis_compiler.worker.js") (Join-Path $StageDir "lapis_compiler.worker.js")

$OptionalAssets = @(
  @{ Src = Join-Path $RepoRoot "addons\crystal_integration\bin\web\libplugin.wasm"; Dst = "libplugin.wasm" },
  @{ Src = Join-Path $RepoRoot "addons\crystal_integration\bin\web\lapis_compiler.js"; Dst = "lapis_compiler.js" },
  @{ Src = Join-Path $RepoRoot "addons\crystal_integration\bin\web\lapis_compiler.wasm"; Dst = "lapis_compiler.wasm" },
  @{ Src = Join-Path $RepoRoot "addons\crystal_integration\rsrc\web\web_link_kit.zip"; Dst = "web_link_kit.zip" },
  @{ Src = Join-Path $RepoRoot "addons\crystal_integration\rsrc\sdk\lapis_sdk.zip"; Dst = "lapis_sdk.zip" }
)
foreach ($item in $OptionalAssets) {
  if (Test-Path $item.Src) {
    Copy-Item -Force $item.Src (Join-Path $StageDir $item.Dst)
  }
}

$prevEap = $ErrorActionPreference
$ErrorActionPreference = "Continue"
try {
  & $PyExe (Join-Path $RepoRoot "scripts\patch_godot_web_editor_html.py") $StageDir
  if ($LASTEXITCODE -ne 0) { throw "patch_godot_web_editor_html.py failed (exit $LASTEXITCODE)" }
} finally {
  $ErrorActionPreference = $prevEap
}

if (Test-Path $OutZip) { Remove-Item -Force $OutZip }
Add-Type -AssemblyName System.IO.Compression.FileSystem
[System.IO.Compression.ZipFile]::CreateFromDirectory($StageDir, $OutZip, [System.IO.Compression.CompressionLevel]::Optimal, $false)

$SizeMb = [Math]::Round((Get-Item $OutZip).Length / 1MB, 2)
Write-Host "[WebEditor] Packaged $OutZip ($SizeMb MB) for Godot $GodotVersion!"
