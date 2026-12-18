[CmdletBinding()]
param([switch]$Install, [string[]]$ProjectRoot)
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
    $value = & git -C $repo @args
    if ($LASTEXITCODE) { throw "Git failed: $args" }
    $value
}
$release = Invoke-RestMethod 'https://api.github.com/repos/gn00982591/AI-Developer-Playbook/releases/latest'
$tag = $release.tag_name
if ($release.draft -or $release.prerelease -or $tag -notmatch '^v[0-9]+(\.[0-9]+)+$') { throw 'Invalid release' }
if (!(Test-Path -LiteralPath $repo)) {
    if (!$Install) { throw 'Run install-shared.ps1 first' }
    [void][IO.Directory]::CreateDirectory($base)
    git clone --branch $tag --single-branch $origin $repo
    if ($LASTEXITCODE) { throw 'Clone failed' }
    Invoke-BookGit switch -c playbook-release
}
$top = Invoke-BookGit rev-parse --show-toplevel
$branch = Invoke-BookGit branch --show-current
if ([IO.Path]::GetFullPath($top) -ne $repo -or (Invoke-BookGit config --get remote.origin.url) -notin @($origin,$origin.Substring(0,$origin.Length-4)) -or
    $branch -notin @('playbook-release','main') -or (Invoke-BookGit status --porcelain --untracked-files=all)) {
    throw 'Expected clean shared installation on main or playbook-release'
}
$before = Invoke-BookGit rev-parse HEAD
Invoke-BookGit fetch --no-tags origin "refs/tags/$tag"
$target = Invoke-BookGit rev-parse 'FETCH_HEAD^{commit}'
$refs = @(Invoke-BookGit ls-remote origin "refs/tags/$tag" "refs/tags/$tag^{}")
if (!$refs.Count -or ($refs[-1] -split '\s+')[0] -ne $target) { throw 'Release tag mismatch' }
if ($before -ne $target) {
    $files = @(Invoke-BookGit ls-tree -r --name-only $target)
    if ('agents/update-playbook.md' -notin $files -or 'tools/register-shared.ps1' -notin $files) { throw 'Release lacks shared installation support' }
    Invoke-BookGit merge-base --is-ancestor HEAD $target
    Invoke-BookGit merge --ff-only $target
}
if ((Invoke-BookGit rev-parse HEAD) -ne $target -or (Invoke-BookGit status --porcelain)) { throw 'Verification failed' }
foreach ($file in 'templates/AGENTS.md','agents/update-playbook.md','tools/register-shared.ps1','tools/check-deployment.ps1') {
    if (![IO.File]::ReadAllText((Join-Path $repo $file)).Trim()) { throw "Missing $file" }
}
Write-Output "$before -> $target $tag $($release.html_url)"
Invoke-BookGit diff --name-status $before $target
$homeDir = if ($env:CODEX_HOME) { $env:CODEX_HOME } else { Join-Path $HOME '.codex' }
& (Join-Path $repo 'tools/register-shared.ps1') -CodexHome $homeDir
if ($paths.Count) { [IO.File]::WriteAllText($roots,(ConvertTo-Json -InputObject $paths)) }
& (Join-Path $repo 'tools/check-deployment.ps1')
