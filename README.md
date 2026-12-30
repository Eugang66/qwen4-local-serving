# qwen4-local-serving

一份在 Windows 上实测的 Qwen4-35B-A3B 本地服务包，以及配置、速度、中文思考与失败记录。

**2026-12-30 更新：本机现在的当前配置是第四套——Strata Q4_K_XL 256K 中文思考快档。** 原来的 llama.cpp 配置继续保留为冻结基线；本仓库不分发模型权重、Strata/llama.cpp 二进制或任何 API key。

> 公开材料已按原始响应/日志重新审计。旧摘要里的“中文前缀导致稳定降速”“reserve384十样本122.34/+8%”等说法已撤回，详见[证据审计](docs/strata/EVIDENCE-AUDIT.md)。不要从报告正文以外的旧摘要抄数字。

## 本机四套配置

| 编号 | 配置/入口 | 运行时与模型 | 上下文 | 角色 |
|---:|---|---|---:|---|
| 01 | `long-256k`（[profile](profiles/long-256k.json)） | llama.cpp b13712 / Q4_K_XL | 262144 | 旧长回归：约45.6 tok/s，保留未运行 |
| 02 | `fast-128k`（[profile](profiles/fast-128k.json)） | llama.cpp b13712 / Q4_K_XL | 131072 | 旧日常：约57.9 tok/s，保留未运行 |
| 03 | `fast-128k-iq4xs`（本机保留，仓库自动启动脚本尚未纳入） | llama.cpp b13712 / UD-IQ4_XS | 131072 | 旧实验快档：约67.7 tok/s，略损质量，保留未运行 |
| **04** | **`strata-q4xl-256k-v2`**（[说明](docs/strata/README.md)） | **Strata 0.2.44 / Qwen4 engine 0.1.97 / Q4_K_XL** | **262144** | **当前运行：中文思考快档** |

四套都复用同一 Qwen4-35B-A3B abliterated 模型的不同量化/引擎，**同机一次只能运行一个 12GB 显存的服务**。前三套保留在旧根 `C:\dsh_model_home`；第四套在 `C:\dsh_model_home2`，不要混用启动器。

## 第四套（当前）：Strata 中文思考快档

| 项目 | 当前值 |
|---|---|
| preset | `qwen4-256k-optimized-v2` |
| 引擎 | Strata CLI 0.2.44 / Terminal 0.1.96；Qwen4 engine `0.1.97-windows-x86_64-cuda-cuda13` |
| 模型 | Qwen4-35B-A3B abliterated UD-Q4_K_XL，custom label `qwen4-q4xl-256k`，262144上下文 |
| 思考 | `xhigh`，thinking on，中文规则模板 + **强制中文思维前缀** + 原生 `reasoning_budget_tokens=8192` |
| 草稿/缓存 | `drafting=mtp`、cjk草稿词表、int8 KV、prefill16384、vram reserve384MiB |
| 速度环境 | `STRATA_ROUTE_TAIL_SKIP=7`、`STRATA_L3_PF_TOP=8` |
| API | LAN `0.0.0.0:8080`，API key必需，LocalSubnet；OpenAI模型ID `qwen4-35b-a3b-custom-qwen4-q4xl-256k` |
| 未启用 | Vision/听觉/Qwen3.8；`reasoning_loop_recovery`、`reasoning_soft_landing`未开 |

完整参数、文件、回退见[docs/strata/README.md](docs/strata/README.md)、[配置参考](docs/strata/config-v2.json)和[复现/运维](docs/strata/RUNBOOK.md)。**Strata 是第三方专用引擎，本仓库不打包其安装器/二进制，也不是实测过的一键新机安装脚本**；请以你取得的对应版本与许可证为准。

### 速度怎么读：不能只报一个“当前tok/s”

- **历史未加中文时的短bench**（2026-12-29，`temp0/seed42/max_tokens700`，n=6）：133.1、136.5、131.2、133.8、130.9、136.4 → **均133.65**，中位133.45，范围130.9–136.5。每轮700 tokens都是reasoning。
- **2026-12-30加中文后的同短bench**（n=6）：132.4、115.7、95.4、140.8、108.5、116.6 → **均118.23**，中位116.15，范围95.4–140.8。但此次每轮reasoning只有275–366/700，其余已经生成正文；草稿接受率65.1%≈旧64.9%。**输出组成变了，不能把差值当纯中文前缀成本或MTP退化。**
- **实际长输出日志**（注入后22:48–00:31，审计请求前）：输出≥1000 tokens的75个完成请求 **均164.2、中位157.9、范围131.5–226.4 tok/s**；≥5000 tokens的10条均168.21；一条12,978 tokens/84s = **157.3 tok/s**。这解释了维护者DSH里看到的146–160范围。
- 结论：短bench接近118、真实长输出常见146–160都是真实观测，测量的是不同任务/输出组成。不要用一个123或一个数字代表整个第四套。
- 核心旧阶段结果：0.1.94 drafting off n5均85.34 → 显式 **MTP** n4均107.20（**+25.6%**）→ 补 **CJK词表** n8均112.725（+5.2%）。其它阶段、淘汰项与样本量见[优化报告](docs/strata/OPTIMIZATION.md)。

