# ============================================================================
#  Qwen4 local serving - start script (repository edition, adapted from the verified lab script)
#  Source of truth for launch flags: this script + ../profiles/*.json + ../manifest.json
#
#  This is NOT a generic upstream llama.cpp installer. It pins the configuration
#  measured on Windows 10 + RTX4070 12GB + llama.cpp b13712 CUDA13.5.
#
#  Thinking behavior is frozen at Unit 2.1: Chinese server-side template,
#  xhigh, hard reasoning budget 8192. Do not tune thinking to chase speed.
#  Speed profile history and rejected ideas: ../docs/EXPERIMENTS.md.
#  Artifacts are verified by ../scripts/bootstrap.ps1; API key lives outside git.
#  Stop the old instance before starting with different parameters.
# ============================================================================

param(
    # -Stop 只停止模型；也可由同仓库 stop.ps1 调用。
    [switch]$Stop,

    # Root folder for model files, runtime, logs and API key. Match bootstrap.ps1 -Root.
    [string]$HomeDir = 'C:\dsh_model_home',

    # ---------------------------- 网络与网页 --------------------------------
    # 改端口时还要同步配置同网段的防火墙规则；不要把此服务暴露到公网。
    [ValidateRange(1024, 65535)]
    [int]$Port = 8080,

    # '0.0.0.0' = 同一局域网内的其他设备可访问；只想本机用就改 '127.0.0.1'。
    [string]$BindAddress = '0.0.0.0',

    # OpenAI 兼容接口里使用的模型名；客户端填写这个名字。
    [string]$ServerName = 'qwen4-35b-a3b-uncensored',

    # 是否启用 llama.cpp 自带网页聊天页面（地址 http://<本机局域网IP>:8080/）。
    [bool]$WebUI = $true,

    # ------------------------- 上下文 / 并发 / 思考 ---------------------------
    # 上下文窗口，单位 token。单位1=32768；单位2提高为262144（256K）。
    # 越大越占显存和内存，会挤压 GPU 专家缓存；若256K跑不动，可先试131072。
    [ValidateRange(4096, 1048576)]
    [int]$ContextSize = 262144,

    # 同时服务多少个请求。单用户首版=1；多人同时用时，其余设备排队。
    # 调大可能分拆/占用 KV 和专家缓存，不建议一开始改。
    [ValidateRange(1, 8)]
    [int]$ParallelSlots = 1,

    # 思考模式：单位2固定默认 'on'，先思考再回答。'off' 只用于对照旧基线。
    [ValidateSet('off', 'on', 'auto')]
    [string]$Reasoning = 'on',

    # 思考深度：仅 Reasoning!=off 时生效。单位2=xhigh，Qwen4 的最高档。
    [ValidateSet('low', 'high', 'xhigh')]
    [string]$ReasoningEffort = 'xhigh',

    # 思考 token 上限：单位2.1默认8192，约2.5–4分钟上限；-1=不限（单位2失控模式）；
    # 0=立即结束；正数=到点由运行时强制结束思考。上限不是“逼它多想”，而是止损。
    [int]$ReasoningBudget = 8192,

    # 预算耗尽时注入思考区的提醒（必须无空格，避免命令行拆参数）。到点后让模型收口，
    # 采用当前最优可执行方案；它是软提醒，真正的硬边界仍是 ReasoningBudget。
    [string]$ReasoningBudgetMessage = '停止继续权衡，采用当前最优可执行方案，立即调用工具或给出最终答案。',

    # 服务端聊天模板：从官方模板副本出发，追加中文思考协议与反循环/先行动规则。
    # 留空字符串则不使用外部模板。修改模板文件后需重启；它不改变工具调用格式。
    [string]$ChatTemplateFile = '',

    # 是否在多轮历史中保留之前的思考内容（true/false）。
    [bool]$PreserveReasoning = $true,

    # API 返回思考内容的方式：
    # deepseek = 思考放 message.reasoning_content，最终回答放 message.content；
    # none = 不拆字段；deepseek-legacy = content 中也保留 <think> 标签。
    [ValidateSet('none', 'deepseek', 'deepseek-legacy')]
    [string]$ReasoningFormat = 'deepseek',

    # ------------------------ 采样（每个 token 怎么选词） ----------------------
    # 单位2是思考模式的 Qwen4 官方推荐起点：
    #   Temperature=1.0, TopP=0.95, TopK=20, MinP=0, PresencePenalty=0.0。
    # 单位1非思考对照值是 Temperature=0.7, TopP=0.8, PresencePenalty=1.5。
    # 温度越低越保守；0=几乎确定；越高越发散。只改数值，不要加引号。
    [double]$Temperature = 1.0,
    [double]$TopP = 0.95,
    [int]$TopK = 20,
    [double]$MinP = 0.0,
    [double]$PresencePenalty = 0.0,
    [double]$RepeatPenalty = 1.0,
    # -1 = 每次随机抽种子；固定整数可复现实验（例如 42）。
    [int]$Seed = -1,

    # 注意：单次回复最多多少 token（max_tokens）是每个 API 请求决定的，
    # 不在服务启动时固定。网页界面里可以调；自带问答脚本用 -MaxTokens 1200。

    # --------------------------- 模型放置 / 性能 ------------------------------
    # 上多少层到 GPU；99=尽量全部。路由专家由下面的 MoE 缓存机制单独管理。
    [int]$GpuLayers = 99,
    # Flash Attention：当前 on。可选 on / off / auto。
    [ValidateSet('on', 'off', 'auto')]
    [string]$FlashAttention = 'on',
    # KV Cache 精度：单位2用 q8_0，省显存给256K上下文和专家缓存。
    # 单位1是 f16。若要最高保真对照可两边都改回 f16，但256K可能挤爆显存。
    [string]$CacheTypeK = 'q8_0',
    [string]$CacheTypeV = 'q8_0',
    # CPU 线程：当前 16（物理核心数）。不是越大越好，32 个逻辑线程可能变慢。
    [ValidateRange(1, 64)]
    [int]$Threads = 16,

    # MoE 热专家缓存，自动版：true=让引擎按空闲显存决定缓存和布局。
    # 单位2.2 + ubatch2048实测自动给约3039MiB GPU缓存；单位1是4733MiB/32K。
    [bool]$MoeCacheFit = $true,
    # 0=交给 MoeCacheFit 自动选；手动填整数 MiB（例如 4733）才覆盖自动缓存大小。
    [int]$MoeCacheMiB = 0,
    # CPU分担未命中比例。单位2.2实测：ubatch2048时0比0.5/0.75略快（约45.6 vs 44.9）；
    # 保持0.0。它是可调实验项，不是越大越好；若改ubatch需重新A/B。
    [ValidateRange(0.0, 1.0)]
    [double]$MoeCacheCpuShare = 0.0,
    # 留空 '': 让 MoeCacheFit 选择；单位1选了 none（主机专家 pinned）。
    # 想手动覆盖可填 auto / none / mmap / mlock / mmap+mlock / dio；
    # mmap 通常不能走最快的图内缓存查找，别在没对照时随意改。
    [string]$LoadMode = '',
    # PLE/Engram 大表的按需加载：auto=大于4GiB时开启；也可 on/off。
    [ValidateSet('on', 'off', 'auto')]
    [string]$LazyMode = 'auto',
    # 单位2.3改默认8192MiB：单槽活跃前缀本来就会复用；开启后侧请求/空闲槽的长前缀可保存到RAM。
    # 实测75K上下文A→小侧请求B→A续问：缓存0需重算75502token/64.34秒；8192只需2050token/2.89秒。
    # 若内存紧张可改0/4096；4096与8192对8K前缀同样有效，8192给长上下文/多状态余量。
    [int]$CacheRamMiB = 8192,
    # 0=自动（单位2.1 auto=4096）。单位2.2设2048/2048：减少计算缓冲，
    # 给GPU专家缓存更多显存。实测decode较基线+约18%，长prefill约-14%，适合长回复。
    # 其它实测：1024更慢，3072也更慢，2048是本轮最佳点。
    [int]$BatchSize = 2048,
    [int]$UbatchSize = 2048,
    # 给 Windows/CUDA 留的安全显存余量，单位 MiB。单位1=1024。
    [int]$FitTargetMiB = 1024,

    # --------------------- 以下为默认关闭的更强/更慢选项 ---------------------
    # MTP投机解码：本机实测深度1/2/3全部慢于关闭（35.5/32.9/27.0 vs 38.6 tok/s），
    # 草稿头在CUDA0且接受率71/56/35%仍输；保持false。改true会加--spec-type draft-mtp。
    [bool]$MtpEnabled = $false,
    [int]$MtpDraftMax = 2,
    [int]$MtpDraftGpuLayers = 99,
    [string]$MtpDraftDevice = 'CUDA0',

    # 视觉投影器路径（看图片才需要）。当前没有下载，不启用；留空即可。
    # 以后下载 mmproj-BF16.gguf 后把完整路径填在下面：
    [string]$VisionProjector = ''
)

