$ErrorActionPreference = 'Stop'
$root = Join-Path $env:RUNNER_TEMP ([guid]::NewGuid().ToString())
$project = Join-Path $root 'A'
$book = Join-Path $project '.agents/AI-Developer-Playbook'
[void][IO.Directory]::CreateDirectory($book)
foreach ($dir in 'tools','templates','agents','docs') { Copy-Item $dir $book -Recurse }
$file = Join-Path $project 'AGENTS.md'
[IO.File]::WriteAllText($file,("Pinned preset" + [Environment]::NewLine + [IO.File]::ReadAllText("$book/tools/legacy/update-v0.81.md")))
& "$book/tools/install-project.ps1" -ProjectPath $project
$first = [IO.File]::ReadAllText($file)
& "$book/tools/install-project.ps1" -ProjectPath $project
if (!$first.StartsWith('Pinned preset') -or !$first.Contains('agents/update-playbook.md') -or $first -cne [IO.File]::ReadAllText($file)) { throw 'Migration' }
$homeDir = Join-Path $env:RUNNER_TEMP ([guid]::NewGuid().ToString())
& ./tools/register-shared.ps1 -CodexHome $homeDir
$entry = Join-Path $homeDir 'AGENTS.md'
[IO.File]::AppendAllText($entry,'custom')
$before = [IO.File]::ReadAllText($entry)
& ./tools/register-shared.ps1 -CodexHome $homeDir
if ($before -cne [IO.File]::ReadAllText($entry)) { throw 'Registration' }
[void][IO.Directory]::CreateDirectory("$root/B/.ai-rules")
[IO.File]::WriteAllText("$root/B/.ai-rules/weekly-report.md",'old')
$reports = @(& ./tools/check-deployment.ps1 -ProjectRoot $root)
if ($reports.Count -ne 2 -or 'Different' -notin $reports.SnapshotWeekly -or 'Match' -notin $reports.ProjectWeekly -or [IO.File]::ReadAllText("$root/B/.ai-rules/weekly-report.md") -ne 'old') { throw 'Deployment' }
$errors = $null
[void][Management.Automation.Language.Parser]::ParseFile((Resolve-Path ./tools/update-playbook.ps1).Path,[ref]$null,[ref]$errors)
if ($errors) { throw $errors }

# Use a disposable runner profile, local release tags and no live release endpoint.
$fixture = Join-Path $env:RUNNER_TEMP ([guid]::NewGuid().ToString())
$shared = Join-Path ([Environment]::GetFolderPath('LocalApplicationData')) 'AI-Developer-Playbook'
if (!$env:GITHUB_ACTIONS -or (Test-Path -LiteralPath $shared)) { throw 'Requires clean GitHub runner' }
git init -q $fixture
foreach ($dir in 'tools','templates','agents') { Copy-Item $dir $fixture -Recurse }
git -C $fixture add -A
git -C $fixture -c user.name=fixture -c user.email=test@example.com commit -qm first
git -C $fixture tag v1.0
git -C $fixture -c user.name=fixture -c user.email=test@example.com commit --allow-empty -qm next
git -C $fixture tag v1.1
$env:GIT_CONFIG_COUNT = '1'
$env:GIT_CONFIG_KEY_0 = 'url.' + $fixture.Replace('\','/') + '.insteadOf'
$env:GIT_CONFIG_VALUE_0 = 'https://github.com/gn00982591/AI-Developer-Playbook.git'
$env:CODEX_HOME = $homeDir
$version = 'v1.0'
function Invoke-RestMethod { [pscustomobject]@{tag_name=$version} }
& ./tools/install-shared.ps1 -ProjectRoot $root
$checkout = Join-Path $shared 'repository'
if ((git -C $checkout rev-parse HEAD) -ne (git -C $fixture rev-parse v1.0)) { throw 'Install' }
$version = 'v1.1'
& "$checkout/tools/update-playbook.ps1"
if ((git -C $checkout rev-parse HEAD) -ne (git -C $fixture rev-parse v1.1)) { throw 'Upgrade' }
$again = @(& "$checkout/tools/update-playbook.ps1" | Where-Object { $_.Project })
if ($again.Count -ne 2) { throw 'Already current scan' }
[IO.File]::WriteAllText("$checkout/untracked.txt",'keep')
$blocked = $false
try { & "$checkout/tools/update-playbook.ps1" } catch { $blocked = $_.Exception.Message -like 'Expected clean*' }
if (!$blocked) { throw 'Dirty checkout not blocked' }
