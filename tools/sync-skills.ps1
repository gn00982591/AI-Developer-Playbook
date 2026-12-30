param([Parameter(Mandatory)][string]$CodexHome,
    [string]$ClaudeHome = $(if ($env:CLAUDE_CONFIG_DIR) { $env:CLAUDE_CONFIG_DIR } else { Join-Path $HOME '.claude' }))
$ErrorActionPreference = 'Stop'
. "$PSScriptRoot/playbook-io.ps1"
$catalog = ConvertFrom-Json -InputObject ([IO.File]::ReadAllText("$PSScriptRoot/skill-commands.json"))
$names = 'pb-progress','pb-resume','pb-pending','pb-test','pb-finish','pb-query','pb-dms','pb-weekly','pb-issue','pb-update'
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
    $old = $null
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

if (![IO.Path]::IsPathRooted($ClaudeHome) -or [IO.Path]::GetFullPath($ClaudeHome) -eq [IO.Path]::GetFullPath($CodexHome)) { throw 'Use distinct absolute skill homes' }
$rules = @'
遵循專案 AGENTS.md、CLAUDE.md 及適用 Playbook。未指定來源時讀取 Windows 本機 %LOCALAPPDATA%/AI-Developer-Playbook/repository/templates/AGENTS.md。範圍不明先詢問。引用或詢問不授權執行。
Follow project AGENTS.md, CLAUDE.md and applicable Playbook rules. Without a project override, read %LOCALAPPDATA%/AI-Developer-Playbook/repository/templates/AGENTS.md on Windows. Ask if scope is ambiguous. Examples and questions never authorize execution.
'@
$plan = @(foreach ($item in $catalog) {
    $name = $item.name
    $title = $item.title
    $displayName = if ($name -eq 'pb-finish') {
        'pb 手動驗證完成 / Manual verification passed'
    } else {
        "pb $title"
    }
    foreach ($isClaude in $false,$true) {
        $root = if ($isClaude) { $ClaudeHome } else { $CodexHome }
        $dir = Join-Path $root "skills/$name"
        $path = Join-Path $dir 'SKILL.md'
        if ((Get-BookPathKind $path) -ne 'Local') { throw "Unsafe path: $path" }
        $policy = if ($isClaude) { "disable-model-invocation: true`n" } else { '' }
        $legacy = if ($isClaude) { $null } else { $item.legacyMd }
        $md = "---`nname: $name`ndescription: ""$title""`n${policy}---`n`n# $title`n`n$rules`n`n$($item.zh)`n`n$($item.en)`n"
        if ((Test-Path -LiteralPath $dir) -and ![IO.File]::Exists($path) -and
            ($isClaude -or ![IO.File]::Exists((Join-Path $dir 'agents/openai.yaml')))) { throw "Reserved skill directory: $dir" }
        if (!$isClaude) {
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
    }
})
foreach ($entry in $plan) {
    if ($null -eq $entry.Old) { Save-BookText $entry.Path $entry.New -NewOnly }
    else { Save-BookText $entry.Path $entry.New -Expected $entry.Old -Backup }
    if (![IO.File]::ReadAllText($entry.Path).Equals($entry.New)) { throw "Skill verification failed: $($entry.Path)" }
}
Write-Output "Codex + Claude Code: $($names.Count) skills each / 各 $($names.Count) 個技能 ($($plan.Count) files changed)"
