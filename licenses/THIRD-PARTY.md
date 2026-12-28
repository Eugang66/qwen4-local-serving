# 第三方来源与授权

本仓库不分发以下第三方权重/运行时；使用、复制或再分发前请核对各自的当前许可证。

## llama.cpp

- 项目：`ggml-org/llama.cpp`，release tag b13712，固定ZIP URL/SHA256在`manifest.json`。
- 仓库/许可证：https://github.com/ggml-org/llama.cpp （上游通常为MIT，具体以该tag的LICENSE为准）。
- 本项目的`template/qwen4_chat_template_zh_reasoning.jinja`是从本机模特内置官方兼容模板副本修改而来；原始模板哈希见`docs/lab-notes/01-unit1-baseline.md`，不属于llama.cpp代码。

## NVIDIA CUDA依赖

- `cudart-llama-bin-win-cuda-13.5-x64.zip`来自同一llama.cpp b13712 GitHub Release资产；其中CUDA DLL受NVIDIA许可约束，以发行包与NVIDIA条款为准。

## 模型

- `mrfakename/Qwen4-35B-A3B-abliterated-GGUF`，revision `7a50b8a1760eae9aa93269d309c1f199e142656a`，`UD-Q4_K_XL`两分片。
- Hugging Face API在组织时报告该repo标签`license:apache-2.0`，下载量78248；这是社区abliterated版，不是Qwen官方原版。基础模型/Qwen4名称与任何额外条款需自行核对模型卡。本repo只记录来源与哈希，不重新分发GGUF。
- 模型“无审查”意味着更少拒答，不意味着没有偏见/事实错误；使用者承担输出合规责任。

## 参考材料

- 同作者项目[Eugang66/fish-phone](https://github.com/Eugang66/fish-phone)：影响本项目把AGENTS入口、规则闸门、失败熔断、可复跑证据写清楚；没有复制其业务源代码。
- 早期参考的Strata调优记录未打包在本发布树；只在实验室历史笔记中被提及。任何其数字仅作研究假设，不是本机结果。

## 本包原创代码/文档

未附整体开源许可证文本；默认作为私人仓库保存。是否公开发布、使用何种许可证由项目所有者决定。第三方内容继续受各自许可证约束。
