param([Parameter(Mandatory=$true)][string]$Label,[int]$RecordCount = 300,[string]$HomeDir = 'C:\dsh_model_home')
$ErrorActionPreference = 'Stop'
$key = (Get-Content -LiteralPath (Join-Path $HomeDir 'ops\qwen4-api-key.txt') -Raw).Trim()
$h = @{Authorization = "Bearer $key"}
$cur = Get-Content -LiteralPath (Join-Path $HomeDir 'logs\qwen4-current.json') -Raw | ConvertFrom-Json
$logDir = Join-Path $HomeDir 'logs'
Write-Output "cache scenario $Label pid=$($cur.Pid) ctx=$($cur.ContextSize) threads=$($cur.Threads) cacheRam=$($cur.CacheRamMiB)"

# A long shared prefix (~8K tokens) followed by two different request tails.
$records = @()
for ($i = 1; $i -le $RecordCount; $i++) {
    $records += "第$i条巡检记录：服务器运行正常，处理器温度、显卡显存占用、系统内存余量和模型日志均处于预期范围内。"
}
$common = "以下是巡检记录。`n" + ($records -join "`n")
$pA = $common + "`n`n问题A：最后一条记录的编号是多少？请只回答：编号:N。"
$pB = '请只回答四个字：天气晴朗。'
$pA2 = $common + "`n`n问题B：请再确认一次，最后一个编号是多少？只回答：编号:N。"
$tests = @(@{name='A'; prompt=$pA}, @{name='B'; prompt=$pB}, @{name='A2'; prompt=$pA2})
$rows = @()
foreach ($t in $tests) {
    $bodyObj = @{model='qwen4-35b-a3b-uncensored'; messages=@(@{role='user'; content=$t.prompt}); temperature=0; max_tokens=8; stream=$false}
    $body = [Text.Encoding]::UTF8.GetBytes(($bodyObj | ConvertTo-Json -Depth 8))
    $sw = [Diagnostics.Stopwatch]::StartNew()
    $r = Invoke-RestMethod 'http://127.0.0.1:8080/v1/chat/completions' -Method Post -Headers $h -ContentType 'application/json; charset=utf-8' -Body $body -TimeoutSec 300
    $sw.Stop()
    $row = [pscustomobject]@{step=$t.name;wall_s=[math]::Round($sw.Elapsed.TotalSeconds,3);usage_prompt=$r.usage.prompt_tokens;completion=$r.usage.completion_tokens;prompt_n=$r.timings.prompt_n;prompt_ms=[math]::Round($r.timings.prompt_ms);prompt_tps=[math]::Round($r.timings.prompt_per_second,2);predicted_n=$r.timings.predicted_n;finish=$r.choices[0].finish_reason;reasoning_chars=$r.choices[0].message.reasoning_content.Length;content_chars=$r.choices[0].message.content.Length}
    $rows += $row
    Write-Output ("  {0}: usage_prompt={1} prompt_n={2} prompt_tps={3} prompt_ms={4} wall_s={5} completion={6} finish={7}" -f $row.step,$row.usage_prompt,$row.prompt_n,$row.prompt_tps,$row.prompt_ms,$row.wall_s,$row.completion,$row.finish)
}
[pscustomobject]@{label=$Label;settings=$cur;rows=$rows} | ConvertTo-Json -Depth 12 | Set-Content (Join-Path $logDir "speed-$Label-cache-scenario.json") -Encoding utf8
