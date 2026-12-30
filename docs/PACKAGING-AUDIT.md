# 打包审计记录（2026-12-28）

> **状态说明（2026-12-30）**：本文件仍是**旧llama.cpp三套基线阶段**的历史资料；其中“当前推荐/当前日常档”等是当时（2026-12-28）的状态。维护者当前运行的是第四套Strata中文思考快档，现状入口见 [docs/strata/README.md](strata/README.md)，数字/撤回见 [证据审计](strata/EVIDENCE-AUDIT.md)。

本文件记录“打包本身”做过的检查，不替代性能实验。

## 内容与来源

- `manifest.json`：模型哈希由本机两分片重新计算，与早先核验记录一致；运行时/ CUDA ZIP哈希本机重算并与llama.cpp GitHub release b13712 API digest对齐。
- 模型上游：HF API确认repo、revision `7a50b8a…`、两个UD-Q4_K_XL文件路径；该模型repo标签license:apache-2.0（仍需核对模型卡/基础模型条款）。
- `template/`：从当前服务使用的文件复制，大小12426字节，SHA-256 `68ef4b4d…698f`与manifest一致。
- `profiles/`：两个profile都能由`start-profile.ps1 -PrintOnly`解析成36个参数；关键值ContextSize131072/262144、xhigh、budget8192、CacheRam8192、Batch/Ubatch2048、MTPfalse与manifest一致。
- `evidence/raw`：77个精选JSON全部可被`ConvertFrom-Json`解析。历史完整stderr、个人项目内容、模型、运行时、API key不在此包。

## 后端/脚本验证

- 所有入库`.ps1`用Windows PowerShell语法解析器：0个语法错误。
- `scripts/bootstrap.ps1 -VerifyOnly`在本机对两个运行时ZIP、两个模型分片、模板重算大小/SHA-256：全部OK，退出0。
- 用仓库脚本实际启动`fast-128k`：PID13460、ContextSize131072、日志fit GPU专家缓存5123MiB；`scripts/verify.ps1` **13/13 PASS**（含`/health=ok`、模型alias、`/props.n_ctx=131072`、中文reasoning、答案含8）。验收后stop。
- 第一次从stop立即启动`long-256k`时暴露竞态：旧PID尚在退出，启动器误报已运行并退出0，随后服务消失、verify失败。已在仓库启动器和生产桌面启动器都改成：停止后等待PID与监听端口都释放；启动检测与端口占用保护保留。
- 修复后重新验证`long-256k`：PID9264，fit GPU缓存3039MiB、`/props.n_ctx=262144`，`verify.ps1` **13/13 PASS**。
- 立即stop后启动`fast-128k`：PID15796，`13/13 PASS`。随后stop：返回“进程和端口均已释放”，检查llama-server进程0个、8080监听0个。测试结束恢复为接手打包时的“服务已停止”状态。
- 生产桌面`Qwen4-Start.ps1`在修复前的副本保存到`C:\dsh_model_home\ops\configs\unit2-3\Qwen4-Start.prestoprawfix.ps1`；修复只涉及等待退出/端口，不改任何运行参数。

## 安全扫描

- 用真实API key值（不打印）扫描发布目录：命中0。
- 正则扫描`Bearer <长token>`、`sk-*`、`hf_*`、`ghp_*`：发布文本命中0。
- 确认发布目录没有`.gguf`、`.zip`、`.exe`、`.dll`；只有脚本、Markdown/JSON/YAML、模板、占位符。
- 真实key只在安装根`C:\dsh_model_home\ops`，不在release目录；`.gitignore`排除了`ops/`、`logs/`、模型/ZIP/EXE/DLL。

## 未完成/不能声称

- 未在全新电脑上实际执行`bootstrap.ps1 -Download`（36GB下载耗时、环境不同）；本机校验路径和本机启动路径已测试。下载脚本依赖`curl.exe`与网络，可手工按manifest下载代替。
- 未将示例DSH YAML加载到新的DSH版本验证；它不含密钥，只是示例。
- 未更改或上传任何GitHub仓库；打包交付是本地目录与ZIP。
- 未做代码签名、服务安装、开机自启或公网暴露。
