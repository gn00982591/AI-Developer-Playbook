$ErrorActionPreference = 'Stop'
$Repo = (Get-Item -LiteralPath (Join-Path $PSScriptRoot '../..')).FullName
$TempRoot = (Get-Item -LiteralPath ([IO.Path]::GetTempPath())).FullName
$Sandbox = Join-Path $TempRoot ('playbook-snapshot-test-' + [Guid]::NewGuid().ToString('N'))
[IO.Directory]::CreateDirectory($Sandbox) | Out-Null
$Project = Join-Path $Sandbox 'sample project [test]'
$Book = Join-Path $Sandbox 'installed'
$Sync = Join-Path $Book 'tools/apply-preset.ps1'
$Target = Join-Path $Project '.ai-rules'

function Check([bool]$Condition, [string]$Message) {
    if (-not $Condition) { throw $Message }
}

function Files-In([string]$Directory) {
    foreach ($File in (Get-ChildItem -LiteralPath $Directory -File -Force -Recurse | Sort-Object FullName)) {
        $File.FullName.Substring($Directory.Length + 1) + '=' + (Get-FileHash -LiteralPath $File.FullName).Hash
    }
}

function Expect-Failure([scriptblock]$Operation) {
    $Failed = $false
    try { & $Operation } catch { $Failed = $true }
    Check $Failed 'Expected an error'
}