### 中文思考：最终可工作的方案

1. **软中文规则**：system头强语言规则+每条user尾提醒；与旧llama已验证模板逐字节相同（SHA-256 `68ef4b4d…698f`）。
2. **强制中文思维前缀**：生成入口预填`好的，我会用简体中文思考。`（prompt tokens，不显示在返回reasoning开头），见[最终模板](template/strata/qwen4_chat_template_zh_prefill.jinja)，SHA-256 `74e9dc8b…91de`。它比单纯“请用中文思考”更能压住长英文system和历史英文reasoning。
3. **原生硬预算8192**：Strata `reasoning_budget_tokens`通过preset shared-settings加载；到点强制收尾。请求自带的预算优先。

2026-12-30重跑10项（完整响应在[evidence/strata/zh-live-20261230.json](evidence/strata/zh-live-20261230.json)）：
- 普通题、严格JSON、短英文system冲突、强制预算、get_weather工具、多轮、长英文system与旧英文reasoning后追问，均按预期出中文思考/正确正文；`reasoning_effort=off`无reasoning。
- **不是hard保证**：数学题4次里1次没有可见reasoning（answer仍正确），另3次正常中文；长英文system reasoning780字符中中文436/Latin116（技术词）。
- **已知供应商行为**：到预算时Strata硬编码追加英文 `I have thought about this long enough; time to give my answer.</think>`；不是模型改回英文，未找到官方配置项，也未改供应商源码。`ThinkingBudgetTokens=0`可去掉硬上限但失去防无限思考。
- **模型自循环是模型问题**：实际DSH长思考里会重复“实际上”，并逐字生成“OK，我意识到我在循环。让我直接行动。”；Strata/DSH代码搜索、当前配置与日志均不支持“脚本插入”，维护者已认定模型自身局限。官方可选`reasoning_loop_recovery`未启用/未A/B。

完整复测与限制见[中文思考报告](docs/strata/CHINESE-THINKING.md)，方法/撤回/证据链见[证据审计](docs/strata/EVIDENCE-AUDIT.md)。

## 旧 llama.cpp 三套与历史资料

旧三套的冻结设置在 `C:\dsh_model_home`：Q4_K_XL 256K约45.6 tok/s、Q4_K_XL128K约57.9、UD-IQ4_XS128K约67.7（旧账历史参考，未在第四套审计时重跑）。仓库原有脚本/profile覆盖前两套Q4_K_XL；IQ4_XS是维护者本机保留的第三套，不在本仓库自动启动脚本里。旧三套都没有被第四套优化修改，当前停止。

- 旧版快速开始、bootstrap/start/verify 说明仍在[docs/REPRODUCE.md](docs/REPRODUCE.md)；它只描述llama.cpp旧方案。
- 旧架构/实验/边界/运维说明仍在`docs/`与`docs/lab-notes/`，均已标注为历史llama资料。
- 旧manifest字段保留以兼容脚本；当前第四套的参考配置在`docs/strata/config-v2.json`。新的`owner_current_configuration`才是当前应看的入口。

## 这个仓库不发布什么

- **不发布模型权重、llama.cpp/Strata/CUDA二进制、API key、token、cookie或本机秘密。**
- 新证据只包含脱敏测速统计/通用合成测试原文，不含真实API key。原始results里的本机配置/密钥字段不直接入库；公开的是提取后的统计。
- 旧的私人项目内容与这个服务复现无关，不提交。

## 阅读入口

1. [docs/strata/README.md](docs/strata/README.md) — 第四套当前状态与入口。
2. [docs/strata/OPTIMIZATION.md](docs/strata/OPTIMIZATION.md) — 所有A/B、原始样本范围、被否决项。
3. [docs/strata/CHINESE-THINKING.md](docs/strata/CHINESE-THINKING.md) — 中文规则/强制前缀/预算、10项复测与bug。
4. [docs/strata/EVIDENCE-AUDIT.md](docs/strata/EVIDENCE-AUDIT.md) — 为什么旧报告有错、哪些数字撤回。
5. [docs/strata/RUNBOOK.md](docs/strata/RUNBOOK.md)、[docs/strata/config-v2.json](docs/strata/config-v2.json) — 配置/操作参考。
6. [evidence/strata/README.md](evidence/strata/README.md) — 脱敏重算和原始响应。
7. [docs/README.md](docs/README.md) — 全部文档地图；旧llama资料为历史。
8. 给后续AI：[AGENTS.md](AGENTS.md)。

**未声称**：Strata全新机器一键安装已验证；不同GPU自动布局一致；完整KLD质量基准；256K满压formal、并发或24h稳定性；中文强制前缀能保证模型不循环。样本小、历史顺序、非盲测；数字用于复现比较，不是SLA。
