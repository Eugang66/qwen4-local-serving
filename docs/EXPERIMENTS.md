# 实验总账：有效、失败、条件与未验证

> **状态说明（2026-12-30）**：本文件仍是**旧llama.cpp三套基线阶段**的历史资料；其中“当前推荐/当前日常档”等是当时（2026-12-28）的状态。维护者当前运行的是第四套Strata中文思考快档，现状入口见 [docs/strata/README.md](strata/README.md)，数字/撤回见 [证据审计](strata/EVIDENCE-AUDIT.md)。

所有结果来自同一台参考机器（见`HARDWARE.md`），2026-12-26至12-28。`evidence/raw/`有可机器读取的原始JSON；`lab-notes/`是当时的完整报告，部分中间“当前”已过时，以本表和`manifest.json`为准。

## 结论速览

| 结论 | 状态 | 关键数字 |
|---|---|---|
| 服务端硬预算＋中文反循环模板 | 采用，思考冻结 | 低预算128 token试验能在到点强制收口；实际8192把失控的一小时级循环压到分钟级 |
| ubatch/batch 2048换GPU专家缓存 | 采用 | 256K decode 38.60→45.61tok/s；缓存1876→3039MiB |
| 128K高速档 | 采用为日常档 | 缓存3039→5123MiB；decode45.61→57.59tok/s；8K prefill907.82→985.47tok/s |
| CacheRamMiB 8192 | 采用（单位2.3） | 75K上下文A→B→A2等待64.34s→2.89s；重算token75502→2050 |
| MTP草稿头深度1/2/3 | **全部否决** | 35.53/32.87/27.01 vs无MTP38.60tok/s；接受率71%/55%/35%仍输 |
| CPU share非零 | 条件有效但不默认 | ubatch4096时0.5曾41.56>38.60；最佳ubatch2048时cs0更快，0.25/0.5/0.75都无益 |
| PLE整表常驻RAM（LazyMode=off） | 无收益，不采用 | cs0.5 ub2048：44.35 vs auto44.87；多占约10.5GiB |
| ubatch 1024/3072 | 比2048差 | 256K cs0：43.94/42.40；128K ub1024 decode均55.27、prefill722.65 |
| Threads 12/20/24/32 | 无稳定收益，保持16 | 12复测：57.86首轮→57.40次轮；prefill1032.8→936.3，均值与16持平 |
| Batch4096 + Ubatch2048 | 证据不足，不改 | 256K prefill923.55vs907.82(+约1.7%)，decode45.36在噪声内 |
| q4 KV /更低量化/再砍上下文 | 未做，不属“保当前质量” | 需单独质量/能力验收 |
| DDR5平台、24GB GPU | 仅分析，未实测 | 不写入实测结果 |

## 测试口径

- **decode基准**：同一中文说明文提示，`temperature=0, seed=42, max_tokens=700`，实际进入xhigh思考，取服务端`timings.predicted_per_second`；单位tok/s。不是短请求，也不是长最终回答专项。
- **prefill基准**：约8026 token中文巡检记录题，max_tokens=8，取`timings.prompt_per_second`和ms；长提示首次/冷前缀测量。
- **前缀缓存场景**：上下文A（约8K/约75K token）、小侧请求B（87 prompt token）、回到共享前缀A2；记录`prompt_n`、耗时、客户端wall。A2差别只在尾部问题措辞。
- 同一进程顺序测试，有限重复，没做随机化/盲测；温度0下reasoning文本长度仍可能变化。性能数字是操作同一版本的相对证据，不是固定SLA。
- 每次改参都要停止/重启（部分启动失败也记录在案，如PowerShell布尔参数绑定失败；不把失败启动当结果）。没有改模型/权重，除明确列出的对比。

## 1. 思考行为（冻结）

### 单位1：32K、Reasoning off、F16 KV

