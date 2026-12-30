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

Write-Host "Tess.Tui example built"
Write-Host "  package : $Package"
Write-Host "  exe     : $Exe"
