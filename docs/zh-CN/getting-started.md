# 如何构建适配器

[English](../getting-started.md) · [中文](../zh-CN/getting-started.md) · [Français](../fr-FR/getting-started.md) · [Español](../es-ES/getting-started.md) · [Русский](../ru-RU/getting-started.md) · [العربية](../ar-SA/getting-started.md)

适配器把存储来源接入 MirrorPulse。先从模板打包并验证示例，再逐步替换示例的内存存储。每个包声明一个根目录，可创建多个独立部署。

## 准备工作

安装 PowerShell 7 和模板 `global.json` 指定的 .NET SDK。使用 Windows 11 x64 或 ARM64 运行相应的 Worker。macOS 和 Linux 可交叉构建 Windows 包。准备独立的 MirrorPulse 测试环境和你能控制的存储来源。

## 构建样例包

通过 [Adapter 模板](https://github.com/mirrorpulse/adapter-template) 创建仓库，并克隆到本机。在 Windows 运行 `Build-Adapter.cmd`，在 macOS 或 Linux 运行 `./build-adapter.sh`。也可以在仓库根目录执行下列命令。

```powershell
pwsh ./Build-Adapter.ps1 -Version 1.0.0-preview.1
```

脚本会把适用于 x64 和 ARM64 的 `.mpadapter` 输出到 `artifacts/release`，并使用一次性开发密钥签名。将包和伴随签名文件放在一起，使用已配置为信任该测试发布者的测试环境。

## 读写测试文件

克隆到空的短路径。若发布时报 runtimeconfig.json 的 MSB3030，请用指定 SDK 在短路径副本重试。在 Windows 安装 PowerShell 7 和 GitHub CLI，用 gh auth login 登录以获取公开测试工具。首次构建后，在只生成过一个包的模板根目录执行以下命令。

```powershell
$packages = @(Get-ChildItem artifacts/release -Recurse -Filter '*.mpadapter')
if ($packages.Count -ne 1) { throw 'Use a clean checkout with one package' }
$package = $packages[0].FullName
$key = [Security.Cryptography.RSA]::Create()
try {
    $key.ImportFromPem([IO.File]::ReadAllText("$package.public.pem"))
    [Convert]::ToHexString([Security.Cryptography.SHA256]::HashData($key.ExportSubjectPublicKeyInfo()))
} finally { $key.Dispose() }
Get-FileHash -LiteralPath $package -Algorithm SHA256 | Select-Object -ExpandProperty Hash
pwsh ./eng/verify-template-worker.ps1 -PackagePath $package
```

通过独立可信渠道比对第一个摘要与构建输出的 DER SubjectPublicKeyInfo 指纹。第二个摘要对应整个包。任何不一致都要停止。临时密钥每次构建都会变化，本次测试签名者应为 MirrorPulse Dry Run。拿同一份签名字节在两个架构分别运行 Worker 测试。

在一次性部署中打开 readme.txt，读取前六个字节（Memory），编辑副本，保存，再次打开并比对字节。尝试重命名并删除该副本。用第二个部署检查隔离。示例进程退出后改动会消失，请另存实际数据。

从 Program.cs 跟踪请求到 MemoryWorker.cs。在 ListAsync 和 ReadAsync 设置断点，再看 BeginUploadAsync 和 ReceiveChunkAsync。文件上限 2 MiB，来源上限 8 MiB。MutateAsync 负责移动和删除。测试过期版本及中途取消。持久后端要把操作 ID、请求指纹、最终版本和改动一起提交。重试读取回执，参数变化则拒绝，证据不足报告结果未知。

[MemoryWorker.cs](https://github.com/mirrorpulse/adapter-sdk/blob/develop/samples/MirrorPulse.Adapter.SampleWorker/MemoryWorker.cs) · [Local](https://github.com/mirrorpulse/adapter-local) · [Worker v2](https://github.com/mirrorpulse/adapter-sdk/blob/develop/spec/worker-v2.md)

## 填写包身份与连接字段

- `eng/release-manifest.json`. 设置全局唯一的适配器 ID、发布者、根目录键和协议范围。发布后保持适配器 ID 和根目录键稳定。
- `template/package/forms/config.xml`. 声明每次部署所用的连接字段，标明必填和选填。
- `template/package/locales/`. 翻译标题、说明、字段、选项和图片替代文本。不同语言文件应保留相同的键。
- `template/package/assets/logo.png`. 添加本地标志。如果更改文件位置，同时更新清单。
- `samples/MirrorPulse.Adapter.SampleWorker/`. 替换内存存储实现，保留 SDK 管理的进程和消息传输。

表单、语言和授权示例见[包配置](../package-configuration.md)。MirrorPulse Host 负责显示表单和保存授权结果。Worker 只接收运行所需的配置和不透明凭据引用。

## 验证读写及恢复

先实现列目录、读取文件状态和有界范围读取。始终使用请求指定的根目录键，将游标限定于原目录，并确保条件写遇到版本不匹配时返回冲突。支持写入后，用相同操作 ID 验证重试和 Worker 重启。参阅[实现 Worker](../implementing-a-worker.md)。

## 安装并运行一个部署

1. 打开设置 → 安装 Adapter，选择包和配套 .public.pem 文件。核对标识、发布者、签名者、用途和指纹，显式授信后再单独确认安装。拒绝无签名包。只有已信任签名者才可使用下方 CLI 命令。

   ```powershell
   mp adapter install --package 'C:\path\to\your-adapter.mpadapter'
   ```

2. 为该包创建部署，填写必填字段并保存。若部署已禁用，先启用。
3. 确认 Worker 已连接且文件夹只显示你配置的来源。打开一个小文件，比对内容。
4. 如果支持写入，用测试文件进行一次编辑，并确认原来源中收到修改。停止并重新打开 Host，核对部署配置及根目录范围。

发布前，按[测试与发布适配器](../test-and-publish.md)中的步骤验证实际发布的签名包和两种 Windows 架构。API 和机器字段使用英文。

## 检查 Worker 会话

Worker 启动后，用 `AdapterWorkerProcessArguments` 读取本次部署参数，通过 `AdapterNamedPipeClient` 建立连接，并让 `AdapterControlChannel` 限定在本次实例和会话。发送 Hello 并保存请求 ID。收到对应的 Ready 后，先调用 `AdapterHandshake.ValidateReady`，再选择协议。仅使用双方确认的能力。读取授权的根目录及字段，连接成功后发送 Connected。禁用的根目录不要连接存储。

保持一个帧读取器，并串行写入完整帧。上传期间仍须处理对应的取消请求。退出时关闭流并释放临时传输资源。避免在响应和日志中带入凭据或原始后端错误。

## 验证并发布

在模板仓库运行下面的验证命令。用临时来源创建两个部署，确认配置和状态相互独立。验证多页目录和字节范围，确认过期版本、错误根目录和无效游标都被拒绝。支持写入时，在上传中断和响应丢失后分别检查原操作 ID、取消清理和已确认的结果。无法证明结果时，保留明确的未知状态。

```powershell
pwsh ./eng/verify.ps1
```

正式包声明一个根目录，同时包含 `win-x64` 和 `win-arm64` Worker、本地素材和必要声明。使用预定的正式发布者及信任策略，对同一份签名包逐一验证两种架构。记录源码提交、包的 SHA-256 和实测结果。发布后保持根目录键、字段键、已发布的选项 ID 和旧包字节稳定。有变化时发布新版本。

发布使用稳定签名身份，PFX 输入仅存于受保护的 CI。发布包、签名、公钥与校验值，另行公布指纹。并排安装更高版本，先切换一个部署，核对读写后再迁移其余部署。失败则暂停并回到上一个兼容且受信的版本。请勿覆盖已发布的字节。

`MIRRORPULSE_ADAPTER_SIGNING_PFX_BASE64` · `MIRRORPULSE_ADAPTER_SIGNING_PFX_PASSWORD` · `pwsh ./Build-Adapter.ps1 -Version 1.0.0 -ReleaseSignature`

## SDK · Windows

```powershell
git clone -b develop https://github.com/mirrorpulse/adapter-sdk.git C:\SDK
Set-Location C:\SDK
dotnet restore MirrorPulse.Adapter.sln --locked-mode
dotnet build MirrorPulse.Adapter.sln -c Release --no-restore
dotnet run --project tests/MirrorPulse.Adapter.ContractTests -c Release --no-build
```

`Actual memory Worker process conformance passed.`
