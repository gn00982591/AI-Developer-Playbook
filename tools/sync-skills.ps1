param([Parameter(Mandatory)][string]$CodexHome,
    [string]$ClaudeHome = $(if ($env:CLAUDE_CONFIG_DIR) { $env:CLAUDE_CONFIG_DIR } else { Join-Path $HOME '.claude' }),
    [System.Collections.IDictionary]$Report = @{})
$Report.RetiredBackups = @()
$Report.Preserved = @()
$Report.Codex = 'Pending'
$Report.Claude = 'Pending'
$expected = @{}
$ErrorActionPreference = 'Stop'
. "$PSScriptRoot/playbook-io.ps1"
$catalog = ConvertFrom-Json -InputObject ([IO.File]::ReadAllText("$PSScriptRoot/skill-commands.json"))
$names = 'pb-progress','pb-resume','pb-new','pb-resume-all','pb-pending','pb-test','pb-finish','pb-weekly','pb-issue','pb-update'
if ($catalog.Count -ne $names.Count -or (Compare-Object $names @($catalog.name) -CaseSensitive)) { throw 'Unexpected skill catalog' }

function Get-SkillDigest([string]$Text) {
    $sha = [Security.Cryptography.SHA256]::Create()
    try { return [BitConverter]::ToString($sha.ComputeHash([Text.Encoding]::UTF8.GetBytes($Text))).Replace('-','') }
    finally { $sha.Dispose() }
}

# Keep the ownership digest outside the hashed payload. Preserve edits and unknown directories.
function New-SkillPlan($Path,$Body,$Legacy,[bool]$Yaml) {
    if ((Get-BookPathKind $Path) -ne 'Local') { throw "Unsafe skill path: $Path" }
    $prefix = if ($Yaml) { '# playbook-v1 ' } else { '<!-- playbook-v1 ' }
    $suffix = if ($Yaml) { '' } else { ' -->' }
    $new = $Body + $prefix + (Get-SkillDigest $Body) + $suffix + "`n"
    $expected[$Path] = $new
    $old = $null
    if ([IO.Directory]::Exists($Path)) { throw "Expected a skill file: $Path" }
    if ([IO.File]::Exists($Path)) {
        $old = [IO.File]::ReadAllText($Path)
        if ($old.Equals($new)) { return }
        $pos = $old.LastIndexOf($prefix,[StringComparison]::Ordinal)
        $owned = $pos -gt 0 -and $old.Substring($pos).Equals($prefix + (Get-SkillDigest ($old.Substring(0,$pos))) + $suffix + "`n")
        if (!$owned -and (!$Legacy -or (Get-FileHash -LiteralPath $Path -Algorithm SHA256).Hash -cne $Legacy)) {
            throw "Custom skill preserved / 已保留自訂技能: $Path"
        }
    }
    [pscustomobject]@{Path=$Path; New=$new; Old=$old}
}

function Test-RetiredFile($Path,$Name,[bool]$Yaml) {
    if ((Get-BookPathKind $Path) -ne 'Local' -or ![IO.File]::Exists($Path)) { return $false }
    $text = [IO.File]::ReadAllText($Path)
    $prefix = if ($Yaml) { '# playbook-v1 ' } else { '<!-- playbook-v1 ' }
    $suffix = if ($Yaml) { '' } else { ' -->' }
    $pos = $text.LastIndexOf($prefix,[StringComparison]::Ordinal)
    if ($pos -le 0) { return $false }
    $body = $text.Substring(0,$pos)
    if (!$text.Substring($pos).Equals($prefix + (Get-SkillDigest $body) + $suffix + "`n")) { return $false }
    if ($Yaml) { return $body.Contains('default_prompt: "$' + $Name + ' ') }
    return $body.StartsWith("---`nname: $Name`n",[StringComparison]::Ordinal)
}

