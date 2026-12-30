$ErrorActionPreference = 'Stop'
$repo = Split-Path $PSScriptRoot -Parent
$base = Split-Path $repo -Parent
if ((Split-Path $repo -Leaf) -ne 'repository' -or (Split-Path $base -Leaf) -ne 'AI-Developer-Playbook') {
    throw 'Expected shared Playbook installation'
}
$month = (Get-Date).ToString('yyyy-MM',[Globalization.CultureInfo]::InvariantCulture)
$marker = Join-Path $base "release-check-$month.txt"
if (Test-Path -LiteralPath $marker) { return }
try {
    $file = [IO.File]::Open($marker,'CreateNew','Write','Read')
} catch [IO.IOException] {
    if (Test-Path -LiteralPath $marker) { return }
    throw
}
try {
    $status = $null
    $result = 'Check failed'
    $state = Get-Content -Raw -LiteralPath "$base\update-state.json" | ConvertFrom-Json
    $head = git -C $repo rev-parse HEAD
    if (!$head -or $head -ne $state.Target -or $state.Stage -ne 'Complete') { throw 'Unverified local version' }
    $release = Invoke-RestMethod 'https://api.github.com/repos/gn00982591/AI-Developer-Playbook/releases/latest' -TimeoutSec 15 -MaximumRedirection 0
    $latest = $release.tag_name
    if ($release.draft -or $release.prerelease -or $latest -notmatch '^v\d+(\.\d+){1,3}$' -or $state.Release -notmatch '^v\d+(\.\d+){1,3}$') { throw 'Unverified release' }
    $status = if ([version]$latest.Substring(1) -gt [version]$state.Release.Substring(1)) { 'Update available' } else { 'No newer release' }
    $result = "$status | installed $($state.Release) | latest $latest"
} catch {
    $result = "Check failed | $($_.Exception.Message)"
} finally {
    $bytes = [Text.Encoding]::UTF8.GetBytes($result)
    try { $file.Write($bytes,0,$bytes.Length) } finally { $file.Dispose() }
}
if ($status -ne 'No newer release') { $result }
