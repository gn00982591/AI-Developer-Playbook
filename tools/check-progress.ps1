[CmdletBinding()]
param([Parameter(Mandatory)][string[]]$Path)
$ErrorActionPreference = 'Stop'
. "$PSScriptRoot/playbook-io.ps1"
. "$PSScriptRoot/progress-audit.ps1"
foreach ($item in $Path) {
    $full = [IO.Path]::GetFullPath($item)
    Get-TrackerAudit ([IO.Path]::GetDirectoryName($full)) ([IO.Path]::GetFileName($full))
}
