# Read only. Never automate Excel, evaluate workbook formulas or resolve external links.
Add-Type -AssemblyName System.IO.Compression.FileSystem
$trackerColors = [ordered]@{Done='548235'; Failed='C00000'; 'In-processing'='BF8F00'; cancel='808080'}

function Read-TrackerXml($Archive, [string]$Name) {
    $part = $Archive.GetEntry($Name)
    if (!$part -or $part.Length -gt 33554432) { throw 'Missing or oversized workbook part' }
    $settings = [Xml.XmlReaderSettings]::new()
    $settings.XmlResolver = $null
    $settings.DtdProcessing = 'Prohibit'
    $settings.MaxCharactersInDocument = 33554432
    $stream = $part.Open()
    try {
        $reader = [Xml.XmlReader]::Create($stream,$settings)
        try {
            $doc = [Xml.XmlDocument]::new()
            $doc.XmlResolver = $null
            $doc.Load($reader)
            return $doc
        } finally { $reader.Dispose() }
    } finally { $stream.Dispose() }
}

function Get-TrackerText($Cell,$Strings) {
    if ($Cell.t -eq 's') {
        $index = [int]$Cell.v
        if ($index -lt 0 -or $index -ge $Strings.Count) { throw 'Invalid string reference' }
        return $Strings[$index]
    }
    if ($Cell.t -eq 'inlineStr') { return $Cell.InnerText }
    return [string]$Cell.v
}

function Get-TrackerColumnNumber([string]$Letters) {
    $number = 0
    foreach ($letter in $Letters.ToUpperInvariant().ToCharArray()) { $number = 26*$number + [int]$letter - 64 }
    return $number
}

# Keep overlaps visible even when one rule already covers the full range.
function Find-TrackerRules($Nodes,$Column,$First) {
    $number = Get-TrackerColumnNumber $Column
    foreach ($node in $Nodes) {
        foreach ($range in ($node.GetAttribute('sqref').Replace('$','') -split '\s+')) {
            if ($range -notmatch '^([A-Z]{1,3})(\d+)(?::([A-Z]{1,3})(\d+))?$') { throw 'Unsupported range' }
            $lo = Get-TrackerColumnNumber $Matches[1]
            $hi = if ($Matches[3]) { Get-TrackerColumnNumber $Matches[3] } else { $lo }
            $end = if ($Matches[4]) { [int]$Matches[4] } else { [int]$Matches[2] }
            if ($lo -le $number -and $hi -ge $number -and $end -ge $First) { $node; break }
        }
    }
}

