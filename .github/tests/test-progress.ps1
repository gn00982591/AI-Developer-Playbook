$ErrorActionPreference = 'Stop'
$VerbosePreference = 'Continue'
$root = Join-Path $env:RUNNER_TEMP ([guid]::NewGuid().ToString())
[void][IO.Directory]::CreateDirectory($root)
$check = (Resolve-Path ./tools/check-progress.ps1).Path
$source = (Resolve-Path ./templates/project-progress.xlsx).Path
function Assert-Book($path,$expected) {
    $before = Get-FileHash -LiteralPath $path
    $stamp = (Get-Item -LiteralPath $path).LastWriteTimeUtc
    $r = & $check -Path $path
    if ($r.Status -ne $expected) { throw ($r | ConvertTo-Json -Depth 6) }
    if ($before.Hash -ne (Get-FileHash -LiteralPath $path).Hash -or $stamp -ne (Get-Item -LiteralPath $path).LastWriteTimeUtc) { throw 'Audit wrote workbook' }
    $r
}
$fresh = Join-Path $root 'new tracker.xlsx'
Copy-Item $source $fresh
$new = Assert-Book $fresh 'Match'
if ($new.Sheets.Count -ne 1 -or $new.Sheets[0].Sheet -ne '專案進度') { throw 'Instruction sheet treated as tracker' }

function Set-FixturePart($name,$part,$edit) {
    $zip = [IO.Compression.ZipFile]::Open($name,'Update')
    try {
        $s = $zip.GetEntry($part).Open()
        try {
            $text = [IO.StreamReader]::new($s).ReadToEnd()
            $bytes = [Text.Encoding]::UTF8.GetBytes((& $edit $text))
            $s.Position = 0
            $s.Write($bytes,0,$bytes.Length)
            $s.SetLength($bytes.Length)
        } finally { $s.Dispose() }
    } finally { $zip.Dispose() }
}
$old = Join-Path $root 'old.xlsx'
Copy-Item $fresh $old
$one = 'xl/worksheets/sheet1.xml'
Set-FixturePart $old $one { param($s) $s.Replace('J3:J1048576','J3:J30').Replace('In-processing,cancel','In-processing') }
$legacy = Assert-Book $old 'Different'
foreach ($issue in 'ValidationRange','StatusList','ColorRange') {
    if ($issue -notin $legacy.Sheets[0].Issues) { throw "Undetected: $issue" }
}
$multi = Join-Path $root 'multi.xlsx'
Copy-Item $fresh $multi
$zip = [IO.Compression.ZipFile]::OpenRead($fresh)
try { $xml = [IO.StreamReader]::new($zip.GetEntry($one).Open()).ReadToEnd() } finally { $zip.Dispose() }
Set-FixturePart $multi 'xl/worksheets/sheet2.xml' {
    param($s)
    ($xml -replace '<x:tableParts.*?</x:tableParts>','').Replace('狀態','Status').Replace('J3:J1048576','J3:J228')
}
$two = Assert-Book $multi 'Different'
if ($two.Sheets.Count -ne 2 -or $two.Sheets[0].Issues.Count -or !$two.Sheets[1].Issues.Count) { throw 'Multi-sheet results lost' }
# A direct paste can bypass validation. Check all rows, including the last one.
$pasted = Join-Path $root 'pasted.xlsx'
Copy-Item $fresh $pasted
Set-FixturePart $pasted $one {
    param($s)
    $s.Replace('</x:sheetData>','<x:row r="31"><x:c r="J31" t="str"><x:v>Cancel</x:v></x:c></x:row><x:row r="1048576"><x:c r="J1048576" t="str"><x:v>Pending</x:v></x:c></x:row></x:sheetData>')
}
$pasteReport = Assert-Book $pasted 'Different'
if ($pasteReport.Sheets[0].InvalidStatusCount -ne 2 -or 'StatusValue:J1048576' -notin $pasteReport.Sheets[0].Issues) { throw 'Pasted value missed' }
$overlap = Join-Path $root 'overlap.xlsx'
Copy-Item $fresh $overlap
Set-FixturePart $overlap $one {
    param($s)
    $s.Replace('<x:dataValidations count="1">','<x:dataValidations count="2"><x:dataValidation type="list" sqref="J31:J50"><x:formula1>"Y,N"</x:formula1></x:dataValidation>')
}
$overlapReport = Assert-Book $overlap 'Different'
if ('ValidationRange' -notin $overlapReport.Sheets[0].Issues) { throw 'Overlap missed' }
# Status column can move independently of the workbook language.
$other = Join-Path $root 'column.xlsx'
Copy-Item $fresh $other
Set-FixturePart $other $one {
    param($s)
    $s.Replace('狀態','placeholder').Replace('備註','Status').Replace('J3:J1048576','K3:K1048576').Replace('J3="','K3="')
}
$alt = Assert-Book $other 'Match'
if ($alt.Sheets[0].ExpectedRange -ne 'K3:K1048576') { throw 'Incorrect column' }
$bad = Join-Path $root 'bad.xlsx'
Copy-Item $fresh $bad
Set-FixturePart $bad 'xl/styles.xml' { param($s) $s.Replace('FF808080','FF000000') }
$color = Assert-Book $bad 'Different'
if ($color.Sheets[0].ColorDifferences[0].ActualARGB -ne 'FF000000' -or 'Color:cancel' -notin $color.Sheets[0].Issues) { throw 'Wrong gray missed' }
Set-FixturePart $bad $one { param($s) $s.Replace('r="J3"','r="J4"') }
$null = Assert-Book $bad 'Review'
[IO.File]::WriteAllText($bad,'damaged')
$null = Assert-Book $bad 'Review'
[IO.File]::WriteAllText("$root/AGENTS.md","<!-- playbook-progress: new tracker.xlsx -->`n[主管進度表](<old.xlsx>)`n<!-- playbook-progress: ../outside.xlsx -->")
$scan = @(& ./tools/check-deployment.ps1 -ProjectRoot $root -Summary -SharedActive -VersionStatus Current)
if ($scan[-1].ProgressTemplate.Status -ne 'Match' -or $scan[-1].ProgressDifferences -ne 1 -or $scan[-1].ProgressUnverified -ne 1 -or
    $scan[0].ProgressWorkbooks.Count -ne 3 -or !$scan[0].NeedsReview) { throw ($scan | ConvertTo-Json -Depth 8) }
