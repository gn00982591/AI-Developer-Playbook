# Run in a disposable cloud workspace. No real GitHub requests or user state.
$ErrorActionPreference = 'Stop'
$root = Join-Path ([IO.Path]::GetTempPath()) ([guid]::NewGuid().ToString())
$base = Join-Path $root 'AI-Developer-Playbook'
$tools = Join-Path $base 'repository/tools'
$check = Join-Path $tools 'monthly-release-check.ps1'
$script:calls = 0
function git { 'fixture' }
function Invoke-RestMethod {
    $script:calls++
    if ($script:latest -eq 'offline') { throw 'offline' }
    @{tag_name=$script:latest; draft=$false; prerelease=$false}
}
function Get-Date { $script:date }
try {
    [void][IO.Directory]::CreateDirectory($tools)
    Copy-Item -LiteralPath "$PSScriptRoot/../tools/monthly-release-check.ps1" -Destination $check
    Set-Content -LiteralPath "$base/update-state.json" -Value '{"Target":"fixture","Stage":"Complete","Release":"v0.9"}'
    $script:date = [datetime]'2026-12-01'
    $script:latest = 'v0.10'
    if ((& $check) -notlike 'Update available*') { throw 'Expected upgrade' }
    if (@(& $check).Count -or $script:calls -ne 1) { throw 'Duplicate check' }
    $script:date = $script:date.AddMonths(1)
    $script:latest = 'v0.9'
    if (@(& $check).Count -or $script:calls -ne 2) { throw 'Expected silent rollover' }
    $script:date = $script:date.AddMonths(1)
    $script:latest = 'offline'
    if ((& $check) -notlike 'Check failed*offline*') { throw 'Expected offline warning' }
    if (@(& $check).Count -or $script:calls -ne 3) { throw 'Retried failure' }
} finally {
    if ([IO.Directory]::Exists($root)) { [IO.Directory]::Delete($root,$true) }
}
