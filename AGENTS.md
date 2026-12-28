# 给后续 AI 的操作入口

你在一个经过本机实测的 Qwen4 本地推理部署包里。目标：**复现当前状态、验证事实、不要重复已失败的调优。**

## 先做什么

1. 读 `manifest.json` 和对应 `profiles/*.json`；它们优先于任何旧报告。
2. 读 `docs/REPRODUCE.md` 了解路径/下载/启动/验收。
3. 做任何变更前读 `docs/EXPERIMENTS.md` 和 `docs/DECISIONS.md`。
4. 中文与用户沟通；结论先行，证据/推测分开。未实测就说未实测。

## 当前应复现的配置

- 运行时：llama.cpp b13712官方Windows CUDA13.5包（哈希在manifest）。
- 模型：`Qwen4-35B-A3B-UD-Q4_K_XL`两个分片（哈希在manifest），不是官方原版Qwen，别换模型而声称复现。
- 日常档 `fast-128k`：`-c 131072`；`long-256k`：`-c 262144`。其余相同。
- 冻结的思考：服务端中文思考模板；`--reasoning on --reasoning-format deepseek --reasoning-effort xhigh --reasoning-budget 8192 --reasoning-preserve`；预算提醒文案在profile。
- 速度：`-b 2048 -ub 2048 --threads 16 --threads-batch 16 --cache-ram 8192 --lazy-mode auto --moe-cache-fit --moe-cache-cpu-share 0 --cache-type-k q8_0 --cache-type-v q8_0 -fa on --spec-type none -ngl 99 --fit-target 1024`。
- API：`--api-key-file <Root>\ops\qwen4-api-key.txt`，默认0.0.0.0:8080，仅可信LAN；OpenAI模型别名`qwen4-35b-a3b-uncensored`。
- MTP关闭；PLE不整表加载；不要把CacheRam改回0。

## 不要做

- **不要优化/更改思考行为来提速度**：用户已验收当前中文thought、xhigh、8192和模板。除非用户明确重新开放此方向。
- 不要把模型/权重/ZIP提交到Git；不要写或打印API key，不要在日志/命令参数暴露key值。不要把`api-key.example.txt`当可用key。
- 不要用旧报告里的中间PID/路径当当前事实；运行时看当前机器的`logs/qwen4-current.json`。服务若在思考/使用，先别停。
- 不要重复MTP深度1/2/3、CPU share 0.25/0.5/0.75、PLE LazyMode off、ubatch1024/3072、线程12/20/24/32、Batch4096这些已测无益尝试，除非硬件/负载变了并且你明确重新A/B。
- 不要把128K说成默认256K；当前用户日常用128K高速档，普通launcher默认256K长档。两个都要留。
- 不要假设DSH客户端配置已自动同步；改服务端context时，客户端`contextWindow`/compaction也要匹配。`clients/dsh`只是示例。

## 验收与边界

- 先用 `scripts/verify.ps1`；它只读当前服务并发一个短冒烟。`verify-artifacts.ps1`重算**大**模型哈希，耗时较长。
- 单轮数字是参考，不是分数挑战。已有样本量有限、同机顺序测量；不要把测量噪声当收益。
- `docs/LIMITS-AND-UPPER-BOUND.md`里区分了实测事实与推断。DDR5、24GB GPU未实测。
- 打包/上传边界：本仓库由维护者本地打包，上传另有人负责。用户未要求就不要再上传、改外部账户或创建release。
- 发现文档冲突时：`manifest.json`+`profiles` > `README` > 本文件 > `docs/lab-notes`历史。
