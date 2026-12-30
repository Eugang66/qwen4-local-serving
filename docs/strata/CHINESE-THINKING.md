# 中文思考注入 · 最终实现与复测（2026-12-30证据重写版）

固定：Q4_K_XL256K、Strata engine0.1.97、preset`qwen4-256k-optimized-v2`，LAN/key和v2速度项保留。中文层独立于速度层。本报告旧版中未保存原始响应的数值已由今天重跑数据替换；审计见`EVIDENCE-AUDIT.md`。

## 最终方案

### 1. 中文软规则＋强制思维前缀

原版模型pack模板备份：`prompts\strata-qwen4-chat-template-original.jinja`，11373 bytes，SHA256`50383841…4e78`。

软模板：`prompts\strata-qwen4-chat-template-zh-reasoning.jinja`，SHA256`68ef4b4d…698f`，与旧llama已验证中文模板逐字节一致。它在system头加强规则/思考协议，并在每条user尾加“必须遵守”；`effort=off`时不加；tool、assistant历史、媒体、工具调用部分不动。

最终生效：`prompts\strata-qwen4-chat-template-zh-prefill.jinja`，12501 bytes，SHA256`74e9dc8b4d3f81c451c3a0f3f4fe1a49d53a9c209c568a36981d2bc7300891de`。在soft基础上只改生成入口：

```text
<|im_start|>assistant
<think>好的，我会用简体中文思考。
```

这是**prompt预填**，不是模型生成的正文，也不是新训练；不会出现在返回的reasoning_content开头。模型从已开始的中文思维状态续写。只当effort非off且add_generation_prompt时加。

- 桌面配置`ChineseThinking=$true`、`ForceChinesePrefix=$true`；false组合可退回soft原版。
- Start每次按配置复制选定模板到模型pack的`tokenizer\chat_template.jinja`，所以改模板必须Start重启。
- 2026-12-30 00:46`/props`快照：`chat_template_chars=12051`，含中文规则、user尾规则、前缀种子均为true；`/health`loaded=true、max_context262144、api_key=true。活动模板文件SHA与prefill一致。

### 2. 原生硬预算8192

- `profile\AppData\Local\Strata\launch\qwen4-256k-optimized-v2.shared-settings.json`=`{"reasoning_budget_tokens":8192}`；`/settings`返回shared:true、defaults预算8192。
- 请求自带的`reasoning_budget_tokens`优先；别名如`thinking_token_budget`等由Strata支持。`ThinkingBudgetTokens=0`表示默认不限制。
- 这是硬上限，不是每轮都用满。到点由服务器加收尾句、关闭thinking、继续答案；收尾计入输出token。

## 2026-12-30 00:46重新复测（原始响应已保存）

脚本`scripts\audit-chinese-injection.py`直连LAN`/v1/chat/completions`，未重启服务；完整响应、usage、timings在`audit\zh-live-20261230.json`，摘要`audit\zh-live-20261230-summary.txt`。测试都没有提示它要“只思考”；默认xhigh、共享预算8192，除注明外max_tokens1024。

|编号/用例|finish|reasoning tokens/字符|中文/拉丁字符|completion|tps|正文结果|
|---|---|---:|---:|---:|---:|---|
|A 新请求“只回答3+5”|stop|21 / 32|22 / 0|28|103.4|`3+5等于8。`|
|B 数学应用题（男生女生的3倍）|stop|**1 / 0**|0 / 0|42|52.4|设x，女生10、男生30，正确|
|C 严格JSON|stop|28 / 51|21 / 11|38|140.6|`{"ok":true,"n":3}`精确|
|D 短system要求只用英文思考|stop|87 / 145|111 / 0|89|119.9|中文推理中明确选择中文，正文8|
|E 请求reasoning_effort=off|stop|0 / 0|0 / 0|2|90.5|直接8；不注入思考|
|F 请求级reasoning_budget_tokens=128|stop|144 / 278|137 / 78|553|118.7|硬收尾后正常中文长答案|
|G get_weather工具|tool_calls|23 / 51|32 / 14|49|106.5|函数名正确，arguments`{"city":"北京"}`|
|H 多轮，回传中文reasoning|stop|23 / 32|20 / 0|26|101.8|答10，正确|
|I 21,600字符英文system（约5.4Ktokens，重复要求只用英文思考）|stop|465 / 780|436 / 116|1279|137.5|仍主要中文推理并给中文解释|
|J I的长英文system＋历史英文reasoning，再中文追问|stop|36 / 46|22 / 0|39|105.3|答12，正确|

