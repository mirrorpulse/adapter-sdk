# 如何构建适配器

适配器把存储来源接入 MirrorPulse。先从模板打包并验证示例，再逐步替换示例的内存存储。每个包声明一个根目录，可创建多个独立部署。

## 准备工作

安装 PowerShell 7 和模板 `global.json` 指定的 .NET SDK。使用 Windows 11 x64 或 ARM64 运行相应的 Worker。macOS 和 Linux 可交叉构建 Windows 包。准备独立的 MirrorPulse 测试环境和你能控制的存储来源。

## 构建样例包

通过 [Adapter 模板](https://github.com/mirrorpulse/adapter-template) 创建仓库，并克隆到本机。在 Windows 运行 `Build-Adapter.cmd`，在 macOS 或 Linux 运行 `./build-adapter.sh`。也可以在仓库根目录执行下列命令。

```powershell
pwsh ./Build-Adapter.ps1 -Version 1.0.0-preview.1
```

脚本会把适用于 x64 和 ARM64 的 `.mpadapter` 输出到 `artifacts/release`，并使用一次性开发密钥签名。将包和伴随签名文件放在一起，使用已配置为信任该测试发布者的测试环境。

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

1. 构建新包，在 MirrorPulse 的适配器管理中安装。使用已信任测试发布者的普通版也可执行下面的 CLI 命令。

   ```powershell
   mp adapter install --package 'C:\path\to\your-adapter.mpadapter'
   ```

2. 为该包创建部署，填写必填字段并保存。若部署已禁用，先启用。
3. 确认 Worker 已连接且文件夹只显示你配置的来源。打开一个小文件，比对内容。
4. 如果支持写入，用测试文件进行一次编辑，并确认原来源中收到修改。停止并重新打开 Host，核对部署配置及根目录范围。

发布前，按[测试与发布适配器](../test-and-publish.md)中的步骤验证实际发布的签名包和两种 Windows 架构。API 和机器字段使用英文。