function Test-TrackerSheet($Xml,$Strings,$Formats,[string]$Title) {
    $headers = @()
    $rows = $Xml.SelectNodes('/*[local-name()="worksheet"]/*[local-name()="sheetData"]/*[local-name()="row"]')
    $last = 0
    foreach ($row in $rows) {
        $n = [int]$row.r
        if ($n -le $last -or $n -gt 1048576) { throw 'Invalid row order' }
        $last = $n
        $seen = @{}
        foreach ($cell in $row.SelectNodes('./*[local-name()="c"]')) {
            if ($cell.r -notmatch '^([A-Z]{1,3})([1-9]\d*)$' -or [int]$Matches[2] -ne $n -or $seen[$cell.r]) { throw 'Invalid or duplicate cell address' }
            $seen[$cell.r] = $true
            $letter = $Matches[1]
            if ($n -le 2 -and (Get-TrackerText $cell $Strings).Trim() -in @('Status','狀態')) {
                $headers += [pscustomobject]@{Column=$letter; First=$n+1}
            }
        }
    }
    if (!$headers.Count) { return }
    if ($headers.Count -ne 1) { throw 'Ambiguous status header' }
    $col = $headers[0].Column
    $first = $headers[0].First
    $start = "$col$first"
    $scope = "${start}:${col}1048576"
    $issues = @()
    $dv = @(Find-TrackerRules ($Xml.SelectNodes('//*[local-name()="dataValidation"]')) $col $first)
    $cf = @(Find-TrackerRules ($Xml.SelectNodes('//*[local-name()="conditionalFormatting"]')) $col $first)
    if ($dv.Count -ne 1 -or $dv[0].sqref.Replace('$','') -ne $scope) { $issues += 'ValidationRange' }
    if ($dv.Count -ne 1 -or $dv[0].type -ne 'list' -or $dv[0].formula1 -cne '"Done,Failed,In-processing,cancel"' -or
        $dv[0].allowBlank -notin 'true','1' -or $dv[0].showDropDown -in 'true','1' -or
        $dv[0].showErrorMessage -notin 'true','1' -or ($dv[0].errorStyle -and $dv[0].errorStyle -ne 'stop')) { $issues += 'StatusList' }
    $observedColors = @()
    $rules = @()
    foreach ($block in $cf) {
        if ($block.sqref.Replace('$','') -ne $scope) { $issues += 'ColorRange' }
        $rules += @($block.cfRule)
    }
    if ($rules.Count -ne 4) { $issues += 'ColorRuleCount' }
    foreach ($key in $trackerColors.Keys) {
        $formula = $start + '="' + $key + '"'
        $rule = @($rules | Where-Object { $_.type -eq 'expression' -and ([string]$_.formula).TrimStart('=') -cin @($formula,('$'+$formula)) })
        $rgb = $null
        if ($rule.Count -eq 1 -and $rule[0].dxfId -match '^\d+
    }
    $invalid = 0
    foreach ($row in $rows) {
        if ([int]$row.r -lt $first) { continue }
        $cell = $row.SelectSingleNode('./*[local-name()="c" and @r="' + $col + $row.r + '"]')
        if (!$cell) { continue }
        $value = Get-TrackerText $cell $Strings
        if ($cell.f -or ($value -and $value -cnotin $trackerColors.Keys)) {
            $invalid++
            if ($invalid -le 10) { $issues += "StatusValue:$($cell.r)" }
        }
    }
    [pscustomobject]@{Sheet=$Title; ExpectedRange=$scope; LastRow=$last
        InvalidStatusCount=$invalid; ColorDifferences=$observedColors
        ValidationRanges=@($dv | ForEach-Object { $_.sqref }); ColorRanges=@($cf | ForEach-Object { $_.sqref })
        Issues=@($issues | Sort-Object -Unique)}
}

function Get-TrackerSheets([string]$Path) {
    $zip = [IO.Compression.ZipFile]::OpenRead($Path)
    try {
        if ($zip.Entries.Count -gt 1024 -or ($zip.Entries | Measure-Object Length -Sum).Sum -gt 67108864) { throw 'Workbook exceeds audit limits' }
        $names = @{}
        foreach ($part in $zip.Entries) {
            if ($names[$part.FullName]) { throw 'Duplicate workbook part' }
            $names[$part.FullName] = $true
        }
        $book = Read-TrackerXml $zip 'xl/workbook.xml'
        $rels = Read-TrackerXml $zip 'xl/_rels/workbook.xml.rels'
        $styles = Read-TrackerXml $zip 'xl/styles.xml'
        $formats = $styles.SelectNodes('//*[local-name()="dxfs"]/*[local-name()="dxf"]')
        $strings = @()
        if ($zip.GetEntry('xl/sharedStrings.xml')) {
            $sst = Read-TrackerXml $zip 'xl/sharedStrings.xml'
            $strings = @($sst.SelectNodes('//*[local-name()="si"]') | ForEach-Object { $_.InnerText })
        }
        foreach ($sheet in $book.SelectNodes('//*[local-name()="sheets"]/*[local-name()="sheet"]')) {
            $rid = $sheet.GetAttribute('id','http://schemas.openxmlformats.org/officeDocument/2006/relationships')
            $link = @($rels.Relationships.Relationship | Where-Object { $_.Id -ceq $rid })
            if (!$rid -or $link.Count -ne 1 -or $link[0].TargetMode -eq 'External') { throw 'Invalid sheet link' }
            if ($link[0].Type -like '*/chartsheet') { continue }
            $target = $link[0].Target -replace '^/xl/',''
            if ($target -notmatch '^worksheets/[^/\\:]+\.xml$') { throw 'Unsupported worksheet location' }
            $xml = Read-TrackerXml $zip "xl/$target"
            Test-TrackerSheet $xml $strings $formats $sheet.GetAttribute('name')
        }
    } finally { $zip.Dispose() }
}

function Get-TrackerAudit([string]$Root,[string]$Relative) {
    $report = [ordered]@{File=$Relative; Status='Review'; Reason='UnsafePath'; Sheets=@()}
    try {
        if ($Relative -notmatch '\.xlsx$' -or $Relative -match '[:*?]|(^|[\\/])\.\.([\\/]|$)' -or [IO.Path]::IsPathRooted($Relative)) { return [pscustomobject]$report }
        $basePath = [IO.Path]::GetFullPath($Root).TrimEnd('\')+'\'
        $full = [IO.Path]::GetFullPath([IO.Path]::Combine($basePath,$Relative))
        if (!$full.StartsWith($basePath,[StringComparison]::OrdinalIgnoreCase) -or (Get-BookPathKind $full) -eq 'Blocked') { return [pscustomobject]$report }
        $report.Reason = 'MissingOrUnavailable'
        $fileInfo = Get-Item -LiteralPath $full -Force -ErrorAction Stop
        if ($fileInfo.PSIsContainer -or $fileInfo.Length -gt 67108864) { return [pscustomobject]$report }
        $report.Reason = 'UnreadableOrInvalid'
        $report.Sheets = @(Get-TrackerSheets $full)
        $report.Reason = 'NoStatusHeader'
        if ($report.Sheets.Count) {
            $report.Reason = ''
            $report.Status = if (@($report.Sheets | Where-Object { $_.Issues.Count }).Count) { 'Different' } else { 'Match' }
        }
    } catch { Write-Verbose "Workbook audit: $_" }
    [pscustomobject]$report
}

function Get-DeclaredTrackers([string]$Root,[string]$Text,[bool]$EntryOnly) {
    # Only inspect local project declarations. No wildcard search or external paths.
    $files = @(foreach ($m in [regex]::Matches($Text,'(?im)^\s*<!--\s*playbook-progress:\s*(.+?)\s*-->\s*$')) { $m.Groups[1].Value.Trim() }
        foreach ($m in [regex]::Matches($Text,'(?i)\[[^\]\r\n]*(?:主管進度表|專案進度|進度追蹤表|Project Tracker)[^\]\r\n]*\]\(<?([^>\r\n]+?\.xlsx)>?\)')) {
            $m.Groups[1].Value
        })
    foreach ($file in $files | Sort-Object -Unique) {
        if ($EntryOnly) { [pscustomobject]@{File=$file;Status='Review';Reason='SyncedEntryOnly';Sheets=@()} }
        else { Get-TrackerAudit $Root $file }
    }
}
 -and [int]$rule[0].dxfId -lt $Formats.Count) {
            $rgb = $Formats[[int]$rule[0].dxfId].font.color.rgb
        }
        if ($rgb -ne ('FF'+$trackerColors[$key])) {
            $issues += "Color:$key"
            $observedColors += [pscustomobject]@{Status=$key; ExpectedRGB=$trackerColors[$key]; ActualARGB=$rgb}
        }
    }
    foreach ($row in $rows) {
        if ([int]$row.r -lt $first) { continue }
        $cell = $row.SelectSingleNode('./*[local-name()="c" and @r="' + $col + $row.r + '"]')
        if (!$cell) { continue }
        $value = Get-TrackerText $cell $Strings
        if ($cell.f -or ($value -and $value -cnotin $trackerColors.Keys)) { $issues += "StatusValue:$($cell.r)"; break }
    }
    [pscustomobject]@{Sheet=$Title; ExpectedRange=$scope; LastRow=$last
        ValidationRanges=@($dv | ForEach-Object { $_.sqref }); ColorRanges=@($cf | ForEach-Object { $_.sqref })
        Issues=@($issues | Sort-Object -Unique)}
}

