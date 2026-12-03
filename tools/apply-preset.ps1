param (
    [Parameter(Mandatory = $true)]
    [string]$Preset,

    [Parameter(Mandatory = $true)]
    [string]$ProjectPath
)

$ErrorActionPreference = 'Stop'
$PlaybookRoot = Split-Path -Parent $PSScriptRoot
$Project = Get-Item -LiteralPath $ProjectPath -Force
if (-not $Project.PSIsContainer) { throw "Project must be a directory: $ProjectPath" }
$ProjectRoot = $Project.FullName
$PresetPath = Join-Path $PlaybookRoot "presets/$Preset.md"
$SecuritySource = Join-Path $PlaybookRoot 'docs/security'
$Target = Join-Path $ProjectRoot '.ai-rules'
$Work = Join-Path $ProjectRoot '.ai-rules.sync'
$Stage = Join-Path $Work 'new'
$Previous = Join-Path $Work 'previous'
$Marker = Join-Path $Work 'owner'
$Owner = 'AI-Developer-Playbook snapshot v1'

function Test-SnapshotDirectory([string]$Path, [string]$Parent) {
    if (-not (Test-Path -LiteralPath $Path)) { return $false }
    $Item = Get-Item -LiteralPath $Path -Force
    if (-not $Item.PSIsContainer -or $Item.Parent.FullName -ne $Parent -or
        $Item.LinkType -in @('Junction', 'SymbolicLink')) {
        throw "Unexpected snapshot directory: $Path"
    }
    return $true
}

function Remove-WorkDirectory([string]$Path) {
    if ($Path -notin @($Stage, $Previous)) { throw "Unexpected working path: $Path" }
    if (Test-SnapshotDirectory $Path $Work) {
        [IO.Directory]::Delete($Path, $true)
    }
}

function Confirm-Copy([string]$Source, [string]$Copy) {
    if ((Get-FileHash -LiteralPath $Source -Algorithm SHA256).Hash -ne
        (Get-FileHash -LiteralPath $Copy -Algorithm SHA256).Hash) {
        throw "Snapshot copy differs from source: $Source"
    }
}

# One writer per project. Closing the handle releases the lock even if this process exits.
$LockPath = Join-Path $ProjectRoot '.ai-rules.sync.lock'
$Lock = [IO.FileStream]::new($LockPath, [IO.FileMode]::OpenOrCreate, [IO.FileAccess]::ReadWrite,
    [IO.FileShare]::None, 4096, [IO.FileOptions]::DeleteOnClose)
$Owned = $false
try {
    if (-not (Test-SnapshotDirectory $Work $ProjectRoot)) {
        [IO.Directory]::CreateDirectory($Work) | Out-Null
    }
    if ([IO.Directory]::GetFileSystemEntries($Work).Length -eq 0) {
        [IO.File]::WriteAllText($Marker, $Owner)
    }
    if (-not [IO.File]::Exists($Marker) -or [IO.File]::ReadAllText($Marker) -ne $Owner) {
        throw "Snapshot workspace has an unknown owner: $Work"
    }
    $Owned = $true

    # A process may have stopped between the two directory renames.
    $HasTarget = Test-SnapshotDirectory $Target $ProjectRoot
    if (Test-SnapshotDirectory $Previous $Work) {
        if ($HasTarget) { Remove-WorkDirectory $Previous }
        else { [IO.Directory]::Move($Previous, $Target) }
    }
    Remove-WorkDirectory $Stage
    [IO.Directory]::CreateDirectory($Stage) | Out-Null

    $AgentFiles = foreach ($Line in (Get-Content -LiteralPath $PresetPath -Encoding UTF8)) {
        if ($Line -match '`(agents/[^`]+\.md)`') { $Matches[1] }
    }
    $AgentFiles = @($AgentFiles | Sort-Object -Unique)
    if (-not $AgentFiles.Count) { throw "No agent rules in preset: $PresetPath" }
    foreach ($AgentFile in $AgentFiles) {
        $Source = Join-Path $PlaybookRoot $AgentFile
        $Copy = Join-Path $Stage (Split-Path -Leaf $AgentFile)
        if ([IO.File]::Exists($Copy)) { throw "Two preset rules use the same filename: $Copy" }
        Copy-Item -LiteralPath $Source -Destination $Copy -Force
        Confirm-Copy $Source $Copy
        # Snapshot security topics live alongside the flattened rule files.
        $Original = [IO.File]::ReadAllText($Copy)
        $Rendered = $Original.Replace('](../docs/security/', '](security/')
        if ($Rendered -cne $Original) {
            [IO.File]::WriteAllText($Copy, $Rendered)
            if ([IO.File]::ReadAllText($Copy) -cne $Rendered) { throw "Snapshot rule differs: $Copy" }
        }
    }

    if (-not (Test-Path -LiteralPath (Join-Path $SecuritySource 'README.md') -PathType Leaf)) {
        throw "Security workflow index missing: $SecuritySource"
    }
    $SecurityCopy = Join-Path $Stage 'security'
    Copy-Item -LiteralPath $SecuritySource -Destination $SecurityCopy -Recurse -Force
    foreach ($File in (Get-ChildItem -LiteralPath $SecuritySource -File -Recurse -Force)) {
        $Relative = $File.FullName.Substring($SecuritySource.Length + 1)
        Confirm-Copy $File.FullName (Join-Path $SecurityCopy $Relative)
    }

    if (Test-SnapshotDirectory $Target $ProjectRoot) { [IO.Directory]::Move($Target, $Previous) }
    [IO.Directory]::Move($Stage, $Target)
} finally {
    try {
        if ($Owned) {
            if (Test-SnapshotDirectory $Previous $Work) {
                if (Test-SnapshotDirectory $Target $ProjectRoot) { Remove-WorkDirectory $Previous }
                else { [IO.Directory]::Move($Previous, $Target) }
            }
            Remove-WorkDirectory $Stage
            if (@([IO.Directory]::GetFileSystemEntries($Work)).Count -eq 1) {
                [IO.File]::Delete($Marker)
                [IO.Directory]::Delete($Work)
            }
        }
    } finally {
        $Lock.Dispose()
    }
}
Write-Host "Preset 套用完成：$Preset"
Write-Host "Rules：$Target"