$ErrorActionPreference = 'Stop'
try { [Console]::OutputEncoding = [Text.Encoding]::UTF8 } catch {}

$root     = $HomeDir
if ([string]::IsNullOrWhiteSpace($ChatTemplateFile)) {
    $repoTemplate = Join-Path (Split-Path -Parent $PSScriptRoot) 'template\qwen4_chat_template_zh_reasoning.jinja'
    $installedTemplate = Join-Path $root 'ops\qwen4_chat_template_zh_reasoning.jinja'
    if (Test-Path -LiteralPath $repoTemplate) { $ChatTemplateFile = $repoTemplate }
    elseif (Test-Path -LiteralPath $installedTemplate) { $ChatTemplateFile = $installedTemplate }
    else { throw 'Chat template not found in repository template/ or <HomeDir>\ops.' }
}
$runtime  = Join-Path $root 'llama-b13712-cuda13.5'
$logs     = Join-Path $root 'logs'
$current  = Join-Path $logs 'qwen4-current.json'
$keyFile  = Join-Path $root 'ops\qwen4-api-key.txt'
$model    = Join-Path $root 'Qwen4-35B-A3B-UD-Q4_K_XL-00001-of-00002.gguf'
$serverExe = Join-Path $runtime 'llama-server.exe'
$firewallRule = 'Qwen4 llama-server LAN 8080'

