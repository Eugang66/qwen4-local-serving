# Qwen4 本机服务使用说明（单位2.3：有界深度思考 + 速度调优 + 前缀缓存）

> 当前默认=单位2.1的思考设置 + 单位2.2速度调优 + 单位2.3跨请求前缀缓存CacheRamMiB8192。单位1、单位2、单位2.1、单位2.2原文件均在 `C:\dsh_model_home\ops\baselines\` 下备份。

## 当前状态与启停

- 当前 llama-server 正在运行单位2.3的128K高速档（建议日常用），PID以 `C:\dsh_model_home\logs\qwen4-current.json` 为准；普通`Qwen4-Start.cmd`仍是256K入口。
- 双击桌面 `Qwen4-Start.cmd` 启动；`Qwen4-Stop.cmd` 停止。
- 网页：`http://192.168.31.59:8080/`；OpenAI API：`http://192.168.31.59:8080/v1`；模型名：`qwen4-35b-a3b-uncensored`。
- API key 在 `C:\dsh_model_home\ops\qwen4-api-key.txt`；只在可信局域网使用，不要发公网。
- 防火墙只放行 LocalSubnet 到 TCP 8080。修改端口还要同步改 `allow-lan.ps1` 并重跑 `Qwen4-Allow-LAN.cmd`。

## 单位2.3默认值

| 项目 | 当前值 | 说明 |
|---|---|---|
| ContextSize | 262144 | 256K上下文 |
| Reasoning | on | 启用思考；极少数请求仍可能无 reasoning，需按实际输出检查 |
| ReasoningEffort | xhigh | 仍为最高档；若日常任务仍慢，可手动改 high 试对照 |
| ReasoningBudget | 8192 | 单请求思考预算硬上限（约2.5–4分钟量级）；不是最低保证 |
| ReasoningBudgetMessage | 停止继续权衡，采用当前最优可执行方案，立即调用工具或给出最终答案。 | 到点写入思考区，提示收口；真正硬边界是预算 |
| ChatTemplateFile | `C:\dsh_model_home\ops\qwen4_chat_template_zh_reasoning.jinja` | 中文思考＋反循环协议 |
| Temperature / TopP / TopK / MinP | 1.0 / 0.95 / 20 / 0.0 | 官方思考模式推荐起点 |
| PresencePenalty / RepeatPenalty / Seed | 0.0 / 1.0 / -1 | |
| CacheTypeK / CacheTypeV | q8_0 / q8_0 | 省显存给256K上下文与专家缓存 |
| ParallelSlots / FlashAttention | 1 / on | 单并发 |
| BatchSize / UbatchSize | 2048 / 2048 | 速度调优：比自动4096释放约1.16GiB计算缓冲给专家缓存 |
| MoeCacheFit / MoeCacheMiB / MoeCpuShare | true / 0(自动3039) / 0 | 主机专家pinned；最终解码约45.6 tok/s |
| MtpEnabled | false | 实测深度1/2/3全部比关闭慢，保持关闭 |
| LazyMode | auto | PLE按需读；实测off常驻内存无收益，保留auto |
| Threads | 16 | 12/20/24/32扫过，无稳定增益，保持16 |
| CacheRamMiB | **8192** | 单位2.3新默认。跨侧请求保存长前缀KV；不改输出/上下文/KV精度 |

速度实测（2026-12-28）：同一700-token xhigh生成任务，单位2.1基线38.47/38.74（均约38.6）→单位2.2 45.34/45.86（另两轮45.31/45.91，合并均值约45.6，**+18%**）。8026-token长提示prefill由1158.6降到约907.8 tok/s（约-22%），这是换缓存/解码速度的代价。对比`CPUshare0.5+ub2048`：decode44.87、prefill991.5；最终选`CPUshare0+ub2048`，对长输出总时延更有利，短提示则0.5可能更好。详细记录 `ops/unit22-report.md`。

## 模板里的思考协议

系统头要求（英文强调＋中文规则）：
- `<think>` 内全程简体中文，禁止英文思考；代码、命令、标识符、路径、错误原文可原样保留。
- 先对齐用户需求与参考做法的差异，只保留能推动下一步的有效推理。
- 方案一旦可执行就停止权衡并行动；不要反复比较已否决的方案。
- 不确定细节用最小工具实验验证；同一方法连续失败两次，先停下核对错误与环境。

每条用户消息末尾的短提醒重复这些关键点。模板从官方兼容模板复制，保留原有工具调用语法。早期只用 system 头时模型仍说英文，已否决；强行在用户消息后插入假 system 轮次会导致解析失败，也已否决；当前规则有效。

**实测**：
- 简单题：`reasoning_content` 22字符、中文“用户要求只回答...直接输出即可。”；正文正确。
- 工具请求：`finish_reason=tool_calls`，合法 `get_weather({"city":"Beijing"})`，中文思考27字符；不破坏工具。
- SSE：11个中文推理增量后到3个正文增量。
- **硬预算试验**：临时设128预算，复杂方案题在 thought 252字符处出现预算提醒并停止权衡，最终正常输出1864 token完整方案，finish_reason=stop。证明到点收口实际生效；随后恢复默认8192。超长1小时失控循环的防御在运行时层，不只靠提示词。

## 调参位置

编辑桌面 `Qwen4-Start.ps1` 顶部 `param(...)`，保存后先 Stop 再 Start。新增：
```powershell
[int]$ReasoningBudget = 8192
[string]$ReasoningBudgetMessage = '...'
```
- 想更快：改 `ReasoningEffort` 为 `high` 或 `low`，或降低 `ReasoningBudget`（如2048/4096）；不要将 `ReasoningBudget` 设回 -1。
- 真正很难的证明/架构问题才临时升预算到16384等，不默认常开。
- DSH 的 `maxTokens:49152` 是最终回答+思考总上限；服务端思考预算负责限制思考部分，两者分开。
- 修改模板文件后必须重启；模板异常时的回退副本在 `C:\dsh_model_home\ops\baselines\unit2-20261228\qwen4_chat_template_zh_reasoning.jinja`。

