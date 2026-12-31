# Tess.Tui examples build script (tessc 0.6.22+)
#
# Usage (Windows PowerShell 5.1 / PowerShell 7+; other platforms may use pwsh):
#   powershell -File examples/build.ps1
#
# Verifies that the .tlb referenced by examples/tess.toml exists, then compiles
# examples/src/main.tess with static plugin mode into examples/dist/<package>[.exe].
# Prints the command text of each step before executing it. Any failure aborts.

$ErrorActionPreference = "Stop"
$Here = (Resolve-Path $PSScriptRoot).Path
$RepoRoot = Split-Path -Parent $Here

function Show-Step([string]$Command) {
    Write-Host "> $Command"
}

Show-Step "Get-Command tessc -ErrorAction SilentlyContinue"
if ($null -eq (Get-Command tessc -ErrorAction SilentlyContinue)) {
    throw "tessc not found in PATH"
}

$Manifest = Join-Path $Here "tess.toml"
Show-Step "Test-Path `"$Manifest`""
if (-not (Test-Path $Manifest)) {
    throw "manifest not found: $Manifest"
}
$ManifestText = Get-Content -Raw -Encoding UTF8 $Manifest
if ($ManifestText -notmatch '(?m)^\s*name\s*=\s*"([^"]+)"\s*$') {
    throw "package name not found in $Manifest"
}
$Package = $Matches[1]
if ($ManifestText -notmatch '(?m)^\s*tlb\s*=\s*"([^"]+)"\s*$') {
    throw "tlb path not found in $Manifest"
}
$TlbRel = $Matches[1]
$Tlb = Join-Path $Here $TlbRel
Show-Step "Test-Path `"$Tlb`""
if (-not (Test-Path $Tlb)) {
    throw "plugin tlb not found: $Tlb (run: powershell -File build.ps1 -OutputDir examples/libs from the repo root)"
}

$OutDir = Join-Path $Here "dist"
Show-Step "New-Item -ItemType Directory -Path `"$OutDir`" -Force"
New-Item -ItemType Directory -Path $OutDir -Force | Out-Null

$Exe = Join-Path $OutDir $Package
if ($env:OS -eq "Windows_NT") {
    $Exe = "$Exe.exe"
}

Show-Step "Push-Location `"$Here`""
Push-Location $Here
try {
    Show-Step "tessc build --plugin-mode=static --manifest tess.toml -o `"$Exe`" src/main.tess"
    & tessc build --plugin-mode=static --manifest tess.toml -o $Exe "src/main.tess"
    if ($LASTEXITCODE -ne 0 -or -not (Test-Path $Exe)) {
        throw "tessc build failed"
    }
} finally {
    Show-Step "Pop-Location"
    Pop-Location
}

# Windows host: rewrite the PE32+ optional-header Subsystem field to 2
# (IMAGE_SUBSYSTEM_WINDOWS_GUI) so double-clicking shows only the window and no
# console window (same approach as the Tess.Win32 examples build script).
if ($env:OS -eq "Windows_NT") {
    Show-Step "Set PE subsystem to Windows GUI (no console window)"
    $Bytes = [System.IO.File]::ReadAllBytes($Exe)
    if ($Bytes.Length -lt 0x40 -or $Bytes[0] -ne 0x4D -or $Bytes[1] -ne 0x5A) {
        throw "not a PE executable: $Exe"
    }
    $PeOffset = [System.BitConverter]::ToInt32($Bytes, 0x3C)
    if ($PeOffset -lt 0 -or $PeOffset + 24 + 68 + 2 -gt $Bytes.Length) {
        throw "truncated PE header: $Exe"
    }
    if ($Bytes[$PeOffset] -ne 0x50 -or $Bytes[$PeOffset + 1] -ne 0x45 -or $Bytes[$PeOffset + 2] -ne 0x00 -or $Bytes[$PeOffset + 3] -ne 0x00) {
        throw "missing PE signature: $Exe"
    }
    $OptOffset = $PeOffset + 24
    $Magic = [System.BitConverter]::ToUInt16($Bytes, $OptOffset)
    if ($Magic -ne 0x20B) {
        throw ("unsupported PE optional header magic 0x{0:X} in {1}" -f $Magic, $Exe)
    }
    $SubsystemOffset = $OptOffset + 68
    $OldSubsystem = [System.BitConverter]::ToUInt16($Bytes, $SubsystemOffset)
    $Bytes[$SubsystemOffset] = 0x02
    $Bytes[$SubsystemOffset + 1] = 0x00
    [System.IO.File]::WriteAllBytes($Exe, $Bytes)
    Write-Host ("  subsystem: {0} -> 2 (Windows GUI)" -f $OldSubsystem)
}

Write-Host "Tess.Tui example built"
Write-Host "  package : $Package"
Write-Host "  exe     : $Exe"
