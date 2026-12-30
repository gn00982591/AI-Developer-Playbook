param (
    [Parameter(Mandatory = $true)]
    [string]$ProjectPath,
    [switch]$UseShared,
    [switch]$MigrateEntry,
    [switch]$DryRun
)

$ErrorActionPreference = 'Stop'
. "$PSScriptRoot/playbook-io.ps1"
$operationLock = $null
if (!$DryRun) { $operationLock = Enter-BookLock }
try {
$PlaybookPath = Split-Path -Parent $PSScriptRoot
$ProjectRoot = (Resolve-Path -LiteralPath $ProjectPath).ProviderPath
$ExpectedPlaybookPath = Join-Path $ProjectRoot '.agents/AI-Developer-Playbook'
if ((Get-BookPathKind "$ProjectRoot/AGENTS.md") -eq 'Blocked') { throw 'Unavailable or linked project entry' }
if ($MigrateEntry) {
    if ($UseShared) { throw 'Choose one migration mode' }
    $file = Join-Path $ProjectRoot 'AGENTS.md'
    $node = Get-Item -LiteralPath $file -Force
    if ($node.LinkType -or ([int]$node.Attributes -band 0x441000)) { throw 'Entry unavailable or linked' }
    $bytes = [IO.File]::ReadAllBytes($file)
    $bom = $bytes.Length -ge 3 -and $bytes[0] -eq 239 -and $bytes[1] -eq 187 -and $bytes[2] -eq 191
    $utf = [Text.UTF8Encoding]::new($bom,$true)
    $original = [IO.File]::ReadAllText($file,$utf)
    $pattern = '(?s)\A\uFEFF?\s*<!-- shared-playbook:(v[12]) -->.*?<!-- /shared-playbook:\1 -->'
    $m = [regex]::Match($original,$pattern)
    if (!$m.Success -or [regex]::Matches($original,'<!-- /?shared-playbook:').Count -ne 2) { throw 'Missing or ambiguous shared block' }
    $v = $m.Groups[1].Value
    $next = $original
    if ($v -eq 'v1') {
        $nl = if ($original.Contains("`r`n")) { "`r`n" } else { "`n" }
        $line = '維護指令依全域共用 Playbook 的 agents/update-playbook.md，舊路徑僅作參考，保留專案例外與外部模組。'
        $newBlock = $m.Value.Replace('<!-- shared-playbook:v1 -->',"<!-- shared-playbook:v2 -->$nl$line").Replace('<!-- /shared-playbook:v1 -->','<!-- /shared-playbook:v2 -->')
        $next = $newBlock + $original.Substring($m.Length)
    }
    [pscustomobject]@{Project=$ProjectRoot; From=$v; To='v2'; Changed=($original -cne $next); Preview=[bool]$DryRun}
    if ($DryRun -or $v -eq 'v2') { return }
    Save-BookText $file $next $utf -Expected $original -Backup
    return
}
if ($DryRun) { throw 'Use -MigrateEntry with -DryRun' }
if ($UseShared) {
    $shared = Join-Path ([Environment]::GetFolderPath('LocalApplicationData')) 'AI-Developer-Playbook/repository'
    if ($PlaybookPath -ne [IO.Path]::GetFullPath($shared)) { throw 'Run the shared installer from the installed repository' }
    $codex = if ($env:CODEX_HOME) { $env:CODEX_HOME } else { Join-Path $HOME '.codex' }
    $registration = & "$PSScriptRoot/register-shared.ps1" -CodexHome $codex -Inspect
    if (!$registration.Current) { throw 'Repair shared registration first' }
    $file = Join-Path $ProjectRoot 'AGENTS.md'
    $managed = "<!-- playbook-project:shared:v2 -->`n使用全域共用 Playbook 的 templates/AGENTS.md，忽略本機獨立副本，保留 .ai-rules/ 優先順序。"
    if (Test-Path -LiteralPath $file) {
        $original = [IO.File]::ReadAllText($file)
        $existing = $original.Replace("`r",'').Trim()
        if ($existing -ceq $managed) { return }
        $standard = [IO.File]::ReadAllText("$PlaybookPath/templates/AGENTS.md").Replace("`r",'').Trim()
        $pattern = '(?s)<!-- ai-developer-playbook:update-playbook -->.*?<!-- /ai-developer-playbook:update-playbook -->'
        $currentBlock = [regex]::Match($standard,$pattern).Value
        $known = @($standard,[IO.File]::ReadAllText("$PSScriptRoot/legacy/project-v0.78.md").Replace("`r",'').Trim())
        foreach ($legacy in 'update-v0.81.md','update-v1.md') {
            $known += $standard.Replace($currentBlock,[IO.File]::ReadAllText("$PSScriptRoot/legacy/$legacy").Replace("`r",'').Trim())
        }
        if ($existing -cnotin $known) { throw 'Custom project rules retained. Review before switching.' }
        Save-BookText $file $managed -Expected $original -Backup
    } else { Save-BookText $file $managed -NewOnly }
    if ([IO.File]::ReadAllText($file) -cne $managed) { throw 'Switch verification failed' }
    return
}
if ((Resolve-Path -LiteralPath $ExpectedPlaybookPath).ProviderPath -ne $PlaybookPath) {
    throw 'Expected Playbook under the target project at .agents/AI-Developer-Playbook.'
}

$SecurityIndex = Join-Path $PlaybookPath 'docs/security/README.md'
if (-not (Test-Path -LiteralPath $SecurityIndex -PathType Leaf)) {
    throw "Security workflow index missing: $SecurityIndex"
}

$CommentsGuide = Join-Path $PlaybookPath 'agents/code-comments.md'
if (-not (Test-Path -LiteralPath $CommentsGuide -PathType Leaf)) {
    throw "Code comments guide missing: $CommentsGuide"
}

$ProgressGuide = Join-Path $PlaybookPath 'agents/project-progress.md'
if (-not (Test-Path -LiteralPath $ProgressGuide -PathType Leaf)) {
    throw "Project progress guide missing: $ProgressGuide"
}

$ReportWorkflows = @('weekly-report', 'meeting-minutes')
foreach ($Workflow in $ReportWorkflows) {
    $Guide = Join-Path $PlaybookPath "agents/$Workflow.md"
    if (-not (Test-Path -LiteralPath $Guide -PathType Leaf)) {
        throw "Report guide missing: $Guide"
    }
}

$ProjectAgents = Join-Path $ProjectRoot 'AGENTS.md'
$Template = Join-Path $PlaybookPath 'templates/AGENTS.md'
if (-not (Test-Path -LiteralPath $ProjectAgents)) {
    Save-BookText $ProjectAgents ([IO.File]::ReadAllText($Template)) -NewOnly
} else {
    $Reader = [System.IO.StreamReader]::new($ProjectAgents, $true)
    try {
        $ExistingRules = $Reader.ReadToEnd()
        $Encoding = $Reader.CurrentEncoding
    } finally {
        $Reader.Dispose()
    }
    if ($ExistingRules -match '<!-- (?:shared-playbook:|playbook-project:shared:)') {
        Write-Output 'Shared mode retained. Use -MigrateEntry for managed bridge changes.'
        return
    }
    $initial = $ExistingRules
    $TemplateRules = Get-Content -LiteralPath $Template -Raw -Encoding UTF8
    $Newline = [Environment]::NewLine
    if ($ExistingRules.Contains("`r`n")) {
        $Newline = "`r`n"
    } elseif ($ExistingRules.Contains("`n")) {
        $Newline = "`n"
    }

    $Workflows = @('update-playbook', 'security-workflow', 'code-comments', 'document-maintenance', 'project-progress', 'project-setup', 'main-specs') + $ReportWorkflows
    # Upgrade only known unmodified blocks, preserving custom instructions.
    $Pattern = '(?s)<!-- ai-developer-playbook:update-playbook -->.*?<!-- /ai-developer-playbook:update-playbook -->'
    $Blocks = [regex]::Matches($ExistingRules, $Pattern)
    if ($Blocks.Count -eq 1) {
        $Old = $Blocks[0].Value
        $New = [regex]::Match($TemplateRules, $Pattern).Value
        $Normalized = $Old.Replace("`r", '')
        if ($Normalized -cne $New.Replace("`r", '')) {
            $Legacy = Join-Path $PlaybookPath 'tools/legacy/update-v0.81.md'
            $Prior = Join-Path $PlaybookPath 'tools/legacy/update-v1.md'
            $Known = @(foreach ($Path in $Legacy,$Prior,(Join-Path $PlaybookPath 'tools/legacy/update-v2.md')) {
                if (Test-Path -LiteralPath $Path) { [IO.File]::ReadAllText($Path).Replace("`r",'').Trim() }
            })
            if ($New -and $Normalized -cin $Known) {
                $ExistingRules = $ExistingRules.Replace($Old, ($New -replace '\r?\n', $Newline))
            } else { Write-Warning 'Custom update entry retained. Review manually.' }
        }
    } elseif ($ExistingRules.Contains('ai-developer-playbook:update-playbook')) {
        throw 'Duplicate or incomplete update entry. Review manually.'
    }
    $Entries = foreach ($Workflow in $Workflows) {
        # Older templates and documented manual entries already load this rule.
        if ($Workflow -eq 'project-progress' -and
            $ExistingRules -cmatch '(?m)^[^\r\n]*更新進度時，載入[^\r\n]*agents/project-progress\.md') {
            continue
        }
        if ($Workflow -in $ReportWorkflows -and
            $ExistingRules -match ('(?m)^[^\r\n]*(?:載入|讀取)[^\r\n]*(?:agents|\.ai-rules)[/\\]' + [regex]::Escape($Workflow) + '\.md\b')) {
            continue
        }
        $Marker = "<!-- ai-developer-playbook:$Workflow -->"
        if (-not $ExistingRules.Contains($Marker)) {
            $EndMarker = "<!-- /ai-developer-playbook:$Workflow -->"
            $BlockPattern = '(?s)' + [regex]::Escape($Marker) + '.*?' + [regex]::Escape($EndMarker)
            $Block = [regex]::Match($TemplateRules, $BlockPattern)
            if (-not $Block.Success) {
                throw "Workflow entry missing from AGENTS.md template: $Workflow"
            }
            $Block.Value -replace '\r?\n', $Newline
        }
    }
    if ($Entries) {
        $Separator = $Newline + $Newline
        $Entry = $Entries -join $Separator
        $ExistingRules += "$Separator$Entry$Newline"
    }
    if ($initial -cne $ExistingRules) { Save-BookText $ProjectAgents $ExistingRules $Encoding -Expected $initial -Backup }
}

Write-Host "Playbook workflows and project setup guidance registered in $ProjectAgents"
Write-Host 'Project setup: record approved template paths, folder layout, and content scope in the project AGENTS.md.'
Write-Host "Project setup rules: $ProgressGuide"
Write-Host 'Support-only work: Include only support-related content.'

} finally { Exit-BookLock $operationLock }