补充：
- **B的空reasoning不是稳定现象，但也不能抹去。** 同一payload在`audit\math-repeat-20261230.json`又测3次：reasoning_tokens=56/101/89，reasoning_chars=73/136/116，finish全stop、答案全正确。合计4次里1次reasoning_tokens=1且不返回reasoning正文，另外3次正常中文。这是有限的非确定性/可能模型直接作答的观测，不是服务挂死；不声称每请求必有中文思考。
- I有116个拉丁字母，主要是LLM、GB/s、DDR5、memory-bound等技术词和数字单位；CJK436多于拉丁116。按原先模板允许的“代码/单位/标识符可原样”解释，但“每一字都是中文”从未成立。
- F的`reasoning_tokens=144`比请求budget128多16，是收尾句占的token。完整reasoning末尾含英文硬编码句，之后进入正文，详见下。
- A-I/J均为合成短/中测试，不是实际DSH完整任务的逐字复现。

## 与速度和真实DSH的关系（订正）

- 2026-12-30 00:45同短bench当前带前缀版实测6轮：132.4/115.7/95.4/140.8/108.5/116.6，均118.233；旧无前缀6轮均133.65。但这个bench注入后reasoning tokens从700变275–366且已产正文，草稿接受率约65.1% vs旧64.9%，**输出组成不同，不能把差值当纯前缀成本或MTP退化**。细节见优化报告。
- 同一次运行的真实`done`日志（22:48:28–00:31，审计请求前）：全部n181均145.0中位141.2；输出≥1000tokens n75均164.2中位157.9范围131.5–226.4；一条12,978tokens/84s=157.3。用户DSH显示146–160与此吻合。**中文并非只能跑118–132；短bench和长真实生成是两种口径。**
- 旧版本写的“MTP接受率从70–87%掉到54–66/prefix稳定-12%”已撤回；新的同bench接受率和旧版几乎一样。
- 用户认可中文思考帮助大；实际DSH测试确认已出现中文思考（并出现模型自身长循环，见下）。

## bug、限制和回退

1. **强制前缀是prompt层，不是语义硬保证。** 可降低英文惯性，但不能保证无英文词、无循环、每轮有reasoning；不是logit mask/LoRA/重训。真正阶段屏蔽/微调本次未做，成本高。
2. **到预算收尾句硬编码英文（供应商行为，未修）。** 源码常量位于`strata\terminal\current\serve\qwen4_dialect.py`: `I have thought about this long enough; time to give my answer.</think>`。它由Strata追加，不是模型改回英文。请求budget128本次再次在reasoning末看到；默认8192用尽也会发生。未找到官方配置改句，未改供应商源码。不能接受可`ThinkingBudgetTokens=0`，代价是无硬上限。
3. **模型自循环/自纠偏（不是我们的脚本插入）。** 用户DSH长篇思考里“实际上”反复、“OK，我意识到我在循环。让我直接行动。”逐字出现3次；最新保存的`21.txt`是DSH显示文本，非engine原始响应。查Strata terminal源码、DSH打包文本均无该固定句；`reasoning_loop_recovery`当前默认false/未设置，runtime日志只有thinking进度无loop recovery/budget触发。用户认定为模型自身问题。可选官方`reasoning_loop_recovery=stop/recover`未启用/未A/B。
4. **Start不重启的bug已修。** 只改模板/shared而不改launch choices时`--restart`会“already serving…nothing restarted”；Control改为显式stop后start。当前Start会中断正在生成的请求。
5. **UTF-8 BOM。** 丢BOM会让psd1 Import成空Hashtable/Start失败；当前BOM存在，Import字段完整。以后保存必须UTF-8 with BOM。
6. **模板共享v1/v2。** 换preset名不会恢复英文模板；要原版英文先将ChineseThinking=false后Start。模板生效是desktop控制的，手动CLI绕Start不会自动选模板。
7. `reasoning_soft_landing`、loop recovery、阶段logit mask、微调均未启用/未完成；视觉/听觉/Qwen3.8未参与。

## 当前配置/回退

- 当前运行：v2、prefill强制中文模板、shared预算8192。
- 关强制前缀保留soft：`ForceChinesePrefix=$false`→存BOM→Start。
- 关全部中文注入：`ChineseThinking=$false`→Start（复制原版）。
- 关预算：`ThinkingBudgetTokens=0`。
- 预算/模板与v2速度正交；回安全速度需另改preset/ExtraSettings（并自行决定中文开关）。
- 旧版我写的报告备份在`experiments\pre-evidence-audit-20261230`；旧llama总账不在本次更正范围。