function Test-Qwen4Server {
    param($Process, $Record)
    if (-not $Process -or $Process.ProcessName -ne 'llama-server') { return $false }
    if ($Process.Path -and $Process.Path -eq $serverExe) { return $true }
    # 在部分权限/会话下 Get-Process 读不到 Path；用“监听端口的 PID 正是它”复核。
    $owned = Get-NetTCPConnection -State Listen -LocalPort ([int]$Record.Port) -ErrorAction SilentlyContinue |
        Where-Object { $_.OwningProcess -eq $Process.Id }
    return [bool]$owned
}

# ------------------------------- 停止模式 ------------------------------------
if ($Stop) {
    if (-not (Test-Path -LiteralPath $current)) {
        '没有找到运行记录；服务可能本来就没有运行。'
        exit 0
    }
    $info = Get-Content -LiteralPath $current -Raw | ConvertFrom-Json
    $oldProc = Get-Process -Id ([int]$info.Pid) -ErrorAction SilentlyContinue
    if (-not $oldProc) {
        '服务已经停止。'
        exit 0
    }
    if (-not (Test-Qwen4Server $oldProc $info)) {
        throw "PID $($info.Pid) 不是预期的 llama-server，拒绝误杀。"
    }
    Stop-Process -Id ([int]$info.Pid)
    # Stop-Process is asynchronous. Wait for BOTH the PID and its listening socket
    # to disappear so an immediate start-profile cannot misreport "already running".
    $deadline = (Get-Date).AddSeconds(20)
    while ((Get-Date) -lt $deadline) {
        $alive = Get-Process -Id ([int]$info.Pid) -ErrorAction SilentlyContinue
        $portListener = Get-NetTCPConnection -State Listen -LocalPort ([int]$info.Port) -ErrorAction SilentlyContinue
        if (-not $alive -and -not $portListener) { break }
        Start-Sleep -Milliseconds 200
    }
    $alive = Get-Process -Id ([int]$info.Pid) -ErrorAction SilentlyContinue
    if ($alive) { throw "PID $($info.Pid) 在20秒内未退出，停止未完成。" }
    $portListener = Get-NetTCPConnection -State Listen -LocalPort ([int]$info.Port) -ErrorAction SilentlyContinue
    if ($portListener) { throw "原PID已退出，但端口$($info.Port)仍被PID $($portListener.OwningProcess)占用。" }
    "Qwen4 已停止（原 PID $($info.Pid)），进程和端口均已释放。"
    exit 0
}

