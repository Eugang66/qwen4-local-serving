# 运行手册

> **状态说明（2026-12-30）**：本文件仍是**旧llama.cpp三套基线阶段**的历史资料；其中“当前推荐/当前日常档”等是当时（2026-12-28）的状态。维护者当前运行的是第四套Strata中文思考快档，现状入口见 [docs/strata/README.md](strata/README.md)，数字/撤回见 [证据审计](strata/EVIDENCE-AUDIT.md)。

## 文件位置

默认安装根`C:\dsh_model_home`：

- 运行时：`llama-b13712-cuda13.5\llama-server.exe`
- 模型：两个`Qwen4-35B-A3B-UD-Q4_K_XL-0000{1,2}-of-00002.gguf`
- API key：`ops\qwen4-api-key.txt`（敏感，别打印/提交）
- 当前运行记录：`logs\qwen4-current.json`（只有设置/日志路径，无key值）
- 启动日志：`logs\qwen4-<时间>.stderr.log`
- 本仓库：可放在任意位置；默认不复制自己到安装根。`start-profile.ps1`通过仓库相对路径读template/profile。

## 启停

```powershell
# 停止（若本来没运行，会提示已停止）
powershell -NoProfile -ExecutionPolicy Bypass -File scripts\stop.ps1

# 日常高速档（ContextSize131072）
powershell -NoProfile -ExecutionPolicy Bypass -File scripts\start-profile.ps1 -Profile fast-128k

# 需要长上下文（262144）；先stop再启动
powershell -NoProfile -ExecutionPolicy Bypass -File scripts\start-profile.ps1 -Profile long-256k

# 验收
powershell -NoProfile -ExecutionPolicy Bypass -File scripts\verify.ps1
```

不能对运行中的服务直接“套新参数”：`start.ps1`会检测已运行的服务器并退出提示。必须先stop。两个profile不要同时占用8080。也可通过`Start-128K-Fast.cmd`等双击。

## 从局域网使用

- 浏览器：`http://<服务器LAN-IP>:8080/`，首次输入API key；内置网页由llama-server提供。
- OpenAI API：baseURL `http://<服务器LAN-IP>:8080/v1`，模型名`qwen4-35b-a3b-uncensored`，Header `Authorization: Bearer <key>`。
- API key只保存在服务器root ops文件及可信客户端的凭据/环境变量中。Windows防火墙必须仅允许LocalSubnet/TCP8080（或另设可信子网）；**不要做公网端口映射**。仓库不自动创建公网规则。

示例（PowerShell，key从文件读，不打印）：

```powershell
$key = (Get-Content "$env:QWEN4_HOME\ops\qwen4-api-key.txt" -Raw).Trim()
$h = @{ Authorization = "Bearer $key" }
$body = @{ model='qwen4-35b-a3b-uncensored'; messages=@(@{role='user';content='只回答：3+5等于几？'}); max_tokens=256 } | ConvertTo-Json -Depth 8
Invoke-RestMethod 'http://127.0.0.1:8080/v1/chat/completions' -Headers $h -Method Post -ContentType 'application/json' -Body $body
```

## 两个档位怎么选

- **fast-128k**：日常首选；只要整个对话/工具结果能放进131072 token。最多省GPU显存给专家缓存，约57.6tok/s基准（actual~52）。
- **long-256k**：明确需要>128K上下文时；decode较慢（约45.6基准），但容量大。
- 客户端上下文声明要匹配：DSH/WorkBuddy里的contextWindow若写262144而服务器实跑128K，可能到越界才触发错误/压缩。改服务器档位时同步调整客户端设置并新开会话。

## 前缀缓存

`CacheRamMiB=8192`默认开启（`--cache-ram`）；单槽活跃前缀自动复用，被小侧请求挤出的长前缀可保存RAM后恢复。75K场景A2从64.34s→2.89s。它占主机RAM（本机空闲很多），不改输出质量。

如果以后内存很紧张，可临时用`-CacheRamMiB 0`对照，但会丢跨请求收益；不要因此误以为当前槽完全没缓存。

## 排障

- 先看`logs\qwen4-current.json`的PID/Stderr；`Get-Process -Id`确认存在。
- 401：key文件/Bearer；不要把key打日志或聊天。
- 端口占用：`Get-NetTCPConnection -State Listen -LocalPort 8080`，stop或换Port（同时通知客户端）。
- 启动失败：看stderr尾部`common_moe_cache_fit`和error。显存不足时可先用long-256k？不，反过来应确认驱动/GPU空闲；当前128K比256K更省显存。若显存更小的其他GPU，需自行降ContextSize/缓存并重新验证，不能假设同样fit。
- 输出乱/工具失败：确认模板文件hash、`--reasoning-format deepseek`、API模型别名；当前实验曾用真实工具调用与SSE冒烟，没证明所有工具。
- 改任何profile后重启并跑`verify.ps1`。

## 回退

- 当前默认：fast-128k和long-256k可一键切换；共同参数在`manifest.json/profiles`。
- 历史完整报告见`docs/lab-notes/`；仓库不自动部署旧单位1/2代码，因为那些步进参数已过时且部分无界思考不适合日常。
- 如果没有备份且要回退到某个旧脚本，只能从原始本机`C:\dsh_model_home\ops\baselines\...`或你保存的私有历史版本取回；本发布包只保留当前可复现主路径与实验证据。
