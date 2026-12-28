[CmdletBinding()]
param(
    [string]$HomeDir = 'C:\dsh_model_home',
    [int]$RequestTimeoutSec = 120
)

# Read-only verification of a deployed service: no restart, no config change.
# API key is read from disk into an Authorization header and never printed.
$ErrorActionPreference = 'Stop'
$RepoRoot = Split-Path -Parent $PSScriptRoot
$manifest = Get-Content -LiteralPath (Join-Path $RepoRoot 'manifest.json') -Raw -Encoding UTF8 | ConvertFrom-Json
$alias = [string]$manifest.server.openai_model_alias
$currentPath = Join-Path $HomeDir 'logs\qwen4-current.json'
$keyPath = Join-Path $HomeDir 'ops\qwen4-api-key.txt'
$checks = New-Object System.Collections.Generic.List[object]
function Add-Check([string]$Name, [bool]$Pass, [string]$Detail) {
    $checks.Add([pscustomobject]@{ check = $Name; pass = $Pass; detail = $Detail })
    if ($Pass) { Write-Host "PASS $Name - $Detail" } else { Write-Host "FAIL $Name - $Detail" }
}

if (-not (Test-Path -LiteralPath $currentPath)) { throw "No running record: $currentPath" }
if (-not (Test-Path -LiteralPath $keyPath)) { throw "No API key file: $keyPath" }
$cur = Get-Content -LiteralPath $currentPath -Raw -Encoding UTF8 | ConvertFrom-Json
$proc = Get-Process -Id ([int]$cur.Pid) -ErrorAction SilentlyContinue
Add-Check 'process-alive' ([bool]$proc) "PID=$($cur.Pid)"
if ($proc) { Add-Check 'process-name' ($proc.ProcessName -eq 'llama-server') "name=$($proc.ProcessName)" }
Add-Check 'profile-context' ($cur.ContextSize -in @(131072, 262144)) "ContextSize=$($cur.ContextSize)"
Add-Check 'speed-tuning' ($cur.BatchSize -eq 2048 -and $cur.UbatchSize -eq 2048 -and [double]$cur.MoeCacheCpuShare -eq 0.0) "Batch=$($cur.BatchSize) Ubatch=$($cur.UbatchSize) CpuShare=$($cur.MoeCacheCpuShare)"
Add-Check 'frozen-thinking' ($cur.Reasoning -eq 'on' -and $cur.ReasoningEffort -eq 'xhigh' -and [int]$cur.ReasoningBudget -eq 8192) "reasoning=$($cur.Reasoning) effort=$($cur.ReasoningEffort) budget=$($cur.ReasoningBudget)"
Add-Check 'mtp-disabled' (-not [bool]$cur.MtpEnabled) "MtpEnabled=$($cur.MtpEnabled)"
Add-Check 'cache-ram' ([int]$cur.CacheRamMiB -eq 8192) "CacheRamMiB=$($cur.CacheRamMiB)"

$port = [int]$cur.Port
$base = "http://127.0.0.1:$port"
$key = (Get-Content -LiteralPath $keyPath -Raw -Encoding UTF8).Trim()
$headers = @{ Authorization = "Bearer $key" }
try { $health = Invoke-RestMethod "$base/health" -Headers $headers -TimeoutSec 10; Add-Check 'health' ($health.status -eq 'ok') "status=$($health.status)" } catch { Add-Check 'health' $false $_.Exception.Message }
try {
    $models = Invoke-RestMethod "$base/v1/models" -Headers $headers -TimeoutSec 10
    $ids = @($models.data | ForEach-Object { $_.id })
    Add-Check 'model-alias' ($ids -contains $alias) ($ids -join ',')
} catch { Add-Check 'model-alias' $false $_.Exception.Message }
try {
    $props = Invoke-RestMethod "$base/props" -Headers $headers -TimeoutSec 10
    $nctx = $props.default_generation_settings.n_ctx
    Add-Check 'runtime-n_ctx' ([int]$nctx -eq [int]$cur.ContextSize) "props.n_ctx=$nctx current.ContextSize=$($cur.ContextSize)"
} catch { Add-Check 'runtime-n_ctx' $false $_.Exception.Message }

# Functional smoke: tiny deterministic arithmetic, expecting Chinese reasoning and a short answer.
try {
    $payload = @{ model = $alias; messages = @(@{ role = 'user'; content = '只回答：3+5等于几？' }); max_tokens = 256; stream = $false } | ConvertTo-Json -Depth 8
    $r = Invoke-RestMethod "$base/v1/chat/completions" -Method Post -Headers $headers -ContentType 'application/json; charset=utf-8' -Body ([Text.Encoding]::UTF8.GetBytes($payload)) -TimeoutSec $RequestTimeoutSec
    $answer = [string]$r.choices[0].message.content
    $reasoning = [string]$r.choices[0].message.reasoning_content
    Add-Check 'smoke-answer' ($r.choices[0].finish_reason -eq 'stop' -and $answer -match '8') "finish=$($r.choices[0].finish_reason) answer=$answer"
    Add-Check 'smoke-reasoning-returned' ($reasoning.Length -gt 0) "reasoning_chars=$($reasoning.Length) (content not printed)"
    Add-Check 'smoke-reasoning-cjk' ($reasoning -match '[\u4e00-\u9fff]') "has CJK reasoning"
} catch { Add-Check 'smoke' $false $_.Exception.Message }

$failed = @($checks | Where-Object { -not $_.pass })
Write-Host ''
if ($failed.Count -gt 0) {
    Write-Host "RESULT: FAIL ($($failed.Count)/$($checks.Count))"
    exit 1
}
Write-Host "RESULT: PASS ($($checks.Count) checks). Note: smoke is a functional probe, not proof of general accuracy."
