#requires -Version 5.1
<#
.SYNOPSIS
    Removes per-user Vesper installation and Desktop / Start Menu shortcuts.
    Preserves user configuration and shell history unless -PurgeConfig is specified.
#>
[CmdletBinding()]
param(
    [string] $InstallDir = (Join-Path $env:LOCALAPPDATA 'Programs\Vesper'),
    [switch] $PurgeConfig
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

$running = Get-Process -Name 'Vesper' -ErrorAction SilentlyContinue
if ($running) {
    $running | Stop-Process -Force
    Start-Sleep -Milliseconds 300
}

foreach ($lnk in @(
    (Join-Path ([Environment]::GetFolderPath('Desktop')) 'Vesper.lnk'),
    (Join-Path ([Environment]::GetFolderPath('Programs')) 'Vesper.lnk')
)) {
    if ($lnk -and (Test-Path -LiteralPath $lnk)) {
        Remove-Item -LiteralPath $lnk -Force
        Write-Host "Removed shortcut: $lnk"
    }
}

$targetDir = $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($InstallDir)
if (Test-Path -LiteralPath $targetDir) {
    Remove-Item -LiteralPath $targetDir -Recurse -Force
    Write-Host "Removed installation: $targetDir"
}

if ($PurgeConfig) {
    $cfgDir = Join-Path $env:APPDATA 'Vesper'
    if (Test-Path -LiteralPath $cfgDir) {
        Remove-Item -LiteralPath $cfgDir -Recurse -Force
        Write-Host "Removed user config: $cfgDir"
    }
}

Write-Host 'Vesper uninstalled.'
