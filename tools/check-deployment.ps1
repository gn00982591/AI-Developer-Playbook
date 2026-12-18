[CmdletBinding()]
param([string[]]$ProjectRoot,[switch]$Summary,[switch]$SharedActive,[string]$Preset)
$ErrorActionPreference = 'Stop'
$repo = Split-Path $PSScriptRoot -Parent
$config = Join-Path (Split-Path $repo -Parent) 'project-roots.json'
if (!$ProjectRoot -and (Test-Path -LiteralPath $config)) {
    $ProjectRoot = @(foreach ($rootPath in (ConvertFrom-Json -InputObject ([IO.File]::ReadAllText($config)))) { [string]$rootPath })
}
$limited = !$ProjectRoot
if ($limited) { $ProjectRoot = @((Get-Location).ProviderPath); Write-Warning 'Workspace only. Configure project roots for complete coverage.' }
function Read-Text($path) { [IO.File]::ReadAllText($path).Replace("`r",'') }
function Compare-Rule($local,$central,[switch]$Rendered) {
    if (!(Test-Path -LiteralPath $local -PathType Leaf)) { return 'Missing' }
    if (!(Test-Path -LiteralPath $central -PathType Leaf)) { return 'Custom' }
    $expected = Read-Text $central
    if ($Rendered) { $expected = $expected.Replace('](../docs/security/', '](security/') }
    if ((Read-Text $local) -ceq $expected) { return 'Match' }
    return 'Different'
}
$expectedAgents = @()
if ($Preset) {
    if ($Preset -notmatch '^[a-z0-9_-]+$') { throw 'Invalid preset name' }
    $presetRules = Read-Text (Join-Path $repo "presets/$Preset.md")
    $expectedAgents = @([regex]::Matches($presetRules,'`agents/([^`/]+\.md)`') | ForEach-Object { $_.Groups[1].Value })
}
$template = Read-Text (Join-Path $repo 'templates/AGENTS.md')
$central = Join-Path $repo 'agents/weekly-report.md'
$issues = [Collections.Generic.List[string]]::new()
$seen = @{}
function Compare-Tree($local,$source,$prefix) {
    $names = @()
    foreach ($folder in @($local,$source)) {
        if (Test-Path -LiteralPath $folder) {
            $node = Get-Item -LiteralPath $folder -Force
            if ($node.Attributes -band [IO.FileAttributes]::ReparsePoint) { throw "Linked directory: $folder" }
            $names += @(Get-ChildItem -LiteralPath $folder -Force | ForEach-Object { $_.Name })
        }
    }
    foreach ($name in $names | Sort-Object -Unique) {
        $a = Join-Path $local $name
        $b = Join-Path $source $name
        if ((Test-Path -LiteralPath $a -PathType Container) -or (Test-Path -LiteralPath $b -PathType Container)) {
            Compare-Tree $a $b "$prefix$name/"
        } else {
            $status = Compare-Rule $a $b
            if ($status -ne 'Match') { "$prefix$name=$status" }
        }
    }
}
function Get-Report($path) {
    $entry = Join-Path $path 'AGENTS.md'
    $snap = Join-Path $path '.ai-rules'
    $book = Join-Path $path '.agents/AI-Developer-Playbook'
    $hasSnapshot = Test-Path -LiteralPath $snap
    $hasBook = Test-Path -LiteralPath $book
    $hasEntry = Test-Path -LiteralPath $entry
    if (!$hasEntry -and !$hasSnapshot -and !$hasBook -and !(Test-Path -LiteralPath (Join-Path $path '.git'))) { return }
    $rules = if ($hasEntry) { Read-Text $entry } else { '' }
    $changes = @(if ($hasSnapshot) {
        $names = @(Get-ChildItem -LiteralPath $snap -File -Filter '*.md' -Force | ForEach-Object { $_.Name }) + $expectedAgents
        foreach ($name in $names | Sort-Object -Unique) {
            $status = Compare-Rule (Join-Path $snap $name) (Join-Path $repo "agents/$name") -Rendered
            if ($status -ne 'Match') { "$name=$status" }
        }
        Compare-Tree (Join-Path $snap 'security') (Join-Path $repo 'docs/security') 'security/'
    })
    $sw = Compare-Rule (Join-Path $snap 'weekly-report.md') $central -Rendered
    $pw = Compare-Rule (Join-Path $book 'agents/weekly-report.md') $central
    $source = 'Unknown'
    $state = 'Review'
    $mode = 'Unknown'
    $standard = $rules.Trim() -ceq $template.Trim()
    $shared = $rules.Trim() -ceq '<!-- playbook-project:shared:v2 -->' + "`n" + '使用全域共用 Playbook 的 templates/AGENTS.md，忽略本機獨立副本，保留 .ai-rules/ 優先順序。'
    if ($rules -match '(?i)playbook[^\r\n]*(鎖版|固定版本|pinned|@v\d)') { $mode = 'Pinned' }
    elseif ($standard -or (($shared -or !$hasEntry) -and $SharedActive)) {
        $mode = if ($standard) { 'Project' } else { 'Shared' }
        if ($hasSnapshot) { $mode = if ($hasBook) { 'Hybrid' } else { 'Snapshot' } }
        if ($sw -ne 'Missing') { $source = 'Snapshot'; $status = $sw }
        elseif ($standard) { $source = 'Project'; $status = $pw }
        else { $source = 'Shared'; $status = Compare-Rule $central $central }
        if ($status -eq 'Match') { $state = 'Match' }
        elseif ($status -eq 'Different') { $state = 'Different' }
    } elseif ($hasEntry -and !$shared) { $mode = 'Custom' }
    [pscustomobject]@{
        Project=$path; Mode=$mode; CentralEntry=[bool]($rules -match 'playbook-project:shared:v2|playbook-update:v2')
        SnapshotWeekly=$sw; ProjectWeekly=$pw; EffectiveSource=$source; Weekly=$state
        SnapshotDifferences=$changes -join ', '; PresetChecked=$Preset
    }
}
function Find-Project($path) {
    try {
        $dir = Get-Item -LiteralPath $path -Force
        if (!$dir.PSIsContainer -or !$dir.Parent -or ($dir.Attributes -band [IO.FileAttributes]::ReparsePoint)) { throw 'Skipped drive, link or non-directory' }
        if ($seen[$dir.FullName] -or $dir.FullName -eq $repo) { return }
        $seen[$dir.FullName] = $true
        try { Get-Report $dir.FullName } catch { $issues.Add("$path : $_") }
        foreach ($child in Get-ChildItem -LiteralPath $dir.FullName -Directory -Force) {
            if ($child.Name -notin @('.git','.agents','.ai-rules','.ai-rules.sync','.ai-output','node_modules','.venv')) { Find-Project $child.FullName }
        }
    } catch { $issues.Add("$path : $_") }
}
$reports = @(foreach ($path in $ProjectRoot) { Find-Project $path })
$reports
foreach ($issue in $issues) { Write-Warning $issue }
if ($Summary) {
    $review = @($reports | Where-Object { $_.Weekly -eq 'Review' }).Count
    [pscustomobject]@{
        Scope=$ProjectRoot; Projects=$reports.Count; Errors=$issues.ToArray(); Skipped=$issues.Count
        Reviewed=$reports.Count-$review; Pending=$review
        Differences=@($reports | Where-Object { $_.SnapshotDifferences -or $_.Weekly -eq 'Different' -or $_.ProjectWeekly -eq 'Different' }).Count
        Coverage=if ($limited -or $issues.Count -or $review -or !$reports.Count) { 'Partial' } else { 'Scanned' }
    }
}
