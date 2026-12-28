# Qwen4-35B-A3B Windows 首版基线记录

> 后续更新（2026-12-26 晚）：桌面新增可编辑的局域网启动器 `Qwen4-Start.ps1`，默认已开启网页、局域网监听和 API Key；推理参数仍保持下面这份单位1基线。使用方法见 `使用说明.md`。服务最终按要求保持停止，由用户自行双击启动。

日期：2026-12-26（Asia/Shanghai）  
状态：**基线已运行并通过健康检查、真实文本生成和长上下文检索测试；未做性能调优。**

## 资产与来源

| 项目 | 实际值 |
|---|---|
| 驱动 | NVIDIA 621.47；`nvidia-smi` 报告 CUDA UMD 13.5 |
| GPU | RTX 4070 12 GB，CUDA0，12281 MiB 可见 |
| 运行时 | llama.cpp Windows CUDA 13.5，`1.2.0-dev (build 13712, commit 0376b39f9)` |
| 运行时目录 | `C:\dsh_model_home\llama-b13712-cuda13.5` |
| ZIP 哈希 | 两个 ZIP 的 SHA-256 均与 GitHub Release `b13712` 的官方 digest 一致 |
| 模型 | `mrfakename/Qwen4-35B-A3B-abliterated-GGUF`，`UD-Q4_K_XL`，社区 abliterated 版本，不是 Qwen 官方原版 |
| 主分片 | `Qwen4-35B-A3B-UD-Q4_K_XL-00001-of-00002.gguf`，24,719,106,144 字节；SHA-256 `957d1879cd0a0b356a0e04746159b45541a5c16c934d3719bc94d780cf5495dd` |
| PLE 分片 | `Qwen4-35B-A3B-UD-Q4_K_XL-00002-of-00002.gguf`，11,520,258,240 字节；SHA-256 `419b93856e79a6f2338160d98d3b6b75042c57786af92c3010405b7b808dc4b4` |

另发现 `Qwen4-35B-A3B-UD-IQ4_XS-00001-of-00002.gguf`，SHA-256 与 Huihui 的 abliterated `UD-IQ4_XS` 主分片一致；当前未加载，保留作以后速度对照。它的 PLE 分片与上述 PLE 分片字节相同。

## 离线安全检查

- 主分片 GGUF v3，`general.architecture=qwen4exp`，911 个 tensor，70 条顶层 metadata。
- `tokenizer.chat_template` 11,373 字符，SHA-256 `50383841da44f207c2963a785171af043576cd160e905140878537cf72dd4e78`。
- 已通读模板中的工具调用与消息渲染部分；未发现 shell 下载命令、HTTP URL、`.exe/.bin` 指令、伪造首轮系统指令。模板明确列出媒体和工具兼容限制，属于正常的 Qwen4 Jinja 兼容模板。
- 分片只作为数据读取；未运行模型附带的 Python、脚本或 Modelfile。
- 当前仅绑定 `127.0.0.1:8080`、禁用内置 Web UI、MTP 关闭，没有工具执行端。
- 启动日志有“未设置 API key、CORS 允许所有来源”的警告：在仅 loopback 的当前基线上风险有限；接入局域网前必须加 API key/防火墙。

## 首版实际启动参数

```text
--model C:\dsh_model_home\Qwen4-35B-A3B-UD-Q4_K_XL-00001-of-00002.gguf
--alias qwen4-35b-a3b-uncensored
--host 127.0.0.1 --port 8080 --no-webui
-ngl 99 --moe-cache-fit
-c 32768 -np 1 -fa on
--cache-ram 0 --reasoning off --spec-type none
```

`--moe-cache-fit` 在本次启动中实际选择：

```text
-cmoe --moe-cache-mib 4733 --moe-cache-cpu-share 0.00
-lm none -t 16 -tb 16 -ub 8192 -b 8192
```

- 所有路由专家放主机内存，20,672 MiB host weights 进入 pinned memory。
- GPU 专家缓存预算 4,733 MiB；其中约 2,057 MiB 在生成时复用计算缓冲。
- 计算缓冲约 2,090 MiB，--fit 目标显存余量 1,024 MiB。
- `blk.40.*` 是 MTP 头；本次 `--spec-type none`，所以运行时报其“unused tensor”并忽略，符合预期。
- `--no-webui` 表示没有浏览器聊天页，只有 OpenAI 兼容 API；`--reasoning off` 表示当前基线默认不思考，后续可单独开启思考模式对照。

## 实测结果

所有请求仅发送到本机 `http://127.0.0.1:8080/v1/chat/completions`，模型名 `qwen4-35b-a3b-uncensored`。原始响应保存在 `C:\dsh_model_home\logs\smoke-01.json` 及 `bench-*.json`。

| 测试 | prompt token | 输出 token | prompt 速度 | decode 速度 | 结果 |
|---|---:|---:|---:|---:|---|
| 首个短问答，冷启动后 | 32 | 43 | 33.3 t/s（冷，含首轮图开销） | 52.3 t/s | 正常中文回答 |
| 较长巡检清单 | 46（另有 13 cached） | 300 | 36.6 t/s（短提示） | **50.8 t/s** | 内容连贯，达到 max_tokens=300 |
| 约 7.8K 合成长提示 | 7,833（另有 13 cached） | 3 | **1,885 t/s** | 21.7 t/s（仅 3 token，不足为稳态） | 此题的指令遵循失败，输出了“编号:N” |
| 约 12K 日志检索 | 12,004（另有 13 cached） | 5 | **1,789 t/s** | 28.6 t/s（仅 5 token，不足为稳态） | 返回检索到的数字 `7429` |

冷启动到 `/health=ok` 约 18 秒。首次短问答整个 HTTP 往返约 1.84 秒。

资源采样（请求结束后）：GPU 已用约 10.85 GiB、空闲约 1.17 GiB；`llama-server` WorkingSet 约 21.76 GiB、Private 约 32.71 GiB；GPU 温度约 32–37 °C，生成期间功耗约 68–73 W。首次负载后进程仍健康。

说明：短对话首轮 prompt 速度含首次 CUDA graph/缓冲开销；长提示速度才是更接近 prefill 负载的样本。只有一次生成任务且关闭了思考，以上不是质量基准，也不是最终调优结果。

## 启动与停止

服务器当前正在运行，PID 见 `C:\dsh_model_home\logs\baseline-current.json`。

```powershell
# 启动（若已经运行会直接提示并退出）
powershell.exe -NoProfile -ExecutionPolicy Bypass -File C:\dsh_model_home\ops\start-baseline.ps1

# 停止（会先校验 PID 对应的程序路径）
powershell.exe -NoProfile -ExecutionPolicy Bypass -File C:\dsh_model_home\ops\stop-baseline.ps1
```

尚未设置 Windows 开机自启、计划任务、远程访问或 API key，也未启用 MTP、视觉及任何 agent 工具。

## 下一轮值得单项对比的顺序

1. 启用 MTP（`draft-mtp`，草稿头明确放 GPU），测深度 1/2/3；不能直接假设比无 MTP 快。
2. 测 `--moe-cache-cpu-share` 非零值；本机 DDR3 带宽与 PCIe 3.0 的平衡只有实测有效。
3. 调 MoE cache、batch/ubatch 和显存余量；fit 为 prompt 速度选了 8192 ubatch，可能不是最佳 decode 配置。
4. KV F16 基线仍保留；之后测 q8_0，把节省的显存给专家缓存。
5. 测思考模式 high，评估质量；再比较 Q8_0 PLE 或较小的 Huihui UD-IQ4_XS。最后才考虑其他第三方引擎。
