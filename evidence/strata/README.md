# Strata 第四套 · 公开证据（2026-12-30）

本目录是维护者本机第四套的实验摘要与合成测试响应；**已移除原始results JSON中的本机`settings.api_key`字段和与复现无关的本机路径**。不包含真实API key/cookie/token。

## 文件

- `variant-summary.json`：从审计前204个`results\*.json`原始响应重算的阶段统计（样本数/均/中位/范围/草稿接受率/usage）及实际runtime `done`日志窗口统计。由维护者审计脚本生成。它包含每组样本tps、预测token数、reasoning_tokens、content_chars，不是摘要二次抄录。
- `bench-live-v2-zhprefix-20261230.json`：2026-12-30约00:45对当前运行的第四套（带中文prefix/budget）新跑的6轮同prompt decode+1次冷prefill。**只保留timings/usage/公开setting字段**；不包含key/private prompt。
- `zh-live-20261230.json`：`audit-chinese-injection.py`重跑的10项完整请求/响应（合成测试prompt、reasoning_content、content、tool_calls、usage/timings、`/health`/`/settings`快照）。没有API key。
- `math-repeat-20261230.json`：数学题首次没有可见reasoning后另测3次的完整响应；三次都有中文reasoning、答案正确。

## 关键的原始统计（别误读）

- 原始results JSON：审计前204→现在211（今日新增7份bench）；public副本只放脱敏汇总，不直接发布RAW的`settings`。
- 注入前最终v2短bench n6均133.65，每轮700 reasoning token。
- 今日带中文prefix同短bench n6均118.23，但每轮reasoning只275–366 tokens，其余为可见正文；两组的draft接受率约64.9% vs65.1%，不是“接受率掉了”。
- 实际runtime `done`注入后22:48–00:31：全部n181均145.0；输出≥1000tokens n75均164.2、中位157.9、范围131.5–226.4；≥5000tokens n10均168.21。单条12978 tokens/84s=157.3。
- 中文矩阵：A原题32chars reasoning/中文22、C严格JSON正确、D短英文system仍中文reasoning、E `effort=off`空、F预算128 rtok144并出现英文vendor收尾、G工具参数正确、H多轮答10、I长英文system rtok465/rchars780/CJK436/Latin116、J历史英文reasoning后仍中文答12。B（数学）首轮rtok1/rchars0，另3轮rtok56/101/89且答对。**prompt steering不是hard mask**。

## 方法/边界

- 历史阶段A/B是当天同机顺序、小样本（多为4–12）、非盲测；不要将短bench和长真实生成或不同输出组成直接因果比较。
- `ROUTE_TAIL_SKIP=7`有损（官方参考，本机未重测KLD）；用户接受。
- 旧报告撤回的错误：reserve384 10-sample122.34/+8%、prefix稳定139→123/MTP退化归因、skip7范围117.9起。详见`docs/strata/EVIDENCE-AUDIT.md`。
- 没做完整质量基准、256K满压formal、并发/24h、新机一键安装；视觉/听觉/Qwen3.8未启用。
- 本地采集脚本来自维护者`C:\dsh_model_home2`的审计包（中文脚本接受可见请求才发测试）；公开库保留结果和算法说明，不发布含本机secret的原始配置文件。
