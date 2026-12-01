#requires -Version 5.1
<#
    Packages the Windows deliverables for ZakoAI Proxy.

      1. directory edition  -> <Release>\ZakoAI-Proxy-<ver>-Windows-x64\   and .zip
      2. single file        -> <Release>\ZakoAI-Proxy-<ver>-Windows-x64.exe
                               (launcher + appended zip payload: zakoai_proxy.dll, web\, ico)

    The payload is a plain deflate zip appended to the launcher image; the trailing
    length sits in a 26-character ASCII trailer that the launcher embeds
    ("KA/OBC__AKZ?len=" + 10 digits), so no external unpacker is needed at runtime.

    Paths default to the layout this script lives in (<work>\scripts\pack-win.ps1), so the
    same file packs whichever version tree it is dropped into. Version comes from
    src\Cargo.toml unless -Version overrides it, and the launcher source must already
    carry the same number in its title and payload stamp.
#>
param(
    [string]$BuildDir,                                  # crate root with target\release
    [string]$WorkDir,                                   # android/ windows/ assets/ docs/
    [string]$ReleaseDir,
    [string]$Version
)

$ErrorActionPreference = 'Stop'
if (-not $WorkDir)    { $WorkDir    = Split-Path -Parent (Split-Path -Parent $MyInvocation.MyCommand.Path) }
if (-not $BuildDir)   { $BuildDir   = Join-Path $WorkDir 'src' }
if (-not $ReleaseDir) { $ReleaseDir = Join-Path $WorkDir 'release' }
if (-not $Version) {
    $manifest = Get-Content (Join-Path $BuildDir 'Cargo.toml') -Raw
    if ($manifest -notmatch '(?m)^version\s*=\s*"([^"]+)"') { throw 'cannot read version from Cargo.toml' }
    $Version = $Matches[1]
}
$launcherSrc = Join-Path $WorkDir 'windows\ZakoAI.Desktop.cs'
$icon        = Join-Path $WorkDir 'assets\zako.ico'
$stageDir    = Join-Path $WorkDir "build\ZakoAI-Proxy-$Version-Windows-x64"
$payloadStage= Join-Path $WorkDir 'build\payload'
$baseName    = "ZakoAI-Proxy-$Version-Windows-x64"

# The launcher is compiled from source, so its strings must match this version already.
$launcherText = Get-Content $launcherSrc -Raw
foreach ($needle in @("ZakoAI Proxy $Version", "`"$Version`:" + ' + payloadLength')) {
    if (-not $launcherText.Contains($needle)) {
        throw "windows\ZakoAI.Desktop.cs does not carry `"$needle`"; bump the launcher before packing"
    }
}

function New-Directory($path) {
    if (Test-Path $path) { Remove-Item $path -Recurse -Force }
    New-Item -ItemType Directory -Force -Path $path | Out-Null
}

function Get-Csc {
    foreach ($candidate in @(
            "$env:SystemRoot\Microsoft.NET\Framework64\v4.0.30319\csc.exe",
            "$env:SystemRoot\Microsoft.NET\Framework\v4.0.30319\csc.exe")) {
        if (Test-Path $candidate) { return $candidate }
    }
    throw 'csc.exe (.NET Framework 4.x) not found'
}

# ---------------------------------------------------------------- 1. compile shell
$exeOut = Join-Path $WorkDir 'windows\ZakoAI.Desktop.exe'
& (Get-Csc) /nologo /target:winexe /platform:anycpu /optimize+ /out:$exeOut "/win32icon:$icon" `
    $launcherSrc /r:System.dll /r:System.Core.dll /r:System.Drawing.dll /r:System.Windows.Forms.dll `
    /r:System.IO.Compression.dll /r:System.IO.Compression.FileSystem.dll
if ($LASTEXITCODE -ne 0) { throw "csc failed with $LASTEXITCODE" }
"launcher: {0:N0} bytes" -f (Get-Item $exeOut).Length | Write-Host

# ---------------------------------------------------------------- 2. stage the tree
New-Directory $stageDir
New-Item -ItemType Directory -Force -Path $payloadStage | Out-Null

$serverExe = Join-Path $BuildDir 'target\release\zakoai-proxy.exe'
$serverDll = Join-Path $BuildDir 'target\release\zakoai_proxy.dll'
if (-not (Test-Path $serverExe)) { throw "missing $serverExe - run cargo build --release first" }
if (-not (Test-Path $serverDll)) { throw "missing $serverDll - run cargo build --release first" }
$webDist = Join-Path $BuildDir 'web\dist'
if (-not (Test-Path (Join-Path $webDist 'index.html'))) { throw "missing $webDist - run npm run build first" }

