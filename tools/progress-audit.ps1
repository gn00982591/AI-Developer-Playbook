# Read only. Never automate Excel, evaluate workbook formulas or resolve external links.
Add-Type -AssemblyName System.IO.Compression.FileSystem
$trackerColors = [ordered]@{Done='548235'; Failed='C00000'; 'In-processing'='BF8F00'; cancel='808080'}


function Open-TrackerReader($Archive,[string]$Name) {
    $part = $Archive.GetEntry($Name)
    if (!$part) { throw 'MissingPart' }
    if ($part.Length -gt 32MB) { throw 'XmlLimit' }
    $settings = [Xml.XmlReaderSettings]::new()
    $settings.CloseInput = $true
    $settings.XmlResolver = $null
    $settings.DtdProcessing = 'Prohibit'
    $settings.MaxCharactersInDocument = 32MB
    $stream = $part.Open()
    try { return [Xml.XmlReader]::Create($stream,$settings) }
    catch { $stream.Dispose(); throw }
}

function Read-TrackerXml($Archive,[string]$Name) {
    $reader = Open-TrackerReader $Archive $Name
    try {
        $doc = [Xml.XmlDocument]::new()
        $doc.XmlResolver = $null
        $doc.Load($reader)
        return $doc
    } finally { $reader.Dispose() }
}

function Get-TrackerFailure($ErrorRecord) {
    $e = $ErrorRecord.Exception.GetBaseException()
    if ($e -is [UnauthorizedAccessException] -or ($e.HResult -band 65535) -eq 5) { return 'AccessDenied' }
    if ($e -is [IO.FileNotFoundException] -or $e -is [IO.DirectoryNotFoundException] -or
        $ErrorRecord.CategoryInfo.Category -eq 'ObjectNotFound') { return 'Missing' }
    if (($e.HResult -band 65535) -in 32,33) { return 'Locked' }
    if ($e.Message -in 'PackageLimit','ExpandedLimit','EntryLimit','XmlLimit','CellLimit','RuleLimit',
        'MissingPart','InvalidCell','InvalidXml','AmbiguousHeader','UnsupportedRange','InvalidProfile',
        'MissingHeader','UnsupportedSheet','SharedStringLimit','AuditTimeout') { return $e.Message }
    if ($e -is [Xml.XmlException]) { return 'InvalidXml' }
    if ($e -is [IO.InvalidDataException]) { return 'InvalidPackage' }
    if ($e -is [IO.IOException]) { return 'ReadError' }
    return 'UnreadableOrInvalid'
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
            if ($range -notmatch '^([A-Z]{1,3})(\d+)(?::([A-Z]{1,3})(\d+))?$') { throw 'UnsupportedRange' }
            $lo = Get-TrackerColumnNumber $Matches[1]
            $hi = if ($Matches[3]) { Get-TrackerColumnNumber $Matches[3] } else { $lo }
            $end = if ($Matches[4]) { [int]$Matches[4] } else { [int]$Matches[2] }
            if ($lo -le $number -and $hi -ge $number -and $end -ge $First) { $node; break }
        }
    }
}


function Get-TrackerPalette($Zip,$Rels) {
    $theme = @{}
    $rel = @($Rels.Relationships.Relationship | Where-Object { $_.Type -like '*/theme' })
    if ($rel.Count -ne 1 -or $rel[0].TargetMode -eq 'External') { return $theme }
    $path = $rel[0].Target -replace '^/xl/',''
    if ($path -notmatch '^theme/[^/\\:]+\.xml$') { return $theme }
    $xml = Read-TrackerXml $Zip "xl/$path"
    $scheme = $xml.SelectSingleNode('//*[local-name()="clrScheme"]')
    $order = 'lt1','dk1','lt2','dk2','accent1','accent2','accent3','accent4','accent5','accent6','hlink','folHlink'
    if ($scheme) {
        foreach ($entry in $scheme.ChildNodes) {
            $index = [array]::IndexOf($order,$entry.LocalName)
            $rgb = if ($entry.srgbClr) { $entry.srgbClr.val } elseif ($entry.sysClr) { $entry.sysClr.lastClr }
            if ($index -ge 0 -and $rgb -match '^[a-f0-9]{6}$') { $theme[[string]$index] = 'FF'+$rgb }
        }
    }
    return $theme
}