function Test-RetiredFolder($Dir,$Name,$Claude) {
    if (!(Test-RetiredFile (Join-Path $Dir 'SKILL.md') $Name $false)) { return $false }
    if (!$Claude -and !(Test-RetiredFile (Join-Path $Dir 'agents/openai.yaml') $Name $true)) { return $false }
    # Only generated files and their existing GUID backups may travel together.
    foreach ($child in Get-ChildItem -LiteralPath $Dir -Force) {
        if ((Get-BookPathKind $child.FullName) -ne 'Local') { return $false }
        if ($child.PSIsContainer) {
            if ($Claude -or $child.Name -cne 'agents') { return $false }
            foreach ($ui in Get-ChildItem -LiteralPath $child.FullName -Force) {
                if ($ui.PSIsContainer -or (Get-BookPathKind $ui.FullName) -ne 'Local' -or
                    $ui.Name -cnotmatch '^openai\.yaml(\.[0-9a-f-]{36}\.bak)?$') { return $false }
            }
        } elseif ($child.Name -cnotmatch '^SKILL\.md(\.[0-9a-f-]{36}\.bak)?$') { return $false }
    }
    return $true
}

function Move-RetiredSkills($Root,[bool]$Claude) {
    foreach ($name in 'pb-dms','pb-query') {
        $dir = Join-Path $Root "skills/$name"
        if ((Get-BookPathKind $dir) -ne 'Local') { throw "Unsafe skill path: $dir" }
        if (!(Test-Path -LiteralPath $dir)) { continue }
        if (!(Test-RetiredFolder $dir $name $Claude)) {
            $Report.Preserved += $dir
            Write-Warning "Custom or unknown skill preserved / 保留自訂或來源不明技能: $dir"
            continue
        }
        $backup = Join-Path $Root "disabled-skills/$name.$([guid]::NewGuid())"
        if ((Get-BookPathKind $backup) -ne 'Local') { throw "Unsafe backup: $backup" }
        [void][IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($backup))
        [IO.Directory]::Move($dir,$backup)
        $Report.RetiredBackups += $backup
        Write-Information "Backup: $backup" -InformationAction Continue
        if ((Test-Path -LiteralPath $dir) -or !(Test-RetiredFolder $backup $name $Claude)) {
            throw "Retired skill backup verification failed: $backup"
        }
    }
}

