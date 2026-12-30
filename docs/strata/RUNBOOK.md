# Strata第四套 · 复现与运维参考

这是维护者本机验证后的参考流程，不是全新机器一键安装脚本。旧llama.cpp的[REPRODUCE](../REPRODUCE.md)仍可复现前三套基线；第四套需要自行从上游取得匹配的Strata版本/许可，并已有/下载同一Qwen4 UD-Q4_K_XL权重。本仓库不分发Strata二进制、模型权重或API key。

## 先备好

- 参考硬件：RTX4070 12GB、Xeon E5-2698B v3、128GB DDR3、Windows10、CUDA13.5驱动621.47。别的GPU需重新验证显存布局/速度。
- Q4_K_XL两分片（哈希在[manifest.json](../../manifest.json)的`model.files`）。
- Strata CLI报告`0.2.44`，Terminal`0.1.96`，Qwen4 engine`0.1.97` CUDA13（0.1.94曾可用但不是最终测量版本）。
- 独立、可核验的目录/程序路径，例如维护者的`C:\dsh_model_home2`；与旧`C:\dsh_model_home`分开。

## 关键设置

- `--context 256k --effort xhigh --vision off --drafting mtp --draft-vocab cjk --kv int8 --vram-reserve-mib 384 --tune skip`
- `--set prefill=16384`
- env `STRATA_ROUTE_TAIL_SKIP=7`、`STRATA_L3_PF_TOP=8`
- `qwen4_mtp_spec=3`（若CLI/配置允许）；日志会明确说明args的`--spec2`被top-level3覆盖。
- LAN：`--access lan --port 8080 --api-key-env <ENV_NAME>`；key只放进程环境/本地secret文件，不放命令行/报告/仓库。

一条维护者CLI参数骨架（路径/ENV按你的环境填；示例不是替代上游文档）：

```powershell
$env:QWEN4_STRATA_API_KEY = (Get-Content '<home2>\secrets\strata-api-key.txt' -Raw).Trim()
strata launch --model-path '<home2>\model\qwen4_q4_k_xl' --custom-label 'qwen4-q4xl-256k' `
  --context 256k --effort xhigh --vision off --drafting mtp --draft-vocab cjk --kv int8 `
  --vram-reserve-mib 384 --tune skip --set prefill=16384 `
  --set STRATA_ROUTE_TAIL_SKIP=7 --set STRATA_L3_PF_TOP=8 `
  --access lan --port 8080 --api-key-env QWEN4_STRATA_API_KEY `
  --save-preset qwen4-256k-optimized-v2 --restart --yes --no-tui
```

官方Strata CLI可能更新；先查对应版本的帮助及许可证。不要照抄不存在的flag。维护者机器的桌面控制脚本只留本机，不在仓库。

## 中文思考要额外做两步

1. **模型pack的活跃tokenizer模板**：先备份原始`...\Strata-data\packs\...\tokenizer\chat_template.jinja`，把[template/strata/qwen4_chat_template_zh_prefill.jinja](../../template/strata/qwen4_chat_template_zh_prefill.jinja)复制为`chat_template.jinja`。这是模型pack级共享模板：v1/v2都会用；关中文要复制回原始/或软模板。
2. **预算**：preset同目录的`<preset>.shared-settings.json`写`{"reasoning_budget_tokens":8192}`（JSON UTF-8，无BOM），或由维护者设置等效shared-settings；`/settings`应返回shared true。请求自己的预算优先。

**必须真正stop→start。** 只改模板/shared不会改launch choices；维护者遇到的Strata `--restart`会回答“already serving these choices; nothing was restarted”，所以被控制的脚本改为显式`strata launch --stop`再launch。代价：应用模板/预算/其他配置会中断当前回答。不要对正在思考/正在DSH测试的服务点Start。
若用psd1保存配置，Windows PowerShell导入必须保留UTF-8 BOM；丢BOM会被当错误编码导致空Hashtable。

验证只读：

```powershell
# 带 Bearer key；不要输出整份 /props.chat_template 或把key写终端日志。
$hh = Invoke-RestMethod 'http://127.0.0.1:8080/health' -Headers @{Authorization="Bearer $env:QWEN4_STRATA_API_KEY"}
$st = Invoke-RestMethod 'http://127.0.0.1:8080/settings' -Headers @{Authorization="Bearer $env:QWEN4_STRATA_API_KEY"}
$pr = Invoke-RestMethod 'http://127.0.0.1:8080/props' -Headers @{Authorization="Bearer $env:QWEN4_STRATA_API_KEY"}
$pr.chat_template.Contains('好的，我会用简体中文思考。')   # 最终prefill; soft时false
$st.shared; $st.defaults.reasoning_budget_tokens
```

## 速度验证口径（照此才可比）

- 短bench用相同中文约650字说明文，temp0 seed42 max_tokens700，`timings.predicted_per_second`；本机历史阶段数据在`evidence/strata/variant-summary.json`。它测得主要是thinking吞吐；加中文前缀后输出会包含正文，不能与旧“全reasoning”直接做因果比较。
- 冷prefill用约300条巡检记录，只看`prompt_n>1000`；缓存重用（prompt_n=4/14）不是冷prefill。n通常1，波动大。
- 真实速度看服务`done`日志并按输出长度分：本次审计前窗口≥1000 tokens的75条均164.2、中位157.9；短bench同前缀版均118.23。两个口径都保留，别合成一个平均数。

## 已否决（原版记录在OPTIMIZATION）

q4_0 KV、spec2/4、ADAPT_OVERLAP、PCIE_BALANCE、L3 top16、POOL_SPIN_US200ms、reserve256风险、自动tune冒进等。MTP在Strata是正收益，旧llama的MTP负结论不能外推。`ROUTE_TAIL_SKIP=7`有损；`L3_PF_TOP=8`官方说不改输出但证据仅小样本。

## 回退/风险

- 关强制前缀保留soft中文：生成模板换成`template/qwen4_chat_template_zh_reasoning.jinja`（与旧llama模板同SHA）→stop→start。
- 关全部中文：恢复原始Strata模板。
- 关硬预算：shared `reasoning_budget_tokens=0`；失去硬上限。
- 回旧安全速度：用v1 preset（去掉两个env）；但模板不与preset绑定，需自己控制。
- `reserve384`当前在用，不宣称已证明最优；显存空闲约0.4–0.7GiB，如与别的GPU程序共住可能换页掉速；更保守可改512但实际速度差未重新A/B。
- 到硬预算的英文收尾句、模型自行循环、一次数学无reasoning、长英文system的少量拉丁技术词都是已记录限制，不是已“全解决”。
- 不要自动开启loop recovery或软着陆；没有A/B与质量检查。不要改供应商源码在本仓库留下魔术补丁。
