# qwen4-local-serving

一份可在 Windows 上复刻的本地 Qwen4-35B-A3B MoE 服务包，以及从实测中得到的配置、边界和失败记录。

**这不是 llama.cpp 的 fork，也不分发模型权重。** 仓库只保存启动/校验脚本、服务端聊天模板、机器可读配置、脱敏测量结果和实验报告；二进制/权重按`manifest.json`里的固定版本、URL、大小和SHA-256下载。

## 当前推荐状态

| 项目 | 值 |
|---|---|
| 核心模型 | `mrfakename/Qwen4-35B-A3B-abliterated-GGUF`, `UD-Q4_K_XL`（社区abliterated，非官方Qwen） |
| 运行时 | llama.cpp b13712 / 1.2.0-dev，CUDA13.5 Windows |
| 当前日常档 | **fast-128k**：ContextSize 131072 |
| 长任务档 | **long-256k**：ContextSize 262144，其余相同 |
| 思考（冻结） | on / xhigh / hard budget 8192 / 中文协议模板 / deepseek reasoning format |
| 速度参数 | Batch=Ubatch=2048；GPU expert cache用`--moe-cache-fit`自动；CPU share 0；MTP off；LazyMode auto；Threads 16 |
| 前缀缓存 | **CacheRamMiB 8192** |
| GPU实测（fast-128k） | 专家缓存5123 MiB，decode 57.37/57.81 tok/s（同机隔离基准）；主人实际使用约52 tok/s |
| 参考硬件 | Xeon E5-2698B v3 16C/32T，4×32GiB DDR3-1866 ECC，RTX4070 12GB，Windows10 IoT LTSC |

> **不要从报告中间版本抄参数。** `manifest.json`与`profiles/*.json`是当前版本；`docs/lab-notes/`是历史记录，部分内容描述旧单位（例如 CacheRam=0 的2.2或无限思考的2）。

## 快速开始（默认安装根 `C:\dsh_model_home`）

前提：Windows 10/11 x64，NVIDIA驱动支持CUDA13.5，使用与本机相近的12GB+显存、64GB+主机内存。其他GPU的自动显存布局可能不同，见[docs/REPRODUCE.md](docs/REPRODUCE.md)。

```powershell
# 在仓库根目录执行。先只下载并校验固定版本的运行时和模型分片（约36GB+656MB）。
powershell -NoProfile -ExecutionPolicy Bypass -File scripts\bootstrap.ps1 -Root C:\dsh_model_home -Download

# 启动日常的128K高速档。若已有服务在跑，先 stop；同端口不允许双开。
powershell -NoProfile -ExecutionPolicy Bypass -File scripts\start-profile.ps1 -Profile fast-128k -HomeDir C:\dsh_model_home

# 只读验收：/health、/v1/models、/props、一条中文思考冒烟；不打印API key。
powershell -NoProfile -ExecutionPolicy Bypass -File scripts\verify.ps1 -HomeDir C:\dsh_model_home
```

也可以双击根目录的 `Start-128K-Fast.cmd` / `Start-256K-Long.cmd` / `Stop-Qwen4.cmd`。没有显式传`-HomeDir`时默认`C:\dsh_model_home`。

API地址：`http://127.0.0.1:8080/v1`；模型别名：`qwen4-35b-a3b-uncensored`；网页：`http://<LAN-IP>:8080/`。**真实API key只会在首次bootstrap时随机生成到`<Root>\ops\qwen4-api-key.txt`，不在仓库、日志或manifest里。**

## 阅读顺序

1. [manifest.json](manifest.json) — 机器可读的版本、哈希、硬件与实测值。
2. [profiles/fast-128k.json](profiles/fast-128k.json)、[profiles/long-256k.json](profiles/long-256k.json) — 两个可复跑档位。
3. [docs/REPRODUCE.md](docs/REPRODUCE.md) — 从空目录到验收，含下载、启动、回退。
4. [docs/EXPERIMENTS.md](docs/EXPERIMENTS.md) — **哪些有效、哪些失败、为什么、适用条件**。
5. [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md)与[docs/LIMITS-AND-UPPER-BOUND.md](docs/LIMITS-AND-UPPER-BOUND.md) — 为什么快、当前上限、硬件该怎么升。
6. [docs/RUNBOOK.md](docs/RUNBOOK.md)、[docs/SECURITY.md](docs/SECURITY.md) — 日常使用、故障、安全。
7. [docs/DECISIONS.md](docs/DECISIONS.md)、[AGENTS.md](AGENTS.md) — 给下一次AI的决策记忆和操作边界。

给AI的入口是[AGENTS.md](AGENTS.md)。实验原始JSON在[evidence/raw](evidence/raw)，历史实验室记录在[docs/lab-notes](docs/lab-notes)。

## 已验证与未验证

**已实测**：同机启动/停止/API key/中文思考/工具调用/流式；从单位1到单位2.3的所有配置变更；75K上下文的跨侧请求前缀缓存。仓库整理后的脚本也在既有安装根上实际起动了两个profile，各过13项验收；停止后立即换档曾暴露一个PID退出竞态，已修复并复测进程/端口释放。

**未声称**：全新电脑一键安装已端到端跑过；不同GPU/CPU自动布局一致；长期运行无偶发问题；所有输出绝无错误或幻觉；DDR5/24GB GPU的预测已实测。打包做的是语法、路径、清单、哈希、密钥扫描；新机器复装是后续验证步骤。

## 不提交什么

- 模型权重`*.gguf`、llama.cpp/CUDA ZIP、解压后的EXE/DLL。
- 真API key、`.env`、`logs/`、本机cookie/凭据。
- 由模型生成的个人项目内容（与本服务复刻无关）。

`SHA256SUMS`覆盖仓库内文本/脚本/证据文件；大文件校验使用`scripts/verify-artifacts.ps1`。

## 来源与声明

llama.cpp、CUDA运行时、模型授权归属上游，详见[licenses/THIRD-PARTY.md](licenses/THIRD-PARTY.md)。此包由维护者在本机验证后整理；未指定开源许可证前默认私人仓库，不自动授予再分发权。方法论受到同作者项目[Eugang66/fish-phone](https://github.com/Eugang66/fish-phone)的“入口规则、实测闸门、被证伪假设”启发，但本包没有复制该项目的业务代码。
