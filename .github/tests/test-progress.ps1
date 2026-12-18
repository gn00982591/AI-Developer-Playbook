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
. ./tools/progress-audit.ps1
$blocked = Get-DeclaredTrackers $root '<!-- playbook-progress: old.xlsx -->' $true
if ($blocked.Reason -ne 'SyncedEntryOnly') { throw 'Synced entry traversal' }
'Progress audit passed'
