param([string[]]$ProjectRoot)
$ErrorActionPreference = 'Stop'
$repo = Split-Path $PSScriptRoot -Parent
$config = Join-Path (Split-Path $repo -Parent) 'project-roots.json'
if (!$ProjectRoot -and (Test-Path -LiteralPath $config)) {
    $ProjectRoot = @([IO.File]::ReadAllText($config) | ConvertFrom-Json)
}
if (!$ProjectRoot) { $ProjectRoot = @((Get-Location).ProviderPath) }
function Compare-Rule($local,$central) {
    if (!(Test-Path -LiteralPath $local -PathType Leaf)) { return 'Missing' }
    if (!(Test-Path -LiteralPath $central -PathType Leaf)) { return 'Custom' }
    if ([IO.File]::ReadAllText($local).Replace("`r",'') -ceq [IO.File]::ReadAllText($central).Replace("`r",'')) { return 'Match' }
    return 'Different'
}
function Find-Project($dir) {
    if (!$dir.Parent -or ($dir.Attributes -band [IO.FileAttributes]::ReparsePoint) -or $dir.FullName -eq $repo) {
        Write-Warning "Skipped $dir"
        return
    }
    $entry = Join-Path $dir.FullName 'AGENTS.md'
    $snap = Join-Path $dir.FullName '.ai-rules'
    $book = Join-Path $dir.FullName '.agents/AI-Developer-Playbook'
    if ((Test-Path -LiteralPath $entry) -or (Test-Path -LiteralPath $snap) -or (Test-Path -LiteralPath $book) -or (Test-Path -LiteralPath (Join-Path $dir.FullName '.git'))) {
        $rules = if (Test-Path -LiteralPath $entry) { [IO.File]::ReadAllText($entry) } else { '' }
        $changes = @(if (Test-Path -LiteralPath $snap) {
            foreach ($item in Get-ChildItem -LiteralPath $snap -File -Filter '*.md' -Force) {
                $status = Compare-Rule $item.FullName (Join-Path $repo "agents/$($item.Name)")
                if ($status -ne 'Match') { "$($item.Name)=$status" }
            }
        })
        $central = Join-Path $repo 'agents/weekly-report.md'
        [pscustomobject]@{
            Project = $dir.FullName
            CentralEntry = [bool]($rules -match 'agents/update-playbook\.md')
            SnapshotWeekly = Compare-Rule (Join-Path $snap 'weekly-report.md') $central
            ProjectWeekly = Compare-Rule (Join-Path $book 'agents/weekly-report.md') $central
            SnapshotDifferences = $changes -join ', '
            EffectiveSource = 'Review AGENTS.md and overrides'
        }
    }
    foreach ($child in Get-ChildItem -LiteralPath $dir.FullName -Directory -Force) {
        if ($child.Name -notin @('.git','.agents','.ai-rules','.ai-output','node_modules','.venv')) { Find-Project $child }
    }
}
foreach ($path in $ProjectRoot) {
    Write-Information "Scope: $path" -InformationAction Continue
    try { Find-Project (Get-Item -LiteralPath $path -Force) }
    catch { Write-Warning "Incomplete scan of $path : $_" }
}
