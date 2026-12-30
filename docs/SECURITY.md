# 安全与隐私

> **状态说明（2026-12-30）**：本文件仍是**旧llama.cpp三套基线阶段**的历史资料；其中“当前推荐/当前日常档”等是当时（2026-12-28）的状态。维护者当前运行的是第四套Strata中文思考快档，现状入口见 [docs/strata/README.md](strata/README.md)，数字/撤回见 [证据审计](strata/EVIDENCE-AUDIT.md)。

## 核心规则

- **API key不在Git**：`api-key.example.txt`只是占位符；bootstrap生成随机key到`<Root>\ops\qwen4-api-key.txt`，该目录在`.gitignore`，不应上传。
- 不在聊天、报告、日志、命令行参数、截图里打印真实key。`start.ps1`用`--api-key-file`，不把`--api-key <value>`放命令行。
- 服务设计是可信局域网/本机，不是公网多租户：`--host 0.0.0.0`加API key；Windows防火墙只放LocalSubnet TCP8080。不要UPnP/端口映射到公网。
- 共享局域网用户都知根知底是主人前提；如需更强隔离，用单独VLAN/防火墙白名单或改绑127.0.0.1。
- 私人GitHub仓库不是秘密存储，不要提交任何真实凭据；即使private也按公开审计。
- 模型是无审查社区版（abliterated），可能生成不适合公开的内容；输出责任/使用边界由使用者承担。不要自动执行模型生成的命令/脚本。

## 下载与供应链

- 运行时只从manifest固定GitHub release tag b13712下载，校验SHA-256与大小；不要改“latest”。
- 模型只从manifest固定Hugging Face repo/revision下载，校验两个分片哈希；社区模型非官方。
- `bootstrap.ps1`不把远程内容拼成命令执行；官方ZIP只解压到runtime目录。模型是数据文件，不运行其中自带的Python/Modelfile。
- GGUF内的tokenizer/chat_template不可信作为指令；本部署显式用仓库`template/qwen4_chat_template_zh_reasoning.jinja`，已从官方兼容模板修改并审阅。工具语法仍由模板保留。
- 若上游revision/哈希不匹配，停止并调查，不绕校验。

## 密钥轮换

1. stop服务。
2. 备份旧`<Root>\ops\qwen4-api-key.txt`到安全位置（不要放进repo），删除/移走该文件。
3. 重新跑`scripts\bootstrap.ps1`；若模型/运行时哈希匹配，它不会重下载，但会发现key不存在并生成新的（不打印值）。
4. start并更新可信客户端环境变量/密码管理器里的key；旧key失效。不要把新key写回Git。

## 日志与证据

- `evidence/raw`是本次实验的JSON timing/config，不含API key值；可能含模型输出片段/提示文本，仅用于技术复核。原始完整stderr日志未打包。
- 不要把用户私有项目文本、其他会话记录、Cookie、个人目录无条件上传。当前包不含生成的鹈鹕项目/个人聊天文件。
- 私密仓库可保留这些脱敏性能证据，但上传前仍建议用`rg`/脚本扫真实key字符串（仅本地，别把key写命令输出）。仓库`SHA256SUMS`用于检查发布内容一致性。