function Get-TrackerSheets([string]$Path) {
    $zip = [IO.Compression.ZipFile]::OpenRead($Path)
    try {
        if ($zip.Entries.Count -gt 1024 -or ($zip.Entries | Measure-Object Length -Sum).Sum -gt 67108864) { throw 'Workbook exceeds audit limits' }
        $names = @{}
        foreach ($part in $zip.Entries) {
            if ($names[$part.FullName]) { throw 'Duplicate workbook part' }
            $names[$part.FullName] = $true
        }
        $book = Read-TrackerXml $zip 'xl/workbook.xml'
        $rels = Read-TrackerXml $zip 'xl/_rels/workbook.xml.rels'
        $styles = Read-TrackerXml $zip 'xl/styles.xml'
        $formats = $styles.SelectNodes('//*[local-name()="dxfs"]/*[local-name()="dxf"]')
        $strings = @()
        if ($zip.GetEntry('xl/sharedStrings.xml')) {
            $sst = Read-TrackerXml $zip 'xl/sharedStrings.xml'
            $strings = @($sst.SelectNodes('//*[local-name()="si"]') | ForEach-Object { $_.InnerText })
        }
        foreach ($sheet in $book.SelectNodes('//*[local-name()="sheets"]/*[local-name()="sheet"]')) {
            $rid = $sheet.GetAttribute('id','http://schemas.openxmlformats.org/officeDocument/2006/relationships')
            $link = @($rels.Relationships.Relationship | Where-Object { $_.Id -ceq $rid })
            if (!$rid -or $link.Count -ne 1 -or $link[0].TargetMode -eq 'External') { throw 'Invalid sheet link' }
            if ($link[0].Type -like '*/chartsheet') { continue }
            $target = $link[0].Target -replace '^/xl/',''
            if ($target -notmatch '^worksheets/[^/\\:]+\.xml$') { throw 'Unsupported worksheet location' }
            $xml = Read-TrackerXml $zip "xl/$target"
            Test-TrackerSheet $xml $strings $formats $sheet.GetAttribute('name')
        }
    } finally { $zip.Dispose() }
}