# ------------------------------ 启动前检查 ------------------------------------
if (-not (Test-Path -LiteralPath $serverExe)) { throw "找不到 llama-server: $serverExe" }
if (-not (Test-Path -LiteralPath $model)) { throw "找不到模型: $model" }
if (-not (Test-Path -LiteralPath $keyFile)) { throw "找不到 API key 文件: $keyFile" }
$apiKey = (Get-Content -LiteralPath $keyFile -Raw).Trim()
if ($apiKey.Length -lt 32) { throw 'API key 文件为空或太短，拒绝启动。' }
if (-not (Test-Path -LiteralPath $logs)) { New-Item -ItemType Directory -Path $logs | Out-Null }

if (Test-Path -LiteralPath $current) {
    $old = Get-Content -LiteralPath $current -Raw | ConvertFrom-Json
    $oldProc = Get-Process -Id ([int]$old.Pid) -ErrorAction SilentlyContinue
    if (Test-Qwen4Server $oldProc $old) {
        "Qwen4 已在运行（PID $($old.Pid)）。本次没有重启，也没有套用新参数。"
        "要改参数：先运行 stop.ps1，再运行 start-profile.ps1。"
        $lanIps = @(Get-NetIPAddress -AddressFamily IPv4 -ErrorAction SilentlyContinue |
            Where-Object { $_.IPAddress -ne '127.0.0.1' -and $_.IPAddress -notlike '169.254.*' } |
            Select-Object -ExpandProperty IPAddress)
        foreach ($ip in $lanIps) { "局域网网页: http://${ip}:$($old.Port)/" }
        "OpenAI API: http://127.0.0.1:$($old.Port)/v1   模型名: $ServerName"
        "API key 文件: $keyFile"
        exit 0
    }
}

$listener = Get-NetTCPConnection -State Listen -LocalPort $Port -ErrorAction SilentlyContinue
if ($listener) { throw "端口 $Port 已被 PID $($listener.OwningProcess) 占用，请先停掉旧服务或改 Port。" }

# ------------------------------- 组装参数 ------------------------------------
$serverArgs = @(
    '--model', $model,
    '--alias', $ServerName,
    '--host', $BindAddress,
    '--port', "$Port",
    '--api-key-file', $keyFile
)
if ($WebUI) { $serverArgs += '--webui' } else { $serverArgs += '--no-webui' }

$inv = [Globalization.CultureInfo]::InvariantCulture
$serverArgs += @(
    '--temp', ([double]$Temperature).ToString($inv),
    '--top-p', ([double]$TopP).ToString($inv),
    '--top-k', "$TopK",
    '--min-p', ([double]$MinP).ToString($inv),
    '--presence-penalty', ([double]$PresencePenalty).ToString($inv),
    '--repeat-penalty', ([double]$RepeatPenalty).ToString($inv),
    '--seed', "$Seed",
    '--reasoning', $Reasoning,
    '--reasoning-format', $ReasoningFormat
)
if ($Reasoning -ne 'off') {
    $serverArgs += @('--reasoning-effort', $ReasoningEffort, '--reasoning-budget', "$ReasoningBudget")
    if ($ReasoningBudget -gt 0 -and $ReasoningBudgetMessage -ne '') {
        $serverArgs += @('--reasoning-budget-message', $ReasoningBudgetMessage)
    }
}
if ($PreserveReasoning) { $serverArgs += '--reasoning-preserve' } else { $serverArgs += '--no-reasoning-preserve' }
if ($ChatTemplateFile -ne '') {
    if (-not (Test-Path -LiteralPath $ChatTemplateFile)) { throw "找不到聊天模板: $ChatTemplateFile" }
    $serverArgs += @('--chat-template-file', $ChatTemplateFile)
}

