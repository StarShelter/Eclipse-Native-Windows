# Eclipse Native
> **Windows 侧载实验版：**本 Fork 新增 iPhone 宿主和 GitHub Actions 生成的**未签名** IPA，用于尝试通过第三方 WatchBridge 安装。**尚未通过 Apple Watch 真机验证。**请阅读 [Windows 安装指南](docs/windows-sideload.zh-CN.md)。下方为原版 Mac/Xcode 安装方法。


[English](README.md) · **简体中文** · [智能体安装 Skill](.agents/skills/install-eclipse-native/SKILL.md) · [MIT 许可证](LICENSE)

转动数码表冠，视角从行星边缘逐渐拉远，穿过三层机械星环，最后展开成旋涡星系。Eclipse Native 是用 SwiftUI 开发的独立 Apple Watch 时钟应用，支持心率显示、静心计时和模块表盘组件。

![掩星、星仪和星系三种交互视图，图中为演示数据](docs/media/dials.png)

**建议先体验 App。** 三种视图和手势都在 App 里。系统表盘可以添加快捷入口，兼容的 46 mm 手表还可以尝试双组件全屏布局。返回时钟的时机由 watchOS 管理，App 无法永久替代系统时钟。

## 安装

需要一台 Mac、完整版 Xcode 和 watchOS 平台支持。工程最低部署版本为 **watchOS 11**，开发及模拟器验证使用 Xcode 27.3。安装到真机前，先在 Xcode 登录自己的 Apple 账户，将手表与 Mac 开发配对，在手表上开启开发者模式并保持解锁。按设备提示完成信任或配对确认。无需安装配套的 iPhone App。

### 最快的方式，交给本地编程智能体

在 Mac 上把下面这段话发给编程智能体。仓库已包含[安装 Skill](.agents/skills/install-eclipse-native/SKILL.md)，无需单独下载。

> 如果本地没有工程，请克隆 https://github.com/yranium2023/Eclipse-Native 。阅读 .agents/skills/install-eclipse-native/SKILL.md，使用 $install-eclipse-native 检查环境，将 Eclipse Native 安装到我已配对的 Apple Watch 并验证能否启动。有多个设备或签名团队时，让我选择。

智能体可以完成编译、签名和部署。Apple 账户登录、设备信任和健康授权由你在设备上确认。系统表盘需要你手动选择。

### 命令行安装

```sh
git clone https://github.com/yranium2023/Eclipse-Native.git
cd Eclipse-Native
./Install.command --check
./Install.command
```

预检只检查 SDK、目标设备和签名团队。[安装脚本](scripts/install.py)使用 Xcode 自动签名，可能会向 Apple 注册 App 标识和设备。脚本从有效的 Apple Development 签名证书识别团队，并据此生成固定的 Bundle ID。它不会修改工程签名配置或系统网络设置。

- **只有 Mac，想先预览** — 运行 `./Install.command --simulator`。如果没有模拟器，先在 Xcode 里创建一台 46 mm 的 watchOS 模拟器。无需签名团队。
- **找到多个候选项** — 运行 `./Install.command --device "手表名称" --team TEAM_ID`，填入完整设备名或 UDID 和十位团队 ID。指定模拟器可用 `--simulator --device "模拟器名称"`。
- **更新已有安装** — 运行 `git pull --ff-only`，使用相同团队和 Bundle ID 再次安装。如果最初使用 Xcode 安装，请在命令后加 `--bundle-id 之前使用的标识符`，避免装成另一个 App。
- **找不到签名证书** — 在 Xcode 的 Settings → Accounts 中选择团队，通过 Manage Certificates 创建 Apple Development 证书。构建失败时，查看 `.build/Watch/build.log` 中的第一条错误。

### 用 Xcode 安装

打开 [EclipseNative.xcodeproj](EclipseNative.xcodeproj)，选择 **EclipseNative** 目标和 **Signing & Capabilities**。选自己的团队，填写唯一的 Bundle Identifier，保持自动签名开启。选择手表作为运行目标，按 **⌘R**。使用模拟器时可直接选择模拟器运行。开发描述文件到期后，需要重新签名安装。

## 读表与操作

