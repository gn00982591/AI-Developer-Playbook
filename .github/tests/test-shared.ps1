$ErrorActionPreference = 'Stop'
$root = Join-Path $env:RUNNER_TEMP ([guid]::NewGuid().ToString())
$project = Join-Path $root 'A'
$book = Join-Path $project '.agents/AI-Developer-Playbook'
[void][IO.Directory]::CreateDirectory($book)
foreach ($dir in 'tools','templates','agents','docs') { Copy-Item $dir $book -Recurse }
$env:CLAUDE_CONFIG_DIR = Join-Path $env:RUNNER_TEMP 'shared-claude'
& {
    $a = Join-Path $env:RUNNER_TEMP 'codex-test'
    $b = Join-Path $env:RUNNER_TEMP 'claude-test'
    $sync = "$book/tools/sync-skills.ps1"
    & $sync $a $b
    foreach ($root in $a,$b) {
      $skills = @(Get-ChildItem "$root/skills/*/SKILL.md")
      if ($skills.Count -ne 10 -or $skills.Directory.Name -contains 'pb-query' -or $skills.Directory.Name -contains 'pb-dms') { throw 'Wrong skill count' }
      if (![IO.File]::ReadAllText("$root/skills/pb-update/SKILL.md").Contains('agents/update-playbook.md')) { throw 'Missing update instructions' }
      $newProject = [IO.File]::ReadAllText("$root/skills/pb-new/SKILL.md")
      $resumeAll = [IO.File]::ReadAllText("$root/skills/pb-resume-all/SKILL.md")
      if (!$newProject.Contains('tasks.md') -or !$newProject.Contains('子專案') -or
          !$resumeAll.Contains('不逐項確認') -or !$resumeAll.Contains('without per-item confirmation')) { throw 'Missing project or batch instructions' }
      foreach ($skill in $skills) {
        $body = [IO.File]::ReadAllText($skill.FullName)
        if ($root -eq $b) {
          if (!$body.Contains('disable-model-invocation: true')) { throw 'Claude policy' }
        } else {
          $ui = [IO.File]::ReadAllText("$($skill.DirectoryName)/agents/openai.yaml")
          if ($skill.Directory.Name -eq 'pb-finish' -and !$ui.Contains('display_name: "pb 手動驗證到提交 / From manual verification to commit"')) { throw 'pb-finish label' }
          if ($skill.Directory.Name -eq 'pb-issue' -and !$ui.Contains('display_name: "pb 問題與解決方案 / Issue and solution"')) { throw 'pb-issue label' }
          if ($skill.Directory.Name -eq 'pb-progress' -and !$ui.Contains('display_name: "pd 更新Excel與MD / Update Excel and Markdown"')) { throw 'pb-progress label' }
          if ($skill.Directory.Name -eq 'pb-weekly' -and !$ui.Contains('display_name: "pb 產生週報(en) / Generate weekly report (EN)"')) { throw 'pb-weekly label' }
          if ($skill.Directory.Name -eq 'pb-test' -and !$ui.Contains('display_name: "pb 產生手動測試清單 / Generate manual test checklist"')) { throw 'pb-test label' }
          if ($skill.Directory.Name -eq 'pb-update' -and !$ui.Contains('display_name: "pb 更新 Playbook / Update Playbook"')) { throw 'Update label' }
          if (!$ui.Contains('allow_implicit_invocation: false')) { throw 'Codex policy' }
          $other = [IO.File]::ReadAllText("$b/skills/$($skill.Directory.Name)/SKILL.md")
          if ($body.Split('#')[1].Split('<')[0] -cne $other.Split('#')[1].Split('<')[0]) { throw 'Content mismatch' }
        }
      }
    }
    # Upgrade an eight-skill Claude installation and adopt unmarked original Codex UI files.
    foreach ($name in 'pb-new','pb-resume-all') {
        [IO.File]::Delete("$b/skills/$name/SKILL.md")
        $uiPath = "$a/skills/$name/agents/openai.yaml"
        $original = [IO.File]::ReadAllText($uiPath).Split('#')[0].Replace("`r`n","`n")
        [IO.File]::WriteAllText($uiPath,$original)
    }
    $upgrade = @{}
    & $sync $a $b -Report $upgrade
    foreach ($client in 'Codex','Claude') {
        $state = if ($client -eq 'Codex') { 'Different' } else { 'Missing' }
        if (@($upgrade.Before[$client] | Where-Object { $_.Status -eq $state }).Count -ne 2) { throw "Wrong upgrade inventory for $client" }
    }
    if ((& $sync $a $b) -notmatch '\(0 files changed\)') { throw 'Project skills not stable after upgrade' }
    # A single Codex skill can have both an outdated UI and a missing body.
    [IO.File]::WriteAllText($uiPath,$original)
    [IO.File]::Delete("$a/skills/pb-resume-all/SKILL.md")
    $mixed = @{}
    & $sync $a $b -Report $mixed
    $row = $mixed.Before.Codex | Where-Object Name -eq 'pb-resume-all'
    if ($row.MissingFiles.Count -ne 1 -or $row.DifferentFiles.Count -ne 1 -or
        $row.MissingFiles[0] -notlike '*SKILL.md' -or $row.DifferentFiles[0] -notlike '*openai.yaml') { throw 'Mixed skill drift hidden' }
    # Partial installations must heal even when no release changes.
    [IO.File]::Delete("$a/skills/pb-test/agents/openai.yaml")
    [IO.File]::Delete("$b/skills/pb-test/SKILL.md")
    $report = @{}
    & $sync $a $b -Report $report
    foreach ($client in 'Codex','Claude') {
        $missing = @($report.Before[$client] | Where-Object { $_.Status -eq 'Missing' })
        if ($missing.Count -ne 1 -or $missing[0].Name -ne 'pb-test' -or !$missing[0].Detail -or
            $report.Expected.Count -ne 10 -or (Compare-Object $report.Expected $report.After[$client].Name) -or
            @($report.After[$client] | Where-Object { $_.Status -ne 'Installed' }).Count) { throw "Incomplete inventory for $client" }
    }
    if ($report.Codex -ne 'Verified (10)' -or $report.Claude -ne 'Verified (10)' -or
        !(Test-Path "$a/skills/pb-test/agents/openai.yaml") -or !(Test-Path "$b/skills/pb-test/SKILL.md")) { throw 'Missing skill repair' }
    foreach ($name in 'pb-query','pb-dms') {
        $folder = "$b/skills/$name"
        [void][IO.Directory]::CreateDirectory($folder)
        $payload = "---`nname: $name`n---`n"
        $sha = [Security.Cryptography.SHA256]::Create()
        try { $digest = [BitConverter]::ToString($sha.ComputeHash([Text.Encoding]::UTF8.GetBytes($payload))).Replace('-','') }
        finally { $sha.Dispose() }
        [IO.File]::WriteAllText("$folder/SKILL.md",$payload + "<!-- playbook-v1 $digest -->`n")
    }
    [IO.File]::AppendAllText("$b/skills/pb-query/SKILL.md",'custom')
    $hash = (Get-FileHash "$b/skills/pb-dms/SKILL.md").Hash
    & $sync $a $b -Report $report
    if ($report.RetiredBackups.Count -ne 1 -or (Test-Path "$b/skills/pb-dms") -or
        (Get-FileHash (Join-Path $report.RetiredBackups[0] 'SKILL.md')).Hash -ne $hash -or
        $report.Preserved.Count -ne 1 -or !(Test-Path "$b/skills/pb-query/SKILL.md")) { throw 'Unsafe retirement' }
    $retired = "$a/skills/pb-query"
    [void][IO.Directory]::CreateDirectory("$retired/agents")
    foreach ($yaml in $true,$false) {
        $payload = if ($yaml) { '  default_prompt: "$pb-query example"' + "`n" } else { "---`nname: pb-query`n---`n" }
        $sha = [Security.Cryptography.SHA256]::Create()
        try { $digest = [BitConverter]::ToString($sha.ComputeHash([Text.Encoding]::UTF8.GetBytes($payload))).Replace('-','') }
        finally { $sha.Dispose() }
        if ($yaml) { [IO.File]::WriteAllText("$retired/agents/openai.yaml",$payload + "# playbook-v1 $digest`n") }
        else { [IO.File]::WriteAllText("$retired/SKILL.md",$payload + "<!-- playbook-v1 $digest -->`n") }
    }
    & $sync $a $b -Report $report
    if ($report.RetiredBackups.Count -ne 1 -or (Test-Path $retired) -or
        !(Test-Path (Join-Path $report.RetiredBackups[0] 'agents/openai.yaml'))) { throw 'Codex retirement' }
    $catalogPath = "$book/tools/skill-commands.json"
    [IO.File]::WriteAllText($catalogPath,([IO.File]::ReadAllText($catalogPath)).Replace('List pending decisions','List unresolved decisions'))
    & $sync $a $b
    foreach ($dest in $a,$b) {
        if (![IO.File]::ReadAllText("$dest/skills/pb-pending/SKILL.md").Contains('List unresolved decisions')) { throw 'Upgrade failed' }
    }
    if ((& $sync $a $b) -notmatch '\(0 files changed\)') { throw 'Not idempotent' }
    $file = "$b/skills/pb-test/SKILL.md"
    [IO.File]::AppendAllText($file,'custom')
    $conflict = @{}
    try { & $sync $a $b -Report $conflict; throw 'Expected conflict' }
    catch { if ($_.Exception.Message -notlike 'Custom skill preserved*') { throw } }
    if ($null -ne $conflict.After -or $conflict.Before.Codex.Count -ne 10 -or $conflict.Before.Claude.Count -ne 10 -or
        'Custom' -notin $conflict.Before.Claude.Status) { throw 'Incomplete conflict report' }
    if (![IO.File]::ReadAllText($file).EndsWith('custom')) { throw 'Lost edits' }
}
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
foreach ($dir in 'tools','templates','agents','docs','presets') { Copy-Item $dir $fixture -Recurse }
git -C $fixture add -A
git -C $fixture -c user.name=fixture -c user.email=test@example.com commit -qm first
git -C $fixture tag v1.0
[IO.File]::AppendAllText("$fixture/agents/weekly-report.md","Updated release weekly rules")
git -C $fixture add agents/weekly-report.md
git -C $fixture -c user.name=fixture -c user.email=test@example.com commit --allow-empty -qm next
git -C $fixture tag v1.1
git -C $fixture rm -q agents/weekly-report.md
git -C $fixture -c user.name=fixture -c user.email=test@example.com commit -qm incomplete
git -C $fixture tag v1.2
$env:GIT_CONFIG_COUNT = '1'
$env:GIT_CONFIG_KEY_0 = 'url.' + $fixture.Replace('\','/') + '.insteadOf'
$env:GIT_CONFIG_VALUE_0 = 'https://github.com/gn00982591/AI-Developer-Playbook.git'
$env:CODEX_HOME = Join-Path $env:RUNNER_TEMP ([guid]::NewGuid().ToString())
$entry = Join-Path $env:CODEX_HOME 'AGENTS.md'
$version = 'v1.0'
function Invoke-RestMethod { [pscustomobject]@{tag_name=$version} }
[void][IO.Directory]::CreateDirectory($env:CODEX_HOME)
$safety = "## 資料安全與任務範圍`r`n保留自訂限制與復原要求"
[IO.File]::WriteAllText($entry,"$safety`n本機指定的專案根目錄為 $root。")
$plan = @(& ./tools/install-shared.ps1 -DryRun)
if ($plan[0].ImportRoots -notcontains $root -or (Test-Path $shared)) { throw 'Import preview' }
$version = 'v1.2'
$rejected = $false
try { & ./tools/install-shared.ps1 } catch { $rejected = $true }
if (!$rejected -or (Test-Path "$shared/repository") -or (Test-Path "$shared/project-roots.json")) { throw 'Incomplete installation published' }
$version = 'v1.0'
& ./tools/install-shared.ps1
if ((ConvertFrom-Json -InputObject ([IO.File]::ReadAllText("$shared/project-roots.json"))) -notcontains $root) { throw 'Import failed' }
$checkout = Join-Path $shared 'repository'
if ((git -C $checkout rev-parse HEAD) -ne (git -C $fixture rev-parse v1.0)) { throw 'Install' }
$daily = [IO.File]::ReadAllText($entry)
if (!$daily.Contains($safety) -or !$daily.Contains('沒有 AGENTS.md') -or !$daily.Contains('playbook-global:v5') -or !$daily.Contains('For shared pb-update runs') -or !$daily.Contains('monthly-release-check.ps1') -or !$daily.Contains('Check Playbook = 檢查 Playbook')) { throw 'Missing everyday defaults' }
$legacy = [IO.File]::ReadAllText("$checkout/tools/legacy/global-v1.md").Replace('{repository}',$checkout)
[IO.File]::WriteAllText($entry,"# Personal`n$safety`n$legacy`n# Retain this")
$version = 'v1.1'
git -C $checkout switch -c main
# A separate handle denies replace, but permits preflight reads.
$beforeFault = (Get-FileHash $entry).Hash
$busy = [IO.File]::Open($entry,'Open','Read','Read')
$failed = $false
try { & "$checkout/tools/update-playbook.ps1" } catch { $failed = $true } finally { $busy.Dispose() }
$stateFile = "$shared/update-state.json"
$state = [IO.File]::ReadAllText($stateFile) | ConvertFrom-Json
if (!$failed -or $state.Stage -ne 'Register' -or $state.Actual -ne (git -C $fixture rev-parse v1.1) -or (Get-FileHash $entry).Hash -ne $beforeFault) { throw 'Failed entry replacement lost the original or checkpoint' }
# A human edits the root list while recovery is pending.
$rootFile = "$shared/project-roots.json"
$oldScope = [IO.File]::ReadAllBytes($rootFile)
[IO.File]::AppendAllText($rootFile,' ')
$scopeEdit = (Get-FileHash $rootFile).Hash
$failed = $false
try { & "$checkout/tools/update-playbook.ps1" } catch { $failed = $_.Exception.Message -like 'Project scope changed*' }
if (!$failed -or (Get-FileHash $rootFile).Hash -ne $scopeEdit) { throw 'Concurrent scope change overwritten' }
[IO.File]::WriteAllBytes($rootFile,$oldScope)
$version = 'v1.0'
$failed = $false
try { & "$checkout/tools/update-playbook.ps1" } catch { $failed = $_.Exception.Message -like 'Recovery target*' }
if (!$failed -or (Get-FileHash $entry).Hash -ne $beforeFault) { throw 'Changed release accepted during recovery' }
$version = 'v1.1'
& "$checkout/tools/update-playbook.ps1"
$state = [IO.File]::ReadAllText($stateFile) | ConvertFrom-Json
if ($state.Stage -ne 'Complete' -or $state.Before -ne (git -C $fixture rev-parse v1.0)) { throw 'Resume did not retain original version' }
if ((git -C $checkout rev-parse HEAD) -ne (git -C $fixture rev-parse v1.1)) { throw 'Upgrade' }
$tracker = "$project/tracker.xlsx"
[IO.File]::Copy("$checkout/templates/project-progress.xlsx",$tracker)
[IO.File]::AppendAllText($file,"`n<!-- playbook-progress: tracker.xlsx -->")
$trackerHash = (Get-FileHash $tracker).Hash
# Simulate an intact v4 entry and missing files on an already-current checkout.
$v4Entry = $([IO.File]::ReadAllText($entry)).Replace('playbook-global:v5','playbook-global:v4')
$v4Entry = [regex]::Replace($v4Entry,'(?m)^(共用安裝執行 pb-update |For shared pb-update runs, ).*\r?\n','')
[IO.File]::WriteAllText($entry,$v4Entry)
[IO.File]::Delete("$env:CODEX_HOME/skills/pb-update/agents/openai.yaml")
[IO.File]::Delete("$env:CLAUDE_CONFIG_DIR/skills/pb-update/SKILL.md")
$again = @(& "$checkout/tools/update-playbook.ps1" | Where-Object { $_.Project })
if ($again.Count -ne 2 -or 'Different' -notin $again.ProjectWeekly) { throw 'Already current scan' }
$verified = [IO.File]::ReadAllText("$shared/logs/last-update.json") | ConvertFrom-Json
if (![IO.File]::ReadAllText($entry).Contains('playbook-global:v5')) { throw 'v4 migration failed' }
foreach ($client in 'Codex','Claude') {
    $inventory = $verified.Registration.Clients
    if (!( $inventory.Before.$client | Where-Object { $_.Name -eq 'pb-update' -and $_.Status -eq 'Missing' }) -or
        !( $inventory.After.$client | Where-Object { $_.Name -eq 'pb-update' -and $_.Status -eq 'Installed' })) { throw "Same-release repair failed for $client" }
}
if ($verified.RepositoryStatus -ne 'Verified' -or $verified.Registration.SharedRules -ne 'Verified' -or
    $verified.Registration.Clients.After.Codex.Count -ne 10 -or $verified.Registration.Clients.After.Claude.Count -ne 10 -or
    $verified.Registration.Skills -ne 'Verified' -or $verified.Registration.Clients.Claude -ne 'Verified (10)' -or
    $verified.Registration.Clients.Codex -ne 'Verified (10)') { throw 'Incomplete update report' }
$projectScan = @($again | Where-Object { $_.Project -eq $project })
if ($projectScan[0].ProgressStatus -ne 'Match' -or (Get-FileHash $tracker).Hash -ne $trackerHash) { throw 'Progress scan on daily update' }
[IO.File]::WriteAllText($file,$first)
$after = [IO.File]::ReadAllText($entry)
if (!$after.Contains($safety) -or !$after.Contains('# Personal') -or !$after.Contains('# Retain this') -or $after.Contains('### 更新共用') -or !(Get-ChildItem $env:CODEX_HOME -Filter '*.bak')) { throw 'Legacy migration' }
$tool = "$checkout/tools/update-playbook.ps1"
$stamp = (Get-Item "$shared/logs/last-update.json").LastWriteTimeUtc
$health = @(& $tool -Check)
if (!$health[0].GlobalEntry -or !$health[0].Current -or $health[0].Dirty -or $health[0].Missing.Count) { throw 'Health' }
if ((Get-Item "$shared/logs/last-update.json").LastWriteTimeUtc -ne $stamp -or [IO.File]::ReadAllText($entry) -cne $after) { throw 'Check modified files' }
$version = 'v1.2'
$failed = $false
try { & $tool } catch { $failed = $true }
if (!$failed -or (git -C $checkout rev-parse HEAD) -ne (git -C $fixture rev-parse v1.1)) { throw 'Bad release advanced' }
$history = [IO.File]::ReadAllText("$shared/logs/last-update.json") | ConvertFrom-Json
if ($history.Result -ne 'Failed' -or $history.Stage -ne 'Verify release') { throw 'Missing failure history' }
$version = 'v1.1'
$conflict = "# 更新 Playbook`nCustom"
[IO.File]::WriteAllText($entry,$conflict)
$failed = $false
try { & $tool } catch { $failed = $_.Exception.Message -like 'Conflicting*' }
if (!$failed -or [IO.File]::ReadAllText($entry) -cne $conflict) { throw 'Custom rules overwritten' }
[IO.File]::WriteAllText($entry,$after)
$convert = "$checkout/tools/install-project.ps1"
$failed = $false
try { & $convert -UseShared -ProjectPath $project } catch { $failed = $_.Exception.Message -like 'Custom project*' }
if (!$failed -or [IO.File]::ReadAllText($file) -cne $first) { throw 'Custom project modified' }
Copy-Item "$checkout/templates/AGENTS.md" $file -Force
& $convert -UseShared -ProjectPath $project
& $convert -UseShared -ProjectPath $project
if (!(Test-Path "$book/tools") -or !(Get-ChildItem $project -Filter '*.bak')) { throw 'Switch lost original' }
$second = Join-Path $env:RUNNER_TEMP ([guid]::NewGuid().ToString())
[void][IO.Directory]::CreateDirectory("$second/new/.git")
& $tool -Configure -ProjectRoot $root,$second,$root
$audit = @(& $tool -Check)
if ($audit[-1].Projects -ne 3 -or $audit[-1].Scope.Count -ne 2 -or $audit[-1].Skipped) { throw 'Scope maintenance' }
if (@($audit | Where-Object { $_.EffectiveSource -eq 'Shared' -and $_.Weekly -eq 'Baseline' -and $_.EffectiveStatus -eq 'Expected' }).Count -ne 2) { throw 'Shared routing' }
$scan = "$checkout/tools/check-deployment.ps1"
$partial = @(& $scan -SharedActive -ProjectRoot "$root/missing",$second -Summary)
if ($partial[-1].Skipped -ne 1 -or $partial[-1].Projects -ne 1 -or $partial[-1].Coverage -ne 'Partial') { throw 'Incomplete scan' }
$snapshot = "$root/B/.ai-rules"
Copy-Item "$checkout/docs/security" "$snapshot/security" -Recurse
$raw = [IO.File]::ReadAllText("$checkout/agents/weekly-report.md")
[IO.File]::WriteAllText("$snapshot/weekly-report.md",$raw.Replace('](../docs/security/','](security/'))
$one = @(& $scan -SharedActive -ProjectRoot "$root/B")
if ($one[0].Weekly -ne 'Match' -or $one[0].SnapshotDifferences) { throw 'Snapshot false positive' }
[IO.File]::AppendAllText("$snapshot/security/README.md",'change')
$one = @(& $scan -SharedActive -ProjectRoot "$root/B" -Preset bug-fix)
if ($one[0].SnapshotDifferences -notmatch 'security/README.md=Different' -or $one[0].SnapshotDifferences -notmatch '=Missing') { throw 'Missing nested or preset differences' }
[IO.File]::WriteAllText("$root/B/AGENTS.md",'Playbook pinned @v0.81')
$pinned = @(& $scan -SharedActive -ProjectRoot "$root/B")
if ($pinned[0].Mode -ne 'Pinned' -or $pinned[0].Weekly -ne 'Review') { throw 'Pinned project incorrectly classified' }
# Synthetic management and development bridges. No customer files or identifiers.
$sample = Join-Path $env:RUNNER_TEMP ([guid]::NewGuid().ToString())
$manage = Join-Path $sample 'management'
$dev = Join-Path $sample 'code'
$skill = "$env:CODEX_HOME/skills/artifact-template-demo"
foreach ($dir in $manage,$dev,$skill) { [void][IO.Directory]::CreateDirectory($dir) }
$legacyBlock = @'
<!-- shared-playbook:v1 -->
Playbook 引用 GitHub 固定版本時，改讀共用模組。
- `agents/sample.md` → `../sample.md`
<!-- /shared-playbook:v1 -->
'@
$body = @'
# Sample 專案管理
曾核對 v0.10，舊安裝 .agents/AI-Developer-Playbook
## 簡短英文支援週報格式
$artifact-template-demo
'@
$sampleFile = "$manage/AGENTS.md"
[IO.File]::WriteAllText($sampleFile,"$legacyBlock`r`n$body")
[IO.File]::WriteAllText("$dev/AGENTS.md","$legacyBlock`n# Sample 程式開發")
$test = @(& $scan -ProjectRoot $manage -SharedActive -Summary)
if ($test[0].Mode -ne 'Shared+Custom' -or !$test[0].NeedsReview -or $test[0].Dependencies.Count -ne 2) { throw 'Legacy classification or missing dependency' }
[IO.File]::WriteAllText("$sample/sample.md",'module')
[IO.File]::WriteAllText("$skill/SKILL.md",'sample')
[IO.File]::WriteAllText("$skill/reference.xlsx",'asset placeholder')
[IO.File]::WriteAllText("$skill/artifact-template.json",'{"reference":"reference.xlsx"}')
$test = @(& $scan -ProjectRoot $manage,$dev -SharedActive -Summary -VersionStatus Current -AllowedModule (Join-Path $sample 'sample.md'))
if ($test[0].Weekly -ne 'CustomRetained' -or !$test[0].HistoricalReference -or !$test[0].LegacyPath -or $test[0].Workspace -ne 'Management' -or $test[1].Workspace -ne 'Development' -or $test[-1].Pending) { throw 'Project routing' }
$hash = (Get-FileHash $sampleFile).Hash
& $convert -MigrateEntry -DryRun -ProjectPath $manage
if ((Get-FileHash $sampleFile).Hash -ne $hash -or (Get-ChildItem $manage -Filter '*.bak')) { throw 'Preview wrote project' }
& $convert -MigrateEntry -ProjectPath $manage
& $convert -MigrateEntry -ProjectPath $manage
$new = [IO.File]::ReadAllText($sampleFile)
if (!$new.EndsWith($body) -or !$new.Contains('../sample.md') -or @(Get-ChildItem $manage -Filter '*.bak').Count -ne 1) { throw 'Non-idempotent block migration' }
$beforePreview = (Get-FileHash $entry).Hash
$logHash = (Get-FileHash "$shared/logs/last-update.json").Hash
$preview = @(& $tool -DryRun -ProjectRoot $manage,$dev)
if (!$preview[0].DryRun -or $preview[-1].Projects -ne 2) { throw 'Preview scope' }
$previewProject = @($preview | Where-Object { $_.Project -eq $manage })
if ($previewProject.Count -ne 1 -or $previewProject[0].Bridge -ne 'v2') { throw "Missing migrated project: $($preview | ConvertTo-Json -Depth 4)" }
if ((Get-FileHash $entry).Hash -ne $beforePreview -or (Get-FileHash "$shared/logs/last-update.json").Hash -ne $logHash) { throw 'Unsafe preview' }
& {
    $null = . $scan -ProjectRoot $manage -SharedActive
    $node = [pscustomobject]@{Attributes=0x80410;LinkType=$null}
    if (!(Test-LocalItem $node)) { throw 'Pinned local sync directory skipped' }
    $node.Attributes = 0x481410
    if (Test-LocalItem $node) { throw 'Offline directory accepted' }
    $node.Attributes = 0x80410
    $node.LinkType = 'Junction'
    if (Test-LocalItem $node) { throw 'Linked directory accepted' }
}
. "$checkout/tools/playbook-io.ps1"
# Inventory all files, hidden git state and empty directories across both dry runs.
function Get-Inventory {
    foreach ($tree in $shared,$env:CODEX_HOME,$sample,$root,$second) {
        foreach ($node in Get-ChildItem -Force -Recurse -LiteralPath $tree | Sort-Object FullName) {
            if ($node.PSIsContainer) { $node.FullName }
            else { $node.FullName + ':' + (Get-FileHash -LiteralPath $node.FullName).Hash + ':' + $node.LastWriteTimeUtc.Ticks }
        }
    }
}
$startTree = @(Get-Inventory)
$refused = $false
try { Save-BookText $entry 'not applied' -Expected 'stale version' -Backup } catch { $refused = $_.Exception.Message -like 'Concurrent change*' }
if (!$refused) { throw 'External edit not protected' }
$null = & $tool -DryRun -ProjectRoot $manage,$root -AllowedModule (Join-Path $sample 'sample.md')
$null = & $convert -MigrateEntry -DryRun -ProjectPath $dev
$null = & $tool -Check
if (Compare-Object $startTree @(Get-Inventory)) { throw 'Read-only tree changed' }
# Detect a second writer in another process.
. "$checkout/tools/playbook-io.ps1"
$guard = Enter-BookLock
try {
    $job = Start-Job -ScriptBlock {
        param($script,$scope)
        try { & $script -Configure -ProjectRoot $scope } catch { $_.Exception.Message }
    } -ArgumentList $tool,$second
    $feedback = Receive-Job $job -Wait -AutoRemoveJob
    if ($feedback -notmatch 'already running') { throw "Concurrent writer not rejected: $feedback" }
} finally { Exit-BookLock $guard }
# Preserve existing roots on addition, remove only by explicit replacement.
& $tool -Configure -ProjectRoot $second
if ((@(& $tool -Check)[-1]).Scope.Count -ne 2) { throw 'Implicit scope removal' }
& $tool -Configure -ReplaceRoots -ProjectRoot $second
if ((@(& $tool -Check)[-1]).Scope.Count -ne 1) { throw 'Explicit replacement failed' }
& $tool -Configure -ProjectRoot $root
$sharedHash = (Get-FileHash $file).Hash
& "$book/tools/install-project.ps1" -ProjectPath $project
if ((Get-FileHash $file).Hash -ne $sharedHash) { throw 'Standalone rerun changed shared mode' }
Copy-Item "$checkout/tools/legacy/project-v0.78.md" "$dev/AGENTS.md" -Force
& $convert -UseShared -ProjectPath $dev
if (![IO.File]::ReadAllText("$dev/AGENTS.md").Contains('playbook-project:shared:v2')) { throw 'Legacy standard template rejected' }
# Emulate a synced root. A nested project and snapshot must not be traversed.
$previousSync = $env:OneDrive
$previousWork = $env:PLAYBOOK_WORK_ROOT
try {
    $env:OneDrive = $manage
    $env:PLAYBOOK_WORK_ROOT = Join-Path $env:RUNNER_TEMP ([guid]::NewGuid().ToString())
    [void][IO.Directory]::CreateDirectory("$manage/.ai-rules")
    [void][IO.Directory]::CreateDirectory("$manage/nested/.git")
    [IO.File]::WriteAllText("$manage/.ai-rules/weekly-report.md",'not inspected')
    [IO.File]::WriteAllText($sampleFile,"$legacyBlock`r`n$body")
    $limited = @(& $scan -ProjectRoot $manage -SharedActive -Summary)
    if ($limited[-1].Projects -ne 1 -or $limited[0].SnapshotWeekly -ne 'Uninspected' -or !$limited[0].NeedsReview -or $limited[0].TemplateReport -ne 'Review') { throw 'Sync boundary' }
    $syncBackups = @(Get-ChildItem $manage -Filter '*.bak').Count
    & $convert -MigrateEntry -ProjectPath $manage
    if (@(Get-ChildItem $manage -Filter '*.bak').Count -ne $syncBackups -or !(Get-ChildItem $env:PLAYBOOK_WORK_ROOT -Recurse -Filter '*.bak')) { throw 'Synced backup location' }
    $link = Join-Path $sample 'alias'
    $null = New-Item -ItemType Junction -Path $link -Target $manage
    if ((Get-BookPathKind "$link/AGENTS.md") -ne 'Blocked') { throw 'Linked ancestor' }
} finally { $env:OneDrive = $previousSync; $env:PLAYBOOK_WORK_ROOT = $previousWork }
function Invoke-RestMethod { throw 'Offline fixture' }
$offline = @(& $tool -Check)
if (!$offline[0].RemoteError -or $offline[-1].Projects -ne 3) { throw 'Offline inspection' }
function Invoke-RestMethod { [pscustomobject]@{tag_name=$version} }
# Summary counts must agree with per-project status, even when all paths were read.
foreach ($status in 'Unknown','Outdated','Candidate','Current') {
    $rows = @(& $scan -SharedActive -ProjectRoot $second -Summary -VersionStatus $status)
    $summary = $rows[-1]
    $count = @($rows | Where-Object { $_.EffectiveStatus -eq 'Review' }).Count
    if ($summary.ScanCoverage -ne 'Complete' -or $summary.Confirmed -ne 0 -or
        $count -ne $summary.Pending -or $summary.Expected + $summary.Different + $summary.Pending -ne $summary.Projects) { throw "Counts: $status" }
    if ($status -eq 'Current') {
        if ($summary.DeploymentStatus -ne 'Expected' -or $summary.Expected -ne 1) { throw 'Expected vs confirmed' }
    } elseif ($summary.Pending -ne 1 -or $summary.Coverage -ne 'Partial' -or $summary.DeploymentStatus -ne 'Review') { throw "False success: $status" }
}
if ($offline[-1].Pending -ne $offline[-1].Projects -or $offline[-1].VersionStatus -ne 'Unknown') { throw 'Offline status' }

# A legacy-only root absent from existing JSON must remain visible until reconciled.
$extra = Join-Path $env:RUNNER_TEMP ([guid]::NewGuid().ToString())
[void][IO.Directory]::CreateDirectory("$extra/.git")
[IO.File]::AppendAllText($entry,"`r`n本機指定的專案根目錄為 $extra。`r`n")
$globalHash = (Get-FileHash $entry).Hash
$rootsHash = (Get-FileHash $rootFile).Hash
$conflictPlan = @(& $tool -DryRun)
$conflictCheck = @(& $tool -Check)
if ($conflictCheck[-1].ScanCoverage -ne 'Partial' -or $conflictPlan[-1].DeploymentStatus -ne 'Review') { throw 'Conflicting scope counted as complete' }
if ($conflictPlan[0].ScopeConflict -notcontains $extra -or $conflictCheck[0].GlobalEntry -or $conflictCheck[0].ScopeConflict -notcontains $extra) { throw 'Scope conflict hidden' }
foreach ($action in 'Update','Register') {
    $blocked = $false
    try {
        if ($action -eq 'Update') { & $tool } else { & "$checkout/tools/register-shared.ps1" -CodexHome $env:CODEX_HOME }
    } catch { $blocked = $_.Exception.Message -like 'Scope conflict*' }
    if (!$blocked -or (Get-FileHash $entry).Hash -ne $globalHash -or (Get-FileHash $rootFile).Hash -ne $rootsHash) { throw "Lost scope: $action" }
}
& $tool -Configure -ProjectRoot $extra
$merged = @(& $tool)
if ($merged[-1].Scope.Count -ne 3 -or $merged[-1].Scope -notcontains $extra -or [IO.File]::ReadAllText($entry).Contains($extra)) { throw 'Explicit reconciliation failed' }

# Make two valid future releases. Interrupt registration after the first fast-forward.
git -C $fixture restore --source=v1.1 --staged --worktree agents/weekly-report.md
git -C $fixture -c user.name=fixture -c user.email=test@example.com commit -qm restored
git -C $fixture tag v1.3
[IO.File]::AppendAllText("$fixture/agents/weekly-report.md","next release")
git -C $fixture add agents/weekly-report.md
git -C $fixture -c user.name=fixture -c user.email=test@example.com commit -qm newer
git -C $fixture tag v1.4
$version = 'v1.3'
[IO.File]::WriteAllText($entry,"# Keep`n$legacy")
$busy = [IO.File]::Open($entry,'Open','Read','Read')
$failed = $false
try { & $tool } catch { $failed = $true } finally { $busy.Dispose() }
if (!$failed -or ([IO.File]::ReadAllText($stateFile) | ConvertFrom-Json).Stage -ne 'Register') { throw 'Recovery fixture did not interrupt' }
$checkpoint = [IO.File]::ReadAllText($stateFile)
function Invoke-RestMethod {
    param($Uri)
    if ($Uri -like '*/tags/v1.3') { return [pscustomobject]@{tag_name='v1.3'} }
    if ($Uri -ne 'https://api.github.com/repos/gn00982591/AI-Developer-Playbook/releases/latest') { throw "Unexpected query: $Uri" }
    if ($noLatest) { throw 'Latest offline' }
    [pscustomobject]@{tag_name='v1.4'}
}
$noLatest = $true
$restored = @(& $tool)
if ($restored[-1].VersionStatus -ne 'Unknown' -or $restored[-1].DeploymentStatus -ne 'Review' -or
    (git -C $checkout rev-parse HEAD) -ne (git -C $fixture rev-parse v1.3)) { throw 'Recovery claimed current offline' }
# Replay the same interrupted checkpoint with a reachable, newer latest release.
[IO.File]::WriteAllText($stateFile,$checkpoint)
$noLatest = $false
$sequence = @(& $tool)
$passes = @($sequence | Where-Object { $_.UpdateStatus -eq 'Complete' })
if ($passes.Count -ne 2 -or $passes[0].TargetVersion -ne 'v1.3' -or $passes[0].LatestRelease -ne 'v1.4' -or
    $passes[0].VersionStatus -ne 'Outdated' -or $passes[0].RecoveryStatus -ne 'Restored' -or
    $passes[1].TargetVersion -ne 'v1.4' -or $sequence[-1].VersionStatus -ne 'Current' -or
    (git -C $checkout rev-parse HEAD) -ne (git -C $fixture rev-parse v1.4)) { throw 'Recovery skipped follow-up or reported stale release as current' }
if ((@(& $tool -Check)[0]).Pending) { throw 'Follow-up checkpoint left pending' }
[IO.File]::WriteAllText("$checkout/untracked.txt",'keep')
$blocked = $false
try { & "$checkout/tools/update-playbook.ps1" } catch { $blocked = $_.Exception.Message -like 'Expected clean*' }
if (!$blocked) { throw 'Dirty checkout not blocked' }

# Simulate unpinned cloud ancestors. Only the verified cloud directory is
# traversable, never the unpinned endpoint itself or an offline parent.
& {
    . "$checkout/tools/playbook-io.ps1"
    function Test-BookCloudTag([string]$Path) { return $Path -eq 'verified' }
    $parent = [pscustomobject]@{Attributes=0x430;LinkType=$null;FullName='verified';PSIsContainer=$true}
    if ((Get-BookReparseKind $parent $true) -ne 'Synced') { throw 'Cloud intermediary blocked' }
    if ((Get-BookReparseKind $parent $false) -ne 'Blocked') { throw 'Unpinned cloud endpoint allowed' }
    $parent.Attributes = 0x410
    if ((Get-BookReparseKind $parent $true) -ne 'Synced') { throw 'Unpinned cloud parent blocked' }
    $parent.FullName = 'unknown'
    if ((Get-BookReparseKind $parent $true) -ne 'Blocked') { throw 'Unknown tag allowed' }
    $parent.FullName = 'verified'
    foreach ($flags in 0x1410,0x40410,0x400410) {
        $parent.Attributes = $flags
        if ((Get-BookReparseKind $parent $true) -ne 'Blocked') { throw 'Cloud recall allowed' }
    }
    $parent.Attributes = 0x80410
    if ((Get-BookReparseKind $parent $false) -ne 'Synced') { throw 'Pinned endpoint blocked' }
    $parent.LinkType = 'SymbolicLink'
    if ((Get-BookReparseKind $parent $true) -ne 'Blocked') { throw 'Link accepted as cloud folder' }
}
$cases = Join-Path $env:RUNNER_TEMP ([guid]::NewGuid().ToString())
$real = Join-Path $cases 'real'
foreach ($sub in 'real/.git','real/.agents/skills','real/.claude','templates','other/.claude','other/.agents/skills') {
    [void][IO.Directory]::CreateDirectory((Join-Path $cases $sub))
}
[IO.File]::WriteAllText("$cases/templates/AGENTS.md",'ordinary project')
$null = New-Item -ItemType Junction -Path "$real/.claude/skills" -Target "$real/.agents/skills"
foreach ($copyName in '.maintenance','upstream') {
    $copy = Join-Path $cases $copyName
    foreach ($sub in 'templates','agents','tools','.git') { [void][IO.Directory]::CreateDirectory("$copy/$sub") }
    foreach ($fileName in 'templates/AGENTS.md','agents/core.md','tools/apply-preset.ps1') { [IO.File]::WriteAllText("$copy/$fileName",'marker') }
}
$inventory = @(& $scan -ProjectRoot $cases -SharedActive -Summary -VersionStatus Current)
$counts = $inventory[-1]
if ($counts.Projects -ne 2 -or $counts.Ignored -ne 3 -or $counts.Skipped -or $counts.ScanCoverage -ne 'Complete' -or
    $counts.IgnoredItems.Reason -notcontains 'InternalSkillJunction' -or $inventory.Project -notcontains $real) {
    throw "Unexpected project discovery: $($counts | ConvertTo-Json -Depth 4)"
}
$direct = @(& $scan -ProjectRoot "$copy/templates" -Summary)
if ($direct[-1].Projects -or $direct[-1].Ignored -ne 1) { throw 'Explicit Playbook template was counted' }
$null = New-Item -ItemType Junction -Path "$cases/other/.claude/skills" -Target "$real/.agents/skills"
$unsafe = @(& $scan -ProjectRoot $cases -Summary)
if ($unsafe[-1].Skipped -ne 1 -or $unsafe[-1].ScanCoverage -ne 'Partial') { throw 'Cross-project alias ignored' }

& "$PSScriptRoot/../../tests/monthly-release-check.ps1"

# Project discovery and cloud policy tests use isolated runner fixtures only.
& {
    $fixtureRoot = Join-Path $env:RUNNER_TEMP ([guid]::NewGuid().ToString())
    foreach ($sub in 'parent/group/app/.git','parent/custom/sub/.git','backup/b/.git','output/o/.git','closed/.git','moved/.git','plain/.git','bad','missing') {
        [void][IO.Directory]::CreateDirectory("$fixtureRoot/$sub")
    }
    [IO.File]::WriteAllText("$fixtureRoot/parent/AGENTS.md",'Use the global shared Playbook templates/AGENTS.md.')
    [IO.File]::WriteAllText("$fixtureRoot/parent/custom/AGENTS.md",'Use a project-specific source')
    foreach ($state in 'closed','moved') {
        [IO.File]::WriteAllText("$fixtureRoot/$state/AGENTS.md","<!-- playbook-status: $state -->")
    }
    [IO.File]::WriteAllText("$fixtureRoot/bad/AGENTS.md",'<!-- playbook-progress: bad.xlsx -->')
    [IO.File]::WriteAllText("$fixtureRoot/bad/bad.xlsx",'invalid')
    [IO.File]::WriteAllText("$fixtureRoot/missing/AGENTS.md",'<!-- playbook-progress: missing.xlsx -->')
    $rows = @(& $scan -ProjectRoot $fixtureRoot -Summary -SharedActive -VersionStatus Current)
    foreach ($reason in 'Closed','Moved','Backup','Output') {
        if ($reason -notin $rows[-1].IgnoredItems.Reason) { throw "Missing exclusion $reason" }
    }
    if ($rows[-1].Projects -ne 7 -or $rows[-1].Skipped -or
        !($rows | Where-Object { $_.EntryFormat -eq 'LegacyEnglish' -and $_.Weekly -eq 'Baseline' }) -or
        !($rows | Where-Object { $_.EntryOrigin -eq 'Inherited' -and $_.CentralEntry -and $_.Project.EndsWith('app') }) -or
        !($rows | Where-Object { $_.Mode -eq 'ParentReview' -and $_.NeedsReview }) -or
        !($rows | Where-Object { $_.Project -like '*plain' -and $_.EntryOrigin -eq 'Global' }) -or
        'FileUnavailable' -notin $rows[-1].FindingCounts.Name -or 'ToolUnresolved' -notin $rows[-1].FindingCounts.Name) {
        throw "Discovery classification: $($rows | ConvertTo-Json -Depth 5)"
    }
    $app = "$fixtureRoot/parent/group/app"
    $overlap = @(& $scan -ProjectRoot $app,"$fixtureRoot/parent" -SharedActive -VersionStatus Current -Summary)
    $child = @($overlap | Where-Object { $_.Project -like '*app' })
    if ($child.Count -ne 1 -or $child[0].EntryOrigin -ne 'Inherited' -or !$child[0].CentralEntry) { throw 'Overlapping roots lost inherited rules' }
    $entryFile = "$fixtureRoot/parent/AGENTS.md"
    [IO.File]::AppendAllText($entryFile,"`n<!-- playbook-progress: missing.xlsx -->")
    $withTracker = @(& $scan -ProjectRoot "$fixtureRoot/parent" -SharedActive -VersionStatus Current)
    if ($withTracker[0].EntryFormat -ne 'LegacyEnglish' -or 'FileUnavailable' -notin $withTracker[0].Findings) { throw 'Tracker changed routing' }
    $block = "<!-- shared-playbook:v1 -->`nShared`n<!-- /shared-playbook:v1 -->"
    [IO.File]::WriteAllText($entryFile,"$block`n$block")
    $duplicate = @(& $scan -ProjectRoot "$fixtureRoot/parent" -SharedActive -VersionStatus Current)
    if ($duplicate[0].CentralEntry -or !$duplicate[0].NeedsReview -or 'RuleMismatch' -notin $duplicate[0].Findings) { throw 'Ambiguous bridge accepted' }
    $absent = @(& $scan -ProjectRoot "$fixtureRoot/plain","$fixtureRoot/unknown" -Summary -VersionStatus Current)
    if ($absent[0].EntryOrigin -ne 'Missing' -or 'RuleMismatch' -notin $absent[0].Findings -or
        $absent[-1].ScanFailures[0].Category -ne 'FileUnavailable') { throw 'Missing vs inaccessible' }

    . "$checkout/tools/playbook-io.ps1"
    . "$checkout/tools/progress-audit.ps1"
    $main = '<!-- playbook-progress: main.xlsx -->'
    $filePath = "$fixtureRoot/main.xlsx"
    Copy-Item "$checkout/templates/project-progress.xlsx" $filePath
    $beforeHash = (Get-FileHash $filePath).Hash
    $denied = @(Get-DeclaredTrackers $fixtureRoot $main $true)
    if ($denied[0].Reason -ne 'NotPinned') { throw 'Unpinned workbook read' }
    $ambiguous = @(Get-DeclaredTrackers $fixtureRoot "$main`n<!-- playbook-progress: other.xlsx -->" $true)
    if ($ambiguous.Count -ne 2 -or @($ambiguous | Where-Object Reason -ne 'SyncedEntryOnly').Count) { throw 'Ambiguous workbook selection' }
    # Emulate only the pinned metadata bit. Keep the real path, access checks and workbook reader.
    function Get-Item($LiteralPath,[switch]$Force,$ErrorAction) {
        $node = Microsoft.PowerShell.Management\Get-Item -LiteralPath $LiteralPath -Force -ErrorAction Stop
        if ($node.FullName -eq [IO.Path]::GetFullPath($filePath)) {
            return [pscustomobject]@{FullName=$node.FullName; Attributes=0x80000; Length=$node.Length; PSIsContainer=$false; LinkType=$null}
        }
        $node
    }
    foreach ($sample in "~~~md`n$main`n~~~","    $main", ('```md' + "`n$main`n" + '```')) {
        if (@(Get-DeclaredTrackers $fixtureRoot $sample $true).Count) { throw 'Example triggered workbook access' }
    }
    $malformed = @(Get-DeclaredTrackers $fixtureRoot "$main`n<!-- playbook-progress: other.xlsx" $true)
    if ('InvalidDeclaration' -notin $malformed.Reason -or 'Match' -in $malformed.Status) { throw 'Malformed selection accepted' }
    $picked = @(Get-DeclaredTrackers $fixtureRoot "$main`n[Project Tracker](extra.xlsx)" $true)
    if ($picked.Count -ne 2 -or $picked[0].Reason -ne 'SyncedEntryOnly' -or $picked[1].Status -ne 'Match' -or
        (Get-FileHash $filePath).Hash -ne $beforeHash) { throw "Pinned audit: $($picked | ConvertTo-Json -Depth 4)" }
}