$serverArgs += @(
    '-ngl', "$GpuLayers",
    '-c', "$ContextSize",
    '-np', "$ParallelSlots",
    '-fa', $FlashAttention,
    '-ctk', $CacheTypeK,
    '-ctv', $CacheTypeV,
    '--threads', "$Threads",
    '--threads-batch', "$Threads",
    '--fit-target', "$FitTargetMiB",
    '--lazy-mode', $LazyMode,
    '--cache-ram', "$CacheRamMiB"
)
if ($MoeCacheFit) { $serverArgs += '--moe-cache-fit' }
if ($MoeCacheMiB -gt 0) { $serverArgs += @('--moe-cache-mib', "$MoeCacheMiB") }
if ($MoeCacheCpuShare -gt 0) { $serverArgs += @('--moe-cache-cpu-share', ([double]$MoeCacheCpuShare).ToString($inv)) }
if ($LoadMode -ne '') { $serverArgs += @('-lm', $LoadMode) }
if ($BatchSize -gt 0) { $serverArgs += @('-b', "$BatchSize") }
if ($UbatchSize -gt 0) { $serverArgs += @('-ub', "$UbatchSize") }
if ($MtpEnabled) {
    $serverArgs += @('--spec-type', 'draft-mtp', '--spec-draft-n-max', "$MtpDraftMax",
        '--spec-draft-ngl', "$MtpDraftGpuLayers", '--spec-draft-device', $MtpDraftDevice)
} else {
    $serverArgs += @('--spec-type', 'none')
}
if ($VisionProjector -ne '') {
    if (-not (Test-Path -LiteralPath $VisionProjector)) { throw "找不到视觉投影器: $VisionProjector" }
    $serverArgs += @('--mmproj', $VisionProjector)
}

# 额外未接入脚本的参数（先了解，别急着加）：
#   --metrics                     开 Prometheus 指标端点，排障/调优时有用
#   --cache-disk <目录>           实验性：把丢弃的 prompt cache 写到磁盘
#   --no-kv-offload               把 KV 放 CPU，省显存但更慢
#   --no-warmup                   跳过预热，首次会慢；不建议
#   --check-tensors               启动时检查 tensor 值，慢，排障用
#   --cors-origins localhost      只允许同源网页取 API；会让第三方浏览器前端无法直连
#   注意 --api-key 明文不要写在命令行，本脚本通过 --api-key-file 传入。

