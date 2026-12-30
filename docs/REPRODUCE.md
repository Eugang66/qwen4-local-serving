# 复现当前状态

> **状态说明（2026-12-30）**：本文件仍是**旧llama.cpp三套基线阶段**的历史资料；其中“当前推荐/当前日常档”等是当时（2026-12-28）的状态。维护者当前运行的是第四套Strata中文思考快档，现状入口见 [docs/strata/README.md](strata/README.md)，数字/撤回见 [证据审计](strata/EVIDENCE-AUDIT.md)。

本文从空安装目录开始。默认根为 `C:\dsh_model_home`，可改成别的路径并同时给 bootstrap/start/verify 传同一 `-Root`/`-HomeDir`。脚本按 ASCII/UTF-8 设置，Windows PowerShell 5.1。

## 0. 前提

- Windows x64；NVIDIA GPU驱动支持CUDA13.5（本机试验621.47）。
- 与参考硬件接近的GPU显存与主机内存：本机RTX4070 12GB、128GiB RAM。64GiB主机内存是合理起步；小于32GiB不建议，需自行减配置并验证。
- 系统有`curl.exe`（Win10 1803+通常有）与`Expand-Archive`。
- 仅本地/可信LAN；不要把8080映射公网。首次需要网络下载模型与运行时（或手工预置并校验）。

本仓库不分发模型、二进制、API key。

## 1. 下载并校验固定资产

在仓库根目录（含`manifest.json`、`scripts\`）执行：

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File scripts\bootstrap.ps1 -Root C:\dsh_model_home -Download
```

它做：
1. 从manifest读取精确版本，不使用“最新版”。
2. 以`curl.exe -L --fail --retry 3 --continue-at -`下载两个官方llama.cpp b13712 Windows CUDA13.5 ZIP到`<Root>`，校验SHA-256后解压到`<Root>\llama-b13712-cuda13.5`。
3. 从Hugging Face固定revision下载两个UD-Q4_K_XL分片到`<Root>`（不提交Git），校验字节数和SHA-256。
4. 若`<Root>\ops\qwen4-api-key.txt`不存在，生成48随机字节的URL-safe key并写入；**不打印key**。

已手工下载的文件可放在`<Root>`并对同名资产重新运行`-Download`；脚本会复用匹配文件，不匹配会报错。

只校验已有文件（对36GB权重重算哈希，可能几分钟）：

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File scripts\verify-artifacts.ps1
```

`bootstrap.ps1 -VerifyOnly` 是同一个校验，不生成key、不下载。

### 资产清单（摘要）

- 运行时ZIP与CUDA ZIP的URL、字节数和digest均在`manifest.json`的`runtime.assets`，来源`https://github.com/ggml-org/llama.cpp/releases/tag/b13712`。
- 模型repo：`mrfakename/Qwen4-35B-A3B-abliterated-GGUF`，revision `7a50b8a1760eae9aa93269d309c1f199e142656a`，路径在`UD-Q4_K_XL/`下。分片本地名去掉了上游子目录，保持llama.cpp按第一分片定位同名分片的要求。
- 两个模型哈希：`957d1879…495dd`（24,719,106,144字节）与`419b9385…4b4`（11,520,258,240字节）；完整值见manifest。
- 模板哈希：`68ef4b4d…b698f`，12,426字节。

## 2. 启动

日常最快、且用户当前使用的档：

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File scripts\start-profile.ps1 -Profile fast-128k -HomeDir C:\dsh_model_home
```

需要超过131072 token上下文时先停止，再启动长档：

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File scripts\stop.ps1
powershell.exe -NoProfile -ExecutionPolicy Bypass -File scripts\start-profile.ps1 -Profile long-256k
```

也可用根目录`Start-128K-Fast.cmd`、`Start-256K-Long.cmd`、`Stop-Qwen4.cmd`。

启动脚本（由已实测的桌面启动器整理成仓库版）将：
- 检查模型第一分片、运行时、key文件和端口；
- 组装固定思考与速度参数，启动隐藏的`llama-server.exe`；
- 等`/health`通过后写`<Root>\logs\qwen4-current.json`（含PID、参数、日志路径；**不含key值**）；
- 日志写到`<Root>\logs\qwen4-<时间>.stderr.log`。

