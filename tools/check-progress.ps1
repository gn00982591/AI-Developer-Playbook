[CmdletBinding()]
param([Parameter(Mandatory)][string[]]$Path,[object[]]$SheetProfile)
$ErrorActionPreference = 'Stop'
. "$PSScriptRoot/playbook-io.ps1"
. "$PSScriptRoot/progress-audit.ps1"
if ($SheetProfile -and $Path.Count -ne 1) { throw 'Specify exactly one workbook for its sheet profiles.' }
foreach ($item in $Path) {
    try {
        $full = [IO.Path]::GetFullPath($item)
        Get-TrackerAudit ([IO.Path]::GetDirectoryName($full)) ([IO.Path]::GetFileName($full)) -Explicit -Profiles $SheetProfile
    } catch { [pscustomobject]@{File=$item;Status='Review';Reason='InvalidPath';Sheets=@()} }
}
