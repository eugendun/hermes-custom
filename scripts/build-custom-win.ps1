# Build this fork's unsigned Windows app and install it beside the official Hermes.
#
#   .\scripts\build-custom-win.ps1                 build + install to %LOCALAPPDATA%\Programs
#   .\scripts\build-custom-win.ps1 -NoInstall      build only
#   .\scripts\build-custom-win.ps1 -NoShortcuts    install, but create no shortcuts
#
# Windows pendant to build-custom-mac.sh: pnpm install, electron-builder pack (no payload
# staging), then robocopy to %LOCALAPPDATA%\Programs\Hermes Custom and a Start Menu shortcut.
#
# No MSIX on purpose: the repo's `dist:win` target builds an MSIX, which needs a signing
# certificate and a trusted publisher. A private build runs fine from its unpacked folder —
# its own appId and its own userData (%APPDATA%\HermesCustom) already keep it beside the
# official app, exactly like the macOS bundle.
#
# HERMES_PYTHON: electron-builder's packaging tools want a prepared interpreter; the Hermes
# install already ships one, so this points at it unless you say otherwise.

[CmdletBinding()]
param(
    [switch]$NoInstall,
    [switch]$NoShortcuts
)

$ErrorActionPreference = 'Stop'

$root = Split-Path -Parent $PSScriptRoot
$appName = 'Hermes Custom'
$tools = Join-Path $env:USERPROFILE '.hermes\tools'
$unpacked = Join-Path $root 'apps\desktop\release\win-unpacked'
$target = Join-Path $env:LOCALAPPDATA "Programs\$appName"

if (-not $env:HERMES_PYTHON) {
    $candidates = Get-ChildItem -Path $tools -Filter 'python.exe' -Recurse -ErrorAction SilentlyContinue |
        Where-Object { $_.FullName -match '\\python-[^\\]+\\python\.exe$' } |
        Sort-Object FullName -Descending
    if ($candidates) { $env:HERMES_PYTHON = $candidates[0].FullName }
}

if (-not $env:HERMES_PYTHON) {
    Write-Warning "HERMES_PYTHON is not set and no interpreter was found under $tools. " +
        "Set it to a Python 3.11+ executable if packaging needs one."
}

$pnpm = (Get-Command pnpm -CommandType Application -ErrorAction SilentlyContinue |
    Select-Object -First 1).Source
if (-not $pnpm) {
    $found = Get-ChildItem -Path $tools -Filter 'pnpm.cmd' -Recurse -ErrorAction SilentlyContinue |
        Sort-Object FullName -Descending |
        Select-Object -First 1
    if ($found) { $pnpm = $found.FullName }
}
if (-not $pnpm) {
    throw "pnpm was not found on PATH or under $tools. Run `hermes pm install` (the Hermes install ships pnpm)."
}

Push-Location $root
try {
    Write-Host "-> pnpm install --frozen-lockfile"
    & $pnpm install --frozen-lockfile
    if ($LASTEXITCODE -ne 0) { throw "pnpm install failed ($LASTEXITCODE)" }

    Write-Host "-> pnpm --dir apps/desktop run pack"
    & $pnpm --dir 'apps\desktop' run pack
    if ($LASTEXITCODE -ne 0) { throw "electron-builder pack failed ($LASTEXITCODE)" }
}
finally {
    Pop-Location
}

$exe = Join-Path $unpacked "$appName.exe"
if (-not (Test-Path $exe)) {
    # The executable name follows product-identity.cjs; fall back to the only plausible binary.
    $exe = Get-ChildItem -Path $unpacked -Filter '*.exe' -ErrorAction SilentlyContinue |
        Where-Object { $_.Name -notmatch '^(chrome_crashpad_handler|elevate|notification_helper|ffmpeg)\.exe$' } |
        Select-Object -First 1 -ExpandProperty FullName
}
if (-not $exe -or -not (Test-Path $exe)) {
    throw "Build finished but no executable was found under $unpacked."
}

Write-Host ""
Write-Host "Built: $exe"

if ($NoInstall) { return }

# A running instance holds the old binary. Match it by image path: the official app and this
# build share the backend, so a name match alone could hit the wrong process.
Get-Process -ErrorAction SilentlyContinue |
    Where-Object {
        try { $_.Path -and $_.Path.StartsWith($target, [System.StringComparison]::OrdinalIgnoreCase) } catch { $false }
    } |
    ForEach-Object {
        Write-Host "Quitting the running $appName (pid $($_.Id))…"
        Stop-Process -Id $_.Id -Force -ErrorAction SilentlyContinue
    }
Start-Sleep -Seconds 2

Write-Host "Installing to $target…"
New-Item -ItemType Directory -Path $target -Force | Out-Null
& robocopy $unpacked $target /MIR /NFL /NDL /NJH /NJS /NP | Out-Null
if ($LASTEXITCODE -ge 8) { throw "robocopy failed ($LASTEXITCODE)" }

$installedExe = Join-Path $target (Split-Path -Leaf $exe)
if (-not $NoShortcuts) {
    $shell = New-Object -ComObject WScript.Shell
    $linkTargets = @(
        (Join-Path ([Environment]::GetFolderPath('Programs')) "$appName.lnk"),
        (Join-Path ([Environment]::GetFolderPath('Desktop')) "$appName.lnk")
    )
    foreach ($link in $linkTargets) {
        if (-not $link) { continue }
        $shortcut = $shell.CreateShortcut($link)
        $shortcut.TargetPath = $installedExe
        $shortcut.WorkingDirectory = $target
        $shortcut.Description = "$appName — private Hermes desktop build"
        $shortcut.Save()
    }
}

Write-Host ""
Write-Host "Installed: $installedExe"
Write-Host "Launch:    & '$installedExe'"
