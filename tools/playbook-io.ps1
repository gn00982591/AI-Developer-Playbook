# Shared by the installed and standalone Windows entry points.
# Query metadata only. Windows Cloud Files tags are 0x9000001A through
# 0x9000F01A in increments of 0x1000. Never trust a folder name alone.
function Test-BookCloudTag([string]$Path) {
    try {
        $utility = Join-Path $env:SystemRoot 'System32/fsutil.exe'
        $lines = @(& $utility reparsepoint query $Path 2>$null)
        if ($LASTEXITCODE -ne 0) { return $false }
        $tag = [regex]::Match(($lines -join "`n"),'(?i)\b0x[0-9a-f]{8}\b')
        return $tag.Success -and $tag.Value -match '(?i)^0x9000[0-9a-f]01a\z'
    } catch { return $false }
}
function Get-BookReparseKind($Item,[bool]$Ancestor) {
    if ($Item.LinkType -or ([int]$Item.Attributes -band 0x441000)) { return 'Blocked' }
    if ($Item.Attributes -band 0x80000) { return 'Synced' }
    if ($Ancestor -and $Item.PSIsContainer -and (Test-BookCloudTag $Item.FullName)) { return 'Synced' }
    return 'Blocked'
}
function Get-BookPathKind([string]$Path) {
    $full = [IO.Path]::GetFullPath($Path)
    if ($full.StartsWith('\\')) { return 'Blocked' }
    $kind = 'Local'
    $leaf = $full.TrimEnd('\')
    $cursor = [IO.Path]::GetPathRoot($full)
    foreach ($segment in $full.Substring($cursor.Length).Split([char]'\')) {
        if (!$segment) { continue }
        $cursor = [IO.Path]::Combine($cursor,$segment)
        if (!(Test-Path -LiteralPath $cursor -ErrorAction Stop)) { break }
        $item = Get-Item -LiteralPath $cursor -Force -ErrorAction Stop
        if ($item.LinkType -or ([int]$item.Attributes -band 0x441000)) { return 'Blocked' }
        if ($item.Attributes -band [IO.FileAttributes]::ReparsePoint) {
            $kind = Get-BookReparseKind $item ($cursor -ne $leaf)
            if ($kind -eq 'Blocked') { return 'Blocked' }
        }
    }
    foreach ($sync in $env:OneDrive,$env:OneDriveCommercial,$env:OneDriveConsumer) {
        if ($sync -and ($full + '\').StartsWith($sync.TrimEnd('\')+'\',[StringComparison]::OrdinalIgnoreCase)) { $kind = 'Synced' }
    }
    return $kind
}
function Enter-BookLock {
    $sid = [Security.Principal.WindowsIdentity]::GetCurrent().User.Value
    $mutex = [Threading.Mutex]::new($false,"Global\AI-Developer-Playbook-$sid")
    try { $owned = $mutex.WaitOne(0) } catch [Threading.AbandonedMutexException] { $owned = $true }
    if (!$owned) { $mutex.Dispose(); throw 'Playbook update already running. Retry after it finishes.' }
    return $mutex
}
function Exit-BookLock($Lock) {
    if ($null -ne $Lock) { $Lock.ReleaseMutex(); $Lock.Dispose() }
}
function Save-BookText {
    param([string]$Path,[string]$Text,[Text.Encoding]$Encoding=[Text.UTF8Encoding]::new($false),
        [switch]$Backup,[string]$Expected,[switch]$NewOnly)
    $Path = [IO.Path]::GetFullPath($Path)
    $kind = Get-BookPathKind $Path
    if ($kind -eq 'Blocked') { throw "Unavailable or linked destination: $Path" }
    $folder = [IO.Path]::GetDirectoryName($Path)
    $name = [IO.Path]::GetFileName($Path)
    if ($kind -eq 'Synced') {
        $folder = $env:PLAYBOOK_WORK_ROOT
        if (!$folder) { $folder = Join-Path ([Environment]::GetFolderPath('LocalApplicationData')) 'AI-Developer-Playbook/work' }
        if (![IO.Path]::IsPathRooted($folder) -or (Get-BookPathKind $folder) -ne 'Local' -or
            [IO.Path]::GetPathRoot($folder) -ne [IO.Path]::GetPathRoot($Path)) { throw 'Set PLAYBOOK_WORK_ROOT to a local non-synced directory on the destination volume.' }
        $folder = Join-Path $folder 'entry-migration'
        if ((Get-BookPathKind $folder) -ne 'Local') { throw 'Invalid migration workspace' }
    }
    [void][IO.Directory]::CreateDirectory($folder)
    $prefix = Join-Path $folder "$name.$([guid]::NewGuid())"
    $tmp = "$prefix.tmp"
    $bak = "$prefix.bak"
    try {
        [IO.File]::WriteAllText($tmp,$Text,$Encoding)
        if ([IO.File]::ReadAllText($tmp,$Encoding) -cne $Text) { throw "Invalid staged file: $Path" }
        if ([IO.File]::Exists($Path)) {
            $actual = [IO.File]::ReadAllText($Path,$Encoding)
            if ($NewOnly -or ($PSBoundParameters.ContainsKey('Expected') -and $actual -cne $Expected)) { throw "Concurrent change: $Path" }
            if ($actual -ceq $Text) { return }
            [IO.File]::Replace($tmp,$Path,$bak)
        } else {
            if ($PSBoundParameters.ContainsKey('Expected')) { throw "Original removed: $Path" }
            [IO.File]::Move($tmp,$Path)
        }
        if ([IO.File]::ReadAllText($Path,$Encoding) -cne $Text) { throw "Verify $Path against $bak before retry" }
        if ([IO.File]::Exists($bak)) {
            if ($Backup) {
                if (Get-Variable BookBackupPaths -ErrorAction SilentlyContinue) { $BookBackupPaths.Add($bak) }
                Write-Information "Backup: $bak" -InformationAction Continue }
            else { [IO.File]::Delete($bak) }
        }
    } finally { if ([IO.File]::Exists($tmp)) { [IO.File]::Delete($tmp) } }
}
