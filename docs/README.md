# 文档地图（2026-12-30）

## 当前状态：第四套 Strata

- [strata/README.md](strata/README.md) — 当前配置、速度口径、中文思考摘要。
- [strata/OPTIMIZATION.md](strata/OPTIMIZATION.md) — 0.1.94→0.1.97 全部有效/否决试验、样本量/范围。
- [strata/CHINESE-THINKING.md](strata/CHINESE-THINKING.md) — 中文模板、强制前缀、原生预算、10项复测与bug。
- [strata/EVIDENCE-AUDIT.md](strata/EVIDENCE-AUDIT.md) — **先看**：旧摘要错误、撤回项、重算口径。
- [strata/RUNBOOK.md](strata/RUNBOOK.md) — 复现/操作/回退参考（非一键安装）。
- [evidence/strata/README.md](../evidence/strata/README.md) — 脱敏原始复测与重算产物。

## 历史：llama.cpp 三套基线（前三套）

以下文档保留2026-12-28的llama.cpp实验/部署资料。维护者本机前三套仍完整保留但当前停止；其中仓库自动脚本覆盖Q4_K_XL的两个profile，IQ4_XS第三套只在维护者本机保留。**旧的“当前推荐/当前日常档/默认”等表述是那个时点，不代表第四套。**

- [REPRODUCE.md](REPRODUCE.md)、[RUNBOOK.md](RUNBOOK.md)、[SECURITY.md](SECURITY.md)
- [ARCHITECTURE.md](ARCHITECTURE.md)、[HARDWARE.md](HARDWARE.md)、[LIMITS-AND-UPPER-BOUND.md](LIMITS-AND-UPPER-BOUND.md)
- [EXPERIMENTS.md](EXPERIMENTS.md)、[DECISIONS.md](DECISIONS.md)、[PACKAGING-AUDIT.md](PACKAGING-AUDIT.md)
- [lab-notes/](lab-notes/) — 逐阶段历史笔记，保留原样。

## 机器/证据入口

- [manifest.json](../manifest.json)：保留旧runtime/model字段供脚本使用；新增`owner_current_configuration`及`strata_reference`指向第四套。
- [profiles/](../profiles/)：仍为llama.cpp两个可执行profile（`fast-128k`、`long-256k`），**不要拿它们喂给Strata**。当前第四套配置在[strata/config-v2.json](strata/config-v2.json)。
- [evidence/strata/](../evidence/strata/)：第四套原始复测/统计；旧llama原始证据仍在`evidence/raw/`。
- [SHA256SUMS](../SHA256SUMS)：更新后的仓库文本/证据校验和（不包含外部二进制/模型）。