function Test-TrackerFormula($Rule,$Start,$Value) {
    # Accept equivalent direct comparisons only. Never evaluate formulas.
    $literal = [regex]::Escape('"'+$Value+'"')
    $ref = '\$?' + $Start
    if ($Rule.type -eq 'cellIs' -and $Rule.operator -eq 'equal') {
        return ([string]$Rule.formula).Trim() -cmatch ('^=?\s*'+$literal+'$')
    }
    if ($Rule.type -ne 'expression') { return $false }
    $formula = ([string]$Rule.formula).Trim() -replace '^=\s*',''
    if ($formula.StartsWith('(') -and $formula.EndsWith(')')) { $formula = $formula.Substring(1,$formula.Length-2).Trim() }
    return $formula -cmatch ('^(?:'+$ref+'\s*=\s*'+$literal+'|'+$literal+'\s*=\s*'+$ref+')$')
}

function Get-TrackerPolicy($Policy) {
    if (!$Policy) { return $trackerColors }
    if ($Policy.Approval -isnot [string] -or !$Policy.Approval.Trim() -or
        $Policy.Sheet -isnot [string] -or !$Policy.Sheet.Trim() -or $Policy.Cell -cnotmatch '^[A-Z]{1,3}[1-9]\d{0,6}$' -or
        !$Policy.Header -or $Policy.Header -isnot [string]) { throw 'InvalidProfile' }
    if (!$Policy.PSObject.Properties['Colors']) { return $trackerColors }
    $colors = [ordered]@{}
    foreach ($prop in $Policy.Colors.PSObject.Properties) {
        if ($prop.Name -notmatch '^[\p{L}\p{N} _.-]{1,50}$' -or $prop.Name.Trim() -cne $prop.Name -or
            $prop.Value -notmatch '^[a-f0-9]{6}$') { throw 'InvalidProfile' }
        $colors.Add($prop.Name,([string]$prop.Value).ToUpperInvariant())
    }
    if ($colors.Count -lt 2 -or $colors.Count -gt 16 -or ($colors.Keys -join ',').Length -gt 255) { throw 'InvalidProfile' }
    return $colors
}