. ./tools/playbook-io.ps1
. ./tools/progress-audit.ps1
$blocked = Get-DeclaredTrackers $root '<!-- playbook-progress: old.xlsx -->' $true
if ($blocked.Reason -ne 'NotPinned' -or $blocked.Sheets.Count) { throw 'Explicit unpinned tracker must remain unread' }
$blocked = Get-DeclaredTrackers $root '[Project Tracker](old.xlsx)' $true
if ($blocked.Reason -ne 'SyncedEntryOnly') { throw 'Synced entry traversal' }
'Progress audit passed'

# Mixed coverage must not produce a false Match.
$mix = Join-Path $root 'mixed.xlsx'
Copy-Item $multi $mix
Set-FixturePart $mix 'xl/worksheets/sheet2.xml' { param($s) $s.Replace('>Status<','>Phase<') }
$unresolved = Assert-Book $mix Review
if ($unresolved.ExpectedSheets -ne 2 -or $unresolved.CheckedSheets -ne 1 -or $unresolved.PendingSheets -ne 1 -or
    $unresolved.Reason -ne 'MissingHeader') { throw ($unresolved | ConvertTo-Json -Depth 6) }
if ($new.SkippedCount -ne 1 -or $new.SkippedSheets[0].Reason -ne 'Instructions') { throw 'Skipped sheets not accounted for' }
$late = Join-Path $root 'late.xlsx'
Copy-Item $fresh $late
Set-FixturePart $late $one {
    param($s)
    $s.Replace('狀態','Old').Replace('J3:J1048576','J4:J1048576').Replace('J3="','J4="') -replace '<x:c r="J3" [^>]*/>','<x:c r="J3" t="str"><x:v>Status</x:v></x:c>'
}
$third = Assert-Book $late Match
if ($third.Sheets[0].ExpectedRange -ne 'J4:J1048576') { throw 'Third row header' }
$custom = Join-Path $root 'custom.xlsx'
Copy-Item $late $custom
Set-FixturePart $custom $one { param($s) $s.Replace('>Status<','>Phase<').Replace('J4="Done"','( "Done" = $J4 )') }
Set-FixturePart $custom 'xl/styles.xml' { param($s) $s.Replace('FF808080','FF123456') }
$null = Assert-Book $custom Review
$profile = '{"File":"custom.xlsx","Sheet":"專案進度","Cell":"J3","Header":"Phase","Approval":"Approved template 1","Colors":{"Done":"548235","Failed":"C00000","In-processing":"BF8F00","cancel":"123456"}}'
$customReport = & $check -Path $custom -SheetProfile (ConvertFrom-Json $profile)
if ($customReport.Status -ne 'ApprovedCustom') { throw ($customReport | ConvertTo-Json -Depth 6) }
$mismatch = & $check -Path $custom -SheetProfile (ConvertFrom-Json $profile.Replace('123456','999999'))
if ($mismatch.Status -ne 'Different') { throw 'Approved custom color drift missed' }
$missingSheet = & $check -Path $fresh -SheetProfile (ConvertFrom-Json $profile.Replace('專案進度','absent'))
if ($missingSheet.Reason -ne 'MissingConfiguredSheet') { throw 'Missing declared sheet' }
$themeFile = Join-Path $root 'theme.xlsx'
Copy-Item $fresh $themeFile
Set-FixturePart $themeFile 'xl/styles.xml' { param($s) $s.Replace('rgb="FF808080"','theme="4"') }
Set-FixturePart $themeFile 'xl/theme/theme1.xml' { param($s) $s -replace '<a:accent1>.*?</a:accent1>','<a:accent1><a:srgbClr val="808080"/></a:accent1>' }
$null = Assert-Book $themeFile Match
Set-FixturePart $themeFile 'xl/styles.xml' { param($s) $s.Replace('theme="4"','theme="4" tint="0.5"') }
$null = Assert-Book $themeFile Review
$handle = [IO.File]::Open($fresh,'Open','Read','None')
try {
    $locked = & $check -Path $fresh
    if ($locked.Reason -ne 'Locked') { throw ($locked | ConvertTo-Json -Depth 4) }
} finally { $handle.Dispose() }
if ((& $check -Path "$root/absent.xlsx").Reason -ne 'Missing') { throw 'Missing file' }
if ((Get-TrackerFailure ([Management.Automation.ErrorRecord]::new([UnauthorizedAccessException]::new(),'test','PermissionDenied',$null))) -ne 'AccessDenied') { throw 'Permission diagnosis' }
$fake = [pscustomobject]@{LinkType=$null;Attributes=0;FullName='fake'}
if ((Get-TrackerAccess $fake Synced $true) -ne 'NotPinned') { throw 'Unpinned allowed' }
$fake.Attributes=0x80000
if ((Get-TrackerAccess $fake Synced $false) -ne 'SyncedEntryOnly' -or (Get-TrackerAccess $fake Synced $true) -ne 'Allowed') { throw 'Automatic sync traversal' }
foreach ($flags in 0x81000,0xC0000,0x480000,0x180000) {
    $fake.Attributes=$flags
    if ((Get-TrackerAccess $fake Synced $true) -eq 'Allowed') { throw 'Cloud recall allowed' }
}
$fake.LinkType='SymbolicLink'; $fake.Attributes=0x80000
if ((Get-TrackerAccess $fake Synced $true) -eq 'Allowed') { throw 'Link followed' }
$targetDir = Join-Path $root 'linked'
$null = New-Item -ItemType Junction -Path $targetDir -Target (Split-Path $source)
if ((& $check -Path "$targetDir/project-progress.xlsx").Reason -ne 'UnsafePath') { throw 'Junction traversal' }
$clean = Join-Path $root 'clean'
[void][IO.Directory]::CreateDirectory($clean)
Copy-Item $custom $clean
[IO.File]::WriteAllText("$clean/AGENTS.md","<!-- playbook-sheet: $profile -->")
[IO.File]::WriteAllText("$root/AGENTS.md","<!-- playbook-progress: bad.xlsx -->`n<!-- playbook-progress: mixed.xlsx -->")
$batch = @(& ./tools/check-deployment.ps1 -ProjectRoot $root -Summary -SharedActive -VersionStatus Current)
if ($batch[-1].ProgressApproved -ne 1 -or $batch[-1].ProgressUnverified -ne 2 -or $batch[-1].ProgressSheets.Pending -ne 1 -or
    'ApprovedCustom' -notin $batch.ProgressStatus) { throw ($batch | ConvertTo-Json -Depth 9) }