Copy-Item $serverExe (Join-Path $stageDir 'zakoai-proxy.exe')
Copy-Item $serverDll (Join-Path $stageDir 'zakoai_proxy.dll')
Copy-Item $exeOut     (Join-Path $stageDir 'ZakoAI.Desktop.exe')
Copy-Item $icon       (Join-Path $stageDir 'zako.ico')
Copy-Item (Join-Path $BuildDir 'LICENSE') (Join-Path $stageDir 'LICENSE')
Copy-Item (Join-Path $BuildDir 'README.md') (Join-Path $stageDir 'README.upstream.md')
Copy-Item (Join-Path $WorkDir 'docs\README-Windows.md') (Join-Path $stageDir 'README-Windows.md')
Copy-Item (Join-Path $WorkDir 'docs\README-Android.md') (Join-Path $stageDir 'README-Android.md')
Copy-Item -Recurse $webDist (Join-Path $stageDir 'web')

@"
@echo off
cd /d "%~dp0"
if exist "ZakoAI.Desktop.exe" (
  start "" "ZakoAI.Desktop.exe"
) else (
  start "" "zakoai-proxy.exe"
)
"@ | Set-Content (Join-Path $stageDir 'start.bat') -Encoding ascii

# A local smoke test leaves runtime state behind; never ship it.
foreach ($junk in 'data', 'logs', '.payload') {
    $path = Join-Path $stageDir $junk
    if (Test-Path $path) { Remove-Item $path -Recurse -Force }
}

# ---------------------------------------------------------------- 3. directory zip
New-Item -ItemType Directory -Force -Path $ReleaseDir | Out-Null
$zipPath = Join-Path $ReleaseDir "$baseName.zip"
if (Test-Path $zipPath) { Remove-Item $zipPath -Force }
Add-Type -AssemblyName System.IO.Compression.FileSystem
[System.IO.Compression.ZipFile]::CreateFromDirectory(
    $stageDir,
    $zipPath,
    [System.IO.Compression.CompressionLevel]::Optimal,
    $true)
"zip: {0} ({1:N1} MB)" -f $zipPath, ((Get-Item $zipPath).Length / 1MB) | Write-Host

# ---------------------------------------------------------------- 4. payload zip
# The single-file build ships the cdylib only: the launcher hosts it in-process.
# Bundling the standalone zakoai-proxy.exe trips endpoint agents (they flag the
# relay PE and delete the whole image), so the exe stays in the directory edition.
New-Directory $payloadStage
Copy-Item $serverDll $payloadStage
Copy-Item $icon $payloadStage
Copy-Item -Recurse (Join-Path $stageDir 'web') (Join-Path $payloadStage 'web')
$payloadZip = Join-Path $WorkDir 'build\payload.zip'
if (Test-Path $payloadZip) { Remove-Item $payloadZip -Force }
[System.IO.Compression.ZipFile]::CreateFromDirectory(
    $payloadStage, $payloadZip, [System.IO.Compression.CompressionLevel]::Optimal, $false)
"payload: {0:N1} MB" -f ((Get-Item $payloadZip).Length / 1MB) | Write-Host

# ---------------------------------------------------------------- 5. build single file
$launcherBytes = [System.IO.File]::ReadAllBytes($exeOut)
$payloadBytes  = [System.IO.File]::ReadAllBytes($payloadZip)
$trailer = [System.Text.Encoding]::ASCII.GetBytes(('KA/OBC__AKZ?len={0:D10}' -f $payloadBytes.Length))
$single = New-Object byte[] ($launcherBytes.Length + $payloadBytes.Length + $trailer.Length)
[Array]::Copy($launcherBytes, 0, $single, 0, $launcherBytes.Length)
[Array]::Copy($payloadBytes, 0, $single, $launcherBytes.Length, $payloadBytes.Length)
[Array]::Copy($trailer, 0, $single, $launcherBytes.Length + $payloadBytes.Length, $trailer.Length)

$singlePath = Join-Path $ReleaseDir "$baseName.exe"
[System.IO.File]::WriteAllBytes($singlePath, $single)
"single: {0} ({1:N1} MB, payload {2:N0} bytes)" -f $singlePath, ($single.Length / 1MB), $payloadBytes.Length | Write-Host

# ---------------------------------------------------------------- 6. self check
$check = [System.IO.File]::ReadAllBytes($singlePath)
$tail = [System.Text.Encoding]::ASCII.GetString($check[($check.Length - 256)..($check.Length - 1)])
$mark = 'KA/OBC__AKZ?len='
$pos = $tail.LastIndexOf($mark, [System.StringComparison]::Ordinal)
if ($pos -lt 0) { throw 'verification: trailer missing' }
$len = [int64]$tail.Substring($pos + $mark.Length, 10)
if ($len -ne $payloadBytes.Length) { throw "verification: length mismatch $len vs $($payloadBytes.Length)" }
$offset = $check.Length - $len - $trailer.Length
if ($check[$offset] -ne 0x50 -or $check[$offset + 1] -ne 0x4B) { throw 'verification: payload is not a zip' }
if ($offset -ne $launcherBytes.Length) { throw "verification: payload offset $offset != launcher length $($launcherBytes.Length)" }
"verified: trailer ok, payload $len bytes at offset $offset, zip magic PK, total $($check.Length) bytes" | Write-Host

Write-Host 'done'
