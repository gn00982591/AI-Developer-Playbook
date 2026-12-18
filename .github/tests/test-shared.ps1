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
