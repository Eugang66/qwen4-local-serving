# 参考硬件与软件版本

> **状态说明（2026-12-30）**：本文件仍是**旧llama.cpp三套基线阶段**的历史资料；其中“当前推荐/当前日常档”等是当时（2026-12-28）的状态。维护者当前运行的是第四套Strata中文思考快档，现状入口见 [docs/strata/README.md](strata/README.md)，数字/撤回见 [证据审计](strata/EVIDENCE-AUDIT.md)。

数据来自2026-12-28本机查询；相同硬件不是保证吞吐一致，但这是所有测量条件。

| 项目 | 本机值 |
|---|---|
| CPU | Intel Xeon E5-2698B v3 @2.00GHz，16核32线程 |
| 主板 | X99平台（档案中称精粤X99M GAMING D3；以实物为准） |
| RAM | 4×32GiB Hynix HMT84GL7AMR4C-RD，DDR3-1866 ECC，四槽全插，共128GiB |
| GPU | NVIDIA GeForce RTX 4070 12GB，12282MiB可见，CUDA0，驱动621.47 |
| CUDA | UMD 13.5；llama.cpp发行包为CUDA13.5 Windows x64 |
| 存储 | 1TB NVMe；具体型号/实测带宽未记录 |
| OS | Microsoft Windows 10 IoT Enterprise LTSC，10.0.19044 x64 |
| PowerShell | 5.1.19041.1237（Windows PowerShell） |
| PCIe | 空闲P-state可显示Gen1 x16；推理负载时观测Gen3 x16 |
| 运行时 | llama.cpp 1.2.0-dev build13712 commit0376b39f9 |
| 模型 | `mrfakename/Qwen4-35B-A3B-abliterated-GGUF` UD-Q4_K_XL，两个GGUF分片，共约36.24GB |

## 已观测资源

- GPU空闲/使用约10.6–10.9GiB，余约1.1–1.4GiB；fit margin目标1024MiB。
- 256K档专家缓存约3039MiB；128K高速档约5123MiB。
- 主机权重约20672MiB pinned；PLE约10.7GiB按需文件读取，未常驻时进程WorkingSet约21–24GiB、Private约32–33GiB。
- OS总可见约127.9GiB，空闲约96–98GiB。进程使用32GiB不是只装了32GiB。
- 单位1（32K/非思考/F16 KV）曾测decode 50.8tok/s；当前单位2.3 128K/xhigh约52–58tok/s，因配置不同不可把两个数字当同一实验。

## 注意

GPU/CPU供电、散热、BIOS版本未纳入manifest；原机具体GPU驱动621.47与CUDA13.5是复现实验条件。BIOS超频/降压未做。若另一台机器显存更小，auto-fit会选择不同缓存，`manifest.observed_measurements`只适用于参考硬件。
