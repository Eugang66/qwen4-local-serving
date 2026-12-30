# 中文思考：软提示、强制前缀、原生预算

适用：Q4_K_XL256K、Strata engine0.1.97、preset`qwen4-256k-optimized-v2`。中文层与速度层独立。目标不是“每字保证中文”，而是在不重训模型的前提下，尽量稳定地得到简短中文思考、有界、别把答案质量拖坏。

## 设计演进

1. **system头强中文规则**（旧llama已验证模板）：在Strata原版Qwen模板的system头加“All text inside `<think>` MUST be in Simplified Chinese…”和中文思考协议（先对齐需求差异、方案可执行就停止权衡、最小实验、连续两次失败先查错）。
2. **每条user消息尾提醒**：`[必须遵守] 用简体中文简洁思考，禁止用英文思考…`。只写system头不够；弱措辞会回英文。tools/assistant历史/媒体/工具调用结构不改；effort=off不注入。soft模板与旧llama模板逐字节相同，SHA-256 `68ef4b4d…698f`。
3. **真实长上下文中仍英文**：维护者DSH发送很长英文system/tool初始化提示、历史含英文reasoning；短API测试中文，但真实会话仍出现英文thinking。说明软规则在冲突的长上下文不够。
4. **最终：强制中文思维前缀**。模板生成入口把`<think>`预填为`<think>好的，我会用简体中文思考。`，模型从已开始的中文思维状态续写。它是prompt tokens，不是生成正文，也不会出现在返回reasoning_content开头。最终模板：[qwen4_chat_template_zh_prefill.jinja](../../template/strata/qwen4_chat_template_zh_prefill.jinja)，SHA-256 `74e9dc8b…91de`。

## 硬预算

- Strata原生shared settings `reasoning_budget_tokens=8192`；请求级同名字段优先（Strata也接受vLLM/Qwen/llama.cpp别名）。
- 到预算时服务器强制收尾，继续正文，不用等模型“自觉”。请求预算128验证：reasoning_tokens=144（含收尾）、finish=stop、正常答案。
- **已知供应商行为**：收尾时Strata在thinking末尾注入硬编码英文`I have thought about this long enough; time to give my answer.</think>`；不是模型改回英文，也不是模板漏。未找到官方配置项，未改Strata源码。`ThinkingBudgetTokens=0`可取消硬上限，但旧经验有过度思考/循环风险。

## 2026-12-30功能复测（合成题，xhigh，shared budget8192）

不是随机题库，也不是质量排行榜；用于证据“机制工作/有哪些边界”。

|用例|结果|边界/解释|
|---|---|---|
|普通“只回答3+5”|reasoning 32字符/CJK22/Latin0；正文答8|基本可用|
|小学应用题|4次（初次+3重复）答案都正确；3次reasoning_tokens=56/101/89；**1次rtok1、没有可见reasoning**|不是每请求必thinking；不是挂死|
|严格JSON `{"ok":true,"n":3}`|reasoning rtok28/chars51；正文精确；finish stop|格式OK|
|短英文system要求英文思考|reasoning145字符/CJK111/Latin0；正文8|短冲突下中文规则占上风|
|请求`reasoning_effort=off`|rtok0/rchars0，直接答8|模式开关OK，未思考|
|请求budget128（复杂比较题）|rtok144/rchars278；含英文收尾；finish stop，正常中文正文|硬收尾OK但英文句在|
|`get_weather`工具|reasoning中文；finish tool_calls；arguments `{"city":"北京"}`正确|工具调用OK|
|多轮回传中文reasoning再问“再加2”|正确答10，reasoning中文|多轮OK|
|21,600字符英文system重复要求英文思考|reasoning780字符，CJK436/Latin116；finish stop，中文长解释|仍主要中文，但**不是零Latin**；多技术词/单位|
|同长英文system+历史英文reasoning后再中文问|reasoning46字符/CJK22/Latin0，正确答12|前缀能压旧语言惯性|
|吞吐参考|该矩阵是功能测试，tps无统计意义；速度看README/EXPERIMENTS|不要从单条看吞吐|

## 模型自身循环（观测与定位）

真实DSH长思考里反复出现“实际上”，且逐字出现“OK，我意识到我在循环。让我直接行动。”3次，但之后仍重复计划。检查Strata terminal源码/DSH打包文本无该固定句；当前`reasoning_loop_recovery`未启用（默认false），运行日志无loop recovery/budget触发。结论：这是模型生成的自纠偏语言，不是维护者脚本/服务器注入。维护者认定模型自身局限，接受这一限制。可选官方`reasoning_loop_recovery=stop/recover`本次未开、未A/B，可能误伤重复代码/列表。

## 正确边界

- **prefix steering不是hard mask**：可降低英文惯性，不能保证永不夹英文、每轮都有thought、绝不自循环或不超预算。真正更硬要靠阶段logit mask、微调/LoRA/steering/换原生中文模型；未做。
- 技术词/标识符/单位可保留英文；本来就不是“零拉丁字母”。
- 模板是shared pack级：v1/v2都用当前active模板；要回英文thinking需把ChineseThinking关掉并重启，不能只换preset名。
- `reasoning_soft_landing`、loop recovery没启用/没A/B；默认硬预算保留。
- 全部是prompt/运行机制层，不改模型权重；质量证据是功能+真实使用，不是KLD/综合基准。下节见[QUALITY.md](../QUALITY.md)。

## 回退

- 只去强制前缀、保留soft中文：用旧llama同款中文模板（`template/qwen4_chat_template_zh_reasoning.jinja`）替换活跃模板→真正重启。
- 去中文注入：恢复原始Strata模型模板（维护者本机有原版备份；公开仓库只展示前缀版本）。
- 去硬预算：shared `reasoning_budget_tokens=0`；失去保底。
- 必须真正stop→start；仅`--restart`在只改模板/预算时不重载（见[RUNBOOK.md](RUNBOOK.md)）。
