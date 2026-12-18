param (
    [Parameter(Mandatory = $true)]
    [string]$ProjectPath
)

$ErrorActionPreference = 'Stop'
$PlaybookPath = Split-Path -Parent $PSScriptRoot
$ProjectRoot = (Resolve-Path -LiteralPath $ProjectPath).ProviderPath
$ExpectedPlaybookPath = Join-Path $ProjectRoot '.agents/AI-Developer-Playbook'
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
    Copy-Item -LiteralPath $Template -Destination $ProjectAgents
} else {
    $Reader = [System.IO.StreamReader]::new($ProjectAgents, $true)
    try {
        $ExistingRules = $Reader.ReadToEnd()
        $Encoding = $Reader.CurrentEncoding
    } finally {
        $Reader.Dispose()
    }
    $TemplateRules = Get-Content -LiteralPath $Template -Raw -Encoding UTF8
    $Newline = [Environment]::NewLine
    if ($ExistingRules.Contains("`r`n")) {
        $Newline = "`r`n"
    } elseif ($ExistingRules.Contains("`n")) {
        $Newline = "`n"
    }

    $Workflows = @('update-playbook', 'security-workflow', 'code-comments', 'document-maintenance', 'project-progress', 'project-setup', 'main-specs') + $ReportWorkflows
    # Upgrade only the unmodified v0.81 block, preserving custom instructions.
    $Pattern = '(?s)<!-- ai-developer-playbook:update-playbook -->.*?<!-- /ai-developer-playbook:update-playbook -->'
    $Blocks = [regex]::Matches($ExistingRules, $Pattern)
    if ($Blocks.Count -eq 1) {
        $Old = $Blocks[0].Value
        $New = [regex]::Match($TemplateRules, $Pattern).Value
        $Normalized = $Old.Replace("`r", '')
        if ($Normalized -cne $New.Replace("`r", '')) {
            $Legacy = Join-Path $PlaybookPath 'tools/legacy/update-v0.81.md'
            if ($New -and (Test-Path -LiteralPath $Legacy) -and
                $Normalized -ceq [IO.File]::ReadAllText($Legacy).Replace("`r", '').Trim()) {
                $ExistingRules = $ExistingRules.Replace($Old, ($New -replace '\r?\n', $Newline))
                [IO.File]::WriteAllText($ProjectAgents, $ExistingRules, $Encoding)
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
        [System.IO.File]::AppendAllText($ProjectAgents, "$Separator$Entry$Newline", $Encoding)
    }
}

Write-Host "Playbook workflows and project setup guidance registered in $ProjectAgents"
Write-Host 'Project setup: record approved template paths, folder layout, and content scope in the project AGENTS.md.'
Write-Host "Project setup rules: $ProgressGuide"
Write-Host 'Support-only work: Include only support-related content.'
