$ErrorActionPreference = 'Stop'
$root = Join-Path $env:RUNNER_TEMP ([guid]::NewGuid().ToString())
[void][IO.Directory]::CreateDirectory($root)
python .github/tests/progress_fixtures.py $root
if ($LASTEXITCODE) { throw 'Fixture generation failed' }
function Measure-TrackerCase($name,$status,$reason) {
    $path = Join-Path $root "$name.xlsx"
    $before = (Get-FileHash $path).Hash
    $watch = [Diagnostics.Stopwatch]::StartNew()
    $r = & ./tools/check-progress.ps1 -Path $path
    $watch.Stop()
    $peak = [math]::Round([Diagnostics.Process]::GetCurrentProcess().PeakWorkingSet64/1MB,1)
    Write-Host "TRACKER_CASE $name status=$($r.Status) reason=$($r.Reason) ms=$($watch.ElapsedMilliseconds) peakMiB=$peak"
    if ($r.Status -ne $status -or $r.Reason -ne $reason) { throw ($r | ConvertTo-Json -Depth 6) }
    if ($watch.Elapsed.TotalSeconds -gt 150 -or $peak -gt 1024) { throw 'Exceeded resource budget' }
    if ((Get-FileHash $path).Hash -ne $before) { throw 'Workbook changed' }
    return $r
}
foreach ($size in 10000,50000,100000) {
    $result = Measure-TrackerCase $size Different ''
    $last = $size + 2
    if ($result.Sheets[0].LastRow -ne $last -or $result.Sheets[0].InvalidStatusCount -ne 1 -or
        "StatusValue:J$last" -notin $result.Sheets[0].Issues) { throw 'Tail status missed' }
}
$wide = Measure-TrackerCase wide Different ''
if ($wide.Sheets[0].InvalidStatusCount -ne 1 -or 'StatusValue:J50002' -notin $wide.Sheets[0].Issues) { throw 'Wide row missed' }
foreach ($name in 'physical','xml0','expanded0','entries0') { $null = Measure-TrackerCase $name Match '' }
$null = Measure-TrackerCase xml1 Review XmlLimit
$null = Measure-TrackerCase expanded1 Review ExpandedLimit
$null = Measure-TrackerCase entries1 Review EntryLimit
$null = Measure-TrackerCase oversize Review PackageLimit
$batch = @(& ./tools/check-progress.ps1 -Path "$root/oversize.xlsx","$root/10000.xlsx","$root/entries0.xlsx")
if (($batch.Status -join ',') -ne 'Review,Different,Match') { throw 'Failure leaked across workbooks' }
