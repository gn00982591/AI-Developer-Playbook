[CmdletBinding()]
param([switch]$DryRun,[string[]]$ProjectRoot,[string[]]$AllowedModule)
$ErrorActionPreference = 'Stop'
& (Join-Path $PSScriptRoot 'update-playbook.ps1') -Install -DryRun:$DryRun -ProjectRoot $ProjectRoot -AllowedModule $AllowedModule