try {
    [IO.Directory]::CreateDirectory($Project) | Out-Null
    [IO.Directory]::CreateDirectory((Join-Path $Book 'tools')) | Out-Null
    [IO.Directory]::CreateDirectory((Join-Path $Book 'docs')) | Out-Null
    Copy-Item -LiteralPath (Join-Path $Repo 'tools/apply-preset.ps1') -Destination $Sync
    foreach ($Part in @('agents', 'presets', 'docs/security')) {
        Copy-Item -LiteralPath (Join-Path $Repo $Part) -Destination (Join-Path $Book $Part) -Recurse
    }
    # Both new and existing projects must point management and development to the shared rules.
    $EntryProject = Join-Path $Sandbox 'entry project [test]'
    $InstalledBook = Join-Path $EntryProject '.agents/AI-Developer-Playbook'
    [IO.Directory]::CreateDirectory((Split-Path -Parent $InstalledBook)) | Out-Null
    Copy-Item -LiteralPath $Book -Destination $InstalledBook -Recurse
    Copy-Item -LiteralPath (Join-Path $Repo 'templates') -Destination $InstalledBook -Recurse
    Copy-Item -LiteralPath (Join-Path $Repo 'docs/Main_Spec_Workflow.md') -Destination (Join-Path $InstalledBook 'docs')
    $Installer = Join-Path $InstalledBook 'tools/install-project.ps1'
    Copy-Item -LiteralPath (Join-Path $Repo 'tools/install-project.ps1') -Destination $Installer
    Copy-Item -LiteralPath (Join-Path $Repo 'tools/playbook-io.ps1') -Destination (Join-Path $InstalledBook 'tools/playbook-io.ps1')
    $ProjectRules = Join-Path $EntryProject 'AGENTS.md'
    $Marker = '<!-- ai-developer-playbook:document-maintenance -->'
    $MainSpecMarker = '<!-- ai-developer-playbook:main-specs -->'
    $MainSpecGuide = '.agents/AI-Developer-Playbook/docs/Main_Spec_Workflow.md'
    & $Installer -ProjectPath $EntryProject
    $NewRules = [IO.File]::ReadAllText($ProjectRules)
    Check ($NewRules.Contains($Marker)) 'New project is missing the document maintenance entry'
    Check ($NewRules.Contains($MainSpecMarker) -and $NewRules.Contains($MainSpecGuide)) 'New project is missing the main specification entry'
    Check (Test-Path -LiteralPath (Join-Path $EntryProject $MainSpecGuide) -PathType Leaf) 'Main specification guide is missing'

    $ExistingRules = "# Existing project`nTracker: project.xlsx`n"
    [IO.File]::WriteAllText($ProjectRules, $ExistingRules)
    & $Installer -ProjectPath $EntryProject
    $UpdatedRules = [IO.File]::ReadAllText($ProjectRules)
    Check ($UpdatedRules.StartsWith($ExistingRules)) 'Installation changed project-specific settings'
    Check ([regex]::Matches($UpdatedRules, [regex]::Escape($Marker)).Count -eq 1) 'Expected one shared maintenance entry'
    Check ([regex]::Matches($UpdatedRules, [regex]::Escape($MainSpecMarker)).Count -eq 1) 'Expected one main specification entry'
    Check ($UpdatedRules.Contains($MainSpecGuide)) 'Existing project is missing the main specification guide reference'
    & $Installer -ProjectPath $EntryProject
    Check ([IO.File]::ReadAllText($ProjectRules) -ceq $UpdatedRules) 'Repeated installation changed the registered rules'

    $Presets = Get-ChildItem -LiteralPath (Join-Path $Book 'presets') -Filter '*.md'
    foreach ($Item in $Presets) {
        & $Sync -Preset $Item.BaseName -ProjectPath $Project
        $Expected = @(foreach ($Line in (Get-Content -LiteralPath $Item.FullName -Encoding UTF8)) {
            if ($Line -match '`(agents/[^`]+\.md)`') {
                $File = Get-Item -LiteralPath (Join-Path $Book $Matches[1])
                $Rule = [IO.File]::ReadAllText($File.FullName).Replace('](../docs/security/', '](security/')
                $Copied = [IO.File]::ReadAllText((Join-Path $Target $File.Name))
                Check ($Copied -ceq $Rule) "Snapshot content differs for $($File.Name)"
                foreach ($Link in [regex]::Matches($Copied, '\]\((security/[^)#]+)(?:#[^)]*)?\)')) {
                    Check (Test-Path -LiteralPath (Join-Path $Target $Link.Groups[1].Value) -PathType Leaf) 'Missing snapshot security topic'
                }
                $File.Name
            }
        }) | Sort-Object -Unique
        $Actual = @(Get-ChildItem -LiteralPath $Target -File | ForEach-Object Name)
        Check (@(Compare-Object $Expected $Actual).Count -eq 0) "Rules differ for $($Item.BaseName)"
        if ($Item.BaseName -in @('new-feature', 'bug-fix', 'sql-change')) {
            Check ($Actual -contains 'dotnet.md') "Missing .NET rules in $($Item.BaseName) Snapshot"
        }
        Check (@(Compare-Object @(Files-In (Join-Path $Book 'docs/security')) @(Files-In (Join-Path $Target 'security'))).Count -eq 0) 'Security topics differ'
    }
    & $Sync -Preset 'review-lite' -ProjectPath $Project
    $Before = @(Files-In $Target)
    foreach ($Module in @('apply.md', 'testing.md', 'dotnet.md')) {
        Check (-not (Test-Path -LiteralPath (Join-Path $Target $Module))) 'Unexpected review-lite module'
        Check (Test-Path -LiteralPath (Join-Path $Book "agents/$Module") -PathType Leaf) 'Missing fallback module'
    }

    [IO.File]::WriteAllText((Join-Path $Book 'presets/broken.md'), '- `agents/core.md`' + [Environment]::NewLine + '- `agents/zz-missing.md`')
    Expect-Failure { & $Sync -Preset 'broken' -ProjectPath $Project }
    Check (@(Compare-Object $Before @(Files-In $Target)).Count -eq 0) 'Failed staging changed the active rules'

    $LockPath = Join-Path $Project '.ai-rules.sync.lock'
    $Held = [IO.FileStream]::new($LockPath, [IO.FileMode]::OpenOrCreate, [IO.FileAccess]::ReadWrite,
        [IO.FileShare]::None, 4096, [IO.FileOptions]::DeleteOnClose)
    try { Expect-Failure { & $Sync -Preset 'bug-fix' -ProjectPath $Project } } finally { $Held.Dispose() }
    Check (@(Compare-Object $Before @(Files-In $Target)).Count -eq 0) 'A second writer changed the snapshot'

    # Recreate an interrupted rename with only the previous snapshot and an incomplete new directory.
    $Work = Join-Path $Project '.ai-rules.sync'
    [IO.Directory]::CreateDirectory((Join-Path $Work 'new')) | Out-Null
    [IO.File]::WriteAllText((Join-Path $Work 'owner'), 'AI-Developer-Playbook snapshot v1')
    $Previous = Join-Path $Work 'previous'
    Check ((Get-Item -LiteralPath $Target -Force).Parent.FullName -eq $Project) 'Unexpected fixture source'
    Check ((Get-Item -LiteralPath $Work -Force).Parent.FullName -eq $Project) 'Unexpected fixture destination'
    [IO.Directory]::Move($Target, $Previous)
    Expect-Failure { & $Sync -Preset 'broken' -ProjectPath $Project }
    Check (@(Compare-Object $Before @(Files-In $Target)).Count -eq 0) 'Previous snapshot was not restored'
    [IO.Directory]::CreateDirectory($Work) | Out-Null  # Interruption just before writing the owner marker.
    & $Sync -Preset 'bug-fix' -ProjectPath $Project
    Check (Test-Path -LiteralPath (Join-Path $Target 'testing.md') -PathType Leaf) 'Retry did not install bug-fix'
    Check (-not (Test-Path -LiteralPath $Work)) 'Transaction directory left behind'
    Write-Host "Passed on PowerShell $($PSVersionTable.PSVersion): all $($Presets.Count) presets, fallback, failed copy, concurrent writer, interrupted replacement and retry."
} finally {
    $Owned = Get-Item -LiteralPath $Sandbox -Force
    if ($Owned.Parent.FullName.TrimEnd([IO.Path]::DirectorySeparatorChar) -eq $TempRoot.TrimEnd([IO.Path]::DirectorySeparatorChar) -and
        $Owned.Name -match '^playbook-snapshot-test-[0-9a-f]{32}$') {
        [IO.Directory]::Delete($Owned.FullName, $true)
    }
}
