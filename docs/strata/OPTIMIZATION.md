# Q4_K_XL 256K · Strata优化报告（2026-12-30证据重写版）

本文件在2026-12-30 00:50根据`results\`原始JSON、engine/runtime日志重新汇总重写；更正明细看`EVIDENCE-AUDIT.md`。旧的缩略叙述不再作为数据源。

## 当前部署（重写时）

- 本机第四套：`C:\dsh_model_home2`；preset **`qwen4-256k-optimized-v2`**，Strata0.2.44/Terminal0.1.96，Qwen4 engine0.1.97 CUDA13；LAN`0.0.0.0:8080`+key。
- 模型：Qwen4-35B-A3B UD-Q4_K_XL，custom label`qwen4-q4xl-256k`，262144context，xhigh/thinking on，vision off。
- `drafting=mtp`、draft vocab cjk、KV int8、prefill16384、vram reserve384、Tune skip、Parallel0。
- 环境：`STRATA_ROUTE_TAIL_SKIP=7`、`STRATA_L3_PF_TOP=8`。
- 当前加中文思考：`ChineseThinking=true`、`ForceChinesePrefix=true`、shared `reasoning_budget_tokens=8192`。
- 安全速度回退preset`qwen4-256k-optimized-v1`仍保留；模板共享，要回英文思考必须另改ChineseThinking=false。
- 记录时服务ready/loaded；本轮审计没有重启它。

## 口径

- 硬件：RTX4070 12GB、Xeon E5-2698B v3、128GB DDR3、Windows10、CUDA13.5。
- 短bench：原旧脚本相同的约650字中文说明文，temperature0、seed42、max_tokens700、stream=false；取`timings.predicted_per_second`。
- 短bench各配置原始n、均、中位、范围如下。均为**同机历史顺序样本，非随机盲测**；`predicted_n=700`，在加中文前均为`reasoning_tokens=700/content_chars=0/finish=length`，所以它测“xhigh思考吞吐”，不是完成回答时延。
- 冷prefill：约300条巡检记录prompt，max_tokens8，仅`prompt_n>1000`计冷；原始大多数为n=1，波动很大（7846prompt约1281–3527tok/s）。带缓存时prompt_n=4/14等，绝不拿来算冷prefill。
- 版本分开：0.1.94阶段与0.1.97阶段不能混绝对数；下表同版本内比较也有时间/GPU状态/样本量问题。

## 0.1.94阶段：从Strata基线到v1

|改动/样本|n|decode均|中位|范围|冷prefill n=1|结论|
|---|---:|---:|---:|---|---:|---|
|off基线（无MTP，其余默认）|5|85.34|88.0|78.2–89.1|1435.1|初始|
|显式MTP（其余近基线）|4|107.20|107.1|98.9–115.7|1281.2|**+25.6%**，最大单项|
|MTP＋CJK词表（两批合计）|8|112.725|113.7|101.5–120.9|1363.0|较MTP +5.2%|
|上项＋prefill8192|4|112.375|112.0|107.2–118.3|3083.0|decode约持平，prefill升|
|上项＋prefill16384|4|113.10|113.4|109.5–116.1|3362.0|保留16384|
|CJK配置改q4_0 KV（prefill4096）|4|103.775|107.3|90.2–110.3|1607.0|更慢；否决|
|prefill16384＋reserve256（两批）|10|123.35|124.65|117.1–129.4|3398.2|快但只约307MiB空闲，不选|
|prefill16384＋reserve384（早期真实批次）|4|124.50|125.9|117.8–128.4|3378.7|早期384仅有这4个可核样本|
|prefill16384＋reserve448（早期）|4|122.90|125.95|100.8–138.9|2909.6|不优于384，未选|

### 必须撤回的384数据

`strata-opt11-final-256k-...-reserve384-decode*.json`的**文件名标签错了**：每条`settings.user_args`实际为`--prefill 16384 --vram-reserve-mib 448`；6个结果均120.9、范围110.6–127.4。它们不能放进384组。旧报告的“384、10样本、均122.34、中位124.85、范围110.6–128.4、比512+8%”在原始results里复现不出来，撤回；早期真384只有`opt09`的4样本。现存原始里没有可用于核512/384严格配对的完整新实验，因此不再宣传“384最快/+8%”。当前保留384是基于已实际跑过/省显存，不是已证明最优；需更稳可改512，但回报数字待重测。

### 其他阶段记录

- **MTP配置坑**：`--drafting auto`对Qwen4实际off；必须显式mtp。旧llama的MTP全负不适用于Strata。
- **spec深度**：旧阶段有`opt12`LAN spec3基线n4均116.5（103.3–122.5）；`opt13-spec4-effective` n6均116.95（96.9–126.6）；`opt14-spec2-effective` n6均110.133（97.6–119.7）。所谓effective以原始`user_args`确实写`--spec4/2`为准；顶层`qwen4_mtp_spec=3`记录会覆盖args默认，后阶段的最终engine日志提示args的`--spec2`被top3覆盖。样本量/时间不同，只能称“未显示spec4稳定胜；spec2这批更慢”，不足以宣称任何统计显著。
- `opt13-lan-spec4`文件名带spec4，但原始`user_args`没有`--spec4`（实际还是旧设置），不作为spec4证据。
- `tune auto quick`的历史记录在不同workload，使用RAW结果困难，未采纳；不纳入性能表。
- 中文注入后的MTP草稿接受率不由这些旧数值推断，见下。

## 0.1.97阶段（官方自动更新后）

更新后默认有变化；0.1.94的绝对性能不再直接套用。以下全是`opt17*–opt23`原始6/12样本，除prefill n=1。

|实验（实际settings/env）|n|decode均|中位|范围|
|---|---:|---:|---:|---|
|0.1.97安全基线，无tailskip/top8|6|123.85|128.15|107.6–136.8|
|＋ROUTE_TAIL_SKIP=7（两批）|12|129.533|130.35|116.2–143.6|
|＋ROUTE_TAIL_SKIP=7＋L3_PF_TOP=8（两批）|12|132.65|133.25|122.0–141.4|
|仅L3_PF_TOP=8、无tailskip|6|123.35|125.3|105.5–136.3|
|ROUTE_TAIL_SKIP=7＋L3_PF_TOP=16|6|128.45|131.85|107.7–137.6|
|skip7＋top8＋POOL_SPIN_US=200000|6|133.817|135.3|123.5–140.5|
|最终v2：skip7＋top8（桌面Start后）|6|133.65|133.45|130.9–136.5|

- 最终`opt23`与`opt19`为相同env/user_args；合18样本均**132.983**、范围122.0–141.4。最终v2与同版本安全基线123.85的描述性差约+7.9%；因为条件为历史顺序、非盲测且样本小，不称“保证+8%”。
- route-tail skip7是**有损**近似：官方RTX5090/UD-Q4_KXL参考KL0.0126、Top-1约97.30%（off exact，来自官方文档，未在本机重测）。用户实测质量接受。L3预取官方说只改性能不改输出。
- 0.1.94 skip7两批12均126.85、中位129.3、范围109.6–134.4；同阶段无skip对照6均122.083。可作另一版本的参考，不与0.1.97混。

### 被否决/负信号的原始统计

- `STRATA_ADAPT_OVERLAP=1, ADAPT_LAG=1, ADAPT_NOWAIT=0`：6均117.217（90.8–125.6）；同批无skip control6均122.083，低于对照，不选。旧解释“禁用ADAPT_FETCH”未在本次原始JSON独立重验。
- `STRATA_PCIE_BALANCE=1`：6均92.75（71.0–121.8），这批严重负信号，不选；单批不能推成通用结论。
- `STRATA_POOL_SPIN_US=200000`：均133.817 vs top8合12均132.65，只约+0.9%，且更耗CPU；不选。
- q4_0 KV和spec2已列上；spec4无稳定优势。
- `opt08` reserve256与`opt09`384/`opt10`448/`opt11`实448是不同批次，未做随机交错；只保留描述统计，别宣称精细“最优预留值”是经稳健验证。

## 中文强制前缀后的速度：两种口径都要保留

### A. 2026-12-30 00:45的今日重测（同一短bench，带前缀/预算）

原始：`results\strata-audit20261230-live-v2-zhprefix-decode1..6.json`。
- 6轮`predicted_per_second`：132.4、115.7、95.4、140.8、108.5、116.6；均**118.233**，中位116.15，范围95.4–140.8。
- 每轮`predicted_n=700`，但`reasoning_tokens`分别366、366、366、275、366、366；`content_chars`518–690；即已结束thinking并生成正文，不是全reasoning。
- draft accepted合计2033/3122=65.1%，与注入前`opt23`的2100/3237=64.9%基本一样。
- 冷prefill（n1）：prompt_n8033（比之前7846多187prompt tokens），2237.8tok/s。旧最后一场opt23 n1是prompt7846、2900.8tok/s；单样本波动大，不能当prefix纯成本。
- **结论**：这个控制prompt在加入中文后录得均值118.23，比注入前133.65低15.42，但输出token组成不同（旧每轮700/700为reasoning，新每轮仅275–366/700为reasoning、其余已进入正文）且n=6波动大；不能归因为“纯前缀损失”或MTP接受率下降。只能如实报告为“当前带中文时的同prompt实测”。

### B. 实际服务日志（更能代表你在DSH看到的速度）

- 当前进程22:48:28启动后到00:31（审计请求开始前），runtime `done:`行n=181：全部均值145.0、中位141.2、范围46.7–226.4。短输出（<1000tokens）n106均131.41；输出≥1000tokens n75均164.2、中位157.9、范围131.5–226.4；≥5000 n10均168.21、中位161.25。
- 其中一条12,978tokens/84s=157.3tok/s。你在DSH看到的146–160浮点与这个长输出区间一致；比单次短bench更贴近真实长生成。
- 这些实跑包括少量早先诊断请求及用户DSH测试，不是可重复的benchmark；但能证明当前前缀版能达到146–160。**之前把139→123写成prefix稳定代价是不成立的；也不能反过来保证每秒都≥146。**

## 最终状态（证据）

- `profile\AppData\Local\Strata\launch\qwen4-256k-optimized-v2.json`：drafting mtp、effort xhigh、thinking on、qwen4_mtp_spec3、host0.0.0.0、user_args=`--prefill 16384 --vram-reserve-mib 384`、env仅`STRATA_ROUTE_TAIL_SKIP=7`/`STRATA_L3_PF_TOP=8`。
- shared-settings `{"reasoning_budget_tokens":8192}`；`/settings`shared:true。
- `runtime`启动提示：args里`--spec2`被`qwen4_mtp_spec=3`覆盖；另`KQP lookup windows up to12`是0.1.97并行/宽窗包的另一开关，不和MTP spec3混谈。
- 新bench raw和新中文测试文件见`EVIDENCE-AUDIT.md`。

## 证据/限制

- 原始JSON共204（审计前）；本次新增7个bench在results，10项中文矩阵在`audit\zh-live-20261230.json`，数学重跑3次在`audit\math-repeat-20261230.json`。
- `scripts\audit-evidence.py`重新生成`audit\evidence-summary.json`（均/中位/范围/接受率等）。
- 旧llama约45.6tok/s、旧Q4 128K76.54、IQ4 95.6属于历史/基线记录，未在本次用新环境重跑；不要与Strata质量等号。
- 未做完整KLD质量回归、并发/满256K formal bench、24h稳定；用户真实质量测试可接受，官方有损参考已注明。
- 不再依据旧报告的“10样本384”“prefix使MTP接受率降低”“当前最快”等未证说法。
