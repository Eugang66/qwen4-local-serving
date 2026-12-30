# 第四套：Strata · Q4_K_XL 256K · 中文思考快档

状态：2026-12-30（Asia/Shanghai）证据审计后。维护者当前运行此配置；前三套llama.cpp冻结保留、全部停止。Strata是第三方专用引擎，本仓库**不分发其二进制**，也没有声称全新机器一键安装验证过。

## 配置一览（从运行配置读取）

| 项 | 值 |
|---|---|
| preset | `qwen4-256k-optimized-v2` |
| 运行时 | Strata CLI `0.2.44` / Terminal build `0.1.96`；Qwen4 engine `0.1.97-windows-x86_64-cuda-cuda13` |
| 模型 | Qwen4-35B-A3B-abliterated UD-Q4_K_XL，custom label `qwen4-q4xl-256k`，262144上下文 |
| 思考 | `xhigh` / thinking on；Vision off |
| 草稿 | 显式 `drafting=mtp`；draft vocab `cjk`；`qwen4_mtp_spec=3` |
| 内存 | KV `int8`；prefill `16384`；VRAM reserve `384MiB` |
| 速度环境 | `STRATA_ROUTE_TAIL_SKIP=7`、`STRATA_L3_PF_TOP=8` |
| 运行路径（维护者） | `C:\dsh_model_home2`；`0.0.0.0:8080`；API key必需、LAN仅本机子网 |
| API模型ID | `qwen4-35b-a3b-custom-qwen4-q4xl-256k` |
| 中文思考 | 中文规则模板 + 强制中文思维前缀 + shared `reasoning_budget_tokens=8192` |

配置参考：[config-v2.json](config-v2.json)。操作说明：[RUNBOOK.md](RUNBOOK.md)。
安全回退：旧Llama安全速度preset `qwen4-256k-optimized-v1`仍在维护者本机；要原版英文thinking需将`ChineseThinking=false`后重启（只换preset名不够，模板共享）。

## 速度证据：两个真实口径

|口径|n|均 tok/s|中位|范围|说明|
|---|---:|---:|---:|---|---|
|历史未加中文前缀，短bench|6|133.65|133.45|130.9–136.5|每轮700 tokens都是reasoning|
|2026-12-30带中文前缀，同短bench|6|118.233|116.15|95.4–140.8|每轮仅275–366 reasoning tokens，其余已经进入正文|
|注入后真实`done`日志，输出≥1000tokens|75|164.2|157.9|131.5–226.4|22:48–00:31，包含少量早先诊断请求|
|其中输出≥5000tokens|10|168.21|161.25|—|单条12978 tokens/84s=157.3tok/s|

**短bench和真实长输出测的不是同样输出组成。** 新bench的MTP草稿接受率为2033/3122=65.1%，旧`opt23`为2100/3237=64.9%，接受率基本相同；因此不能把118 vs133的差说成MTP退化，也不能当纯prefix成本。实际DSH里看到的146–160在长输出日志中有依据。

旧阶段已复算：0.1.94 off基线 n5均85.34 → 显式MTP n4均107.20（+25.6%）→ CJK词表两批8均112.725（+5.2%）。完整表、样本、否决项在[OPTIMIZATION.md](OPTIMIZATION.md)。

## 中文思考怎么做的

1. system头强简体中文规则 + 每条user尾提醒；soft模板与旧llama模板逐字节一致（`template/qwen4_chat_template_zh_reasoning.jinja`，SHA-256 `68ef4b4d…698f`）。
2. **最终强制中文思维前缀**：在生成入口预填`好的，我会用简体中文思考。`，模型从已开始的中文思维续写。见[template/strata/qwen4_chat_template_zh_prefill.jinja](../../template/strata/qwen4_chat_template_zh_prefill.jinja)，SHA-256 `74e9dc8b…91de`；这是prompt tokens，不会出现在返回的reasoning_content开头。
3. shared settings：`{"reasoning_budget_tokens":8192}`；请求自己的预算优先。到点强制收尾。

2026-12-30重跑10项（[原始响应](../../evidence/strata/zh-live-20261230.json)）：普通题、严格JSON、短英文system冲突、硬预算、get_weather、多轮、长英文system及历史英文reasoning追问均按预期；`reasoning_effort=off`不thinking。
但**不是hard保证**：数学题4次中1次没有可见reasoning（答案仍对），另3次正常；长英文system的reasoning中仍有116个拉丁字符（多为技术词）。模型自行循环是模型问题，不是脚本注入。

已知供应商行为：到硬预算时Strata在thinking末尾追加英文`I have thought about this long enough; time to give my answer.</think>`，不是模型改回英文；未改供应商源码。`ThinkingBudgetTokens=0`可以取消硬上限，但失去防无限思考。完整细节见[CHINESE-THINKING.md](CHINESE-THINKING.md)。

## 为什么有证据审计

旧摘要曾声称：
- “中文前缀把速度从139降到123，MTP接受率下降”——**撤回**：真实长输出日志和今天同bench数据不支持这种稳定因果。
- “reserve384十样本均122.34/中位124.85/+8%/最快”——**撤回**：`opt11`文件名标384但原始`settings.user_args`实际是448；真384早期仅4样本均124.5。384当前仍在用，但未被证明最优。
- “ROUTE_TAIL_SKIP=7范围117.9–143.6”——**改**：12样本范围116.2–143.6（旧范围只取了前6个）。

证据审计记录了错误原因（把上下文压缩后的摘要当原始证据）、逐项更正、原始值来源和未测边界：[EVIDENCE-AUDIT.md](EVIDENCE-AUDIT.md)。原始证据只有204个旧结果JSON+新增7个bench；小样本非盲测。不要把历史均值当SLA或统计显著。

## 文件

- [OPTIMIZATION.md](OPTIMIZATION.md)：0.1.94→0.1.97阶段表、被否决项、原始样本数/区间。
- [CHINESE-THINKING.md](CHINESE-THINKING.md)：模板/前缀/预算、10项新复测、异常与限制。
- [EVIDENCE-AUDIT.md](EVIDENCE-AUDIT.md)：旧错误/撤回/重算。
- [RUNBOOK.md](RUNBOOK.md)：复现参考、重启注意事项、回退。
- [evidence/strata](../../evidence/strata/)：脱敏汇总与合成测试原始响应。
- [AGENTS.md](../../AGENTS.md)、[docs/README.md](../README.md)：后续AI/资料地图。
