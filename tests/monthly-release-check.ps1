# Run in a disposable cloud workspace. No real GitHub requests or user state.
$ErrorActionPreference = 'Stop'
$root = Join-Path ([IO.Path]::GetTempPath()) ([guid]::NewGuid().ToString())
$base = Join-Path $root 'AI-Developer-Playbook'
$tools = Join-Path $base 'repository/tools'
$check = Join-Path $tools 'monthly-release-check.ps1'
$monthlyFixture = @{ calls = 0 }
function git { 'fixture' }
function Invoke-RestMethod {
    $monthlyFixture.calls++
    if ($monthlyFixture.latest -eq 'offline') { throw 'offline' }
    @{tag_name=$monthlyFixture.latest; draft=$false; prerelease=$false}
}
function Get-Date { $monthlyFixture.date }
try {
    [void][IO.Directory]::CreateDirectory($tools)
    Copy-Item -LiteralPath "$PSScriptRoot/../tools/monthly-release-check.ps1" -Destination $check
    Set-Content -LiteralPath "$base/update-state.json" -Value '{"Target":"fixture","Stage":"Complete","Release":"v0.9"}'
    $monthlyFixture.date = [datetime]'2026-12-01'
    $monthlyFixture.latest = 'v0.10'
    if ((& $check) -notlike 'Update available*') { throw 'Expected upgrade' }
    if (@(& $check).Count -or $monthlyFixture.calls -ne 1) { throw 'Duplicate check' }
    $monthlyFixture.date = $monthlyFixture.date.AddMonths(1)
    $monthlyFixture.latest = 'v0.9'
    if (@(& $check).Count -or $monthlyFixture.calls -ne 2) { throw 'Expected silent rollover' }
    $monthlyFixture.date = $monthlyFixture.date.AddMonths(1)
    $monthlyFixture.latest = 'offline'
    if ((& $check) -notlike 'Check failed*offline*') { throw 'Expected offline warning' }
    if (@(& $check).Count -or $monthlyFixture.calls -ne 3) { throw 'Retried failure' }
} finally {
    if ([IO.Directory]::Exists($root)) { [IO.Directory]::Delete($root,$true) }
}
