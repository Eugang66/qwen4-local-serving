[CmdletBinding()]
param([string]$Root = 'C:\dsh_model_home')
$ErrorActionPreference = 'Stop'
& (Join-Path $PSScriptRoot 'bootstrap.ps1') -Root $Root -VerifyOnly
exit $LASTEXITCODE