'Advanced progress audit passed'
# Real shared-string headers and cells, and equivalent cellIs formula.
$sharedBook = Join-Path $root 'strings.xlsx'
Copy-Item $fresh $sharedBook
Set-FixturePart $sharedBook 'xl/sharedStrings.xml' {
    param($s)
    '<sst xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main"><si><t>Status</t></si><si><t>Done</t></si></sst>'
}
Set-FixturePart $sharedBook $one {
    param($s)
    $s = $s -replace '<x:c r="J2" [^>]*>.*?</x:c>','<x:c r="J2" t="s"><x:v>0</x:v></x:c>'
    $s = $s -replace '<x:c r="J3" [^>]*/>','<x:c r="J3" t="s"><x:v>1</x:v></x:c>'
    $s.Replace('type="expression" priority="1"','type="cellIs" operator="equal" priority="1"').Replace('J3="Done"','"Done"')
}
$null = Assert-Book $sharedBook Match
$oldCloudRoot = $env:OneDrive
try {
    $env:OneDrive = $root
    if ((Get-BookPathKind $fresh) -ne 'Synced') { throw 'Sync fixture is not active' }
    $auto = Get-TrackerAudit $root 'new tracker.xlsx'
    if ($auto.Reason -ne 'SyncedEntryOnly') { throw "Unexpected sync result $($auto.Reason)" }
    if ((& $check -Path $fresh).Reason -ne 'NotPinned') { throw 'Explicit sync path without pin' }
} finally { $env:OneDrive = $oldCloudRoot }
if ((Get-DeclaredTrackers $root '<!-- playbook-sheet: invalid -->' $false).Reason -ne 'InvalidProfile') { throw 'Malformed profile accepted' }
'Profile, shared string and sync path regressions passed'
