# 文档地图（2026-12-30）

## 当前第四套：Strata

- [../README.md](../README.md) — **展示面**：问题、结论、方法/结果、为什么快/瓶颈、质量、快速入口。
- [strata/README.md](strata/README.md) — 第四套配置、实现与运维注意。
- [strata/EXPERIMENTS.md](strata/EXPERIMENTS.md) — 方法/条件/结果/为什么的详细技术记录。
- [strata/CHINESE-THINKING.md](strata/CHINESE-THINKING.md) — 软规则→强制前缀→预算；复测与边界。
- [strata/RUNBOOK.md](strata/RUNBOOK.md) — 复现参考、启停/回退、已知坑（非一键安装）。
- [strata/config-v2.json](strata/config-v2.json) — 机器可读参考。
- [QUALITY.md](QUALITY.md) — **质量检测方法**：功能验收、真实使用、官方KL/Top-1参考、未做项。
- [HISTORY.md](HISTORY.md)、[../CHANGELOG.md](../CHANGELOG.md) — 过程记录：逐步尝试的来历与文档更正。
- [../template/strata/](../template/strata/) — 原版模板、最终中文前缀模板。

## 旧 llama.cpp 三套（冻结历史，前三套）

以下仍是2026-12-28留下的原始llama.cpp资料，**原内容保留未改**；其中“当前推荐/当前日常档”是当时的状态。仓库自动启动脚本覆盖两个Q4_K_XL profile；第三套IQ4_XS只保留在维护者本机。当前第四套不靠它们启动。

- [REPRODUCE.md](REPRODUCE.md)、[RUNBOOK.md](RUNBOOK.md)、[SECURITY.md](SECURITY.md)
- [ARCHITECTURE.md](ARCHITECTURE.md)、[HARDWARE.md](HARDWARE.md)、[LIMITS-AND-UPPER-BOUND.md](LIMITS-AND-UPPER-BOUND.md)
- [EXPERIMENTS.md](EXPERIMENTS.md)、[DECISIONS.md](DECISIONS.md)、[PACKAGING-AUDIT.md](PACKAGING-AUDIT.md)
- [lab-notes/](lab-notes/)；[../evidence/README.md](../evidence/README.md) + `../evidence/raw/`（原仓库已有）
- [../archive/2026-12-28-llama-v1/](../archive/2026-12-28-llama-v1/) — 被当前入口文档替代的旧README/AGENTS/manifest/SHA原文；完整旧树见git历史。

## 机器可读入口

- [../manifest.json](../manifest.json) — 旧llama字段保留兼容；`owner_current_configuration`/`configuration_inventory`/`strata_reference`是当前第四套入口。
- [../profiles/](../profiles/) — 仍是llama.cpp两套可执行profile；不要用于Strata。第四套看[strata/config-v2.json](strata/config-v2.json)。
- 当前离线展示不包含第四套原始实验数据/响应（只在维护者本机审计包与上一版git提交历史）；文中的aggregated数字用于论证，并带样本/条件/限制。