# Stream rows once. Keep only a current cell, the status rules and bounded diagnostics.
function Test-TrackerSheet($Reader,$Strings,$Formats,[string]$Title,$Theme,$Policy,$Budget) {
    $colors = Get-TrackerPolicy $Policy
    $col = ''
    $last = $invalid = $first = $checkedCells = 0
    $issues = @()
    $labels = @{}
    $rulesDoc = [Xml.XmlDocument]::new()
    $rulesDoc.XmlResolver = $null
    $validation = [Collections.Generic.List[object]]::new()
    $formatting = [Collections.Generic.List[object]]::new()
    $seen = [Collections.Generic.HashSet[string]]::new()
    $header = if ($Policy) { @($Policy.Header) } else { @('Status','狀態') }
    $isSheet = $false
    while ($Reader.Read()) {
        if ($Reader.NodeType -ne [Xml.XmlNodeType]::Element) { continue }
        $tag = $Reader.LocalName
        if ($tag -eq 'worksheet' -and $Reader.Depth -eq 0) { $isSheet = $true }
        if ($tag -eq 'row' -and $Reader.Depth -eq 2) {
            $n = [int]$Reader.GetAttribute('r')
            if ($n -le $last -or $n -gt 1048576) { throw 'InvalidCell' }
            if ($Budget.Elapsed.TotalSeconds -gt 120) { throw 'AuditTimeout' }
            $last = $n
            $seen.Clear()
            continue
        }
        if ($tag -eq 'dataValidation' -or $tag -eq 'conditionalFormatting') {
            if (($validation.Count+$formatting.Count) -ge 4096) { throw 'RuleLimit' }
            $sub = $Reader.ReadSubtree()
            try { [void]$sub.Read(); $node = $rulesDoc.ReadNode($sub) } finally { $sub.Dispose() }
            if ($tag -eq 'dataValidation') { $validation.Add($node) } else { $formatting.Add($node) }
            continue
        }
        if ($tag -ne 'c' -or $Reader.Depth -ne 3) { continue }
        if (++$checkedCells -gt 1500000) { throw 'CellLimit' }
        $address = $Reader.GetAttribute('r')
        if ($address -cnotmatch '^([A-Z]{1,3})([1-9]\d*)$' -or [int]$Matches[2] -ne $last -or !$seen.Add($address)) { throw 'InvalidCell' }
        $letter = $Matches[1]
        $candidate = if ($Policy) { $address -ceq $Policy.Cell } else { $last -le 20 }
        $statusCell = $col -and $letter -eq $col -and $last -ge $first
        if (!$candidate -and !$statusCell) { continue }
        $sub = $Reader.ReadSubtree()
        try { [void]$sub.Read(); $cell = $rulesDoc.ReadNode($sub) } finally { $sub.Dispose() }
        $value = Get-TrackerText $cell $Strings
        if ($last -eq 1 -and $letter -in 'A','B','C') { $labels[$letter] = $value }
        if ($candidate -and $value.Trim() -in $header) {
            if ($col) { throw 'AmbiguousHeader' }
            $col = $letter
            $first = $last+1
            continue
        }
        if ($statusCell -and ($cell.SelectSingleNode('./*[local-name()="f"]') -or ($value -and $value -cnotin $colors.Keys))) {
            $invalid++
            if ($invalid -le 10) { $issues += "StatusValue:$address" }
        }
    }
    if (!$isSheet) { throw 'InvalidXml' }
    if (!$col) {
        if (!$Policy -and $Title -eq '填寫規範' -and $labels.A -eq '欄位' -and $labels.B -eq '欄寬' -and $labels.C -eq '定義／填寫規則') {
            return [pscustomobject]@{Sheet=$Title; Status='Skipped'; Reason='Instructions'}
        }
        throw 'MissingHeader'
    }
    if ($first -gt 1048576 -or (Get-TrackerColumnNumber $col) -gt 16384) { throw 'InvalidCell' }
    $start = "$col$first"
    $scope = "${start}:${col}1048576"
    $dv = @(Find-TrackerRules $validation $col $first)
    $cf = @(Find-TrackerRules $formatting $col $first)
    $list = '"' + ($colors.Keys -join ',') + '"'
    if ($dv.Count -ne 1 -or $dv[0].sqref.Replace('$','') -ne $scope) { $issues += 'ValidationRange' }
    if ($dv.Count -ne 1 -or $dv[0].type -ne 'list' -or $dv[0].formula1 -cne $list -or
        $dv[0].allowBlank -notin 'true','1' -or $dv[0].showDropDown -in 'true','1' -or
        $dv[0].showErrorMessage -notin 'true','1' -or ($dv[0].errorStyle -and $dv[0].errorStyle -ne 'stop')) { $issues += 'StatusList' }
    $observedColors = @()
    $rules = [Collections.Generic.List[object]]::new()
    foreach ($block in $cf) {
        if ($block.sqref.Replace('$','') -ne $scope) { $issues += 'ColorRange' }
        foreach ($item in $block.cfRule) { $rules.Add($item) }
    }
    if ($rules.Count -ne $colors.Count) { $issues += 'ColorRuleCount' }
    foreach ($key in $colors.Keys) {
        $rule = @($rules | Where-Object { Test-TrackerFormula $_ $start $key })
        $rgb = $null
        if ($rule.Count -eq 1 -and $rule[0].dxfId -match '^\d+$' -and [int]$rule[0].dxfId -lt $Formats.Count) {
            $color = $Formats[[int]$rule[0].dxfId].font.color
            if ($color -and (!$color.tint -or $color.tint -eq '0')) {
                $rgb = if ($color.rgb) { $color.rgb } elseif ($null -ne $color.theme) { $Theme[[string]$color.theme] }
            }
            if (!$rgb) { $issues += 'UnresolvedColor' }
        }
        if ($rgb -ne ('FF'+$colors[$key])) {
            $issues += "Color:$key"
            $observedColors += [pscustomobject]@{Status=$key; ExpectedRGB=$colors[$key]; ActualARGB=$rgb}
        }
    }
    $status = if ('UnresolvedColor' -in $issues) { 'Review' } elseif ($issues.Count) { 'Different' } elseif ($Policy) { 'ApprovedCustom' } else { 'Match' }
    [pscustomobject]@{Sheet=$Title; ExpectedRange=$scope; LastRow=$last; Status=$status
        Reason=if ($status -eq 'Review') { 'UnresolvedColor' } else { '' }
        Profile=if ($Policy) { 'Project' } else { 'Standard' }
        InvalidStatusCount=$invalid; ColorDifferences=$observedColors
        ValidationRanges=@($dv | ForEach-Object { $_.sqref }); ColorRanges=@($cf | ForEach-Object { $_.sqref })
        Issues=@($issues | Sort-Object -Unique)}
}

