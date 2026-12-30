# Changelog

本项目的过程记录。性能结论的详细条件见`docs/strata/EXPERIMENTS.md`，当前状态见`README.md`，早期逐阶段笔记见`docs/lab-notes/`。旧版本不删除：除git历史外，被当前入口替代的文件原文放在`archive/`。

## 2026-12-30 — 文档重写：从实验流水账改为项目展示

### Changed

- **README重写为展示面**：开头直接回答这是什么项目；列出本机四套配置、当前第四套参数、实测速度与口径、方法/结果表、为什么在这个环境快与瓶颈、质量检测做到哪、快速上手、边界与来源。
- 新增`docs/HISTORY.md`：2026-12-28 llama.cpp三档 → 12-29换Strata优化 → 中文思考两次迭代 → 12-30证据复核的过程。
- 新增`docs/QUALITY.md`：把功能冒烟、真实使用接受、官方有损路由参考结果/95%区间、未做质量基准分开。
- 新增`docs/strata/EXPERIMENTS.md`（由上一版`OPTIMIZATION.md`改名并整理）：方法/结果/为什么的详细技术记录。
- 重写`docs/strata/README.md`、`CHINESE-THINKING.md`、`RUNBOOK.md`、`docs/README.md`、根`AGENTS.md`、`manifest.json`为当前第四套入口。
- 保留原llama旧文档与旧`evidence/raw/`；不再在旧文档顶上加统一banner（更新前文档原文在git历史，入口文档原文在archive，内容完全未改）。

### Removed

- 删除上一提交新增的大块实验数据/审计文件（`evidence/strata/*`、`docs/strata/EVIDENCE-AUDIT.md`、`docs/strata/BASELINE.md`）。这些数据只是论据，不是仓库展示成果；完整数据继续留在维护者本机。
- 第四套原始results/响应不再入public tree。README只保留聚合统计和官方参考，且注明测量条件。

### Preserved

- `archive/2026-12-28-llama-v1/`：更新前的README/AGENTS/manifest/SHA256SUMS原文快照。
- git提交`09d04f28ea…`及之前：旧llama.cpp初始版本完整历史；`cfa11fa…`：第一次Strata更新（含被重组的实验数据，历史可追溯，不在当前树）。
- `profiles/`、`scripts/`、旧llama的`docs/`、旧模板和旧`evidence/raw`均保持原内容（本次未改）。

### Corrections（事实更正）

- 撤回“中文强制前缀稳定把速度139→123、原因是MTP接受率下降”：真实长输出与带中文的新bench是不同输出组成；新bench接受率约65.1%≈旧64.9%。保留两种真实速度口径：
  - 历史上未加中文短bench n6均133.65；
  - 2026-12-30带中文同短bench n6均118.23（但已混合正文，非纯prefix成本）；
  - 注入后真实长输出≥1000token n75均164.2、中位157.9（维护者DSH看到146–160）。
- 撤回“reserve384十样本122.34/+8%/最优”：`opt11`标签写384但原始`settings.user_args`实际448。真384早期4样本均124.5；当前384继续保留，但不称已证明最优。
- `ROUTE_TAIL_SKIP=7`12样本均值129.53正确，范围应为116.2–143.6，不是旧117.9–143.6（旧只取了前6样本）。
- 中文测试旧数字没有原始响应的不再引用；以2026-12-30重跑10项功能+数学题4次（1次无可见reasoning、3次正常中文）为准。长英文system仍有少量拉丁技术词。
- 记录教训：不把对话摘要/标签当证据；对照要同输出组成/同条件；小样本为描述性结果非统计证明。

### Repository / metadata

- 仓库改名为 **`qwen4-35b-a3b-rtx4070-x99-local-serving`**：机器可读地包含模型/qwen4 a3b/RTX4070/X99/local serving检索词。旧URL由GitHub重定向。
- 描述/主题更新为Qwen4-35B-A3B、RTX4070、Xeon X99、local LLM、Strata、llama.cpp、256K context、Chinese reasoning等（见仓库About/topics）。
- README等新增/改写文本的结构参考GitHub官方README解释与Strata公开报告写法：**what/why/how + 方法、条件、样本、结果、区间、限制、未验证**，不把数据堆当展示。

## 2026-12-30 — `cfa11fa` 第一次Strata更新（历史，已被上面的重构替代）

- 尝试：把维护者第四套Strata工作全部带入仓库——改写README/AGENTS/manifest、加`docs/strata/`中文模板/优化/中文测试、加入大量脱敏实验数据、给旧llama文档加banner、重算SHA。
- 结果：远端`main`从`09d04f28ea`推到`cfa11fa9bee…`，29文件。
- 复盘问题：把项目展示写成实验数据堆、对旧入口文档做了大替换而不是保留原文、标题/仓库名没有覆盖RTX4070/X99/Qwen4-A3B等搜索关键词。因此有上一节的重构。
- 有效的技术工作仍保留：第四套配置/验证、中文前缀与预算、证据纠错结论，均整理进当前README/docs；原始数据/审计大文件移出当前树。

## 2026-12-28 — 初始发布（llama.cpp基线）

- `4edab89577` Initialize repository；`09d04f28ea` Initial release: Qwen4 local serving package (Unit 2.3)。
- 内容：Windows/CUDA13.5固定版本llama.cpp b13712与模型分片；fast-128k/long-256k profile；启动/verify脚本；中文模板与硬预算8192；experiment ledger与lab notes；MTP/CPU share/ubatch/线程/CacheRam等否决项；旧证据`evidence/raw`。
- 当时状态与原始文档见`archive/2026-12-28-llama-v1/`或git提交。该阶段维护者日常用128K档；当前已改为第四套Strata Q4_K_XL 256K。
