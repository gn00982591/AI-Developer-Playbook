[CmdletBinding()]
param([switch]$DryRun,[string[]]$ProjectRoot)
$ErrorActionPreference = 'Stop'
& (Join-Path $PSScriptRoot 'update-playbook.ps1') -Install -DryRun:$DryRun -ProjectRoot $ProjectRoot
