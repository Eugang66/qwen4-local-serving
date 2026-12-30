# 给后续 AI 的入口（2026-12-30，当前第四套Strata）

这是一个单机Qwen4-35B-A3B本地服务项目：RTX4070 12GB + Xeon X99/DDR3。先看展示面`README.md`，再看`docs/strata/README.md`、`docs/strata/EXPERIMENTS.md`、`docs/QUALITY.md`、`docs/HISTORY.md`、`CHANGELOG.md`。

## 当前事实

- 本机四套：01 `long-256k`、02 `fast-128k`（llama.cpp Q4_K_XL）、03 `fast-128k-iq4xs`（仅维护者本机保留）、**04 Strata Q4_K_XL256K中文快档，当前运行**。仓库`profiles/`仍是旧llama两个可执行profile；不要把`docs/strata/config-v2.json`喂给llama脚本。
- 第四套：Strata CLI0.2.44/Terminal0.1.96；Qwen4 engine0.1.97 CUDA13；UD-Q4_K_XL，context262144，xhigh/thinking on，Vision off；`drafting=mtp`，draft vocab cjk，int8KV，prefill16384，VRAMreserve384；env `STRATA_ROUTE_TAIL_SKIP=7`、`STRATA_L3_PF_TOP=8`；`qwen4_mtp_spec=3`（日志覆盖args的--spec2）。第三方引擎；仓库不分发二进制/权重，不是一键新机安装。
- 中文：soft规则 + **强制思维前缀**`<think>好的，我会用简体中文思考。` + shared `reasoning_budget_tokens=8192`。soft模板与旧llama相同（SHA68ef…）；最终前缀模板SHA74e9…。前缀是prompt，不是hard logit mask。
- 速度口径：未加中文v2短bench n6均133.65；加中文同短bench n6均118.233但输出含正文（不能当纯prefix成本；草稿接受约65%≈旧）；实际长输出≥1000tokens n75均164.2、中位157.9、单条12978=157.3。维护者DSH看到的146–160有日志依据。不要只报一个“真实速度”。
- 质量：功能冒烟通过为主（数学题4次1次无reasoning、另3次正常）；维护者真实使用接受；`ROUTE_TAIL_SKIP=7`有损，官方参考KL0.01260/Top1一致97.30%（RTX5090/DFlash2/spec6，不是本机）；未做本地KLD/综合准确率基准。严格质量优先用v1无skip。详见`docs/QUALITY.md`。

## 不要做/必须知道

- **不要重复旧错误**：把压缩摘要/标签当证据；混合不同输出组成/样本批次的均值范围。已撤回：中文prefix稳定139→123且MTP接受率下降；reserve384十样本122.34/+8%/最优（`opt11`标签写384实为448；真384早期4样本124.5）；skip7范围117.9–143.6（正确116.2–143.6）。详细过程只用`CHANGELOG.md`。
- 不要把新原始实验数据/响应大包提交回仓库；本仓库只收方法/结果/为什么/可复现配置，原数据留维护者本机。不要把旧llama文档覆盖/删除；它们原样保留，旧入口快照在`archive/2026-12-28-llama-v1/`，历史由git保存。
- 不要提交模型权重、引擎二进制、API key、cookie/token或真实私人日志。不要打印密钥。维护者桌面控制脚本/secret不在repo。
- 已否决不要再开：q4_0KV、spec2/4、ADAPT_OVERLAP、PCIE_BALANCE、L3top16、SPIN200ms、reserve256冒险、不经确认的tune。MTP在Strata是正收益；旧llama的MTP负结论不能跨引擎搬。
- 中文前缀不是hard mask：会夹英文技术词、可能无可见reasoning、模型自行循环是模型问题（非脚本/服务器注入）。到硬预算Strata追加英文收尾句，是供应商硬编码，未改源码；别把这说成模型改回英文。
- 运行中的维护者服务不要打断。改模板/预算/shared时`--restart`可能报already serving不重载；必须显式stop→start，会中断回答。psd1需UTF-8 BOM。维护者当前在`C:\dsh_model_home2`，完整原始审计文件也在本机。
- 证据边界：小样本、同机顺序、非盲测，不是SLA/统计显著；未做完整质量KLD、满256K formal、并发/24h/新机一键、视觉听觉/Qwen3.8。不同GPU/内存/引擎版本要重测，不把本机结果外推。
- 其余旧`docs/`属llama历史；发现冲突时当前状态以`README.md`、`docs/strata/*`、`manifest.json`中的`owner_current_configuration`为准。旧doc原文不改，历史由`archive/`+git保存。