**启动参数不是从旧报告解析，profile JSON→start-profile映射→start.ps1组装。** 打包时已在现有安装根上实际启动验证：`fast-128k`与`long-256k`各通过13项`verify.ps1`检查（含`/props.n_ctx`、中文reasoning冒烟）；从停止后立即切换档位也验证成功。未声称“空机器从头下载并启动”的全链路已经端到端跑过；下载脚本做了语法/清单核验，资产哈希在本机核对。

## 3. 验收

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File scripts\verify.ps1 -HomeDir C:\dsh_model_home
```

检查：进程存在、参数是当前档的ContextSize、Batch/Ubatch2048、CPUshare0、xhigh/8192、MTP关、CacheRam8192、API key可访问`/health`、模型alias存在、`/props`的`n_ctx`与当前档一致；发一条“3+5等于几”冒烟，要求返回中文reasoning且答案含8。

注意：冒烟通过不等于证明所有回答无幻觉；它是部署健康检查。

成功启动后可观察：
- 日志中`common_moe_cache_fit`应有`--ubatch-size 2048, kept as given`，以及自动选择的GPU缓存：128K档本机**5123MiB**，256K档**3039MiB**（`--moe-cache-fit`会随驱动/GPU空闲显存微调，非固定承诺）。
- `logs/qwen4-current.json`的`ContextSize`最终应为131072或262144；`CacheRamMiB`=8192；`MtpEnabled`=false。
- 启动日志应出现`--cache-ram`/`cache-idle-slots`不再报requires cache-ram（CacheRam>0）。

## 4. 调档、停止与回退

不能带新参数重启正在运行的实例；脚本检测到同executable在跑会拒绝重启。

```powershell
scripts\stop.ps1
scripts\start-profile.ps1 -Profile long-256k
```

两个profile只差ContextSize；其余都相同（xhigh/8192/模板/q8 KV/Batch2048/CacheRam8192等）。旧单位2.1/2.2/2.3的实测脚本和过程见`docs/lab-notes`，不建议把旧中间参数直接套在新环境。当前回退只需在两profile间切换；若需要完全关服务用stop。

## 5. 可选客户端（不是服务运行必需）

- 网页：`http://127.0.0.1:8080/`或`http://<LAN-IP>:8080/`，浏览器输入API key。
- OpenAI兼容：base `http://<HOST>:8080/v1`，model `qwen4-35b-a3b-uncensored`，Bearer key从`<Root>\ops\qwen4-api-key.txt`取。**不要打印到控制台或提交。**
- DSH：`clients/dsh/cordis.patch.example.yml`是参考补丁，没有密钥；设`QWEN4_LOCAL_API_KEY`并用你的实际DSH配置流程安装。当前profile是128K时把`contextWindow`设为131072并调整compaction；用256K时设262144。该客户端文件未在本包中重新端到端验证，不能保证各DSH版本一致。

## 6. 复跑性能实验（可选）

服务运行后：

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File scripts\bench-decode.ps1 -Label myrun -DecodeRuns 2
powershell.exe -NoProfile -ExecutionPolicy Bypass -File scripts\bench-prefix-cache.ps1 -Label cachetest -RecordCount 300
```

脚本默认连`127.0.0.1:8080`并在`<HomeDir>\logs`写JSON；用同一提示、temperature=0 seed42 max_tokens=700测解码，用300/2900条记录测长前缀。数字受GPU温度、Windows后台、驱动影响。复现验收应看相对趋势，不要求复刻每一个小数。详见`docs/EXPERIMENTS.md`。

## 7. 常见失败

- `Checksum/size mismatch`：文件截断/版本变了/镜像不对。重新下载并校验，不要绕过。
- 端口占用：先`stop.ps1`，或改profile/`start.ps1 -Port`；不要把两个模型同时指同一端口。
- 显存不足/启动退出：确认没有其他GPU任务；`--moe-cache-fit`按理自动让出，但此包记录的是12GB RTX4070。小显存需减ContextSize/换profile并重新验证。
- API返回401：确认Bearer key文件正确；key值不显示，属正常。
- 上下文超限：用`long-256k`，不是把128K服务硬塞到200K。客户端声明的`contextWindow`也要匹配。
- 服务未运行：`verify.ps1`退出1是正常信号；先看`logs\qwen4-current.json`和最新stderr。