| 视图 | 读法 |
| --- | --- |
| 掩星 Eclipse | 左侧弧线滚动显示秒数。星标位置或月相亮面表示手表电量。 |
| 星仪 Orbit | 三条轨道由内向外依次表示时、分、秒。 |
| 星系 Galaxy | 内侧标记显示本月进度，外侧标记显示当天进度。 |

| App 内的操作 | 效果 |
| --- | --- |
| 转动数码表冠或上下轻扫 | 在三个视图之间变焦 |
| 轻点屏幕 | 在星标和月相两种电量样式之间切换 |
| 左右轻扫 | 在时间右侧和上方之间切换日期位置 |
| 拇指与食指隔空互点两下，需设备支持 | 掩星 → 星仪 → 星系 → 星仪 → 掩星 |
| 长按 | 打开设置，调整星轨样式、扩散光圈、静心计时和模块表盘 |

星标越高或月相亮面越大，剩余电量越多。月相分为 20% 及以下、21% 至 59%、60% 及以上三档。手表返回的电量可能经过取整，系统表盘使用的快照也可能滞后。设置页跟随系统显示英文、简体中文或繁体中文，表盘日期保留英文。

## 添加到模块表盘

<p align="center">
  <img src="docs/media/slot.png" width="190" alt="组件选择页里的打开 Eclipse 和时间左侧">
  <img src="docs/media/modular.gif" width="190" alt="实验性模块表盘的星轨动画预览">
</p>

长按系统表盘，选择 **编辑 → 复杂功能**，点选需要的位置，在 **Eclipse Native** 下选择对应组件。完成后按数码表冠保存。

| 使用方式 | 中间 | 左下角 | 右下角 | 其他位置 |
| --- | --- | --- | --- | --- |
| 保留心率图和闹钟 | 保持原样 | 打开 Eclipse | 保持原样 | 保持原样 |
| 全屏布局，时间组件放左下角 | 星空 · 中间 | 时间 · 左侧 | 关闭 | 全部关闭，包含日期 |
| 全屏布局，时间组件放右下角 | 星空 · 中间 | 关闭 | 时间 · 右侧 | 全部关闭，包含日期 |

全屏布局建议新建一张普通的 **模块（Modular）** 表盘，颜色选 **多色（Multicolor）**，关闭背景。时间组件只能选一个，左右位置要对应。如果出现时间重叠，先移除时间组件，再按表格检查位置。轻点星空或时间即可进入 App。需要刷新时，在 App 内长按，选择 **模块表盘 → 刷新表盘**。

**全屏布局仍在实验阶段。** 它利用了 ClockKit 未公开的图像尺寸行为，按 **416 × 496 像素** 设计。其他尺寸或系统版本可能只显示普通组件。系统表盘上的弧线表示分钟。锁屏、常亮或省电时，动画和刷新可能暂停。时间异常时请切回标准系统时钟。此工程供个人开发测试使用。

## 心率与静心计时

<img src="docs/media/meditation-zh.png" width="185" alt="静心时长和默认关闭的延长运行开关">

- **心率** — 长按后找到 **心率 → 连接健康**，按需授权读取。App 显示最近两小时内最新的可读心率，设置页可查看实际测量时间。收到新的 HealthKit 样本后更新。它不启动训练、不写入健康记录，也无法强制传感器连续采样。
- **静心计时** — 长按进入 **静心计时**，选择 5、10、20、30 或 60 分钟，再打开 **延长运行**。轻点 **返回表盘**，可跟随底部两个光点呼吸。再次关闭开关可提前结束。使用计时无需授权健康数据。
- **返回时钟** — 延长运行默认关闭，到时不会自动续期。离开 App 可能会提前结束静心会话。平时的返回时间在手表 **设置 → 通用 → 返回时钟 → Eclipse Native** 里调整。

## 开发检查

```sh
./Checks/Run.command
/usr/bin/python3 -m unittest discover -s Checks -p 'test_*.py'
```

检查覆盖时间计算、交互、电量、计时和心率监听。选择 watchOS 模拟器后按 **⌘U** 运行界面测试。图中数据均为演示数据。仓库不包含配乐、个人签名证书或描述文件。

**© 2026 · Designed and developed by yranium** · [MIT 许可证](LICENSE)

实验性布局参考了 [P3R-LiveClock](https://github.com/Hastur-02/P3R-LiveClock) 的原理说明，保留了[原许可声明](ThirdPartyLicense.txt)。Eclipse 使用独立绘制的美术素材。