function Get-TrackerSheets([string]$Path,$Profiles) {
    $budget = [Diagnostics.Stopwatch]::StartNew()
    $zip = [IO.Compression.ZipFile]::OpenRead($Path)
    try {
        if ($zip.Entries.Count -gt 1024) { throw 'EntryLimit' }
        if (($zip.Entries | Measure-Object Length -Sum).Sum -gt 64MB) { throw 'ExpandedLimit' }
        $names = @{}
        foreach ($part in $zip.Entries) {
            if ($names[$part.FullName]) { throw 'Duplicate workbook part' }
            if ($part.FullName -match '\.(xml|rels)$' -and $part.Length -gt 32MB) { throw 'XmlLimit' }
            $names[$part.FullName] = $true
        }
        $book = Read-TrackerXml $zip 'xl/workbook.xml'
        $rels = Read-TrackerXml $zip 'xl/_rels/workbook.xml.rels'
        $styles = Read-TrackerXml $zip 'xl/styles.xml'
        $formats = $styles.SelectNodes('//*[local-name()="dxfs"]/*[local-name()="dxf"]')
        $theme = Get-TrackerPalette $zip $rels
        $strings = [Collections.Generic.List[string]]::new()
        if ($zip.GetEntry('xl/sharedStrings.xml')) {
            $sst = Open-TrackerReader $zip 'xl/sharedStrings.xml'
            $doc = [Xml.XmlDocument]::new()
            $doc.XmlResolver = $null
            try {
                while ($sst.Read()) {
                    if ($sst.NodeType -eq 'Element' -and $sst.LocalName -eq 'si') {
                        if ($strings.Count -ge 500000) { throw 'SharedStringLimit' }
                        $sub = $sst.ReadSubtree()
                        try { [void]$sub.Read(); $strings.Add($doc.ReadNode($sub).InnerText) } finally { $sub.Dispose() }
                    }
                }
            } finally { $sst.Dispose() }
        }
        $titles = @{}
        $targets = @{}
        foreach ($sheet in $book.SelectNodes('//*[local-name()="sheets"]/*[local-name()="sheet"]')) {
            $title = $sheet.GetAttribute('name')
            if (!$title -or $titles[$title]) { throw 'InvalidXml' }
            $titles[$title] = $true
            try {
                $profile = @($Profiles | Where-Object { $_ -and $_.Sheet -eq $title })
                if ($profile.Count -gt 1) { throw 'InvalidProfile' }
                $rid = $sheet.GetAttribute('id','http://schemas.openxmlformats.org/officeDocument/2006/relationships')
                $link = @($rels.Relationships.Relationship | Where-Object { $_.Id -ceq $rid })
                if (!$rid -or $link.Count -ne 1 -or $link[0].TargetMode -eq 'External') { throw 'UnsupportedSheet' }
                if ($link[0].Type -like '*/chartsheet' -and !$profile.Count) {
                    [pscustomobject]@{Sheet=$title;Status='Skipped';Reason='Chart'}
                    continue
                }
                $target = $link[0].Target -replace '^/xl/',''
                if ($link[0].Type -notlike '*/worksheet' -or $target -notmatch '^worksheets/[^/\\:]+\.xml$' -or $targets[$target]) { throw 'UnsupportedSheet' }
                $targets[$target] = $true
                if ($budget.Elapsed.TotalSeconds -gt 120) { throw 'AuditTimeout' }
                $reader = Open-TrackerReader $zip "xl/$target"
                try { Test-TrackerSheet $reader $strings $formats $title $theme $profile[0] $budget }
                finally { $reader.Dispose() }
            } catch {
                [pscustomobject]@{Sheet=$title;Status='Review';Reason=(Get-TrackerFailure $_)}
            }
        }
        foreach ($profile in $Profiles) {
            if (!$profile.Sheet -or !$titles[[string]$profile.Sheet]) {
                [pscustomobject]@{Sheet=$profile.Sheet;Status='Review';Reason='MissingConfiguredSheet'}
            }
        }
    } finally { $zip.Dispose() }
}

