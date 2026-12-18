[CmdletBinding()]
param([switch]$DryRun,[switch]$Install,[switch]$Check,[switch]$Configure, [string[]]$ProjectRoot)
$ErrorActionPreference = 'Stop'
$base = Join-Path ([Environment]::GetFolderPath('LocalApplicationData')) 'AI-Developer-Playbook'
$repo = Join-Path $base 'repository'
$origin = 'https://github.com/gn00982591/AI-Developer-Playbook.git'
$roots = Join-Path $base 'project-roots.json'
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
$required = @('templates/AGENTS.md','agents/update-playbook.md','agents/weekly-report.md','agents/project-progress.md','tools/install-shared.ps1','tools/update-playbook.ps1','tools/register-shared.ps1','tools/check-deployment.ps1','tools/legacy/global-v1.md')
$stage = 'Preflight'
$before = $null
$target = $null
$log = [ordered]@{Time=[DateTime]::UtcNow.ToString('o'); Result='Failed'}
if ($Check -and ($Install -or $Configure)) { throw 'Check is read-only' }
if ($Configure -and !$paths.Count) { throw 'Specify all project roots' }
$paths = @($paths | Sort-Object -Unique)
$import = @()
if (!(Test-Path -LiteralPath $roots) -and (Test-Path -LiteralPath "$homeDir/AGENTS.md")) {
    $globalText = [IO.File]::ReadAllText("$homeDir/AGENTS.md")
    $import = @(foreach ($line in [regex]::Matches($globalText,'(?m)^本機指定的專案根目錄為[ \t]+([A-Za-z]:[\\/][^\r\n]+?)。[ \t]*\r?
    if (!$paths.Count) { return }
    if (Test-Path -LiteralPath $roots) { [IO.File]::Copy($roots,"$roots.$([guid]::NewGuid()).bak") }
    [IO.File]::WriteAllText($roots,(ConvertTo-Json -InputObject $paths))
}
function Get-Registration {
    & (Join-Path $PSScriptRoot 'register-shared.ps1') -CodexHome $homeDir -Repository $repo -Inspect
}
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
    [pscustomobject]@{DryRun=$true; LocalHead=$local; Dirty=$dirty; CurrentEntry=$entry.Current; MigrateGlobal=$entry.Migrating; ImportRoots=$import; Scope=$paths; Legacy=$legacyStatus; Candidate=(Split-Path $PSScriptRoot -Parent)}
    & "$PSScriptRoot/check-deployment.ps1" -ProjectRoot $paths -SharedActive -Summary
    return
}
$log.Legacy = $legacyStatus
if ($legacyStatus.LegacySchedule -eq 'ReviewEnabled') { Write-Warning 'Review legacy updater schedule. No task has been changed.' }
try {
    if ($Configure) {
        if (!(Test-Path -LiteralPath "$repo/.git")) { throw 'Install first' }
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
        $release = Invoke-RestMethod 'https://api.github.com/repos/gn00982591/AI-Developer-Playbook/releases/latest'
        $tag = $release.tag_name
        if ($release.draft -or $release.prerelease -or $tag -notmatch '^v[0-9]+(\.[0-9]+)+$') { throw 'Invalid release' }
        $refs = @(& git ls-remote $origin "refs/tags/$tag" "refs/tags/$tag^{}")
        if ($LASTEXITCODE -or !$refs.Count) { throw 'Cannot resolve release' }
        $target = ($refs[-1] -split '\s+')[0]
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
        git clone --branch $tag --single-branch $origin $repo
        if ($LASTEXITCODE) { throw 'Clone failed' }
        Invoke-BookGit switch -c playbook-release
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
            Legacy=$legacyStatus; Head=$before; LocalVersion=(Invoke-BookGit describe --tags --always); Latest=$tag; ReleaseCommit=$target
            Current=($before -eq $target); RemoteError=$remoteError; Branch=$branch; Origin=$url; ValidCheckout=$valid
            Dirty=$dirty; GlobalEntry=[bool]$entry.Current; EntryError=$entryError; Missing=$missing
        }
        & (Join-Path $PSScriptRoot 'check-deployment.ps1') -ProjectRoot $paths -Summary -SharedActive:($entry.Current -and !$entryError -and !$missing.Count -and $valid)
        return
    }
    if (!$valid -or $dirty) { throw 'Expected clean shared installation on main or playbook-release' }
    $stage = 'Verify release'
    Invoke-BookGit fetch --no-tags origin "refs/tags/$tag"
    if ((Invoke-BookGit rev-parse 'FETCH_HEAD^{commit}') -ne $target) { throw 'Release tag mismatch' }
    foreach ($file in $required) {
        if (![string]::Join('',@(Invoke-BookGit show "${target}:$file")).Trim()) { throw "Invalid release file: $file" }
    }
    if ($before -ne $target) {
        Invoke-BookGit merge-base --is-ancestor HEAD $target
        $stage = 'Fast-forward'
        Invoke-BookGit merge --ff-only $target
    }
    if ((Invoke-BookGit rev-parse HEAD) -ne $target -or (Invoke-BookGit status --porcelain)) { throw 'Verification failed' }
    foreach ($file in $required) {
        if (![IO.File]::ReadAllText((Join-Path $repo $file)).Trim()) { throw "Missing $file" }
    }
    Write-Output "$before -> $target $tag $($release.html_url)"
    Invoke-BookGit diff --name-status $before $target
    $stage = 'Register'
    & (Join-Path $repo 'tools/register-shared.ps1') -CodexHome $homeDir
    if ($Install -or $import.Count) { Save-Roots }
    $stage = 'Audit'
    $result = @(& (Join-Path $repo 'tools/check-deployment.ps1') -Summary -SharedActive -ProjectRoot $paths)
    $log.After = Invoke-BookGit rev-parse HEAD
    $log.GlobalEntry = $homeDir
    $log.Scan = $result
    $log.Result = $result[-1].Coverage
    $result
} catch {
    $log.Error = $_.Exception.Message
    if (!$Check) { Write-Warning "Stopped at $stage. Correct the reported problem and rerun installation or update. Do not reset Git." }
    throw
} finally {
    if (!$Check -and (Test-Path -LiteralPath $base)) {
        $log.Stage = $stage
        $log.Before = $before
        $log.Target = $target
        $log.Release = $tag
        try {
            $logs = Join-Path $base 'logs'
            [void][IO.Directory]::CreateDirectory($logs)
            $json = ConvertTo-Json -InputObject $log -Depth 8
            [IO.File]::WriteAllText((Join-Path $logs "$([guid]::NewGuid()).json"),$json)
            [IO.File]::WriteAllText((Join-Path $logs 'last-update.json'),$json)
        } catch { Write-Warning "Could not persist history: $_" }
    }
}
)) {
        $legacyRoot = Get-Item -LiteralPath $line.Groups[1].Value -Force
        if (!$legacyRoot.PSIsContainer -or !$legacyRoot.Parent) { throw 'Invalid legacy scope' }
        $legacyRoot.FullName
    })
    if (!$Configure -and ($Install -or !$paths.Count -or $DryRun)) { $paths = @(($paths + $import) | Sort-Object -Unique) }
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
    if (Test-Path -LiteralPath $roots) { [IO.File]::Copy($roots,"$roots.$([guid]::NewGuid()).bak") }
    [IO.File]::WriteAllText($roots,(ConvertTo-Json -InputObject $paths))
}
function Get-Registration {
    & (Join-Path $PSScriptRoot 'register-shared.ps1') -CodexHome $homeDir -Repository $repo -Inspect
}
try {
    if ($Configure) {
        if (!(Test-Path -LiteralPath "$repo/.git")) { throw 'Install first' }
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
        $release = Invoke-RestMethod 'https://api.github.com/repos/gn00982591/AI-Developer-Playbook/releases/latest'
        $tag = $release.tag_name
        if ($release.draft -or $release.prerelease -or $tag -notmatch '^v[0-9]+(\.[0-9]+)+$') { throw 'Invalid release' }
        $refs = @(& git ls-remote $origin "refs/tags/$tag" "refs/tags/$tag^{}")
        if ($LASTEXITCODE -or !$refs.Count) { throw 'Cannot resolve release' }
        $target = ($refs[-1] -split '\s+')[0]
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
        git clone --branch $tag --single-branch $origin $repo
        if ($LASTEXITCODE) { throw 'Clone failed' }
        Invoke-BookGit switch -c playbook-release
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
            Head=$before; LocalVersion=(Invoke-BookGit describe --tags --always); Latest=$tag; ReleaseCommit=$target
            Current=($before -eq $target); RemoteError=$remoteError; Branch=$branch; Origin=$url; ValidCheckout=$valid
            Dirty=$dirty; GlobalEntry=[bool]$entry.Current; EntryError=$entryError; Missing=$missing
        }
        & (Join-Path $PSScriptRoot 'check-deployment.ps1') -ProjectRoot $paths -Summary -SharedActive:($entry.Current -and !$entryError -and !$missing.Count -and $valid)
        return
    }
    if (!$valid -or $dirty) { throw 'Expected clean shared installation on main or playbook-release' }
    $stage = 'Verify release'
    Invoke-BookGit fetch --no-tags origin "refs/tags/$tag"
    if ((Invoke-BookGit rev-parse 'FETCH_HEAD^{commit}') -ne $target) { throw 'Release tag mismatch' }
    foreach ($file in $required) {
        if (![string]::Join('',@(Invoke-BookGit show "${target}:$file")).Trim()) { throw "Invalid release file: $file" }
    }
    if ($before -ne $target) {
        Invoke-BookGit merge-base --is-ancestor HEAD $target
        $stage = 'Fast-forward'
        Invoke-BookGit merge --ff-only $target
    }
    if ((Invoke-BookGit rev-parse HEAD) -ne $target -or (Invoke-BookGit status --porcelain)) { throw 'Verification failed' }
    foreach ($file in $required) {
        if (![IO.File]::ReadAllText((Join-Path $repo $file)).Trim()) { throw "Missing $file" }
    }
    Write-Output "$before -> $target $tag $($release.html_url)"
    Invoke-BookGit diff --name-status $before $target
    $stage = 'Register'
    & (Join-Path $repo 'tools/register-shared.ps1') -CodexHome $homeDir
    if ($Install) { Save-Roots }
    $stage = 'Audit'
    $result = @(& (Join-Path $repo 'tools/check-deployment.ps1') -Summary -SharedActive -ProjectRoot $paths)
    $log.After = Invoke-BookGit rev-parse HEAD
    $log.GlobalEntry = $homeDir
    $log.Scan = $result
    $log.Result = $result[-1].Coverage
    $result
} catch {
    $log.Error = $_.Exception.Message
    if (!$Check) { Write-Warning "Stopped at $stage. Correct the reported problem and rerun installation or update. Do not reset Git." }
    throw
} finally {
    if (!$Check -and (Test-Path -LiteralPath $base)) {
        $log.Stage = $stage
        $log.Before = $before
        $log.Target = $target
        $log.Release = $tag
        try {
            $logs = Join-Path $base 'logs'
            [void][IO.Directory]::CreateDirectory($logs)
            $json = ConvertTo-Json -InputObject $log -Depth 8
            [IO.File]::WriteAllText((Join-Path $logs "$([guid]::NewGuid()).json"),$json)
            [IO.File]::WriteAllText((Join-Path $logs 'last-update.json'),$json)
        } catch { Write-Warning "Could not persist history: $_" }
    }
}