- 300 token长生成解码约50.8tok/s；短问答约52.3tok/s；12K日志检索prompt约1789tok/s。
- 32K上下文在真实DSH请求中撞到40600>32768、truncated等，且旧客户端配置缺capacity/无合法effort映射导致模板冲突。单位1只是起点，不是当前目标。

### 单位2：256K、q8 KV、xhigh、ReasoningBudget=-1

- 思考无上限；一次长测试出现约1小时、32531字符/876行，反复在write/apply_patch/edit之间摇摆（“让我”多、reconsider多次），结果拖极长且用户不接受。
- 也试过只在system头注入中文、之后再在user消息尾加规则；最终语言协议需要强措辞并且随每条user消息提醒。强行插入伪system轮次造成模板解析失败，已撤回。
- 因此不再追求“无限思考时间越长越好”；用户明确接受有界深度的质量上限。

### 单位2.1：有界思考（当前冻结）

- `ReasoningBudget=8192`，超预算由运行时强制结束think并注入收口提醒；不是只靠模型自觉。临时用`-ReasoningBudget 128`启动复杂设计题：reasoning约252字符（包含到点提醒）后转入回答，最终正常finish=stop、completion1864、52.5秒、37.4tok/s。之后恢复8192。
- 正常小问：中文reasoning约22字符；工具调用finish=tool_calls、合法`get_weather({"city":"Beijing"})`；SSE返回中文reasoning增量后到正文。模板中英文强调规则需保留，删弱过语言强制后模型又转英文，已复测否决。
- 用户“3测”：15688字符/373行，无“让我”/reconsider循环，进入实际几何/SVG/JS设计；8192预算在它推敲细节时收口，全流程约7分钟，结果基本满足要求。用户认为思考质量可接受，**决定冻结思考优化**。
- 服务端模板/API key/默认档位是全局控制面；普通客户端不必逐台复制提示词。客户端如需精确上下文元数据仍需声明对应ContextSize。

## 2. 单位2.2：速度首轮

### 基线

- 256K、q8 KV、xhigh/8192、MTP关：decode 38.47与38.74（均约38.60tok/s）；8026 prefill约1158.6tok/s。
- fit：host experts 20672MiB pinned，GPU专家缓存1876MiB，compute约2342MiB，context约3468MiB，margin1024MiB；Ubatch自动4096。

### MTP草稿头（继承此前计划，先测）

命令行设MtpEnabled=true，日志确认`creating MTP draft context`与草稿头`--spec-draft-ngl 99 --spec-draft-device CUDA0`；API timings实际回报draft_n/draft_n_accepted。`/props`某字段显示not reliable but timings prove active.

| 深度 | decode tok/s | draft accepted | mean accepted len | 相对无MTP |
|---:|---:|---:|---:|---:|
|1|35.53|290/408=71.1%|1.71|约-8%|
|2|32.87|367/661=55.5%|2.11|约-15%|
|3|27.01|359/1017=35.3%|2.06|约-30%|

结论：**当前256K配置全否决**。草稿越深接受率下降、草稿量上升；host DDR3专家加载/GPU计算/KV与draft显存成本压过收益。128K/DDR5未重测，不当作永久定律。详细机理见`ARCHITECTURE.md`。

### CPU share（有交叉效应）

| 配置 | decode tok/s | 观察 |
|---|---:|---|
| cs0.25，ubatch自动4096 |38.70|几乎不变|
| cs0.50，ubatch自动4096|41.18,41.94（均41.56）|看似+7.7%|
| cs0.75，ubatch自动4096|41.62,41.10,41.94（均41.55）|相近|
| cs0.50，ubatch2048|44.96,44.75,44.91（均44.87）|低于cs0同ubatch|
| cs0.25，ubatch2048|42.98,43.19（均43.08）|反而差|
| cs0，ubatch2048|45.31,45.91,45.34,45.86（均45.61）|最佳|