function Get-TrackerAccess($Item,[string]$Kind,[bool]$Explicit) {
    $flags = [int]$Item.Attributes
    if ($Item.LinkType -or ($flags -band 0x441000) -or $Kind -eq 'Blocked') { return 'UnsafePath' }
    if ($Kind -eq 'Synced' -or ($flags -band 0x400)) {
        if (!$Explicit) { return 'SyncedEntryOnly' }
        if (!($flags -band 0x80000) -or ($flags -band 0x100000)) { return 'NotPinned' }
        if (($flags -band 0x400) -and !(Test-BookCloudTag $Item.FullName)) { return 'UnknownCloudTag' }
    }
    return 'Allowed'
}

function Get-TrackerAudit([string]$Root,[string]$Relative,[switch]$Explicit,$Profiles,[switch]$RequirePinned) {
    $report = [ordered]@{File=$Relative; Status='Review'; Reason='UnsafePath'; Sheets=@(); SkippedSheets=@()
        ExpectedSheets=0; CheckedSheets=0; SkippedCount=0; PendingSheets=0; DifferentSheets=0; ApprovedSheets=0}
    try {
        if ($Relative -match '(^|[\\/])\.ai-output([\\/]|$)') { return [pscustomobject]$report }
        if ($Relative -notmatch '\.xlsx$' -or $Relative -match '[:*?]|(^|[\\/])\.\.([\\/]|$)' -or [IO.Path]::IsPathRooted($Relative)) { return [pscustomobject]$report }
        $basePath = [IO.Path]::GetFullPath($Root).TrimEnd('\')+'\'
        $full = [IO.Path]::GetFullPath([IO.Path]::Combine($basePath,$Relative))
        if (!$full.StartsWith($basePath,[StringComparison]::OrdinalIgnoreCase)) { return [pscustomobject]$report }
        $kind = Get-BookPathKind $full
        if ($kind -eq 'Blocked') { return [pscustomobject]$report }
        $fileInfo = Get-Item -LiteralPath $full -Force -ErrorAction Stop
        if ($RequirePinned) { $kind = 'Synced' }
        $access = Get-TrackerAccess $fileInfo $kind $Explicit.IsPresent
        if ($access -ne 'Allowed') { $report.Reason = $access; return [pscustomobject]$report }
        if ($fileInfo.PSIsContainer) { return [pscustomobject]$report }
        if ($fileInfo.Length -gt 64MB) { throw 'PackageLimit' }
        $all = @(Get-TrackerSheets $full $Profiles)
        $report.SkippedSheets = @($all | Where-Object Status -eq 'Skipped')
        $report.SkippedCount = $report.SkippedSheets.Count
        $report.Sheets = @($all | Where-Object Status -ne 'Skipped')
        $report.ExpectedSheets = $report.Sheets.Count
        $pending = @($report.Sheets | Where-Object Status -eq 'Review')
        $report.PendingSheets = $pending.Count
        $report.CheckedSheets = $report.ExpectedSheets - $pending.Count
        $report.DifferentSheets = @($report.Sheets | Where-Object Status -eq 'Different').Count
        $report.ApprovedSheets = @($report.Sheets | Where-Object Status -eq 'ApprovedCustom').Count
        if (!$report.ExpectedSheets) { $report.Reason = 'NoStatusHeader' }
        elseif ($pending.Count) { $report.Reason = $pending[0].Reason }
        else {
            $report.Reason = ''
            $report.Status = if ($report.DifferentSheets) { 'Different' } elseif ($report.ApprovedSheets) { 'ApprovedCustom' } else { 'Match' }
        }
    } catch { $report.Reason = Get-TrackerFailure $_ }
    [pscustomobject]$report
}

function Get-DeclaredTrackers([string]$Root,[string]$Text,[bool]$EntryOnly) {
    # Fenced examples and indented code are not active declarations.
    $fence = $null
    $active = foreach ($line in ($Text -split '\r?\n')) {
        if ($fence) {
            if ($line -match $fence) { $fence = $null }
            continue
        }
        if ($line -match '^ {0,3}(`{3,}|~{3,})') {
            $fence = '^ {0,3}' + $Matches[1][0] + '{' + $Matches[1].Length + ',}\s*$'
            continue
        }
        if ($line -notmatch '^( {4}| *\t)') { $line }
    }
    $Text = $active -join "`n"
    # Only inspect local project declarations. No wildcard search or external paths.
    $markers = [regex]::Matches($Text,'(?im)^[ \t]*<!--[ \t]*playbook-progress:[ \t]*([^<>\r\n]+?)[ \t]*-->[ \t]*$')
    $primary = @($markers | ForEach-Object { $_.Groups[1].Value.Trim().Replace('\','/') })
    if ($EntryOnly -and [regex]::Matches($Text,'(?im)^[ \t]*<!--[ \t]*playbook-progress\b').Count -ne $markers.Count) {
        $primary = @()
        [pscustomobject]@{File='';Status='Review';Reason='InvalidDeclaration';Sheets=@()}
    }
    $files = @(foreach ($m in $markers) { $m.Groups[1].Value.Trim() }
        foreach ($m in [regex]::Matches($Text,'(?i)\[[^\]\r\n]*(?:主管進度表|專案進度|進度追蹤表|Project Tracker)[^\]\r\n]*\]\(<?([^>\r\n]+?\.xlsx)>?\)')) {
            $m.Groups[1].Value
        })
    $profiles = @()
    foreach ($line in ($Text -split '\r?\n')) {
        if ($line -notmatch '^\s*<!--\s*playbook-sheet:') { continue }
        try {
            if ($line -notmatch '^\s*<!--\s*playbook-sheet:\s*(\{.*\})\s*-->\s*$') { throw 'InvalidProfile' }
            $item = ConvertFrom-Json -InputObject $Matches[1] -ErrorAction Stop
            if (!$item.File -or $item.File -isnot [string]) { throw 'InvalidProfile' }
            $null = Get-TrackerPolicy $item
            $profiles += $item
            $files += $item.File
        } catch { [pscustomobject]@{File='';Status='Review';Reason='InvalidProfile';Sheets=@()} }
    }
    foreach ($file in $files | ForEach-Object { $_.Replace('\','/') } | Sort-Object -Unique) {
        if ($EntryOnly -and ($primary.Count -ne 1 -or $file -ne $primary[0])) {
            [pscustomobject]@{File=$file;Status='Review';Reason='SyncedEntryOnly';Sheets=@()}
        }
        else {
            $policy = @($profiles | Where-Object { $_.File.Replace('\','/') -eq $file })
            Get-TrackerAudit $Root $file -Profiles $policy -Explicit:$EntryOnly -RequirePinned:$EntryOnly
        }
    }
}
