# Run only on a fresh GitHub-hosted Windows runner.
$ErrorActionPreference = 'Stop'
if ($env:GITHUB_ACTIONS -ne 'true' -or $env:TEST_RUNNER_KIND -ne 'github-hosted' -or $env:RUNNER_OS -ne 'Windows') { throw 'Hosted Windows CI only' }
$base = Join-Path ([Environment]::GetFolderPath('LocalApplicationData')) 'AI-Developer-Playbook'
if (Test-Path -LiteralPath $base) { throw 'Expected an empty runner profile' }
$ui = (Get-UICulture).Name
$system = (Get-WinSystemLocale).Name
$culture = (Get-Culture).Name
Write-Host "UI=$ui System=$system Culture=$culture PowerShell=$($PSVersionTable.PSVersion)"
if ($ui -ne 'en-US' -or $system -ne 'en-US' -or $culture -ne 'en-US') { throw 'Expected English Windows' }

$root = Join-Path $env:RUNNER_TEMP ([guid]::NewGuid().ToString())
$env:CODEX_HOME = Join-Path $root 'Codex 測試'
$scope = Join-Path $root 'Projects 專案'
$project = Join-Path $scope 'Sample 範例'
$entry = Join-Path $env:CODEX_HOME 'AGENTS.md'
$repo = Join-Path $base 'repository'
$updater = Join-Path $repo 'tools/update-playbook.ps1'
$custom = 'Keep this rule 保留自訂規則'
[void][IO.Directory]::CreateDirectory($env:CODEX_HOME)
[void][IO.Directory]::CreateDirectory((Join-Path $project '.git'))
[IO.File]::WriteAllText($entry,$custom)
$utf8 = [Text.UTF8Encoding]::new($false,$true)
function Invoke-TestGit {
    $result = & git @args
    if ($LASTEXITCODE) { throw "Git fixture failed: $args" }
    $result
}
# Resolve releases locally. All clone, fetch, verification and fast-forward operations use real Git.
$old = 'b697c865bc45ed7850ee2dad3bb398ebcbef0f61'
$new = Invoke-TestGit rev-parse HEAD
Invoke-TestGit merge-base --is-ancestor $old $new
Invoke-TestGit tag v99000.1 $old
Invoke-TestGit tag v99000.2 $new
$source = ([uri]::new($env:GITHUB_WORKSPACE)).AbsoluteUri
$env:GIT_CONFIG_COUNT = '1'
$env:GIT_CONFIG_KEY_0 = "url.$source.insteadOf"
$env:GIT_CONFIG_VALUE_0 = 'https://github.com/gn00982591/AI-Developer-Playbook.git'
$env:GIT_ALLOW_PROTOCOL = 'file'
function Invoke-RestMethod([string]$Uri) {
    if ($Uri -ne 'https://api.github.com/repos/gn00982591/AI-Developer-Playbook/releases/latest') { throw "Unexpected API: $Uri" }
    [pscustomobject]@{tag_name=$env:TEST_RELEASE; draft=$false; prerelease=$false; html_url=$source}
}
function Get-TestSnapshot {
    foreach ($item in Get-ChildItem -LiteralPath $base,$env:CODEX_HOME,$scope -Recurse -File -Force | Sort-Object FullName) {
        "$($item.FullName) $((Get-FileHash -LiteralPath $item.FullName).Hash)"
    }
}
function Assert-Check([string]$Expected,[string]$Head) {
    $before = @(Get-TestSnapshot)
    $output = @(& $updater -Check)
    $status = @($output | Where-Object { $_.Head })
    $scan = @($output | Where-Object { $_.PSObject.Properties['Projects'] })
    $details = @($output | Where-Object { $_.PSObject.Properties['Project'] })
    if ($details.Count -ne 1 -or $details[0].Project -cne $project -or $details[0].VersionStatus -ne $Expected) { throw 'Unexpected project or version' }
    if ($status.Count -ne 1 -or $status[0].Head -ne $Head -or !$status[0].GlobalEntry -or !$status[0].ValidCheckout -or $status[0].Dirty -or $status[0].Missing.Count -or $status[0].RemoteError) { throw 'Invalid checkout or registration' }
    if ($scan.Count -ne 1 -or $scan[0].VersionStatus -ne $Expected -or $scan[0].Projects -ne 1 -or $scan[0].Errors.Count -or $scan[0].Scope -notcontains $scope) { throw "Unexpected deployment scan: $($scan | ConvertTo-Json -Depth 4)" }
    if (Compare-Object $before @(Get-TestSnapshot)) { throw 'Check changed files' }
    Write-Host "Read-only check passed: $Expected"
}
$env:TEST_RELEASE = 'v99000.1'
& "$PSScriptRoot/install-shared.ps1" -ProjectRoot $scope
if (![IO.File]::ReadAllText($entry,$utf8).Contains('playbook-global:v2')) { throw 'Missing original entry' }
$env:TEST_RELEASE = 'v99000.2'
Assert-Check Outdated $old
$result = @(& $updater)
if (!($result | Where-Object { $_.UpdateStatus -eq 'Complete' -and $_.TargetVersion -eq 'v99000.2' })) { throw 'Upgrade failed' }
Assert-Check Current $new
$rules = [IO.File]::ReadAllText($entry,$utf8)
foreach ($token in @($custom,'playbook-global:v5','For shared pb-update runs','monthly-release-check.ps1','Check Playbook = 檢查 Playbook','Update Playbook = 更新 Playbook')) {
    if (!$rules.Contains($token)) { throw "Missing text: $token" }
}
$roots = @(ConvertFrom-Json -InputObject ([IO.File]::ReadAllText("$base/project-roots.json",$utf8)))
if ($roots.Count -ne 1 -or $roots[0] -cne $scope) { throw 'Project roots changed' }
foreach ($relative in @('docs/security/套件建置與部署.md','docs/security/敏感資料與稽核復原.md','docs/Usage.en.md','docs/Usage.md')) {
    if (![IO.File]::ReadAllText((Join-Path $repo $relative),$utf8).Trim()) { throw "Empty file: $relative" }
}
