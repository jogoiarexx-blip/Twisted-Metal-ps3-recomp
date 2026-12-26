param(
    [Parameter(Mandatory=$true)][string]$Root,
    [Parameter(Mandatory=$true)][ValidateSet('setup','play')][string]$Action,
    [switch]$EvilHD
)
$ErrorActionPreference = 'Stop'
try {
    if ($Action -eq 'setup') {
        $script = Join-Path $Root 'tools/setup.ps1'
        if ($EvilHD) { & $script } else { & $script -SkipEvilHd }
    } else {
        & (Join-Path $Root 'play.bat')
    }
    if ($null -ne $LASTEXITCODE) { exit $LASTEXITCODE }
    exit 0
} catch {
    Write-Error $_
    exit 1
}