## DSH 测试机配置（仍需你复制回去）

桌面 `cordis.patch.yml` 已备好但此前你还没拷回测试机。它仍是单位2.2所需（思考设置未变）：
- default model `qwen4-local / qwen4-35b-a3b-uncensored / reasoningEffort:xhigh`
- `contextWindow:262144`, `maxTokens:49152`
- `reasoningEfforts`: low/high/xhigh 映射；删除 medium；不提供 off
- 原配置备份 `cordis.patch.unit1-testmachine.bak.yml`

复制到测试机 `%USERPROFILE%\.dsh\profiles\desktop\cordis.patch.yml`，完全退出重开 DSH，新建会话。其默认压缩阈值按同版本0.3.0-rc.5计算约147456 tokens（56.25%）。

## 项目侧工作方法（提示词之外的实装）

新增 `C:\dsh_model_home\ops\prompts\qwen4-borrow-protocol.AGENTS.md`，并复制到桌面 `Qwen4-借鉴式工作协议.AGENTS.md`。把内容合并到测试机项目的 `AGENTS.md` 顶部或对应工作区。它负责“思考内容”：
- 先写需求差集：用户目标/参考实际解决的问题/同构处/差异处；
- 只选一个主方案和最多一个备选，优先最小可逆动作与工具反馈；
- 同一方法失败两次熔断，核对环境后再决定换方法，否则停下报告；
- 用可观察结果验收，成功后回写方法，不保存冗长原始思考。

位置分工：服务端模板管语言、简洁、先行动和硬边界；项目 AGENTS 管具体任务的需求对齐与借鉴方法；工具/测试给客观对错。不要把所有规则都塞成一个巨型提示词。

## 工作记录

- 诊断与单位2：`C:\dsh_model_home\ops\unit2-report.md`
- 单位2.1说明与验收：`C:\dsh_model_home\ops\unit21-report.md`
- 单位2.2速度调优：`C:\dsh_model_home\ops\unit22-report.md`
- 当前运行记录：`C:\dsh_model_home\logs\qwen4-current.json`
- 本轮验证：`unit21-smoke-simple-v2.json`, `unit21-budget-test-128.json`, `unit21-tool-test.json`, `unit21-stream.sse` 位于 logs。

## 可选高速档：128K上下文（2026-12-28第二轮实测）

- 默认不变：双击 `Qwen4-Start.cmd` 仍是256K单位2.2，当前服务也是256K。
- 桌面新增 `Qwen4-Start-128K.cmd`：先双击 `Qwen4-Stop.cmd`，再双击它；用相同模型、xhigh/8192/中文模板、ubatch2048/cs0，只把ContextSize改为131072。要回默认，先Stop再双击`Qwen4-Start.cmd`。
- 实测：GPU专家缓存3039→5123MiB；decode45.61→57.59tok/s（+26.3%）；8026-token prefill907.8→985.5tok/s；75,626-token大提示1330tok/s/56.85s。
- 为何不设默认：它只能放131072token；已准备的DSH配置声明262144，如果服务器悄悄变小，客户端会误以为还有空间，可能到128K才报错。给DSH用高速档时，需要同时把contextWindow设为131072并相应调整compaction阈值/headroom；未在测试机验证过这一套，所以先保留256K零配置主路径。
- 真实日志参考（15:05–17:24，52次，零错误）：最大上下文78,281，所有请求均低于128K；但prompt处理用了383秒、生成667秒，长prefill占比高，所以高速档价值主要在重复长上下文任务。
- 128K档下ubatch1024更慢（decode均55.27/prefill722.65），所以仍用2048；Batch4096+Ubatch2048只带来噪声级/约1.7%差异，不采纳为默认。

## 单位2.3：前缀缓存为什么有用、怎么用（2026-12-28第三轮）

- 默认 `CacheRamMiB=8192` 已写入启动脚本。无需额外操作；`Qwen4-Start-128K.cmd` 与普通256K启动都会使用这个值。
- 单槽正在处理的连续对话本来会做LCP前缀复用；开启RAM缓存后，**被小侧请求顶出/闲置的主上下文**也能被保存再恢复。启动日志的`--cache-idle-slots requires --cache-ram`提示了这个机制。
- 同机实测三段A→B→A2：约8K提示回A时，缓存0重算7902/8026 token、客户端7.69s；缓存8192只重算2050 token、2.52s（约-67%）。约75K提示：缓存0重算75502/75626 token、64.34s；缓存8192只重算2050 token、2.89s（**约-95.5%等待**）。首次A的耗时基本不变，所以这是减少重复prefill，不是提高单token decode速率。
- 多占的是空闲主机内存：75K大场景后进程WS约21.8GiB/private32.8GiB、系统空闲约97.8GiB，仍很富余。不改模型/思考/KV/上下文，不降低输出质量。
- MTP为什么没采用：草稿头先猜token、主模型批量验证；本机深度1/2/3接受率71%/55%/35%，平均接受长度没有随深度提高（约1.71→2.11→2.06），草稿与验证计算、DDR3专家加载/显存缓存争用却增加，结果35.53/32.87/27.01都低于无MTP38.60。草稿头都在CUDA0。详见 `ops/unit23-report.md`。
- 最新报告：`ops/unit23-report.md`。若要回退到单位2.2，用 `ops/baselines/unit2.2-20261228/Qwen4-Start.ps1` 覆盖桌面启动脚本，停止后重启。