# ------------------------------- 启动进程 ------------------------------------
$stamp = Get-Date -Format 'yyyyMMdd-HHmmss'
$stdout = Join-Path $logs "qwen4-$stamp.stdout.log"
$stderr = Join-Path $logs "qwen4-$stamp.stderr.log"
$proc = Start-Process -FilePath $serverExe -ArgumentList $serverArgs -WorkingDirectory $runtime `
    -RedirectStandardOutput $stdout -RedirectStandardError $stderr -PassThru -WindowStyle Hidden

[pscustomobject]@{
    Pid = $proc.Id
    Started = (Get-Date).ToString('o')
    Stdout = $stdout
    Stderr = $stderr
    Port = $Port
    BindAddress = $BindAddress
    ContextSize = $ContextSize
    ParallelSlots = $ParallelSlots
    Reasoning = $Reasoning
    ReasoningEffort = $ReasoningEffort
    ReasoningBudget = $ReasoningBudget
    ReasoningBudgetMessage = $ReasoningBudgetMessage
    ChatTemplateFile = $ChatTemplateFile
    Temperature = $Temperature
    TopP = $TopP
    TopK = $TopK
    MinP = $MinP
    PresencePenalty = $PresencePenalty
    RepeatPenalty = $RepeatPenalty
    Seed = $Seed
    GpuLayers = $GpuLayers
    FlashAttention = $FlashAttention
    CacheTypeK = $CacheTypeK
    CacheTypeV = $CacheTypeV
    Threads = $Threads
    MoeCacheFit = $MoeCacheFit
    MoeCacheMiB = $MoeCacheMiB
    MoeCacheCpuShare = $MoeCacheCpuShare
    LoadMode = $LoadMode
    LazyMode = $LazyMode
    CacheRamMiB = $CacheRamMiB
    BatchSize = $BatchSize
    UbatchSize = $UbatchSize
    FitTargetMiB = $FitTargetMiB
    WebUI = $WebUI
    MtpEnabled = $MtpEnabled
    MtpDraftMax = $MtpDraftMax
    MtpDraftGpuLayers = $MtpDraftGpuLayers
    MtpDraftDevice = $MtpDraftDevice
    VisionProjector = $VisionProjector
    Args = ($serverArgs -join ' ')
} | ConvertTo-Json | Set-Content -LiteralPath $current -Encoding utf8

$probeHost = $BindAddress
if ($BindAddress -in @('0.0.0.0', '::', '127.0.0.1')) { $probeHost = '127.0.0.1' }
$healthHeaders = @{ Authorization = "Bearer $apiKey" }
$deadline = (Get-Date).AddSeconds(240)
$ready = $false
while ((Get-Date) -lt $deadline) {
    if (-not (Get-Process -Id $proc.Id -ErrorAction SilentlyContinue)) {
        "启动失败，进程提前退出。日志尾部："
        if (Test-Path -LiteralPath $stderr) { Get-Content -LiteralPath $stderr -Tail 25 }
        throw "llama-server 未能启动，完整日志: $stderr"
    }
    try {
        $resp = Invoke-WebRequest -UseBasicParsing -Uri "http://${probeHost}:$Port/health" -Headers $healthHeaders -TimeoutSec 2
        if ($resp.StatusCode -eq 200) { $ready = $true; break }
    } catch {}
    Start-Sleep -Seconds 2
}
if (-not $ready) { throw "服务 240 秒内没有就绪；PID $($proc.Id)，请查看 $stderr" }

"Qwen4 已启动（PID $($proc.Id)）。"
"默认推理配置：上下文 ${ContextSize} token，并发 ${ParallelSlots}，思考 ${Reasoning}（${ReasoningEffort}，budget=${ReasoningBudget}，到点提醒收口），中文思考协议模板=${ChatTemplateFile}，温度 ${Temperature}。"
$lanIps = @(Get-NetIPAddress -AddressFamily IPv4 -ErrorAction SilentlyContinue |
    Where-Object { $_.IPAddress -ne '127.0.0.1' -and $_.IPAddress -notlike '169.254.*' } |
    Select-Object -ExpandProperty IPAddress)
if ($BindAddress -eq '0.0.0.0') {
    foreach ($ip in $lanIps) { "局域网网页: http://${ip}:$Port/" }
    "OpenAI API: http://127.0.0.1:$Port/v1   模型名: $ServerName"
} else {
    "网页/API: http://${BindAddress}:$Port/   模型名: $ServerName"
}
"API key 文件（不要发到公网）: $keyFile"
"日志: $stderr"

if ($BindAddress -notin @('127.0.0.1', '::1', 'localhost')) {
    $rule = Get-NetFirewallRule -DisplayName $firewallRule -ErrorAction SilentlyContinue
    if (-not $rule) {
        Write-Warning "未检测到防火墙放行规则，局域网设备可能被 Windows 防火墙挡住。以管理员运行 Qwen4-Allow-LAN.cmd 一次即可。"
    }
}
