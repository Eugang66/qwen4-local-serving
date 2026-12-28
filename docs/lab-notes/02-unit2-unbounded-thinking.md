# Qwen4 单位2：深度思考 xhigh + 中文思考（2026-12-28）

状态：已实装到 llama.cpp，测试通过，当前运行 PID 见 `logs/qwen4-current.json`。

## 单位2与单位1

| 参数 | 单位1（基准，已备份） | 单位2（当前） |
|---|---:|---:|
| ContextSize | 32768 | 262144 |
| CacheTypeK / V | f16 / f16 | q8_0 / q8_0 |
| Reasoning | off | on |
| ReasoningEffort | high（未生效） | xhigh |
| ReasoningBudget | 不传 | -1（不限） |
| ReasoningFormat | deepseek | deepseek |
| PreserveReasoning | true | true |
| Temperature / TopP / TopK / MinP | 0.7 / 0.8 / 20 / 0.0 | 1.0 / 0.95 / 20 / 0.0 |
| PresencePenalty / RepeatPenalty / Seed | 1.5 / 1.0 / -1 | 0.0 / 1.0 / -1 |
| ChatTemplateFile | 原始官方模板 | `ops/qwen4_chat_template_zh_reasoning.jinja` |
| ParallelSlots / FlashAttention | 1 / on | 1 / on |
| MTP / CPU share | off / 0 | off / 0 |
| WebUI / LAN / API key | on / 0.0.0.0 / on | 同左 |

单位1所有原脚本/说明/实测日志已备份至 `ops/baselines/unit1-20261228/`。

## 单位2实际加载

- `/props`：`n_ctx=262144`、温度1.0、top_p0.95、top_k20、min_p0、presence_penalty0。
- fit 在256K q8 KV下自动选择：`-cmoe --moe-cache-mib 1876 -lm none -t 16 -tb 16 -ub 4096 -b 4096`。
- fit 预算：moe-cache-mib 1876、上下文约3468 MiB、计算缓冲2342 MiB、模型2324 MiB、margin1024 MiB；主机专家20672 MiB pinned。
- 启动后 GPU约10.55GiB已用、约1.45GiB空闲。

## 中文思考模板

从官方兼容模板副本出发，只添加两处提示（不改变工具调用字段和QWEN token结构）：

1. 在首条内部 system header 末尾添加英文+中文的强制规则，要求 `<think>` 内只用简体中文。
2. 每条 user 消息内容末尾追加中文提醒：“在你的 <think> 思考区必须全程使用简体中文推理……先完成实际的中文思考，再给最终答案。代码、命令、标识符和错误原文可保持原样。”

第一版只加在 system header，实测模型仍用英文思考，已否决。第二版尝试在用户消息后插入额外 system 轮次，导致 llama.cpp 的 peg-native 解析失败，已否决。当前版本把要求追加在真实 user 内容里，正常解析并且模型遵守。

`/apply-template` 已确认渲染文本包含规则。实际响应：

- 中文简单题：`reasoning_content` 35字符、20个汉字，例如“用户要求只回答…思考需要用简体中文…”，正文正确。
- 英文问题：reasoning 用中文；正文因提示偏中文（这是模型语言偏置，不代表英文能力丢失）。
- 工具调用：`finish_reason=tool_calls`，合法 `get_weather({"city":"Beijing"})`，说明模板没有破坏 OpenAI tools。
- SSE：19个推理增量先到（中文），2个正文增量后到；保留可监测思考。
- DSH 风格请求（显式 `reasoning_effort=xhigh`, `max_completion_tokens=49152`）：正常，思考中文。

**边界**：提示注入+模式设置不能数学上保证每次至少生成N个思考token；模型仍可能对个别请求提前结束思考。若业务要求必须，应检查响应 `reasoning_content` 非空，空则重试/判失败，而不是声称已从引擎层硬性保证。

## 测试机的 DSH 配置诊断

原始 `cordis.patch.yml`（只读分析，原备份 `Desktop/cordis.patch.unit1-testmachine.bak.yml`）：

- `agent-default-model` 指向 `qwen4-local/qwen4-35b-a3b-uncensored`，没有 `reasoningEffort`。
- provider 的模型条目没有 `contextWindow`、没有 `maxTokens`，没有 `compat`。
- `reasoningEfforts` 只有 `low: low`、`medium: medium`、`high: high`；Qwen4与llama.cpp模板不接受 medium，且没有 xhigh。没有 off 映射。
- 末尾有孤立的无效 `- id: qwen4-35b-a3b-uncensored` 行。

对照本机安装 DSH 0.3.0-rc.5 的 `dsh-llm-pi-ai` 默认：未声明大小的 hand-declared model 回退到 `defaultContextWindow=1,000,000`、`defaultMaxTokens=128,000`；压缩默认 `headroomTokens=65536`、`thresholdRatio=0.8`、`retainRatio=0.16`。而实际 llama-server 只有32768。单位1日志实测到：

- 3次 `request (...) exceeds the available context size (32768 tokens)`，最高一次请求40600 token。
- 2次 `stop processing ... truncated=1`，n_tokens到32767。
- 5次模板异常：`Conflicting thinking settings...`（请求带思考档位而服务端旧值为 `--reasoning off`）。
- 长代码生成曾到9064 token、耗时180秒；另有64/65 token的小型辅助请求多次出现（标题/摘要侧请求）。这些会占满单槽并打断主对话前缀复用。

因此主要问题是 **设备端DSH未声明真实模型容量与合法思考档位 + 服务端仍是单位1**，不是模型本身“突然不支持上下文”。

## 已修改的测试机配置（桌面 `cordis.patch.yml`）

- 默认模型 `reasoningEffort: xhigh`
- 模型 `contextWindow: 262144`、`maxTokens: 49152`
- `reasoningEfforts`: `low/low`、`high/high`、`xhigh/xhigh`（删 medium，不提供 off）
- 删除末尾孤立 `- id`
- YAML 用安装版 `yaml` 解析通过（5个顶层条目）。

按 DSH 0.3.0-rc.5 默认规则计算：

```
thresholdTokens = floor(min(262144*0.8, 262144-49152-65536))
                = floor(min(209715.2, 147456))
                = 147456（56.25%）
retainedTokens ≈ (262144-49152)*0.16 = 34079
```

压缩会比单位1的32K上限晚很多，但还没到75%。要提高到75%需要把 `headroomTokens` 调到16384，且当前版本标准预设嵌套在 `preset-standard` 的完整 plugins 列表里，单独加一个顶层 compaction-basic 覆盖不会命中，需要替换整个预设声明；测试机version未提供，未擅自生成大段覆盖。先把容量/档位改对，观察新请求的header/压缩事件。

生效：把桌面 `cordis.patch.yml` 复制回测试机 `%USERPROFILE%\.dsh\profiles\desktop\cordis.patch.yml`，完全退出并重开DSH，开新会话（旧会话可能保留旧request header）。API Key仍从环境引用 `QWEN4_LOCAL_API_KEY` 读取，不在文件中。

## 初步速度

单位1实测解码约50.8 tok/s（非思考、F16 KV、32K）。单位2的 xhigh 简单请求实测解码约32–38 tok/s，且会多生成思考token，端到端等待明显更长。这是换取深度思考与256K上下文的代价。后续可单独 A/B MTP 草稿头放GPU、CPU share、ubatch/cache；但先确认DSH新配置生效和实际长任务质量。