结论：ubatch4096时CPU帮算未命中确有提升；但后来缩ubatch2048增加的GPU缓存更关键，且在最佳ubatch下CPU参与带来争抢/同步，cs0最好。不能把ubatch4096的+7.7%都归给CPU share。

### ubatch/batch、缓存分配

| ubatch（b同）| cs | GPU cache MiB | decode tok/s（样本） | 均值 |
|---:|---:|---:|---|---:|
|4096(自动)|0|1876|38.47,38.74|38.60|
|1024|0.5|3104|43.47,42.94,44.20|43.54|
|2048|0.5|3039|44.96,44.75,44.91|44.87|
|1024|0|3104|43.66,44.22|43.94|
|**2048**|**0**|**3039**|**45.31,45.91,45.34,45.86**|**45.61**|
|3072|0|2489|42.40|—|

最终：`BatchSize=UbatchSize=2048`、CPU share0、MTP off。compute2342→1178MiB，缓存1876→3039MiB。decode约+18.1%，但8K prefill1158.55→907.82tok/s约-21.6%。对长生成/长思考的总时延更划算，对极短回复则prefill代价可能占主导。

### PLE全常驻RAM

- `LazyMode=off`让fit host weights20672→31659MiB、WorkingSet约32.3GiB/private约43.2GiB。
- cs0.5/ub2048下decode44.44,44.05,44.56（均44.35）低于auto44.87；prefill1012对992在噪声内。
- 结论：不采用，auto更省内存；NVMe/页缓存并未构成主瓶颈。

### 短提示均衡备选（不默认）

最终cs0 ub2048长prefill908；cs0.5 ub2048 decode44.87、prefill991.5，对短回复更平衡。用户主要负载是长xhigh生成，默认选cs0。它是可选权衡，不是“0.5一定差”。

## 3. 第二轮：128K高速档

### 真实单位2.2日志（15:05–17:24）

- 52次timing请求，0错误/截断。
- 生成27014 token/666.6s，权重解码约40.5tok/s；prompt处理253924token/383.1s，约占总模型时间36.5%。
- 最大上下文78281token；所有请求<131072。大请求：77308token prefill101.27s@763；42186@55.68s；15K级718–773tok/s。
- 单槽前缀复用有效：56K历史后很多轮prompt_n仅344/776/40。CacheRam0只是禁用闲置槽保存，不是禁用当前槽复用。

### 只把ContextSize降到131072

fit：context3468→1768MiB，compute1178→794MiB，**GPU专家缓存3039→5123MiB**。

| 指标（其余同单位2.2） | 256K | 128K fast |
|---|---:|---:|
| decode（相同700token）|45.61（4次）|**57.37,57.81，均57.59（+26.3%）**|
| fresh prefill 8026 token |907.82tok/s|**985.47tok/s**|
| 大提示 |实际77308token@763tok/s/101.3s|合成75626token@1330.36tok/s/56.85s（同量级，不是同文）|

- 128K下再缩ub1024：cache5268MiB但decode53.37,57.17（均55.27）、prefill722.65；更差，仍用2048/cs0。
- 128K模式仅适合全上下文<131072；不能保证所有长任务。用户实际每日使用此档，反馈约52tok/s且干净正常。
- 未改默认launcher的ContextSize：客户端如果声明256K但服务只有128K会失配（可能上下文越界才触发error/compaction）。全系统“到手即用”的256K主路径保留。

### Batch与Ubatch解耦

256K `BatchSize=4096,UbatchSize=2048`：cache3039、compute1178与2048/2048相同；prefill923.55vs907.82（约+1.7%），decode45.36落在噪声内。仅一轮，不改默认。

## 4. 第三轮：线程与跨请求前缀缓存（单位2.3）

### 线程数（128K）

