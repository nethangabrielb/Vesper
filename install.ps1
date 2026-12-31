#requires -Version 5.1
<#
.SYNOPSIS
    Installs Vesper per-user (no administrator privileges required) and creates
    Start Menu and Desktop shortcuts.
#>
[CmdletBinding()]
param(
    [string] $InstallDir = (Join-Path $env:LOCALAPPDATA 'Programs\Vesper'),
    [switch] $NoDesktopShortcut,
    [switch] $NoStartMenuShortcut
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

$sourceDir = $PSScriptRoot
$required = @('Vesper.exe', 'vesper-pulse.exe', 'vesper-relay.exe', 'vesper-bridge', 'vesper-pty', 'shell\launch.sh')
foreach ($rel in $required) {
    if (-not (Test-Path -LiteralPath (Join-Path $sourceDir $rel))) {
        throw "Missing '$rel' next to install.ps1. Run install.ps1 from an extracted Vesper release folder."
    }
}

$targetDir = $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($InstallDir)
$running = Get-Process -Name 'Vesper' -ErrorAction SilentlyContinue
if ($running) {
    Write-Host 'Stopping running Vesper instance(s)...'
    $running | Stop-Process -Force
    Start-Sleep -Milliseconds 300
}

if ($sourceDir.TrimEnd('\') -ine $targetDir.TrimEnd('\')) {
    if (Test-Path -LiteralPath $targetDir) {
        Remove-Item -LiteralPath $targetDir -Recurse -Force
    }
    [void][IO.Directory]::CreateDirectory($targetDir)
    Copy-Item -Path (Join-Path $sourceDir '*') -Destination $targetDir -Recurse -Force
}

$exe = Join-Path $targetDir 'Vesper.exe'
$wsh = New-Object -ComObject WScript.Shell

if (-not $NoDesktopShortcut) {
    $desktop = [Environment]::GetFolderPath('Desktop')
    if ($desktop) {
        $sc = $wsh.CreateShortcut((Join-Path $desktop 'Vesper.lnk'))
        $sc.TargetPath = $exe
        $sc.WorkingDirectory = $targetDir
        $sc.IconLocation = "$exe,0"
        $sc.Description = 'Vesper — Native Windows & WSL2 Terminal'
        $sc.Save()
        Write-Host "Desktop shortcut: $(Join-Path $desktop 'Vesper.lnk')"
    }
}

if (-not $NoStartMenuShortcut) {
    $programs = [Environment]::GetFolderPath('Programs')
    if ($programs) {
        $sc = $wsh.CreateShortcut((Join-Path $programs 'Vesper.lnk'))
        $sc.TargetPath = $exe
        $sc.WorkingDirectory = $targetDir
        $sc.IconLocation = "$exe,0"
        $sc.Description = 'Vesper — Native Windows & WSL2 Terminal'
        $sc.Save()
        Write-Host "Start Menu shortcut: $(Join-Path $programs 'Vesper.lnk')"
    }
}

Write-Host "Installed Vesper to $targetDir"
