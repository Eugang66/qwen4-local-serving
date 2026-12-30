# 第四套：Strata Q4_K_XL 256K 中文思考快档

状态：2026-12-30，维护者当前运行。前三套llama.cpp冻结保留、全部停止。Strata是第三方专用引擎；本仓库不分发其安装器/二进制，也没有声称全新机器一键安装。

## 当前配置（从运行配置核对）

| 项 | 值 |
|---|---|
| preset | `qwen4-256k-optimized-v2` |
| 运行时 | Strata CLI `0.2.44` / Terminal build `0.1.96`；Qwen4 engine `0.1.97-windows-x86_64-cuda-cuda13` |
| 模型 | Qwen4-35B-A3B-abliterated UD-Q4_K_XL，custom label `qwen4-q4xl-256k`，262144上下文 |
| 思考 | `xhigh` / thinking on；Vision off |
| 草稿 | 显式 `drafting=mtp`；draft vocab `cjk`；`qwen4_mtp_spec=3` |
| 内存 | KV `int8`；prefill `16384`；VRAM reserve `384MiB`；Tune skip；Parallel0 |
| 速度环境 | `STRATA_ROUTE_TAIL_SKIP=7`、`STRATA_L3_PF_TOP=8` |
| API | 维护者本机 `0.0.0.0:8080`，LAN、仅本机子网，key必需；模型ID `qwen4-35b-a3b-custom-qwen4-q4xl-256k` |
| 中文层 | 规则soft模板 + 强制中文思维前缀 + shared `reasoning_budget_tokens=8192` |

机器可读参考：[config-v2.json](config-v2.json)。操作/回退：[RUNBOOK.md](RUNBOOK.md)。
安全速度回退preset `qwen4-256k-optimized-v1`在维护者本机保留；模板是shared pack级，换preset名不会自动恢复英文thinking，需改中文开关并重启。

## 工作方式

```text
Qwen4-35B-A3B专家大多不在12GB显存 → GPU专家缓存 + 主机DDR3/PCIe补充
Strata + MTP(草稿) + CJK词表 → 每verify窗口产出更多token
Q4_K_XL + int8KV + 256K上下文 → 固定质量/能力约束
中文规则soft + 预填第一个中文think token + 硬预算8192 → 中文思考可控
有损ROUTE_TAIL_SKIP=7 + L3预取top8 → 少量额外速度，需区分质量风险
```

## 速度结论（必须带口径）

- 未加中文时v2短bench：n6均**133.65**、中位133.45、范围130.9–136.5。
- 2026-12-30加中文后的同短bench：n6均**118.233**、中位116.15、范围95.4–140.8；但此时每轮700tokens仅275–366为reasoning，其余已经进入正文。**输出组成不同，不能当纯prefix成本**；草稿接受率65.1%≈旧64.9%。
- 注入后真实runtime `done`日志（22:48–00:31，审计请求前）：输出≥1000token共n75，均**164.2**、中位157.9、范围131.5–226.4；≥5000 n10均168.21；单条12978token/84s=157.3。实际DSH看到的146–160有日志依据。
- 主阶段（0.1.94）：off n5均85.34 → 显式MTP n4均107.20（+25.6%）→ CJK n8均112.725（+5.2%）→ 更高prefill/更多GPU expert槽等。完整条件和否决项见[EXPERIMENTS.md](EXPERIMENTS.md)。

## 为什么/瓶颈

- 12GB VRAM无法容纳35B总权重；GPU expert cache对实际长请求（≥1000token，n75）的命中率均值**85.95%**、中位85.9%、范围81.6–92.6%，仍有约8–18%的路由要从主机侧取专家；日志报告每请求约0.5%–3.6% routed experts over PCIe。**显存容量→专家缓存→主机DDR3/PCIe带宽**是主要约束链。
- 256K上下文占VRAM，挤压专家缓存。旧llama128K比256K快也符合这个解释。reserve384只留约0.4–0.7GiB空闲；想更大缓存需更大显存/更小KV等，不能免费拿。
- MTP提升每步有效token，并非提高显存带宽；CJK词表降低中文草稿失配。这些和缓存/预取互补。更细的DRAM/PCIe counter profiling没做，故是实测+硬件约束解释，不是精确占比。

## 中文思考设计

- **soft模板**：与旧llama已验证模板同字节`template/qwen4_chat_template_zh_reasoning.jinja`，SHA-256 `68ef4b4d…698f`；system头规则+每条user尾提醒。
- **最终实现**：在生成入口预填`好的，我会用简体中文思考。`，让模型从已开始的中文思维续写。见[template/strata/qwen4_chat_template_zh_prefill.jinja](../../template/strata/qwen4_chat_template_zh_prefill.jinja)，SHA-256 `74e9dc8b…91de`。prompt tokens不会显示在返回reasoning_content开头。
- **预算**：原生`reasoning_budget_tokens=8192`，请求自己的预算优先；到点强制收尾。
- 不是hard mask：数学题4次中1次没有可见reasoning（答案仍正确），另3次正常；21,600字符英文system的reasoning中CJK436/Latin116（技术词）；模型自身会长循环（用户认定为模型问题）。
- 到预算时Strata会在thinking末尾注入硬编码英文`I have thought about this long enough; time to give my answer.</think>`，不是模型改用英文。未找到官方配置改句、未改供应商源码；`ThinkingBudgetTokens=0`取消硬上限。

详见[CHINESE-THINKING.md](CHINESE-THINKING.md)、[QUALITY.md](../QUALITY.md)。

## 资源/运维注意

- 2026-12-30审计时：PID8824自2026-12-29 22:48:28，服务ready/loaded；记录时GPU约11.1GiB used、余约0.7GiB；空闲RAM约76GiB；engine WS约42.6GiB（会随会话增长）。
- **模板和shared预算不在launch choices里**：只改这些文件时`--restart`会报“already serving…nothing restarted”；必须显式`strata launch --stop`再起，这也会中断当前生成。别在维护者正测试/思考时重启。
- psd1/密钥在维护者本机，不提交仓库；psd1需UTF-8 BOM。API key只从local secret读入进程env，日志不可输出key。
- 当前v2的有损项skip7是质量取舍；要更保守用v1无skip。详情[QUALITY.md](../QUALITY.md)与[EXPERIMENTS.md](EXPERIMENTS.md)。
