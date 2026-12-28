[CmdletBinding()]
param([string]$HomeDir = 'C:\dsh_model_home')
$ErrorActionPreference = 'Stop'
& (Join-Path $PSScriptRoot 'start.ps1') -Stop -HomeDir $HomeDir
exit $LASTEXITCODE
