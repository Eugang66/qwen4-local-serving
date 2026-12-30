# Strata初始部署与三套旧Qwen4基线（2026-12-30证据重写版）

> 这是历史基线：最初验证Strata能否跑旧Qwen4权重。当前第四套已是`qwen4-256k-optimized-v2`+中文前缀，详见`OPTIMIZATION.md`、`README.md`。初稿里“当前正在运行旧128K”的状态只属于当时，已不是现状。

## 初始部署（历史）

- 工作只在`C:\dsh_model_home2`；旧home三套未改；权重用硬链接。
- Strata官方Terminal0.1.96，CLI报告`strata0.2.44`，Python3.12.15。最初Qwen4 engine0.1.94；2026-12-29晚官方feed自动升**0.1.97**，现在的最终第四套用0.1.97。
- CLI包装`strata-local.cmd`；配置/日志隔离在home2的`profile\AppData\Local\Strata`。
- 已准备好Q4_K_XL两类/两上下文及IQ4_XS的实验权重；视觉mmproj、Whisper只有文件，未启用；Qwen3.8下载不完整未加载。当前第四套Vision off。
- 最初Strata默认模板输出英文thinking；后来中文注入另见中文报告。

## 同口径原始数据复核

短bench：`scripts\bench-strata.ps1`，同一约650字中文说明文，temp0/seed42/max_tokens700；`timings.predicted_per_second`；这些样本都是英文/xhigh思考用尽、content0、finish=length，只测吞吐。
冷prefill：约300条巡检记录，prompt_n7846（旧llama为8026，模板不同）；只取冷启动（prompt_n>1000）的样本；带缓存prompt_n=4/14不算。

|历史Strata配置（drafting off，xhigh）|decode n/均值/范围|冷prefill（n=1为主）|
|---|---|---|
|Q4_K_XL128K|5；76.54；68.6–82.3（两批：75.6/79.8，82.3/68.6/76.4）|2052.9、1143.9（两次冷，波动大）|
|UD-IQ4_XS128K|2；95.60；92.9–98.3|1601.7|
|Q4_K_XL256K（opt01，初始基线）|5；85.34；78.2–89.1；中位88.0|1435.1（另一次prompt_n=4是缓存，不算）|

- 旧llama参考（旧账，不是这次重测）：Q4_K_XL128K均57.88tok/s、IQ4_XS128K均67.71、Q4_K_XL256K约45.6。Strata的tokenizer/template/xhigh等不同，只能当跨引擎粗略参考，不能当同质量对照。旧报告“+32%/+41%”仅是这些比值的描述。
- 当时Strata Q4_K_XL256K与旧llama相比明显更快，但默认英文thinking/质量不同，需要后来优化与中文注入。
- **命名注意**：最终报告里的“v1安全档”是后来0.1.94优化后的preset，不是这里的drafting off初始基线；最终v2为0.1.97。不要把初始85.34与后来0.1.97基线123.85当同一时点。

## 初始验证结论

- Strata能加载三套旧Q4_K_XL/IQ4_XS权重并简单中文答对；当时是文本可用性/速度探索，不是完整质量验收。
- `drafting off`只关闭显式MTP草稿；后续证明Strata显式MTP是最大正收益，故“off”只作为起点的基线，不是最终建议。
- 当时未做完整质量回归、并发、长时稳定、视觉/听觉/Qwen3.8；这些仍未完成。
- 初始数字已按`results\strata-qwen4-*`原始响应复算；汇总见`audit\evidence-summary.json`。