if (![IO.Path]::IsPathRooted($ClaudeHome) -or [IO.Path]::GetFullPath($ClaudeHome) -eq [IO.Path]::GetFullPath($CodexHome)) { throw 'Use distinct absolute skill homes' }
$rules = @'
遵循專案 AGENTS.md、CLAUDE.md 及適用 Playbook。未指定來源時讀取 Windows 本機 %LOCALAPPDATA%/AI-Developer-Playbook/repository/templates/AGENTS.md。範圍不明先詢問。引用或詢問不授權執行。
Follow project AGENTS.md, CLAUDE.md and applicable Playbook rules. Without a project override, read %LOCALAPPDATA%/AI-Developer-Playbook/repository/templates/AGENTS.md on Windows. Ask if scope is ambiguous. Examples and questions never authorize execution.
'@
# Collect both clients before permitting any writes. One row per expected skill.
function Get-ClientPlan($inventory) {
foreach ($item in $catalog) {
    $name = $item.name
    $title = $item.title
    $displayName = if ($item.PSObject.Properties['displayName']) { $item.displayName } else { "pb $title" }
    foreach ($isClaude in $false,$true) {
        $client = if ($isClaude) { 'Claude' } else { 'Codex' }
        $row = [ordered]@{Name=$name; Status='Installed'; Detail=''; MissingFiles=@(); DifferentFiles=@()}
        $inventory[$client] += $row
        try {
            $root = if ($isClaude) { $ClaudeHome } else { $CodexHome }
            $dir = Join-Path $root "skills/$name"
            $path = Join-Path $dir 'SKILL.md'
            if ((Get-BookPathKind $path) -ne 'Local') { throw "Unsafe path: $path" }
            $policy = if ($isClaude) { "disable-model-invocation: true`n" } else { '' }
            $legacy = if ($isClaude) { $null } else { $item.legacyMd }
            $md = "---`nname: $name`ndescription: ""$title""`n${policy}---`n`n# $title`n`n$rules`n`n$($item.zh)`n`n$($item.en)`n"
            if ((Test-Path -LiteralPath $dir) -and ![IO.File]::Exists($path) -and
                ($isClaude -or ![IO.File]::Exists((Join-Path $dir 'agents/openai.yaml'))) -and
                @(Get-ChildItem -LiteralPath $dir -Force).Count -gt 0) { throw "Reserved skill directory: $dir" }
            $changes = @(if (!$isClaude) {
                $ui = @"
interface:
  display_name: "$displayName"
  short_description: "Playbook · $title"
  default_prompt: "`$$name $title"
policy:
  allow_implicit_invocation: false
"@
                New-SkillPlan (Join-Path $dir 'agents/openai.yaml') ($ui + "`n") $item.legacyUi $true
            }
            New-SkillPlan $path $md $legacy $false
            )
            if ($changes.Count) {
                $row.MissingFiles = @(foreach ($change in $changes) { if ($null -eq $change.Old) { $change.Path } })
                $row.DifferentFiles = @(foreach ($change in $changes) { if ($null -ne $change.Old) { $change.Path } })
                $row.Status = if ($row.MissingFiles.Count) { 'Missing' } else { 'Different' }
                $row.Detail = ($changes.Path -join ', ')
                $changes
            }
        } catch {
            $row.Detail = $_.Exception.Message
            $row.Status = if ($row.Detail -like 'Custom skill preserved*' -or $row.Detail -like 'Reserved skill directory*') { 'Custom' } else { 'Unverified' }
            if (!$inventory.Error) { $inventory.Error = $_ }
        }
    }
}
}
function Read-Inventory($phase) {
    $snapshot = @{Codex=@(); Claude=@(); Error=$null}
    $changes = @(Get-ClientPlan $snapshot)
    $Report[$phase] = @{Codex=$snapshot.Codex; Claude=$snapshot.Claude}
    foreach ($client in 'Codex','Claude') {
        $summary = foreach ($row in $snapshot[$client]) {
            $detail = if ($row.MissingFiles.Count -and $row.DifferentFiles.Count) { '+Different' } else { '' }
            "$($row.Name)=$($row.Status)$detail"
        }
        Write-Information "$client $phase ($($names.Count)): $($summary -join ', ')" -InformationAction Continue
    }
    if ($snapshot.Error) { throw $snapshot.Error }
    $changes
}

$Report.Expected = @($catalog.name)
$Report.After = $null
$plan = @(Read-Inventory Before)
if ($expected.Count -ne 3 * $names.Count) { throw 'Incomplete skill manifest' }
try {
    foreach ($entry in $plan) {
        if ($null -eq $entry.Old) { Save-BookText $entry.Path $entry.New -NewOnly }
        else { Save-BookText $entry.Path $entry.New -Expected $entry.Old -Backup }
        if (![IO.File]::ReadAllText($entry.Path).Equals($entry.New)) { throw "Skill verification failed: $($entry.Path)" }
    }
    foreach ($client in 'Codex','Claude') {
        $claude = $client -eq 'Claude'
        $root = if ($claude) { $ClaudeHome } else { $CodexHome }
        $Report[$client] = 'Failed'
        Move-RetiredSkills $root $claude
    }
} finally {
    # Keep the observed state in the update log even after a partial write.
    $remaining = @(Read-Inventory After)
}
if ($remaining.Count) { throw "Skill verification failed: $($remaining.Path -join ', ')" }
foreach ($client in 'Codex','Claude') {
    $Report[$client] = "Verified ($($names.Count))"
    Write-Information "$client skills: $($Report[$client])" -InformationAction Continue
}
Write-Output "Codex + Claude Code: $($names.Count) skills each / 各 $($names.Count) 個技能 ($($plan.Count) files changed)"
