[CmdletBinding()]
param(
    [string]$Root = 'C:\dsh_model_home',
    [switch]$Download,
    [switch]$VerifyOnly,
    [switch]$ForceExtract
)

# Prepare a directory for the pinned llama.cpp runtime + GGUF weights.
# This script never contains or prints an API key. It creates a random key if absent.
$ErrorActionPreference = 'Stop'
$RepoRoot = Split-Path -Parent $PSScriptRoot
$ManifestPath = Join-Path $RepoRoot 'manifest.json'
if (-not (Test-Path -LiteralPath $ManifestPath)) { throw "manifest.json missing: $ManifestPath" }
$m = Get-Content -LiteralPath $ManifestPath -Raw -Encoding UTF8 | ConvertFrom-Json
$runtimeDir = Join-Path $Root $m.runtime.install_directory_name
$logsDir = Join-Path $Root 'logs'
$opsDir = Join-Path $Root 'ops'

function Get-Sha256([string]$Path) {
    return (Get-FileHash -Algorithm SHA256 -LiteralPath $Path).Hash.ToLowerInvariant()
}

function Test-PinnedFile([string]$Path, [string]$Sha256, [long]$Bytes) {
    if (-not (Test-Path -LiteralPath $Path -PathType Leaf)) { return $false }
    $f = Get-Item -LiteralPath $Path
    if ($Bytes -gt 0 -and $f.Length -ne $Bytes) { return $false }
    return ((Get-Sha256 $Path) -eq $Sha256.ToLowerInvariant())
}

function Assert-PinnedFile([string]$Path, [string]$Sha256, [long]$Bytes, [string]$Label) {
    if (-not (Test-PinnedFile $Path $Sha256 $Bytes)) {
        throw "Checksum/size mismatch or missing: $Label ($Path)"
    }
    Write-Host "OK   $Label"
}

function Get-Asset([string]$Url, [string]$Destination) {
    $parent = Split-Path -Parent $Destination
    if (-not (Test-Path -LiteralPath $parent)) { New-Item -ItemType Directory -Path $parent -Force | Out-Null }
    $part = "$Destination.part"
    if (-not (Get-Command curl.exe -ErrorAction SilentlyContinue)) {
        throw 'curl.exe not found. Windows 10 1803+ normally contains it; install curl or download the file manually.'
    }
    Write-Host "DOWNLOAD $Url"
    & curl.exe -L --fail --retry 3 --retry-delay 3 --continue-at - --output $part $Url
    if ($LASTEXITCODE -ne 0) { throw "curl failed ($LASTEXITCODE) for $Url; partial file: $part" }
    Move-Item -LiteralPath $part -Destination $Destination -Force
}

# -VerifyOnly audits files that already exist and never downloads or generates a key.
if ($VerifyOnly) {
    $failed = $false
    foreach ($a in $m.runtime.assets) {
        $p = Join-Path $Root $a.file
        try { Assert-PinnedFile $p $a.sha256 $a.bytes $a.file } catch { Write-Host "FAIL $($_.Exception.Message)"; $failed = $true }
    }
    foreach ($f in $m.model.files) {
        $p = Join-Path $Root $f.local_name
        try { Assert-PinnedFile $p $f.sha256 $f.bytes $f.local_name } catch { Write-Host "FAIL $($_.Exception.Message)"; $failed = $true }
    }
    Assert-PinnedFile (Join-Path $RepoRoot 'template\qwen4_chat_template_zh_reasoning.jinja') $m.thinking_protocol.template_sha256 $m.thinking_protocol.template_bytes 'template hash'
    if (-not (Test-Path -LiteralPath (Join-Path $runtimeDir 'llama-server.exe'))) { Write-Host "FAIL runtime not extracted: $runtimeDir"; $failed = $true } else { Write-Host 'OK   llama-server.exe present' }
    if ($failed) { exit 1 }
    Write-Host 'All checked artifacts match the manifest.'
    exit 0
}

if (-not (Test-Path -LiteralPath $Root)) { New-Item -ItemType Directory -Path $Root -Force | Out-Null }
foreach ($d in $logsDir, $opsDir) { if (-not (Test-Path -LiteralPath $d)) { New-Item -ItemType Directory -Path $d -Force | Out-Null } }

# Runtime: use already-downloaded official ZIPs or fetch them if -Download was given.
foreach ($a in $m.runtime.assets) {
    $p = Join-Path $Root $a.file
    if (-not (Test-PinnedFile $p $a.sha256 $a.bytes)) {
        if (-not $Download) { throw "Missing/unverified runtime archive $p. Re-run with -Download." }
        if (Test-Path -LiteralPath $p) { Remove-Item -LiteralPath $p -Force }
        Get-Asset $a.url $p
        Assert-PinnedFile $p $a.sha256 $a.bytes $a.file
    } else { Write-Host "OK   $($a.file) (existing)" }
}

$serverExe = Join-Path $runtimeDir 'llama-server.exe'
if ($ForceExtract -or -not (Test-Path -LiteralPath $serverExe)) {
    if (-not (Test-Path -LiteralPath $runtimeDir)) { New-Item -ItemType Directory -Path $runtimeDir -Force | Out-Null }
    foreach ($a in $m.runtime.assets) {
        Write-Host "EXTRACT $($a.file) -> $runtimeDir"
        Expand-Archive -LiteralPath (Join-Path $Root $a.file) -DestinationPath $runtimeDir -Force
    }
}
if (-not (Test-Path -LiteralPath $serverExe)) { throw "llama-server.exe missing after extraction: $serverExe" }

# Model shards: official Hugging Face pinned revision from manifest.
$baseUrl = $m.model.repo_url.TrimEnd('/') + '/resolve/' + $m.model.revision + '/'
foreach ($f in $m.model.files) {
    $p = Join-Path $Root $f.local_name
    if (-not (Test-PinnedFile $p $f.sha256 $f.bytes)) {
        if (-not $Download) { throw "Missing/unverified model shard $p. Re-run with -Download." }
        if (Test-Path -LiteralPath $p) { Remove-Item -LiteralPath $p -Force }
        Get-Asset ($baseUrl + $f.repo_path) $p
        Assert-PinnedFile $p $f.sha256 $f.bytes $f.local_name
    } else { Write-Host "OK   $($f.local_name) (existing)" }
}

# Generate a random API key if absent. It is intentionally never printed or written to this repo.
$keyFile = Join-Path $opsDir 'qwen4-api-key.txt'
if (-not (Test-Path -LiteralPath $keyFile)) {
    $bytes = New-Object byte[] 48
    $rng = [Security.Cryptography.RandomNumberGenerator]::Create()
    try { $rng.GetBytes($bytes) } finally { $rng.Dispose() }
    $key = [Convert]::ToBase64String($bytes).Replace('+', '-').Replace('/', '_').TrimEnd('=')
    [IO.File]::WriteAllText($keyFile, $key, (New-Object Text.UTF8Encoding($false)))
    Write-Host "CREATED API key file (value not displayed): $keyFile"
} else {
    Write-Host "OK   API key file exists (value not read/displayed): $keyFile"
}

Write-Host ''
Write-Host 'Bootstrap complete. Suggested next commands:'
Write-Host "  powershell -NoProfile -ExecutionPolicy Bypass -File `"$PSScriptRoot\verify.ps1`" -HomeDir `"$Root`""
Write-Host "  powershell -NoProfile -ExecutionPolicy Bypass -File `"$PSScriptRoot\start-profile.ps1`" -Profile fast-128k -HomeDir `"$Root`""