function Get-TrackerAudit([string]$Root,[string]$Relative) {
    $report = [ordered]@{File=$Relative; Status='Review'; Reason='UnsafePath'; Sheets=@()}
    try {
        if ($Relative -notmatch '\.xlsx$' -or $Relative -match '[:*?]|(^|[\\/])\.\.([\\/]|$)' -or [IO.Path]::IsPathRooted($Relative)) { return [pscustomobject]$report }
        $basePath = [IO.Path]::GetFullPath($Root).TrimEnd('\')+'\'
        $full = [IO.Path]::GetFullPath([IO.Path]::Combine($basePath,$Relative))
        if (!$full.StartsWith($basePath,[StringComparison]::OrdinalIgnoreCase) -or (Get-BookPathKind $full) -eq 'Blocked') { return [pscustomobject]$report }
        $report.Reason = 'MissingOrUnavailable'
        $fileInfo = Get-Item -LiteralPath $full -Force -ErrorAction Stop
        if ($fileInfo.PSIsContainer -or $fileInfo.Length -gt 67108864) { return [pscustomobject]$report }
        $report.Reason = 'UnreadableOrInvalid'
        $report.Sheets = @(Get-TrackerSheets $full)
        $report.Reason = 'NoStatusHeader'
        if ($report.Sheets.Count) {
            $report.Reason = ''
            $report.Status = if (@($report.Sheets | Where-Object { $_.Issues.Count }).Count) { 'Different' } else { 'Match' }
        }
    } catch { Write-Verbose "Workbook audit: $_" }
    [pscustomobject]$report
}

function Get-DeclaredTrackers([string]$Root,[string]$Text,[bool]$EntryOnly) {
    # Only inspect local project declarations. No wildcard search or external paths.
    $files = @(foreach ($m in [regex]::Matches($Text,'(?im)^\s*<!--\s*playbook-progress:\s*(.+?)\s*-->\s*$')) { $m.Groups[1].Value.Trim() }
        foreach ($m in [regex]::Matches($Text,'(?i)\[[^\]\r\n]*(?:主管進度表|專案進度|進度追蹤表|Project Tracker)[^\]\r\n]*\]\(<?([^>\r\n]+?\.xlsx)>?\)')) {
            $m.Groups[1].Value
        })
    foreach ($file in $files | Sort-Object -Unique) {
        if ($EntryOnly) { [pscustomobject]@{File=$file;Status='Review';Reason='SyncedEntryOnly';Sheets=@()} }
        else { Get-TrackerAudit $Root $file }
    }
}
