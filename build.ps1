#requires -Version 5.1
[CmdletBinding()]
param(
    [Parameter(Mandatory)][string] $WindowsBlood,
    [Parameter(Mandatory)][string] $LinuxBlood,
    [string] $Distro = 'Ubuntu',
    [string] $OutputDir = (Join-Path $PSScriptRoot 'out')
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

function Assert-BloodVersion([string] $Platform, [string] $Version, [int] $Status) {
    if ($Status -ne 0) { throw "$Platform Blood --version failed (exit $Status): $Version" }
    if ($Version -cnotmatch '^blood 0\.0\.27(?: \([^\r\n]*\))?$') {
        throw "$Platform requires Blood 0.0.27; received '$Version'."
    }
    Write-Host "$Platform`: $Version"
}

$compiler = (Get-Command -Name $WindowsBlood -CommandType Application -ErrorAction Stop).Source
$destination = $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($OutputDir)
if (Test-Path -LiteralPath $destination) {
    throw "Output already exists: $destination. Choose a new -OutputDir."
}
if (-not $LinuxBlood.StartsWith('/')) { throw '-LinuxBlood must be an absolute Linux path.' }

$version = & $compiler --version
Assert-BloodVersion 'Windows' "$version" $LASTEXITCODE
$kernel = wsl.exe -d $Distro --exec /bin/bash --noprofile --norc -c 'uname -r'
if ($LASTEXITCODE -ne 0) { throw "Cannot query WSL distro '$Distro' (exit $LASTEXITCODE)." }
if ($kernel -notmatch 'WSL2') { throw "Expected WSL2 for '$Distro'; kernel: $kernel." }
$version = wsl.exe -d $Distro --exec $LinuxBlood --version
Assert-BloodVersion $Distro "$version" $LASTEXITCODE

# Stage next to the requested directory so publication is a single non-replacing rename.
$parent = [IO.Path]::GetDirectoryName($destination.TrimEnd('\', '/'))
$stage = Join-Path $parent ('.vesper-' + [guid]::NewGuid().ToString('N'))
Push-Location -LiteralPath $PSScriptRoot
try {
    $bundle = Join-Path $stage 'bundle'
    [void][IO.Directory]::CreateDirectory((Join-Path $bundle 'shell\zsh'))
    $targets = [ordered]@{
        'bterm.main'     = 'Vesper.exe'
        'hostpulse.main' = 'vesper-pulse.exe'
        'relay.main'     = 'vesper-relay.exe'
    }
    foreach ($entry in $targets.Keys) {
        $binary = Join-Path $stage $targets[$entry]
        & $compiler build $entry --release --opt 3 --lto thin -o $binary
        if ($LASTEXITCODE -ne 0) { throw "Windows build of $entry failed (exit $LASTEXITCODE)." }
        if (-not [IO.File]::Exists($binary)) { throw "Missing compiler output: $binary" }
        [IO.File]::Move($binary, (Join-Path $bundle $targets[$entry]))
    }

    # Feed only ASCII script text to bash. Pass paths separately, never as shell code.
    $buildBridge = @'
set -euo pipefail
compiler=$1
stage=$(wslpath -u "$2")
work=$(mktemp -d /tmp/vesper-build.XXXXXXXX)
trap 'rm -rf -- "$work"' EXIT
cp -R -- workspace.blood package.blood apps pkg "$work/"
cd "$work"
lto_flags=()
if command -v ld.lld >/dev/null 2>&1; then
    lto_flags=(--lto thin)
fi
"$compiler" build bridge.main --release --opt 3 "${lto_flags[@]}" -o vesper-bridge
"$compiler" build guestpty.main --release --opt 3 "${lto_flags[@]}" -o vesper-pty
install -m 755 vesper-bridge vesper-pty "$stage/"
# Absorb the PowerShell pipeline's trailing CRLF.
'@
    $buildBridge.Replace("`r", '') | wsl.exe -d $Distro --exec /bin/bash --noprofile --norc -s -- $LinuxBlood $bundle
    if ($LASTEXITCODE -ne 0) { throw "WSL bridge build failed in '$Distro' (exit $LASTEXITCODE)." }

    $assets = @(
        'LICENSE', 'THIRD-PARTY-NOTICES.md', 'UNICODE-LICENSE.txt',
        'install.ps1', 'uninstall.ps1',
        'shell\bashrc', 'shell\init.fish', 'shell\zsh\.zshenv', 'shell\zsh\.zshrc',
        'shell\bridge.sh', 'shell\echo.sh', 'shell\finish.sh', 'shell\launch.sh',
        'shell\paths.sh', 'shell\prompt.sh', 'shell\pulse.sh', 'shell\run.sh'
    )
    foreach ($asset in $assets) {
        $src = Join-Path $PSScriptRoot $asset
        $dst = Join-Path $bundle $asset
        if ($asset.StartsWith('shell\')) {
            [IO.File]::WriteAllText($dst, [IO.File]::ReadAllText($src).Replace("`r`n", "`n"))
        } else {
            [IO.File]::Copy($src, $dst)
        }
    }
    $bundledFonts = @(
        'fonts\JetBrainsMono-Regular.ttf',
        'fonts\JetBrainsMono-Bold.ttf',
        'fonts\JetBrainsMono-Italic.ttf',
        'fonts\JetBrainsMono-BoldItalic.ttf'
    )
    foreach ($font in $bundledFonts) {
        $fsrc = Join-Path $PSScriptRoot $font
        if ([IO.File]::Exists($fsrc)) {
            [void][IO.Directory]::CreateDirectory((Join-Path $bundle 'fonts'))
            [IO.File]::Copy($fsrc, (Join-Path $bundle $font))
        }
    }
    [IO.Directory]::Move($bundle, $destination)
    Write-Host "Built $destination"
} finally {
    Pop-Location
    if ([IO.Directory]::Exists($stage)) { Remove-Item -LiteralPath $stage -Recurse -Force }
}