| Threads | decode各次（tok/s） | 均值 | prefill各次（tok/s） |
|---:|---|---:|---|
|16基线两次启动|57.37,57.81；56.39,57.98|57.39|985.47；987.73|
|12两次启动|57.30,58.43；56.81,58.00|57.64|1032.79；936.26|
|20|56.88,58.06|57.47|999.91|
|24|56.89,58.04|57.47|1001.98|
|32|56.80,57.98|57.39|969.29|

12线程首轮看似prefill+4.8%，复测消失。保持16。没有证据支持更多物理线程/逻辑线程增益。

### CacheRam：A→B→A2

128K fast，Threads16，只改CacheRamMiB。A读长巡检记录；B是独立小请求；A2回到同一长前缀的另一问。

约8K上下文：

| CacheRamMiB | A prompt_n /时间 | B prompt_n | A2 prompt_n | A2 prefill | A2 wall |
|---:|---:|---:|---:|---:|---:|
|0|8024 /8.37s|87|7902/8026|7.52s|7.69s|
|4096|8024 /8.04s|87|2050/8026|2.29s|2.54s|
|8192|8024 /8.05s|87|2050/8026|2.27s|2.52s|

约75K上下文：

| CacheRamMiB | A prompt_n /时间 | B prompt_n | A2 prompt_n | A2 prefill | A2 wall |
|---:|---:|---:|---:|---:|---:|
|0|75624 /59.59s|87|75502/75626|64.07s|64.34s|
|8192|75624 /59.82s|87|2050/75626|2.35s|2.89s|

结论：**CacheRamMiB=8192设为默认单位2.3**。首次A成本不变；侧请求后复用长前缀，75K等待约-95.5%。4096对8K足够，8192为长状态/多条余量。占用主机RAM而非VRAM；资源观测仍富余。输出质量设置未变。

## 5. 明确未测试/不应声称

- q4_0/q4_1 KV、混合K/V、再降权重量化、ContextSize<128K的“保质量”收益；会改变精度或可用上下文，需另行质量验收。
- DDR5平台、RTX3090/4090 24GB、其他GPU、不同CPU；所有性能增益预测未经实测。
- MTP在128K/DDR5/不同温度或非xhigh负载上是否翻盘；当前默认不启用。
- Qwen4-35B-A3B其他prompt的普遍无幻觉、长稳/高并发、多用户吞吐；本包只跑了单槽请求。
- 其他第三方引擎（ghost-infer/Strata/NInfer）未测试，不宣称它们不好；它们的多路聚合数字不等同这里单用户目标。
- `CacheRam`在超长多槽并发或磁盘prompt缓存`--cache-disk`未验证；仓库不给默认启用。

## 6. 证据索引（部分）

- 单位1：`evidence/raw/bench-long-generation.json`, `bench-long-prompt.json`, `baseline-current.json`。
- 单位2.1思考/工具/预算：`unit21-smoke-simple-v2.json`, `unit21-budget-test-128.json`, `unit21-tool-test.json`, `unit23-functional.json`。
- 单位2.2 MTP：`speed-mtp1.json`, `speed-mtp2.json`, `speed-mtp3.json`；baseline：`speed-baseline-decode*.json`。
- CPU share/ubatch/PLE：`speed-cpushare*.json`, `speed-cs0*.json`, `speed-unit22*.json`, `speed-*lazyoff*.json`, `speed-b4096-ub2048-*.json`。
- 128K：`speed-128k-decode*.json`, `speed-128k-longprefill.json`, `speed-128k-ub1024-*.json`, `speed-128k-ub2048-78k-longprefill.json`。
- 线程：`speed-128k-threads*.json`。
- 前缀缓存：`speed-128k-cache0-cache-scenario.json`, `speed-128k-cache4096-cache-scenario.json`, `speed-128k-cache8192-cache-scenario.json`, `speed-128k-cache0-75k-cache-scenario.json`, `speed-128k-cache8192-75k-cache-scenario.json`。

原始JSON含当时服务器完整settings（包括Args）。它们不含API key值；路径只属于实验机，不代表你机器上的路径。
