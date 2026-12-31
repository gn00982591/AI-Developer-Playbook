[CmdletBinding()]
param([string[]]$ProjectRoot,[string[]]$ScopeConflict,[switch]$Summary,[switch]$SharedActive,[string]$Preset,[string[]]$AllowedModule,[ValidateSet('Unknown','Current','Outdated','Candidate')][string]$VersionStatus='Unknown')
. "$PSScriptRoot/playbook-io.ps1"
$ErrorActionPreference = 'Stop'
. "$PSScriptRoot/progress-audit.ps1"
$repo = Split-Path $PSScriptRoot -Parent
$config = Join-Path (Split-Path $repo -Parent) 'project-roots.json'
if (!$ProjectRoot -and (Test-Path -LiteralPath $config)) {
    $ProjectRoot = @(foreach ($rootPath in (ConvertFrom-Json -InputObject ([IO.File]::ReadAllText($config)))) { [string]$rootPath })
}
$limited = !$ProjectRoot
if ($limited) { $ProjectRoot = @((Get-Location).ProviderPath); Write-Warning 'Workspace only. Configure project roots for complete coverage.' }
function Test-LocalItem($node) {
    # Offline, RecallOnOpen and RecallOnDataAccess must not trigger hydration.
    if (!$node -or ([int]$node.Attributes -band 0x441000)) { return $false }
    if ($node.Attributes -band [IO.FileAttributes]::ReparsePoint) {
        return (($node.Attributes -band 0x80000) -ne 0 -and !$node.LinkType)
    }
    return $true
}
function Read-Text($path) {
    if ((Get-BookPathKind $path) -eq 'Blocked') { throw "Linked or unavailable ancestor: $path" }
    if (!(Test-LocalItem (Get-Item -LiteralPath $path -Force))) { throw "Unavailable or linked: $path" }
    [IO.File]::ReadAllText($path).Replace("`r",'') }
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
function Get-Dependencies($path,$rules) {
    $codex = if ($env:CODEX_HOME) { $env:CODEX_HOME } else { Join-Path $HOME '.codex' }
    foreach ($mapping in [regex]::Matches($rules,'(?m)^\s*- `(agents/[^\r\n`]+)`\s*→\s*`([^\r\n`]+)`')) {
        $name = $mapping.Groups[1].Value
        $ref = $mapping.Groups[2].Value
        $status = 'Review'
        if ($ref -match '^\.\.?[\\/]' -and $ref -notmatch '[:*?]') {
            try {
                $resolved = [IO.Path]::GetFullPath((Join-Path $path $ref))
                $inside = $resolved.StartsWith($path.TrimEnd('\')+'\',[StringComparison]::OrdinalIgnoreCase)
                if ((!$inside -and $resolved -notin $AllowedModule) -or (Get-BookPathKind $resolved) -eq 'Blocked') { throw 'External dependency needs an explicit path' }
                $file = Get-Item -LiteralPath $resolved -Force
                if (!$file.PSIsContainer -and $file.Length -and (Test-LocalItem $file)) { $status = 'Present' }
            } catch { $status = 'MissingOrDenied' }
        }
        [pscustomobject]@{Name=$name; Type='Module'; Status=$status}
    }
    $names = [regex]::Matches($rules,'artifact-template-[a-z0-9-]+') | ForEach-Object { $_.Value } | Sort-Object -Unique
    foreach ($name in $names) {
        $dir = Join-Path $codex "skills/$name"
        $status = 'Review'
        try {
            $info = (Read-Text "$dir/artifact-template.json") | ConvertFrom-Json
            $reference = [IO.Path]::GetFullPath((Join-Path $dir $info.reference))
            if (!$reference.StartsWith($dir + [IO.Path]::DirectorySeparatorChar,[StringComparison]::OrdinalIgnoreCase)) { throw 'External reference' }
            foreach ($item in "$dir/SKILL.md",$reference) {
                if ((Get-BookPathKind $item) -eq 'Blocked') { throw 'Linked skill ancestor' }
                $file = Get-Item -LiteralPath $item -Force
                if ($file.PSIsContainer -or !$file.Length -or !(Test-LocalItem $file)) { throw 'Unavailable skill asset' }
            }
            $status = 'Present'
        } catch { $status = 'MissingOrReview' }
        [pscustomobject]@{Name=$name; Type='Skill'; Status=$status}
    }
}
function Get-Report($path,[bool]$EntryOnly,$ParentEntry) {
    $entry = Join-Path $path 'AGENTS.md'
    $snap = Join-Path $path '.ai-rules'
    $book = Join-Path $path '.agents/AI-Developer-Playbook'
    $hasSnapshot = Test-Path -LiteralPath $snap
    $hasBook = !$EntryOnly -and (Get-BookPathKind (Join-Path $path '.agents')) -eq 'Local' -and (Test-Path -LiteralPath $book)
    if ($hasSnapshot -and !$EntryOnly -and (Get-BookPathKind $snap) -ne 'Local') { throw 'Snapshot directory outside local scope' }
    $hasEntry = Test-Path -LiteralPath $entry
    if (!$hasEntry -and !$hasSnapshot -and !$hasBook -and !(Test-Path -LiteralPath (Join-Path $path '.git'))) { return }
    if ($hasEntry -and $EntryOnly) {
        if ((Get-BookPathKind $entry) -eq 'Blocked') { throw 'Blocked synced entry' }
        $entryNode = Get-Item -LiteralPath $entry -Force
        if (([int]$entryNode.Attributes -band 0x100000) -or
            (([int]$entryNode.Attributes -band 0x400) -and !(Test-BookCloudTag $entry))) { throw 'Unavailable synced entry' }
    }
    $rules = if ($hasEntry) { Read-Text $entry } else { '' }
    # Only an unambiguous declaration at the start of the local entry changes scope.
    if ($rules -match '\A\s*<!-- playbook-status: (moved|closed) -->[ \t]*(?:\n|\z)' -and
        [regex]::Matches($rules,'(?i)<!--\s*playbook-status:').Count -eq 1) {
        $reason = if ($Matches[1] -eq 'moved') { 'Moved' } else { 'Closed' }
        $omitted.Add([pscustomobject]@{Path=$path; Reason=$reason})
        return
    }
    $changes = @(if ($hasSnapshot -and !$EntryOnly) {
        $names = @(Get-ChildItem -LiteralPath $snap -File -Filter '*.md' -Force | ForEach-Object { $_.Name }) + $expectedAgents
        foreach ($name in $names | Sort-Object -Unique) {
            $status = Compare-Rule (Join-Path $snap $name) (Join-Path $repo "agents/$name") -Rendered
            if ($status -ne 'Match') { "$name=$status" }
        }
        Compare-Tree (Join-Path $snap 'security') (Join-Path $repo 'docs/security') 'security/'
    })
    $sw = if ($EntryOnly -and $hasSnapshot) { 'Uninspected' } elseif ($hasSnapshot) { Compare-Rule (Join-Path $snap 'weekly-report.md') $central -Rendered } else { 'Missing' }
    $pw = if ($EntryOnly) { 'Uninspected' } elseif ($hasBook) { Compare-Rule (Join-Path $book 'agents/weekly-report.md') $central } else { 'Missing' }
    $source = 'Unknown'
    $state = 'Review'
    $mode = 'Unknown'
    # A tracker declaration adds metadata, not a replacement rule source.
    $routing = [regex]::Replace($rules,'(?im)^ *<!-- *playbook-progress: *[^<>\r\n]+? *--> *$','').Trim()
    $standard = $routing -ceq $template.Trim()
    $shared = $routing -ceq '<!-- playbook-project:shared:v2 -->' + "`n" + '使用全域共用 Playbook 的 templates/AGENTS.md，忽略本機獨立副本，保留 .ai-rules/ 優先順序。'
    $english = $routing -match '(?i)\A(?:<!-- playbook-project:shared:v[12] -->\s*)?Use (?:the )?(?:global )?shared Playbook(?:''s)? templates/AGENTS\.md(?:, ignore (?:the )?local standalone copy, and preserve \.ai-rules/ precedence)?\.?\z'
    $shared = $shared -or $english
    $origin = if ($hasEntry) { 'Local' } elseif ($ParentEntry) { 'Inherited' } elseif ($SharedActive) { 'Global' } else { 'Missing' }
    $blockedParent = !$hasEntry -and $ParentEntry -and !$ParentEntry.CanInherit
    $bridge = [regex]::Match($rules,'(?s)\A\s*<!-- shared-playbook:(v[12]) -->.*?<!-- /shared-playbook:\1 -->')
    $ambiguousBridge = [regex]::Matches($rules,'(?i)<!--\s*/?shared-playbook:').Count -ne $(if ($bridge.Success) { 2 } else { 0 })
    $body = $rules.Substring($bridge.Length)
    $workspace = if ($body -match '(?m)^# .*專案管理') { 'Management' } elseif ($body -match '(?m)^# .*程式開發') { 'Development' } else { 'Unspecified' }
    $deps = @(Get-Dependencies $path $rules)
    $dependencyReview = @($deps | Where-Object { $_.Status -ne 'Present' }).Count
    $customWeekly = $body -match '(?m)^#{1,6}\s+.*(?:英文支援週報格式|自訂週報|週報專屬格式)'
    $pin = $body -match '(?im)^\s*(?:[-*#]+\s*)?(?:AI-Developer-)?Playbook\s*(?:鎖版|固定版本|pinned|@v\d|版本鎖定)' 
    if ($blockedParent) { $mode = 'ParentReview' }
    elseif ($pin) { $mode = 'Pinned' }
    elseif ($ambiguousBridge) { $mode = 'AmbiguousBridge' }
    elseif ($bridge.Success) {
        $mode = 'Shared+Custom'
        if ($SharedActive) {
            $source = if ($sw -ne 'Missing') { 'Snapshot' } else { 'Shared' }
            $state = if ($sw -ne 'Missing') { $sw } else { if (Test-Path -LiteralPath $central -PathType Leaf) { 'Baseline' } else { 'Missing' } }
        }
    }
    elseif ($standard -or (($shared -or !$hasEntry) -and $SharedActive)) {
        $mode = if ($standard) { 'Project' } else { 'Shared' }
        if ($hasSnapshot) { $mode = if ($hasBook) { 'Hybrid' } else { 'Snapshot' } }
        if ($sw -ne 'Missing') { $source = 'Snapshot'; $status = $sw }
        elseif ($standard) { $source = 'Project'; $status = $pw }
        else { $source = 'Shared'; $status = if (Test-Path -LiteralPath $central -PathType Leaf) { 'Baseline' } else { 'Missing' } }
        if ($status -in @('Match','Baseline')) { $state = $status }
        elseif ($status -eq 'Different') { $state = 'Different' }
    } elseif ($hasEntry -and !$shared) { $mode = 'Custom' }
    $general = $state
    $generalSource = $source
    if ($customWeekly -and !$pin) { $state = 'CustomRetained'; $source = 'ProjectOverride' }
    $trackers = @(Get-DeclaredTrackers $path $body $EntryOnly)
    $trackerReview = @($trackers | Where-Object { $_.Status -notin 'Match','ApprovedCustom' }).Count
    $review = $trackerReview -or $VersionStatus -ne 'Current' -or $dependencyReview -or $general -in @('Uninspected','Review','Missing','Custom') -or $state -in @('Review','Missing','Custom') -or ($bridge.Success -and !$SharedActive)
    $findings = @(foreach ($tracker in $trackers) {
        if ($tracker.DifferentSheets -gt 0) { 'RuleMismatch' }
        if ($tracker.Status -eq 'Different' -or $tracker.Reason -in 'InvalidDeclaration','InvalidProfile','MissingConfiguredSheet') { 'RuleMismatch' }
        elseif ($tracker.Reason -in 'Missing','Locked','AccessDenied','UnsafePath','UnknownCloudTag','NotPinned') { 'FileUnavailable' }
        elseif ($tracker.Reason -eq 'SyncedEntryOnly') { 'ScopeLimited' }
        elseif ($tracker.Status -eq 'Review') { 'ToolUnresolved' }
    }
    if ($changes.Count -or $general -in 'Different','Missing' -or $origin -eq 'Missing') { 'RuleMismatch' }
    if ($dependencyReview) { 'DependencyReview' }
    if ($VersionStatus -ne 'Current') { 'VersionUnverified' }
    if ($general -eq 'Uninspected') { 'ScopeLimited' }
    if ($pin) { 'Pinned' }
    elseif ($ambiguousBridge -or $origin -eq 'Missing' -or (($shared -or $bridge.Success) -and !$SharedActive)) { 'RuleMismatch' }
    elseif ($blockedParent) { 'ParentReview' }
    elseif ($general -eq 'Review') { 'ToolUnresolved' })
    [pscustomobject]@{
        EntryOrigin=$origin
        EntryPath=if ($hasEntry) { $entry } elseif ($ParentEntry) { $ParentEntry.Path } else { $null }
        EntryFormat=if ($english) { 'LegacyEnglish' } elseif ($shared) { 'Shared' } elseif ($bridge.Success) { 'Bridge' } else { $mode }
        CanInherit=[bool]($shared -and !$hasSnapshot -and !$pin -and !$ambiguousBridge)
        Findings=@($findings | Sort-Object -Unique)
        ProgressWorkbooks=$trackers
        ProgressStatus=if (!$trackers.Count) { 'NotDeclared' } elseif ($trackerReview) { 'Review' } elseif ('ApprovedCustom' -in $trackers.Status) { 'ApprovedCustom' } else { 'Match' }
        ScanMode=if ($EntryOnly -and @($trackers | Where-Object { $_.Reason -notin 'SyncedEntryOnly','InvalidProfile' }).Count) { 'SyncedDeclaredFile' } elseif ($EntryOnly) { 'SyncedEntryOnly' } else { 'LocalProject' }
        VersionStatus=$VersionStatus; GeneralSource=$generalSource; FileComparison=$general
        EffectiveStatus=if ($review) { 'Review' } elseif ($general -eq 'Different') { 'Different' } else { 'Expected' }
        CustomReport=if ($customWeekly) { 'CustomRetained' } else { 'NotDeclared' }
        TemplateReport=if (!$deps.Count) { 'NotDeclared' } elseif ($dependencyReview) { 'Review' } else { 'DependenciesPresent' }
        Workspace=$workspace; Bridge=$bridge.Groups[1].Value; Dependencies=$deps; NeedsReview=[bool]$review
        HistoricalReference=[bool]($body -match '/blob/[a-f0-9]{7,40}/|(?:核對|採用).*?v\d+\.\d+')
        LegacyPath=[bool](!$hasBook -and $body -match '\.agents[/\\]AI-Developer-Playbook')
        WeeklyOverride=$customWeekly
        Project=$path; Mode=$mode; CentralEntry=[bool](!$ambiguousBridge -and !$pin -and ($shared -or ($origin -eq 'Inherited' -and !$blockedParent) -or $bridge.Success -or $rules -match 'playbook-update:v2'))
        SnapshotWeekly=$sw; ProjectWeekly=$pw; EffectiveSource=$source; Weekly=$state
        SnapshotDifferences=$changes -join ', '; PresetChecked=$Preset
    }
}
# Omit the Playbook itself by its layout, not by generic names such as
# "templates", "tools" or "project". Include old clones without a root AGENTS.md.
function Test-BookCopy([string]$Path) {
    if (!(Test-Path -LiteralPath (Join-Path $Path 'templates') -PathType Container)) { return $false }
    foreach ($file in 'templates/AGENTS.md','agents/core.md','tools/apply-preset.ps1') {
        $marker = Join-Path $Path $file
        if ((Get-BookPathKind $marker) -ne 'Local' -or !(Test-Path -LiteralPath $marker -PathType Leaf)) { return $false }
    }
    return $true
}
function Test-KnownSkillAlias($Child) {
    if ($Child.Name -ne 'skills' -or $Child.Parent.Name -ne '.claude' -or $Child.LinkType -ne 'Junction') { return $false }
    $project = $Child.Parent.Parent.FullName
    $expected = [IO.Path]::GetFullPath((Join-Path $project '.agents/skills'))
    $target = @($Child.Target)
    return $target.Count -eq 1 -and $target[0] -and
        [IO.Path]::GetFullPath($target[0]).TrimEnd('\') -eq $expected -and
        (Get-BookPathKind $expected) -eq 'Local' -and (Test-Path -LiteralPath $expected -PathType Container)
}
$omitted = [Collections.Generic.List[object]]::new()
$scanFailures = [Collections.Generic.List[object]]::new()
function Add-ScanFailure($path,$failure) {
    $issues.Add("$path : $failure")
    $type = if ($failure.CategoryInfo.Category -in 'ObjectNotFound','PermissionDenied' -or
        $failure.Exception.GetBaseException() -is [IO.IOException] -or
        $failure.Exception.Message -match 'Blocked|Unavailable|Linked|Skipped drive|outside local scope') { 'FileUnavailable' } else { 'ToolUnresolved' }
    $scanFailures.Add([pscustomobject]@{Path=$path; Category=$type; Reason=$failure.Exception.Message})
}
function Find-Project($path,[switch]$Explicit,$ParentEntry) {
    try {
        if ($path -match '(^|[\\/])\.ai-output([\\/]|$)') {
            $omitted.Add([pscustomobject]@{Path=$path; Reason='Output'})
            return
        }
        $kind = Get-BookPathKind $path
        if ($kind -eq 'Blocked') { throw 'Blocked ancestor' }
        $dir = Get-Item -LiteralPath $path -Force
        if ($seen[$dir.FullName]) { return }
        $linked = $kind -eq 'Synced'
        if (!$dir.PSIsContainer -or !$dir.Parent -or !(Test-LocalItem $dir) -or ($linked -and !$Explicit)) { throw 'Skipped drive, link or non-directory' }
        $seen[$dir.FullName] = $true
        if (!$linked -and ($dir.FullName -eq $repo -or (Test-BookCopy $dir.FullName) -or
            ($dir.Name -eq 'templates' -and (Test-BookCopy $dir.Parent.FullName)))) {
            $omitted.Add([pscustomobject]@{Path=$dir.FullName; Reason='PlaybookCopy'})
            return
        }
        try {
            $report = Get-Report $dir.FullName $linked $ParentEntry
            if ($report) {
                $report
                if ($report.EntryOrigin -eq 'Local') {
                    $ParentEntry = @{Path=$report.EntryPath; CanInherit=$report.CanInherit}
                }
            } elseif ($omitted.Count -and $omitted[$omitted.Count-1].Path -eq $dir.FullName) { return }
        } catch {
            Add-ScanFailure $path $_
            $ParentEntry = @{Path=(Join-Path $path 'AGENTS.md'); CanInherit=$false}
        }
        if ($linked) { return }
        foreach ($child in Get-ChildItem -LiteralPath $dir.FullName -Directory -Force) {
            if ($child.Name -in '.ai-output','backup','backups','output','outputs','備份','輸出' -and $child.FullName -notin $roots) {
                $reason = if ($child.Name -in 'backup','backups','備份') { 'Backup' } else { 'Output' }
                $omitted.Add([pscustomobject]@{Path=$child.FullName; Reason=$reason})
                continue
            }
            if (Test-KnownSkillAlias $child) {
                $omitted.Add([pscustomobject]@{Path=$child.FullName; Reason='InternalSkillJunction'})
                continue
            }
            if ($child.Name -notin @('.git','.agents','.ai-rules','.ai-rules.sync','node_modules','.venv')) { Find-Project $child.FullName -Explicit:($child.FullName -in $roots) -ParentEntry $ParentEntry }
        }
    } catch { Add-ScanFailure $path $_ }
}
# Visit containing roots first so overlapping roots retain their nearest entry.
$roots = @(foreach ($configured in $ProjectRoot) {
    try {
        if ([string]::IsNullOrWhiteSpace($configured)) { throw 'Empty scan root' }
        $fullRoot = $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($configured)
        if (![IO.Path]::IsPathRooted($fullRoot)) { throw 'Invalid scan root' }
        if ($fullRoot -eq [IO.Path]::GetPathRoot($fullRoot)) { $fullRoot } else { $fullRoot.TrimEnd('\') } } catch { Add-ScanFailure $configured $_ }
})
$nested = @{}
foreach ($candidate in $roots) {
    $parent = [IO.Path]::GetDirectoryName($candidate)
    while ($parent) {
        if ($parent -in $roots) { $nested[$candidate] = $true; break }
        $parent = [IO.Path]::GetDirectoryName($parent)
    }
}
$reports = @(
    foreach ($path in $roots) { if (!$nested[$path]) { Find-Project $path -Explicit:(!$limited) } }
    foreach ($path in $roots | Sort-Object Length) { if ($nested[$path] -and !$seen[$path]) { Find-Project $path -Explicit:(!$limited) } }
)
$reports
foreach ($issue in $issues) { Write-Warning $issue }
if ($Summary) {
    $review = @($reports | Where-Object { $_.NeedsReview }).Count
    $expected = @($reports | Where-Object { $_.EffectiveStatus -eq 'Expected' }).Count
    $different = @($reports | Where-Object { $_.EffectiveStatus -eq 'Different' }).Count
    $differences = @($reports | Where-Object { $_.SnapshotDifferences -or $_.FileComparison -eq 'Different' -or $_.ProjectWeekly -eq 'Different' }).Count
    $baseline = Get-TrackerAudit $repo 'templates/project-progress.xlsx'
    $progress = @($reports | ForEach-Object { $_.ProgressWorkbooks } | Where-Object { $_ })
    $incomplete = $ScopeConflict.Count -or $limited -or $issues.Count -or !$reports.Count
    [pscustomobject]@{
        VersionStatus=$VersionStatus
        ScanFailures=$scanFailures.ToArray()
        FindingCounts=@(@(
            foreach ($item in $reports) { $item.Findings }
            foreach ($failure in $scanFailures) { $failure.Category }
            if ($ScopeConflict.Count -or $limited) { 'ScopeLimited' }
            if ($baseline.Status -eq 'Different') { 'RuleMismatch' }
            elseif ($baseline.Status -ne 'Match') {
                if ($baseline.Reason -in 'Missing','Locked','AccessDenied','UnsafePath','UnknownCloudTag','NotPinned') { 'FileUnavailable' }
                else { 'ToolUnresolved' }
            }
        ) | Group-Object | Select-Object Name,Count)
        ScanCoverage=if ($incomplete) { 'Partial' } else { 'Complete' }
        DeploymentStatus=if ($baseline.Status -ne 'Match' -or $incomplete -or $review -or $VersionStatus -ne 'Current') { 'Review' } elseif ($differences) { 'Different' } else { 'Expected' }
        ProgressTemplate=$baseline
        ProgressApproved=@($progress | Where-Object { $_.Status -eq 'ApprovedCustom' }).Count
        ProgressDifferences=@($progress | Where-Object { $_.DifferentSheets -gt 0 }).Count
        ProgressSheets=[pscustomobject]@{
            Expected=($progress | ForEach-Object { [int]$_.ExpectedSheets } | Measure-Object -Sum).Sum
            Checked=($progress | ForEach-Object { [int]$_.CheckedSheets } | Measure-Object -Sum).Sum
            Skipped=($progress | ForEach-Object { [int]$_.SkippedCount } | Measure-Object -Sum).Sum
            Pending=($progress | ForEach-Object { [int]$_.PendingSheets } | Measure-Object -Sum).Sum
        }
        ProgressUnverified=@($progress | Where-Object { $_.Status -eq 'Review' }).Count
        Expected=$expected; Different=$different; Confirmed=0
        CustomRetained=@($reports | Where-Object { $_.CustomReport -eq 'CustomRetained' }).Count
        Ignored=$omitted.Count; IgnoredItems=$omitted.ToArray()
        Scope=$ProjectRoot; ScopeConflict=$ScopeConflict; Projects=$reports.Count; Errors=$issues.ToArray(); Skipped=$issues.Count
        Reviewed=$reports.Count-$review; Pending=$review
        Differences=$differences
        Coverage=if ($baseline.Status -ne 'Match' -or $incomplete -or $review) { 'Partial' } else { 'Scanned' }
    }
}
