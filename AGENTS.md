# 给后续 AI 的操作入口（2026-12-30，第四套Strata更新）

目标：复现当前状态、验证事实、不要重复失败、不要从旧摘要抄数字。当前维护者机器有**四套**：前三套llama.cpp冻结保留（停止）；**第四套Strata中文思考快档当前运行**。本仓库不分发模型权重/引擎二进制/API key。

## 先读

1. `README.md` 当前总览；`manifest.json`（旧llama字段保留给脚本，新增`owner_current_configuration`和`strata_reference`）。
2. `docs/strata/README.md`、`docs/strata/EVIDENCE-AUDIT.md`（先看撤回项）、`docs/strata/OPTIMIZATION.md`、`docs/strata/CHINESE-THINKING.md`、`docs/strata/RUNBOOK.md`。
3. `evidence/strata/README.md` 与脱敏JSON；旧llama资料在`docs/`其余文件及`docs/lab-notes/`，仅历史。

## 当前应复现/承认的事实（第四套）

- 引擎：Strata CLI0.2.44/Terminal0.1.96；Qwen4 engine0.1.97 CUDA13（0.1.94旧实验组有明确版本分界）。第三方引擎，本仓库无其安装器不保证新机一键。
- 模型：Qwen4-35B-A3B-abliterated UD-Q4_K_XL，同一Q4权重硬链接/准备；context262144；xhigh/thinking on；Vision off。
- preset `qwen4-256k-optimized-v2`；drafting **显式mtp**（旧llama的MTP负收益不能搬）、draft vocab cjk、KV int8、prefill16384、VRAMreserve384；env `STRATA_ROUTE_TAIL_SKIP=7`、`STRATA_L3_PF_TOP=8`；qwen4_mtp_spec=3（日志覆盖args--spec2）。
- 中文：ChineseThinking=true、ForceChinesePrefix=true、shared预算8192；活动模板是`template/strata/qwen4_chat_template_zh_prefill.jinja`；soft旧中文模板同旧llama（SHA68ef…698f）。
- 安全回退：v1安全速度preset在维护者本机保留；模板共享v1/v2，要原版英文需ChineseThinking=false，单独换preset名不够。API key只在维护者本机secret/env，不写仓库。
- 旧三套参考：Q4_K_XL256K~45.6、Q4_K_XL128K~57.9、IQ4_XS128K~67.7tok/s（旧账未重跑）；仓库自动脚本目前只覆盖前两个Q4_K_XL llama档，第三套IQ4只本机保留。

## 必须遵守的事实边界

- **不要把旧摘要/对话压缩当证据。** 数字从`evidence/strata/variant-summary.json`或维护者原始results重算；核对每条JSON实际`settings`，不要信文件名。`opt11`标签写384实为448；`opt13-lan-spec4`实际没启用spec4，这些已被审计标出。
- **撤回**：中文prefix稳定139→123/MTP接受率下降归因；reserve384十样本122.34、中位124.85/+8%/最快；route skip7范围117.9–143.6（正确12样本范围116.2–143.6）。详见`EVIDENCE-AUDIT.md`。
- **速度两个口径**：加中文前缀后的同短bench n6均118.233（但输出组成变了，不是纯prefix成本）；注入后实际长输出≥1000tokens n75均164.2/中位157.9，单条12978=157.3。用户DSH看到146–160属实。不要只报一个“真实速度”。
- **中文不是hard保证**：数学题1/4次没有可见reasoning；长英文system有少量拉丁技术词；模型会自身循环/复读“我意识到我在循环…”，不是脚本/Strata注入；用户已认定模型问题。强制预算到点Strata硬编码英文收尾句，不是模型改用英文，本次未改供应商。
- 未做完整质量/KLD、256K满压formal、并发/24h新机一键；不要把单批小样本当统计显著/SLA。
- 别启用已否决项（q4KV、spec2/4、ADAPT_OVERLAP、PCIE_BALANCE、top16、SPIN200、reserve256冒险等），除非用户明确要求并重新A/B。
- 不打印/上传API key、cookie、token；不要输出私密本机配置里的secret字段。不要把模型/权重/EXE/DLL提交Git。不要改前三套旧home配置；第四套当前运行，别为改文档重启/打断生成。
- 桌面控制/真实engine位于维护者本机（不在公开repo）；用户已明确授权本次git更新。未经授权不要push公开repo或创建release。
- 需要改运行配置：模板/预算文件变化不改变launch choices，仅`--restart`可能“already serving/nothing restarted”，须显式stop→start；会中断当前回答。psd1必须UTF-8 BOM。当前真实源/审计在`C:\dsh_model_home2`。
