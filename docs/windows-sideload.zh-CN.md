# Windows + iPhone 安装实验：Eclipse Native

> **状态：实验性，尚未经过 Apple Watch Series 11 真机验证。**
> 本 Fork 保留原有手表端源码，新增一个只负责安装分发的 iOS 宿主。并不保证 Apple 免费开发者签名支持 HealthKit / 所有 ClockKit 复杂功能。

## 已做的改动

- 新增 `EclipseHost` iOS SwiftUI target，显示简短使用说明，不读取用户数据。
- 将原有 `EclipseNative` watchOS target 作为嵌入式 Watch App，路径为 `Payload/EclipseHost.app/Watch/EclipseNative.app`。
- watchOS 保持独立运行：`WKRunsIndependentlyOfCompanionApp = YES`。
- 改用 `dev.starshelter.eclipsenative`（iPhone）和 `dev.starshelter.eclipsenative.watchkitapp`（Watch），避免与原作者的开发安装 ID 冲突。
- GitHub Actions 的 `xcode-27` macOS runner 编译 **未签名** IPA；所有签名都在本机完成。

## 第 1 步：获得编译结果（不需要 Mac）

1. 打开 Fork 的 [Actions](https://github.com/StarShelter/Eclipse-Native-Windows/actions/workflows/build-companion.yml)。
2. 选择 **Build unsigned WatchBridge companion IPA**，查看最新成功的运行；如果主分支中存在此工作流，也可点击 **Run workflow**。
3. 在运行页面的 **Artifacts** 下载 `EclipseNative-companion-unsigned`。
4. 解压 GitHub Artifact ZIP，获得 `EclipseNative-companion-unsigned.ipa`。

**在 Actions 未显示成功之前，请不要将 IPA 当成已验证的安装包。** 若失败，先查看 `companion-build-log`，不要直接安装。

## 第 2 步：准备 Windows 与设备

1. Windows 10 22H2 / Windows 11。
2. iPhone 已与 **唯一一块** Apple Watch 配对；WatchBridge 当前不支持同时有多块已配对手表。
3. 准备可传输数据的 USB 线。安装 [Apple Devices](https://apps.microsoft.com/detail/9np83lwlpz9k)（或 iTunes），使 Apple Mobile Device Service 正常运行。
4. 从 [WatchBridge 官方 Releases](https://github.com/AdminZachary/WatchBridge/releases/latest) 下载 Windows 版本；它是**非官方第三方工具**，源代码需要自行评估信任边界。
5. 在 Windows 上启动 WatchBridge，按 UI 提示使用 USB 连接 iPhone、确认信任并准备 Apple Watch 开发者模式。手表上的启用、重启和信任确认需要手动操作。
6. 使用 WatchBridge **本地**登录用于开发签名的 Apple ID，选择第 1 步的 IPA，尝试重签、安装到 iPhone 及 Watch，并在 Watch 上启动。

### 安全与隐私

- **不要**将 Apple ID 密码、2FA 验证码、设备配对记录、开发证书私钥、Provisioning Profile、健康数据或未脱敏日志提交至 GitHub、Issue、Actions Secret 或聊天。
- 公开仓库里的 IPA 是**未签名**的，不是可以直接用 Safari 在 iPhone 上安装的文件。
- WatchBridge 不是 Apple 官方项目；其 Apple ID 登录、开发者注册与签名依赖第三方实现。请自行评估其源码与发布包完整性。
- 免费 Apple ID 开发签名可能需要约每 7 天续签；续签是否覆盖 Series 11 需真机测试。
- 实验性 ClockKit complication 和 HealthKit entitlement 可能因免费签名或系统权限失败。

## 已知问题

- [ ] Xcode 27 云端编译是否通过（以 Actions 实际运行结果为准）
- [ ] 生成的 IPA 能否被 WatchBridge 正确识别与重签
- [ ] 是否能安装到 Series 11 46mm GPS
- [ ] 首次启动、3 种钟表动画、表冠交互、心率与复杂功能是否正常
- [ ] Wi-Fi 自动续签是否正常

如果编译失败，保留最早的 **error:** 行；如果设备安装失败，先脱敏再报告错误类型。不需要提供 Apple ID、UDID 或健康数据。

## 本地 macOS 调试（可选）

```bash
xcodebuild -project EclipseNative.xcodeproj -scheme EclipseHost \
  -configuration Release -destination 'generic/platform=iOS' \
  -derivedDataPath .build/ci CODE_SIGNING_ALLOWED=NO build

python3 scripts/package_companion.py \
  --app .build/ci/Build/Products/Release-iphoneos/EclipseHost.app
```

原项目作者：[yranium2023/Eclipse-Native](https://github.com/yranium2023/Eclipse-Native)。本 Fork 基于 MIT 授权，保留原版权声明。WatchBridge 由独立社区维护。
