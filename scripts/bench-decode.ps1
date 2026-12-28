param([Parameter(Mandatory=$true)][string]$Label,[int]$DecodeRuns = 2,[string]$HomeDir = 'C:\dsh_model_home')
$ErrorActionPreference = 'Stop'
$key = (Get-Content -LiteralPath (Join-Path $HomeDir 'ops\qwen4-api-key.txt') -Raw).Trim()
$h = @{Authorization = "Bearer $key"}
$cur = Get-Content -LiteralPath (Join-Path $HomeDir 'logs\qwen4-current.json') -Raw | ConvertFrom-Json
$logDir = Join-Path $HomeDir 'logs'
Write-Output "benchmark $Label pid=$($cur.Pid) ctx=$($cur.ContextSize) threads=$($cur.Threads) cacheRam=$($cur.CacheRamMiB)"

# Long prompt first on a fresh process to measure full prefill.
$parts = @()
for ($i = 1; $i -le 300; $i++) {
    $parts += "第$i条巡检记录：服务器运行正常，处理器温度、显卡显存占用、系统内存余量和模型日志均处于预期范围内。"
}
$long = '请阅读以下巡检记录，最后只输出其中出现的最后一个编号，格式为“编号:N”，不要解释。' + "`n" + ($parts -join "`n")
$bodyLong = @{ model = 'qwen4-35b-a3b-uncensored'; messages = @(@{role='user'; content=$long}); temperature = 0; max_tokens = 8; stream = $false } | ConvertTo-Json -Depth 8
$r = Invoke-RestMethod 'http://127.0.0.1:8080/v1/chat/completions' -Method Post -Headers $h -ContentType 'application/json; charset=utf-8' -Body ([Text.Encoding]::UTF8.GetBytes($bodyLong)) -TimeoutSec 300
Write-Output "  longprefill prompt_n=$($r.timings.prompt_n) tps=$([math]::Round($r.timings.prompt_per_second,2)) ms=$([math]::Round($r.timings.prompt_ms))"
[pscustomobject]@{label="$Label-longprefill";finish=$r.choices[0].finish_reason;usage=$r.usage;timings=$r.timings;settings=$cur} | ConvertTo-Json -Depth 12 | Set-Content (Join-Path $logDir "speed-$Label-longprefill.json") -Encoding utf8

# Decode benchmark: same fixed prompt/temp/seed and forced 700 generated tokens.
$prompt = '请用中文写一篇约650字的说明文，主题是：为什么本地部署大模型时，内存容量和内存带宽不是一回事。要求分点清楚、内容具体、不要标题、不要重复。'
$body = @{ model = 'qwen4-35b-a3b-uncensored'; messages = @(@{role='user'; content=$prompt}); temperature = 0; seed = 42; max_tokens = 700; stream = $false } | ConvertTo-Json -Depth 8
$vals = @()
for ($j = 1; $j -le $DecodeRuns; $j++) {
    $r = Invoke-RestMethod 'http://127.0.0.1:8080/v1/chat/completions' -Method Post -Headers $h -ContentType 'application/json; charset=utf-8' -Body ([Text.Encoding]::UTF8.GetBytes($body)) -TimeoutSec 300
    $tps = [math]::Round($r.timings.predicted_per_second, 2)
    $vals += $tps
    Write-Output "  decode$j=$tps tok/s reasoning_chars=$($r.choices[0].message.reasoning_content.Length)"
    [pscustomobject]@{label="$Label-decode$j";finish=$r.choices[0].finish_reason;usage=$r.usage;timings=$r.timings;settings=$cur} | ConvertTo-Json -Depth 12 | Set-Content (Join-Path $logDir "speed-$Label-decode$j.json") -Encoding utf8
}
Write-Output "  avg=$([math]::Round(($vals | Measure-Object -Average).Average,2))"
