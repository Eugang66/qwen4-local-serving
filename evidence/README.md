# 原始证据说明

`raw/`里是旧llama.cpp阶段实验机日志目录下挑选的机器可读JSON（速度/功能/前缀缓存试验）。它们不是当前配置入口。**2026-12-30新增第四套Strata证据在[`strata/`](strata/README.md)**；当前参数看`../docs/strata/README.md`、`../docs/strata/config-v2.json`与`../manifest.json`。旧`../profiles/`仍是llama.cpp profile。

## 命名

- `bench-*.json`, `baseline-current.json`, `smoke-01.json`：单位1（32K、无思考、F16 KV）基线。
- `unit21-*.json`：有界思考、预算128实验、工具/流式冒烟。
- `speed-baseline-*.json`：单位2.1/2.2的256K对照。
- `speed-mtp*.json`：MTP深度1/2/3，含`draft_n`,`draft_n_accepted`与settings。
- `speed-cpushare*.json`：CPU share 0.25/0.5/0.75试验；`speed-cs0*.json`：cs0/不同ubatch。
- `speed-*lazyoff*.json`：PLE整表常驻试验。
- `speed-128k-*.json`：128K fast的decode/prefill/ubatch/78K实测。
- `speed-128k-threads*.json`：线程扫描，包括复测`r2`。
- `speed-128k-cache*.json`：A→B→A2前缀缓存场景（8K/75K，CacheRam0/4096/8192）。
- `speed-unit22-*.json`：单位2.2最终/compare；`speed-b4096-ub2048-*.json`：Batch解耦。
- `unit23-functional.json`：单位2.3最终中文思考冒烟。

## 脱敏与限制

- 旧llama原始JSON保留当时运行设置（`settings`/`Args`）以利核查；可能含实验机路径`C:\dsh_model_home`和用户目录名，但不含API key。**Strata原始results含本机key字段，所以没有原样公开**：`strata/`里的版本是移除secret/private路径后的脱敏统计与合成响应。
- 这些JSON来自单机、顺序、有限重复测量；吞吐不是固定SLA。不同GPU/后台/温度会变。
- 未打包完整stderr日志/SSE原文；若需要，原实验机保留了日志。历史完整Markdown在`../docs/lab-notes/`。
- 所有值是历史证据，不代表每次使用都会重现同样的小数。最新用户真实体验约52tok/s，非严格性能测试。
