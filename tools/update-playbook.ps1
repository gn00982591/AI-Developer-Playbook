[CmdletBinding()]
param([switch]$DryRun,[switch]$Install,[switch]$Check,[switch]$Configure,[switch]$ReplaceRoots, [string[]]$ProjectRoot,[string[]]$AllowedModule)
$ErrorActionPreference = 'Stop'
. "$PSScriptRoot/playbook-io.ps1"
$operationLock = $null
if (!$Check -and !$DryRun) { $operationLock = Enter-BookLock }
try {
$base = Join-Path ([Environment]::GetFolderPath('LocalApplicationData')) 'AI-Developer-Playbook'
$repo = Join-Path $base 'repository'
$origin = 'https://github.com/gn00982591/AI-Developer-Playbook.git'
$roots = Join-Path $base 'project-roots.json'
if ($ReplaceRoots -and !$Configure) { throw 'ReplaceRoots requires Configure' }
if ((Get-BookPathKind $base) -ne 'Local') { throw 'Shared state must be local' }
$stateFile = Join-Path $base 'update-state.json'
function Get-ScopeHash {
    if (!(Test-Path -LiteralPath $roots)) { return 'Absent' }
    return (Get-FileHash -LiteralPath $roots -Algorithm SHA256).Hash
}
$BookBackupPaths = [Collections.Generic.List[string]]::new()
$pending = $null
if (Test-Path -LiteralPath $stateFile) {
    $pending = ConvertFrom-Json -InputObject ([IO.File]::ReadAllText($stateFile))
    if ($pending.Stage -eq 'Complete') { $pending = $null }
    elseif ($Configure) { throw 'Resume the unfinished update before configuration' }
}
$paths = @(foreach ($p in $ProjectRoot) {
    $dir = Get-Item -LiteralPath $p
    if (!$dir.PSIsContainer -or !$dir.Parent) { throw "Expected a project directory: $p" }
    $dir.FullName
})
function Invoke-BookGit {
    $value = & git --no-optional-locks -C $repo @args
    if ($LASTEXITCODE) { throw "Git failed: $args" }
    $value
}

$homeDir = if ($env:CODEX_HOME) { $env:CODEX_HOME } else { Join-Path $HOME '.codex' }
$required = @('docs/security/Local_Database_Testing.md','agents/data-access.md','docs/security/SQL_Manual_Execution.md','docs/security/套件建置與部署.md','agents/core.md','docs/security/敏感資料與稽核復原.md','templates/AGENTS.md','agents/update-playbook.md','agents/weekly-report.md','agents/project-progress.md','tools/install-shared.ps1','tools/update-playbook.ps1','tools/register-shared.ps1','tools/check-deployment.ps1','tools/progress-audit.ps1','tools/legacy/global-v1.md','tools/playbook-io.ps1','tools/install-project.ps1','tools/legacy/project-v0.78.md','tools/legacy/update-v0.81.md','tools/legacy/update-v1.md')
$stage = 'Preflight'
$before = $null
$target = $null
$log = [ordered]@{Time=[DateTime]::UtcNow.ToString('o'); Result='Failed'; RepositoryStatus='Pending'; Registration=@{SharedRules='Pending'; Skills='Pending'}}
if ($Check -and ($Install -or $Configure)) { throw 'Check is read-only' }
if ($Configure -and !$paths.Count) { throw 'Specify all project roots' }
$paths = @($paths | Sort-Object -Unique)
$import = @()
if (!(Test-Path -LiteralPath $roots) -and (Test-Path -LiteralPath "$homeDir/AGENTS.md")) {
    $globalText = [IO.File]::ReadAllText("$homeDir/AGENTS.md")
    $import = @(foreach ($line in [regex]::Matches($globalText,'(?m)^本機指定的專案根目錄為[ \t]+([A-Za-z]:[\\/][^\r\n]+?)。[ \t]*\r?$')) {
        $legacyRoot = Get-Item -LiteralPath $line.Groups[1].Value -Force
        if (!$legacyRoot.PSIsContainer -or !$legacyRoot.Parent) { throw 'Invalid legacy scope' }
        $legacyRoot.FullName
    })
    if (!$Configure -and (!$Check -or !$paths.Count)) { $paths = @(($paths + $import) | Sort-Object -Unique) }
}
$originalRoots = $null
if (Test-Path -LiteralPath $roots) {
    $originalRoots = [IO.File]::ReadAllText($roots)
    if (!$ReplaceRoots) {
        $saved = @(foreach ($p in (ConvertFrom-Json -InputObject $originalRoots)) {
            if (![IO.Path]::IsPathRooted($p)) { throw 'Invalid project-roots.json' }
            [string]$p
        })
        if ($Install -or $Configure -or !$paths.Count) { $paths = @(($paths + $saved) | Sort-Object -Unique) }
    }
}
if ($pending -and !$Check) {
    if ($pending.Home -ne $homeDir -or $pending.Target -notmatch '^[0-9a-f]{40}$') { throw 'Unexpected recovery context' }
    if ($pending.Release -notmatch '^v[0-9]+(\.[0-9]+)+\z' -or $pending.Stage -notin 'Verified','Scope','Register','Audit') { throw 'Invalid recovery metadata' }
    if ((Get-ScopeHash) -ne $pending.ScopeHash) {
        $alreadySaved = $pending.Stage -eq 'Scope' -and $pending.SaveScope -and $originalRoots -ceq (ConvertTo-Json -InputObject @($pending.Roots))
        if (!$alreadySaved) { throw 'Project scope changed during interrupted update. Compare with update-state.json before retry.' }
    }
    foreach ($priorBackup in $pending.Backups) { $BookBackupPaths.Add($priorBackup) }
    $paths = @($pending.Roots)
}
function Save-Checkpoint([string]$Step) {
    $record = [ordered]@{Stage=$Step; Before=$before; Target=$target; Release=$tag; Home=$homeDir; Roots=$paths; SaveScope=$persist; ScopeHash=(Get-ScopeHash); Backups=$BookBackupPaths.ToArray(); Actual=(Invoke-BookGit rev-parse HEAD)}
    Save-BookText $stateFile (ConvertTo-Json -InputObject $record -Depth 6)
}
function Get-LegacyStatus {
    $tasks = @()
    $state = 'Unknown'
    try {
        $tasks = @(Get-ScheduledTask -ErrorAction Stop | Where-Object {
            $_.TaskName -like 'AI Developer Playbook*' -or $_.Actions.Arguments -match 'shared-playbook\.ps1'
        } | ForEach-Object { [string]$_.State })
        $state = if (!$tasks.Count) { 'Absent' } elseif (@($tasks | Where-Object { $_ -ne 'Disabled' }).Count) { 'ReviewEnabled' } else { 'Disabled' }
    } catch { $state = 'Unknown' }
    [pscustomobject]@{LegacyRunner=(Test-Path -LiteralPath "$base/shared-playbook.ps1"); LegacySchedule=$state}
}
function Save-Roots {
    if (!$paths.Count) { return }
    $payload = ConvertTo-Json -InputObject $paths
    if ($null -eq $originalRoots) { Save-BookText $roots $payload -NewOnly }
    else { Save-BookText $roots $payload -Expected $originalRoots -Backup }
    $roundtrip = @(foreach ($value in (ConvertFrom-Json -InputObject ([IO.File]::ReadAllText($roots)))) { [string]$value })
    if (Compare-Object $paths $roundtrip) { throw 'Scope verification failed' }
}
function Get-Registration {
    $plan = & (Join-Path $PSScriptRoot 'register-shared.ps1') -CodexHome $homeDir -Repository $repo -Inspect
    if ($plan.ScopeConflict.Count -and !$Check -and !$DryRun) {
        throw "Scope conflict. Reconcile AGENTS.md and project-roots.json before updating: $($plan.ScopeConflict -join ', ')"
    }
    return $plan
}
function Resolve-ReleaseCommit($release) {
    $tag = $release.tag_name
    if ($release.draft -or $release.prerelease -or $tag -notmatch '^v[0-9]+(\.[0-9]+)+$') { throw 'Invalid release' }
    $refs = @(& git ls-remote $origin "refs/tags/$tag" "refs/tags/$tag^{}")
    if ($LASTEXITCODE -or !$refs.Count) { throw 'Cannot resolve release' }
    return ($refs[-1] -split '\s+')[0]
}

$followUp = $false
$legacyStatus = Get-LegacyStatus
if ($DryRun) {
    if ($Configure -or $Check) { throw 'DryRun previews installation or update only' }
    $entry = Get-Registration
    $installed = Test-Path -LiteralPath "$repo/.git"
    $local = if ($installed) { Invoke-BookGit rev-parse HEAD } else { 'NotInstalled' }
    $dirty = $installed -and [bool](Invoke-BookGit status --porcelain --untracked-files=all)
    if (!$paths.Count -and (Test-Path -LiteralPath $roots)) {
        $paths = @(foreach ($p in (ConvertFrom-Json -InputObject ([IO.File]::ReadAllText($roots)))) { [string]$p })
    }
    [pscustomobject]@{DryRun=$true; ScopeConflict=$entry.ScopeConflict; Pending=$pending; LocalHead=$local; Dirty=$dirty; CurrentEntry=$entry.Current; MigrateGlobal=$entry.Migrating; ImportRoots=$import; Scope=$paths; Legacy=$legacyStatus; Candidate=(Split-Path $PSScriptRoot -Parent)}
    & "$PSScriptRoot/check-deployment.ps1" -ProjectRoot $paths -SharedActive -Summary -ScopeConflict $entry.ScopeConflict -VersionStatus Candidate -AllowedModule $AllowedModule
    return
}
$log.Legacy = $legacyStatus
if ($legacyStatus.LegacySchedule -eq 'ReviewEnabled') { Write-Warning 'Review legacy updater schedule. No task has been changed.' }
try {
    if ($Configure) {
        if (!(Test-Path -LiteralPath "$repo/.git")) { throw 'Install first' }
        if (!$ReplaceRoots -and $import.Count) { $paths = @(($paths + $import) | Sort-Object -Unique) }
        Save-Roots
        $log.Result = 'Configured'
        Write-Output $paths
        return
    }
    if (!$paths.Count -and (Test-Path -LiteralPath $roots)) {
        $saved = @(foreach ($rootPath in (ConvertFrom-Json -InputObject ([IO.File]::ReadAllText($roots)))) { [string]$rootPath })
        foreach ($path in $saved) { if (![IO.Path]::IsPathRooted($path)) { throw 'Invalid project-roots.json' } }
    }
    $remoteError = $null
    try {
        $api = 'https://api.github.com/repos/gn00982591/AI-Developer-Playbook/releases'
        $release = if ($pending -and !$Check) { Invoke-RestMethod "$api/tags/$($pending.Release)" } else { Invoke-RestMethod "$api/latest" }
        $tag = $release.tag_name
        $target = Resolve-ReleaseCommit $release
    } catch {
        if (!$Check) { throw }
        $remoteError = "$_"
    }
    $entryError = $null
    try { $entry = Get-Registration } catch {
        if (!$Check) { throw }
        $entryError = "$_"
    }
    if (!(Test-Path -LiteralPath $repo)) {
        if (!$Install) { throw 'Run install-shared.ps1 first' }
        $stage = 'Clone'
        [void][IO.Directory]::CreateDirectory($base)
        $staging = Join-Path $base "install-$([guid]::NewGuid())"
        $log.Staging = $staging
        git clone --branch $tag --single-branch $origin $staging
        if ($LASTEXITCODE) { throw 'Clone failed' }
        $head = git -C $staging rev-parse HEAD
        if ($LASTEXITCODE -or $head -ne $target) { throw 'Clone release mismatch' }
        foreach ($file in $required) {
            if (![IO.File]::ReadAllText((Join-Path $staging $file)).Trim()) { throw "Incomplete install: $file" }
        }
        git -C $staging switch -c playbook-release
        if ($LASTEXITCODE) { throw 'Cannot prepare release branch' }
        [IO.Directory]::Move($staging,$repo)
    }
    $top = Invoke-BookGit rev-parse --show-toplevel
    $branch = Invoke-BookGit branch --show-current
    $url = Invoke-BookGit config --get remote.origin.url
    $dirty = [bool](Invoke-BookGit status --porcelain --untracked-files=all)
    $before = Invoke-BookGit rev-parse HEAD
    $valid = [IO.Path]::GetFullPath($top) -eq $repo -and $url -in @($origin,$origin.Substring(0,$origin.Length-4)) -and $branch -in @('playbook-release','main')
    if ($Check) {
        $missing = @(foreach ($file in $required) {
            try { if (![IO.File]::ReadAllText((Join-Path $repo $file)).Trim()) { $file } } catch { $file }
        })
        [pscustomobject]@{
            Pending=$pending; ScopeConflict=$entry.ScopeConflict; Legacy=$legacyStatus; Head=$before; LocalVersion=(Invoke-BookGit describe --tags --always); Latest=$tag; ReleaseCommit=$target
            Current=($before -eq $target); RemoteError=$remoteError; Branch=$branch; Origin=$url; ValidCheckout=$valid
            Dirty=$dirty; GlobalEntry=[bool]$entry.Current; EntryError=$entryError; Missing=$missing
        }
        $versionState = if (!$target -or $dirty -or !$valid -or $missing.Count) { 'Unknown' } elseif ($before -eq $target) { 'Current' } else { 'Outdated' }
        & (Join-Path $PSScriptRoot 'check-deployment.ps1') -VersionStatus $versionState -AllowedModule $AllowedModule -ProjectRoot $paths -Summary -ScopeConflict $entry.ScopeConflict -SharedActive:($entry.Current -and !$entryError -and !$missing.Count -and $valid)
        return
    }
    if (!$valid -or $dirty) { throw 'Expected clean shared installation on main or playbook-release' }
    $persist = $Install -or $import.Count -gt 0
    if ($pending) {
        if ($target -ne $pending.Target -or $tag -ne $pending.Release -or $before -notin @($pending.Before,$pending.Target)) { throw 'Recovery target or checkout changed. Preserve state for review.' }
        $persist = $pending.SaveScope
        $log.ResumedFrom = $pending.Stage
        $before = $pending.Before
    }
    $stage = 'Verify release'
    Invoke-BookGit fetch --no-tags origin "refs/tags/$tag"
    if ((Invoke-BookGit rev-parse 'FETCH_HEAD^{commit}') -ne $target) { throw 'Release tag mismatch' }
    foreach ($file in $required) {
        if (![string]::Join('',@(Invoke-BookGit show "${target}:$file")).Trim()) { throw "Invalid release file: $file" }
    }
    Invoke-BookGit merge-base --is-ancestor HEAD $target
    Save-Checkpoint 'Verified'
    if ((Invoke-BookGit rev-parse HEAD) -ne $target) {
        $stage = 'Fast-forward'
        Invoke-BookGit merge --ff-only $target
    }
    if ((Invoke-BookGit rev-parse HEAD) -ne $target -or (Invoke-BookGit status --porcelain)) { throw 'Verification failed' }
    foreach ($file in $required) {
        if (![IO.File]::ReadAllText((Join-Path $repo $file)).Trim()) { throw "Missing $file" }
    }
    $log.RepositoryStatus = 'Verified'
    Write-Output "$before -> $target $tag $($release.html_url)"
    Invoke-BookGit diff --name-status $before $target
    $stage = 'Scope'
    Save-Checkpoint $stage
    if ($persist) { Save-Roots }
    $stage = 'Register'
    Save-Checkpoint $stage
    $log.Registration.SharedRules = 'Failed'
    $register = Join-Path $repo 'tools/register-shared.ps1'
    if ((Get-Command -Name $register).Parameters.ContainsKey('Report')) {
        & $register -CodexHome $homeDir -Report $log.Registration
        if ($log.Registration.SharedRules -ne 'Verified' -or $log.Registration.Skills -ne 'Verified') {
            throw 'Shared installation verification incomplete'
        }
    } else {
        # An older release can be the starting point of a fresh install or recovery.
        & $register -CodexHome $homeDir
        $log.Registration.SharedRules = 'Verified'
        $log.Registration.Skills = 'LegacyUnverified'
        Write-Warning 'Legacy release does not report client verification.'
    }
    $log.TargetVersion = $tag
    $log.RecoveryStatus = 'NotRequired'
    $latest = $tag
    $versionState = 'Current'
    if ($pending) {
        $log.RecoveryStatus = 'Restored'
        $latest = $null
        $versionState = 'Unknown'
        try {
            $fresh = Invoke-RestMethod "$api/latest"
            $freshCommit = Resolve-ReleaseCommit $fresh
            $latest = $fresh.tag_name
            if ($freshCommit -eq $target) { $versionState = 'Current' }
            elseif ($latest -ne $tag) {
                $versionState = 'Outdated'
                $followUp = $true
            } else { throw 'Restored tag changed during verification' }
        } catch {
            $log.LatestError = $_.Exception.Message
            Write-Warning "Recovery succeeded but latest release verification failed: $_"
        }
    }
    $log.LatestRelease = $latest
    $log.VersionStatus = $versionState
    $stage = 'Audit'
    Save-Checkpoint $stage
    $result = @(& (Join-Path $repo 'tools/check-deployment.ps1') -Summary -SharedActive -ProjectRoot $paths -VersionStatus $versionState -AllowedModule $AllowedModule)
    $log.After = Invoke-BookGit rev-parse HEAD
    $log.GlobalEntry = $homeDir
    $log.Scan = $result
    if ($log.After -ne $target -or (Invoke-BookGit status --porcelain)) {
        $log.RepositoryStatus = 'Failed'
        throw 'Repository changed during verification'
    }
    Save-Checkpoint Complete
    $log.Result = $result[-1].Coverage
    $log.UpdateStatus = if ($log.Registration.Skills -eq 'Verified') { 'Complete' } else { 'Review' }
    $log.DeploymentStatus = $result[-1].DeploymentStatus
    [pscustomobject]@{UpdateStatus=$log.UpdateStatus; RepositoryStatus=$log.RepositoryStatus; Registration=$log.Registration; RecoveryStatus=$log.RecoveryStatus; TargetVersion=$tag; LatestRelease=$latest; VersionStatus=$versionState; FollowUp=$followUp}
    $result
} catch {
    $log.UpdateStatus = 'Failed'
    if ($stage -in 'Verify release','Fast-forward','Clone') { $log.RepositoryStatus = 'Failed' }
    if (!$Check -and !$DryRun) {
        Write-Warning "Repository=$($log.RepositoryStatus) SharedRules=$($log.Registration.SharedRules) Skills=$($log.Registration.Skills)"
    }
    $log.Error = $_.Exception.Message
    try { $log.After = Invoke-BookGit rev-parse HEAD } catch { $log.After = 'Unknown' }
    if (!$Check) { Write-Warning "Stopped at $stage. Correct the reported problem and rerun installation or update. Do not reset Git." }
    throw
} finally {
    if (!$Check -and (Test-Path -LiteralPath $base)) {
        $log.Backups = $BookBackupPaths.ToArray()
        $log.Stage = $stage
        $log.Before = $before
        $log.Target = $target
        $log.Release = $tag
        try {
            $logs = Join-Path $base 'logs'
            [void][IO.Directory]::CreateDirectory($logs)
            $json = ConvertTo-Json -InputObject $log -Depth 12
            Save-BookText (Join-Path $logs "$([guid]::NewGuid()).json") $json -NewOnly
            Save-BookText (Join-Path $logs 'last-update.json') $json
        } catch { Write-Warning "Could not persist history: $_" }
    }
}

# The first run has already recorded Complete and its own immutable history.
# A single fresh update revalidates the latest tag and all fast-forward guards.
if ($followUp) {
    & "$repo/tools/update-playbook.ps1" -ProjectRoot $paths -AllowedModule $AllowedModule
}
} finally { Exit-BookLock $operationLock }
