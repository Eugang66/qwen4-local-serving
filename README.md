# Qwen4-35B-A3B on RTX 4070 + Xeon X99: local serving with llama.cpp → Strata

![model](https://img.shields.io/badge/model-Qwen4--35B--A3B-blue)
![gpu](https://img.shields.io/badge/GPU-RTX%204070%2012GB-76b900)
![cpu](https://img.shields.io/badge/CPU-Xeon%20X99%2FDDR3-555)
![context](https://img.shields.io/badge/context-256K-informational)
![status](https://img.shields.io/badge/status-owner%20accepted%20%C2%B7%20limited%20evidence-orange)

**Qwen4-A3B（Qwen4-35B-A3B-abliterated，Q4_K_XL）在 RTX 4070 12GB + Xeon X99 / DDR3 主机上的本地推理实测。**
这里记录的不是“又一把参数”，而是一条有因果的优化路径：llama.cpp 能跑到哪里、换 Strata 后真正有效的方法是什么、为什么在这块12GB卡上快得起来、瓶颈在哪，以及质量结论到底有多少证据。

> 当前状态（2026-12-30）：**第四套 Strata 中文思考快档是本机当前配置**。旧llama.cpp三套/文档保留为历史基线。模型权重、引擎二进制、API key、推理请求日志与原始实验数据**不在仓库**。
>
> 先读：[方法与结果](#方法试了什么结果是什么) · [为什么/瓶颈](#为什么在这个环境快瓶颈在哪) · [质量怎么测](#质量怎么测结论到哪一步) · [动手复现](#快速开始与复现)

## TL;DR

| | 当前第四套 |
|---|---|
| 引擎 / 模型 | Strata 0.2.44（Qwen4 engine 0.1.97） / Qwen4-35B-A3B-abliterated **UD-Q4_K_XL** |
| 上下文 / 思考 | **262144**，xhigh，thinking on；中文规则模板 + 强制中文思维前缀 + 原生硬预算8192 |
| 实测吞吐 | 真实长输出 **146–160 tok/s 左右**（日志：≥1000 token，n=75，均164.2、中位157.9、范围131.5–226.4）；同prompt 700-token短bench为118.23 |
| 旧对照 | llama.cpp Q4_K_XL256K约45.6 tok/s；Strata 0.1.94 off基线85.34 → 显式MTP107.20（+25.6%）→ CJK词表112.73 → 后续到最终v2的短bench133.65 |
| 质量证据 | 功能冒烟通过为主；维护者真实使用接受；有损路由的官方参考 KL/Top-1已注明。**未做完整质量基准/KLD，不保证与精确路由等质量** |

本机现在有四套：`01 long-256k`、`02 fast-128k`（llama.cpp Q4_K_XL）、`03 fast-128k-iq4xs`（llama.cpp IQ4_XS实验，仅维护者本机保留）以及**当前运行的 `04 Strata Q4_K_XL 256K 中文思考快档`**。前三套配置和脚本没被第四套改动，当前全部停止。

## 问题、约束与选择

- 目标硬件只有 **12GB VRAM**，但模型总参数35B（MoE，激活约3B）、要256K上下文。Q4_K_XL权重约36GB，不可能全部放显存，必然有专家权重/缓存走主机内存。
- 用户要求中文思考可见、思考必须有界、实际质量可接受；同时尽量保留CPU/RAM给以后多模态。不能靠降IQ/上下文或无限思考“提速度”。**优化模型固定为Q4_K_XL 256K**。
- 旧llama.cpp三套档位：Q4_K_XL256K约45.6 tok/s，Q4_K_XL128K约57.9，UD-IQ4_XS128K约67.7（旧账；未在第四套审计时重跑）。主要瓶颈是12GB显存限制了GPU专家缓存（128K更多缓存、更快；256K较慢），更小/更低bit量化又伤质量。
- 所以换引擎，而不是继续压bit：**Strata专用MoE serving + 本机重测**。结论按实测走，旧llama的“MTP全负、Batch/CacheRam甜点”等不迁移为Strata结论。

## 方法：试了什么，结果是什么

完整数字、样本数与淘汰原因见 [docs/strata/EXPERIMENTS.md](docs/strata/EXPERIMENTS.md)；总时间线见 [docs/HISTORY.md](docs/HISTORY.md)。这里只列决策相关结论。

| 方法 | 实测结果 | 决策 / 读法 |
|---|---|---|
| 换引擎：llama.cpp → Strata | 固定Q4_KXL256K、drafting off下Strata 0.1.94 n5均**85.34**，旧llama约45.6 | 结构性提升；引擎/模板不同，不是等质量严格对照。0.1.94→0.1.97后重测，不能混版本 |
| **显式MTP草稿** | 85.34→**107.20**（n4，**+25.6%**）；`--drafting auto`在Qwen4会实际回退off | 最大单项；必须显式mtp。旧llama的MTP负结论不适用 |
| **CJK草稿词表** | MTP→MTP+cjk两批8样本均**112.725**（约+5.2%） | 只改草稿器；补官方词表。接受率约70%左右（阶段） |
| **prefill 8192→16384** | 冷prefill单样本3083→3362 tok/s；decode n4 112.375→113.10（基本持平） | 加速读入；不夸大对decode贡献；保留16384 |
| **VRAM reserve 512→384MiB** | 更少保留→更多GPU专家槽；早期真384 n4均124.50，256两批n10均123.35 | 保留384在用；旧“10样本122.34/+8%/最优”已撤回（标签错，见下） |
| **ROUTE_TAIL_SKIP=7**（有损） | 0.1.97两批12样本均**129.53**（116.2–143.6）vs基线n6均123.85；约+4.6% | 保留但明确是有损近似；质量风险见下节。官方参考KL0.0126/Top1 97.30%（非本机测） |
| **L3_PF_TOP=8**（预取top4→8） | 单独n6均123.35（≈基线123.85），与skip7组合两批12均132.65（约再+2.4%） | 小信号、官方说不改输出；保留作组合项，不吹成主因 |
| **最终v2短bench** | 未加中文前缀时n6 `133.1/136.5/131.2/133.8/130.9/136.4`，均**133.65**，中位133.45 | 与同配置两批12合18样本均132.98。历史顺序、非盲测、小样本；+7.9%对基线只是描述性差 |
| 强制中文思维前缀 | 短普通题/JSON/工具/多轮/长英文system/带英文reasoning历史后仍中文为主；见下 | 比只写system/user软规则可靠；仍不是hard mask |
| 原生思考预算8192 | 请求级128能触发硬收尾，finish=stop并正常答 | 硬机制有效；到点收尾句是Strata硬编码英文（已知） |

### 否决/没采用（避免重复踩）

- **q4_0 KV**：n4均103.775，低于同阶段int8的112.725；更慢且改数值。
- **spec2/4**：无稳定胜；spec2一批n6均110.13低于LAN spec3 n4均116.5；spec4 n6均116.95≈持平。最终保留实际spec3（日志明确args的`--spec2`被`qwen4_mtp_spec=3`覆盖）。
- **ADAPT_OVERLAP=1** 同批n6均117.22低于无skip对照122.08；**PCIE_BALANCE=1**单批n6均92.75严重负信号；**L3_PF_TOP=16** n6均128.45低于top8；**POOL_SPIN_US=200ms** n6均133.82仅噪声级+0.9%且更耗CPU。
- reserve256/448没有稳健证据优于384；当前384不是“已证明最优”，只是保留在用的取舍（想更保守可试512，需重测）。
- **无法复现的旧数字已撤回**：`opt11`文件名写reserve384，原始`settings.user_args`实际是448；旧“384十样本122.34/+8%”不再作为结论。旧“prefix让MTP接受率下降、稳定139→123”也被今天同bench否定（接受率65.1%≈旧64.9%）。这是一份报告方法纠错；详细过程见[CHANGELOG](CHANGELOG.md)。

## 为什么在这个环境快，瓶颈在哪

**实测支持的解释：这是“显存装不下全部专家”的12GB显卡问题，不是CPU算力不够，也不像单纯kernel少算力。**

1. **显存是关键稀缺资源。** 本机GPU专家缓存命中率：注入后真实请求≥1000 token的75条，均值85.95%、中位85.9%、范围81.6–92.6%。也就是约一成多到两成的路由要取主机侧专家；日志同时报告每请求约`+0.5%–3.6%` routed experts over PCIe。reserve512→384增加GPU专家槽的早期实验也带来了decode改善——容量直接转换成了速度。
2. **256K上下文吃掉VRAM，专家缓存被挤压。** 同样权重，旧llama 128K约57.9 vs256K约45.6，说明上下文越短可给专家缓存越多、decode越快。第四套选择256K并压到reserve384后约0.4–0.7GiB空闲；再想要更多GPU缓存需要更少KV/更小上下文/更大显存，不能白拿。
3. **主机内存DDR3和PCIe是下一层瓶颈。** GPU GDDR6X带宽远高于四通道DDR3-1866（理论量级约500GB/s vs约60GB/s）；缓存miss的专家要经主机内存/PCIe。当前速度提升项（更多缓存槽、预取top8、有损跳过低排名miss专家）都沿着这条路径。**未用DRAM/PCIe硬件计数器做profiling，因此这是性能证据+硬件约束支持的解释，不是精确占比。**
4. **MTP解决的是每步产出更多token，不是提高显存带宽。** +25.6%的MTP与+5.2%的CJK词表共同把“每verify窗口有效token”推高；这是与带宽瓶颈互补，不是替代。最终短bench约133.65，真实长输出常见146–160，说明输出组成/长度也会影响解码速率。

**没解决/尚未测量**：24GB显卡或DDR5的实测、GPU/CPU硬件性能计数器、精确的吞吐瓶颈占比、256K满压/并发/24h稳定、全新电脑一键安装。Strata内部“为何比llama.cpp基线高”的base85 vs llama45.6未逐项拆解；不把猜测当定论。

## 为什么换Strata后MTP反而有用

同一份llama.cpp实验里MTP深度1/2/3都输；Strata则+25.6%。这说明**优化项必须绑定引擎版本**：草稿模型与验证窗口的适配、词表、acceptance、调度会改变成本收益。Strata还支持CJK草稿词表和不同的MoE缓存路径。不能把旧llama的flag结论外推到另一引擎，这也是本仓库的项目方法：同一prompt/同一模型/分阶段重测、保留被否决项和版本边界。

## 中文思考：从“要求它”到预填第一个中文思维token

旧llama模板已有中文规则；搬回Strata短请求有效，但真实DSH长英文初始化提示+历史英文reasoning仍会英文。最终做法（见[模板](template/strata/qwen4_chat_template_zh_prefill.jinja)）：

- system头强中文规则 + 每条user尾提醒（与旧llama已验收模板同字节，SHA-256 `68ef4b4d…698f`）；
- **生成入口强制预填**`好的，我会用简体中文思考。`（prompt tokens，不显示在返回reasoning开头；模板SHA-256 `74e9dc8b…91de`）；
- Strata原生shared `reasoning_budget_tokens=8192`，到点硬收尾；请求自带预算优先。

2026-12-30重跑10项功能矩阵：普通题、严格JSON、短英文system冲突、硬预算128、get_weather工具、多轮、21,600字符英文system及历史英文reasoning追问均按预期；`effort=off`无reasoning。
**限制**：prompt steering不是hard mask——数学应用题4次中1次没返回可见reasoning（答案仍对），另3次正常；长英文system的reasoning仍有116个拉丁字母（技术词/单位）。到预算时Strata会追加硬编码英文收尾句`I have thought about this long enough; time to give my answer.`，不是模型改用英文；未改供应商代码。
**模型自行循环**：DSH真实长思考里会反复“实际上”，并逐字生成“OK，我意识到我在循环。让我直接行动。”；查源代码/配置/日志不支持“脚本插入”，loop recovery未启用。维护者认定这是模型自身问题。官方可选loop recovery/soft landing未A/B。

更多：[中文思考设计记录](docs/strata/CHINESE-THINKING.md)。

## 质量怎么测：结论到哪一步

**先说结论：这是功能验收+真实使用接受+公开参考，不是完整质量基准。当前带skip7的v2是有质量风险的有损配置；要严格质量请用v1无skip。**

| 层次 | 怎么测 | 结果与边界 |
|---|---|---|
| 确定性功能冒烟 | 3+5、小学应用题、严格JSON `{"ok":true,"n":3}`、天气工具调用（function name+arguments）、多轮、effort off、预算128、长英文system冲突 | 均按预期；数学题1/4次无可见reasoning但答案正确；**只证明接口/格式/基本指令，不证明综合推理质量** |
| 中文思考协议 | 同一10项矩阵保存实际`reasoning_content`，统计CJK/拉丁和rtok | 多数为中文、软提示不足时强制前缀有效；长英文上下文仍有少量拉丁技术词，不能保证每轮思考或绝不循环 |
| 真实使用 | 维护者实际DSH/v2任务质量确认、中文思考质量认可；实际长会话看到循环并认定为模型自身 | 是使用验收，非盲评；不能外推到所有人所有任务 |
| 有损路由的公开参考（非本机测） | Strata官方`UD-Q4_K_XL`在RTX5090、DFlash2 spec6，48 prompts、12,288 forced-token positions：`ROUTE_TAIL_SKIP=7`对exact routing的KL、Top-1一致率、95%区间 | KL **0.01260** [0.00981,0.01612]，Top-1一致 **97.30%**（skip off exact=100%）。**这是官方不同硬件/配置的参考，不是本机RTX4070/普通MTP/spec3的实测，不能保证等质量。** |
| 未做 | 本机KLD、固定token位置验证、MMLU/GSM8K/HumanEval等准确率集、完整多轮质量回归、盲评 | 没有这些数据；因此质量结论仅限功能通过/用户接受，不能称“质量无损”或SOTA |
| 无损项 | L3预取官方称不改输出；只改速度 | 本机未单独验证“bitwise same”；视为官方说明，不是实测质量证明 |

**怎么读质量数字**：KL越接近0越好；Top-1一致率是相对exact路由的最高概率token相同比例，不是“回答准确率”。0.0126和97.3%是**路由近似造成的差异**，不是任务正确率。官方测试很规范，但条件不同——这也是为什么本仓库没有把官方数字写成“我们本机质量实测”。

如果对正确率/稳定性是第一位：用保留的**v1安全速度preset（无ROUTE_TAIL_SKIP、无L3top8）**或旧llama档；历史短bench v1/基线约123.85 vs v2 133.65（历史小样本）。旧模板共享受ChineseThinking开关控制。

## 快速开始与复现

这不是一键安装包：**不提交模型权重、引擎二进制、API key**。旧llama.cpp的bootstrap/start/verify仍在[docs/REPRODUCE.md](docs/REPRODUCE.md)（历史路径）；Strata第四套的参考需要自备匹配的Strata版本/许可和Q4_K_XL权重，细节见：

- [第四套配置与实现](docs/strata/README.md)、[机器可读配置](docs/strata/config-v2.json)
- [Strata复现/运维参考](docs/strata/RUNBOOK.md)
- [实验方法与结果](docs/strata/EXPERIMENTS.md)、[质量评估说明](docs/QUALITY.md)
- [完整历史与更正](CHANGELOG.md)、[文档地图](docs/README.md)

最短的安全操作要点：第四套用**显式mtp + CJK vocab + int8 KV + prefill16384 + reserve384 + skip7 + top8 + 中文前缀 + 预算8192**；模板/预算改动要真正stop→start（维护者碰到Strata `--restart`只看launch choices而报already serving，不重载模板/预算）。运行中的服务不要随便重启；它会中断当前回答。桌面脚本/私有key路径不在仓库。

## 文件结构与内容

- `README.md` — 展示面：问题、结论、方法、瓶颈、质量、入口。
- `docs/HISTORY.md`、`CHANGELOG.md` — 过程记录/为什么走到今天/更正。
- `docs/strata/` — 第四套技术说明、实验方法、中文思考、运维参考、config-v2。
- `template/strata/` — 原版Q4模板与最终中文前缀模板。
- `profiles/`、`docs/REPRODUCE.md`、`docs/EXPERIMENTS.md` 等 — **旧llama.cpp基线**（原样保留）。
- `archive/2026-12-28-llama-v1/` — 更新前的入口文件快照；旧完整树见git标签/初始commit历史。
- `manifest.json` — 旧llama字段兼容保留；`owner_current_configuration`/`configuration_inventory`/`strata_reference`是当前第四套入口。
- `evidence/raw/` — 旧llama历史原始证据（原仓库已有，保留未改）；**第四套原始实验数据不提交**，项目只保留方法/摘要论证。

## 边界、失败与不做的方向

- **模型循环**：中文长思考中出现重复措辞、自述“我意识到我在循环”。这是模型自身局限（用户已接受），不是我们的脚本/服务器提示；硬预算最终会截断但不等同于解决推理质量。
- **中文前缀是软约束**：不是logit mask/LoRA/微调；极端/长上下文仍有不同语言混合或不思考。更深的方向（阶段logit mask、微调、steering）未做，成本和风险高。
- **硬预算到点的英文收尾句**是供应商程序注入，不是模型改回英文；未改供应商源码；`ThinkingBudgetTokens=0`会取消保底。
- **没有**完整质量/KLD、并发、满256K正式压测、24h、DDR5/24GB GPU实测、视觉/听觉/Qwen3.8接入、全新机器一键安装。
- A/B多为同一台机顺序样本n4–12、非盲测、时间不同；数字是argument/测量证据，不是SLA或统计证明。旧摘要的错误已撤回，今天更保守。

## 来源与致谢

- 运行时：Strata Terminal（第三方专用引擎，本仓库不重分发）；前代基线 llama.cpp b13712 CUDA13.5。模型为 `mrfakename/Qwen4-35B-A3B-abliterated-GGUF` UD-Q4_K_XL（社区量化，非官方Qwen）。许可/归属见[licenses/THIRD-PARTY.md](licenses/THIRD-PARTY.md)与上游模型卡。
- README结构参考了GitHub官方“README应回答项目做什么/为什么有用/怎样开始/哪里求助/谁维护”以及常见benchmark报告的做法：**方法、条件、样本量、结果、区间/限制**分开写。参考：[About READMEs](https://docs.github.com/en/repositories/managing-your-repositorys-settings-and-features/customizing-your-repository/about-readmes)；质量报告的KL/Top-1范例来自Strata随附文档。
- 本仓库不主张重新许可上游模型/引擎；没有明确LICENSE不自动赋予再分发权。
