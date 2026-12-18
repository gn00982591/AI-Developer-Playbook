[CmdletBinding()]
param([string[]]$ProjectRoot)
$ErrorActionPreference = 'Stop'
& (Join-Path $PSScriptRoot 'update-playbook.ps1') -Install -ProjectRoot $ProjectRoot
