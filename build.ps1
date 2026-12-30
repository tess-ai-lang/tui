# Tess.Tui L2 plugin .tlb build script (tessc 0.6.22+)
#
# Usage (Windows PowerShell 5.1 / PowerShell 7+; other platforms may use pwsh):
#   powershell -File build.ps1 [-SourceDir src/tui] [-OutputDir dist] [-Platform win|posix]
#
# Builds <OutputDir>/tess.tui.<version>.tlb from <SourceDir>/tess.tui.tess.
# The sources are staged into the system temp directory together with a manifest
# carrying only [package]/[lib]/[lib.exports]/[build] (no [plugins.*] entry), so
# -SourceDir/-OutputDir and POSIX overrides never touch the repository manifest.
# POSIX builds replace the staged win.tess backend with posix.tess and swap the
# package_platform literal to posix-x64 (posix.tess declares executable/library
# names for Linux: libgtk-3.so.0 / libgobject-2.0.so.0 / libglib-2.0.so.0).
# Prints the command text of each step before executing it.
# Any failure aborts the build.

param(
    [string]$SourceDir = "src/tui",
    [string]$OutputDir = "dist",
    [ValidateSet("win", "posix")]
    [string]$Platform = $(if ($env:OS -eq "Windows_NT") { "win" } else { "posix" })
)

function Show-Step([string]$Command) {
    Write-Host "> $Command"
}

$ErrorActionPreference = "Stop"
$RepoRoot = (Resolve-Path $PSScriptRoot).Path
if (-not [System.IO.Path]::IsPathRooted($SourceDir)) {
    $SourceDir = Join-Path $RepoRoot $SourceDir
}
if (-not [System.IO.Path]::IsPathRooted($OutputDir)) {
    $OutputDir = Join-Path $RepoRoot $OutputDir
}

Show-Step "Get-Command tessc -ErrorAction SilentlyContinue"
if ($null -eq (Get-Command tessc -ErrorAction SilentlyContinue)) {
    throw "tessc not found in PATH"
}

$Manifest = Join-Path $RepoRoot "tess.toml"
Show-Step "Test-Path `"$Manifest`""
if (-not (Test-Path $Manifest)) {
    throw "manifest not found: $Manifest"
}
Show-Step "Get-Content -Raw -Encoding UTF8 `"$Manifest`""
$ManifestText = Get-Content -Raw -Encoding UTF8 $Manifest
if ($ManifestText -notmatch '(?m)^\s*version\s*=\s*"([^"]+)"\s*$') {
    throw "version not found in [package] section of $Manifest"
}
$Version = $Matches[1]
if ($ManifestText -notmatch '(?m)^\s*root\s*=\s*"([^"]+)"\s*$') {
    throw "root not found in [lib] section of $Manifest"
}
$RootRel = $Matches[1]

$RootSource = Join-Path $SourceDir "tess.tui.tess"
Show-Step "Test-Path `"$RootSource`""
if (-not (Test-Path $RootSource)) {
    throw "plugin source not found: $RootSource"
}

$Tlb = Join-Path $OutputDir "tess.tui.$Version.tlb"
Show-Step "New-Item -ItemType Directory -Path `"$OutputDir`" -Force"
New-Item -ItemType Directory -Path $OutputDir -Force | Out-Null

$Utf8NoBom = New-Object System.Text.UTF8Encoding($false)

$Stage = Join-Path ([System.IO.Path]::GetTempPath()) ("tess-tui-plugin-" + [System.Guid]::NewGuid().ToString("N"))
$StageRootRel = Split-Path -Parent $RootRel
$StageSrc = Join-Path $Stage $StageRootRel

try {
    # 1. Copy plugin sources (top-level *.tess only) into the staged layout.
    Show-Step "New-Item -ItemType Directory -Path `"$StageSrc`" -Force"
    New-Item -ItemType Directory -Path $StageSrc -Force | Out-Null
    Show-Step "Copy-Item `"$SourceDir/*.tess`" `"$StageSrc`""
    Copy-Item (Join-Path $SourceDir "*.tess") $StageSrc

    # 2. POSIX build: swap the backend and the platform literal.
    if ($Platform -eq "posix") {
        $StageWin = Join-Path $StageSrc "win.tess"
        $StagePosix = Join-Path $StageSrc "posix.tess"
        Show-Step "Copy-Item `"$StagePosix`" `"$StageWin`" -Force"
        Copy-Item $StagePosix $StageWin -Force
        $StagedRoot = Join-Path $StageSrc "tess.tui.tess"
        Show-Step "[System.IO.File]::ReadAllText(`"$StagedRoot`").Replace('return `"win-x64`";', 'return `"posix-x64`";')"
        $StagedText = [System.IO.File]::ReadAllText($StagedRoot)
        $StagedText = $StagedText.Replace('return "win-x64";', 'return "posix-x64";')
        [System.IO.File]::WriteAllText($StagedRoot, $StagedText, $Utf8NoBom)

        # POSIX GTK shared-library names.
        $StagedPosix = Join-Path $StageSrc "win.tess"
        Show-Step "[System.IO.File]::ReadAllText(`"$StagedPosix`").Replace('libgtk-3-0.dll', 'libgtk-3.so.0') ..."
        $PosixText = [System.IO.File]::ReadAllText($StagedPosix)
        $PosixText = $PosixText.Replace("libgtk-3-0.dll", "libgtk-3.so.0")
        $PosixText = $PosixText.Replace("libgobject-2.0-0.dll", "libgobject-2.0.so.0")
        $PosixText = $PosixText.Replace("libglib-2.0-0.dll", "libglib-2.0.so.0")
        [System.IO.File]::WriteAllText($StagedPosix, $PosixText, $Utf8NoBom)
    }

    # 3. Staged manifest: drop [plugins.*] (the plugin has no dependencies).
    $StagedManifest = $ManifestText
    $PluginsIdx = $StagedManifest.IndexOf("[plugins.")
    if ($PluginsIdx -ge 0) {
        $StagedManifest = $StagedManifest.Substring(0, $PluginsIdx).TrimEnd()
    }
    $StagedManifest = $StagedManifest + "`n"
    $StagedManifestPath = Join-Path $Stage "tess.toml"
    Show-Step "[System.IO.File]::WriteAllText(`"$StagedManifestPath`", <manifest without [plugins.*]>, UTF8NoBOM)"
    [System.IO.File]::WriteAllText($StagedManifestPath, $StagedManifest, $Utf8NoBom)

    # 4. Build the standalone .tlb from staging.
    if (Test-Path $Tlb) {
        Show-Step "Remove-Item -Force `"$Tlb`""
        Remove-Item -Force $Tlb
    }
    Show-Step "Push-Location `"$Stage`""
    Push-Location $Stage
    try {
        Show-Step "tessc build --plugin-mode=static -o `"$Tlb`" `"$RootRel`""
        & tessc build --plugin-mode=static -o $Tlb $RootRel
        if ($LASTEXITCODE -ne 0 -or -not (Test-Path $Tlb)) {
            throw "tessc build --plugin-mode=static failed"
        }
    } finally {
        Show-Step "Pop-Location"
        Pop-Location
    }
} finally {
    if (Test-Path $Stage) {
        Show-Step "Remove-Item -Recurse -Force `"$Stage`""
        Remove-Item -Recurse -Force $Stage
    }
}

Write-Host "Tess.Tui L2 plugin .tlb built"
Write-Host "  platform : $Platform"
Write-Host "  version  : $Version"
Write-Host "  tlb      : $Tlb"
Write-Host "  size     : $((Get-Item $Tlb).Length) bytes"
