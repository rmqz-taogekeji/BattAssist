# BattAssist

<p align="center">
  <a href="README.md">简体中文</a> · <a href="README.en.md">English</a>
</p>

<p align="center">
  <img src="docs/icon.png" width="120" alt="BattAssist 图标">
</p>

<p align="center">
  <b>一款 Apple 风格的 iOS 电池健康与底层数据查看工具</b><br>
  纯只读 · 本地解析 · 不联网 · 不上传 · 开源（GPL-3.0）
</p>

<p align="center">
  <a href="https://github.com/rmqz-taogekeji/BattAssist">https://github.com/rmqz-taogekeji/BattAssist</a>
</p>

<p align="center">
  <img src="https://img.shields.io/badge/platform-iOS%2017.0%2B-blue" alt="iOS 17+">
  <img src="https://img.shields.io/badge/architecture-arm64-lightgrey" alt="arm64">
  <img src="https://img.shields.io/badge/license-GPL--3.0-green" alt="GPL-3.0">
</p>

## 简介

BattAssist 读取 iPhone 每天生成的 Analytics 分析日志，在手机上直接查看电池的底层遥测数据：实际保持率、系统显示健康度、循环次数、设计容量与当前满充容量、历史峰值 FCC、温度区间、电压电流极值、加权内阻、电芯原装判定等。

所有数据都在设备本地解析与保存，应用不发起任何网络请求，也不会上传任何信息。

## 界面预览

<p align="center">
  <img src="docs/ui-preview.png" width="100%" alt="BattAssist 界面预览：概览、电池详情、历史记录、趋势图与关于">
</p>

## 功能

- **概览**：统一的双列指标卡片——电池健康（实际保持率）、系统显示健康度、设计容量、当前满充容量、循环次数、平均温度；下方列表展示电芯原装判定、峰值充电功率、加权内阻、电池生产周、累计工作时间。支持下拉刷新、诊断日志与「导入日志」兜底。
- **详情**：容量（设计 / 满充 / 原始最大 / 系统最大 / FCC 峰值与最低 / NCC / Qmax）、健康与验机（循环、保持率、序列号是否变更、意外关机计数、高电量停留天数）、温度统计、电压电流极值、Ra 内阻表柱状图、安全事件。页面最下方设有「原始数据」入口。
- **原始数据**：位于「详情」页底部，点进去即可查看日志里的全部 `last_value_*` 字段，支持搜索、文本选中、一键复制全部。
- **历史记录**：
  - 每次打开 App 自动记录一次电池快照；
  - **2 小时内重复打开且电池数据没有变化时不重复写入**（手机电量与充电状态不计入变化判断）；
  - 页面顶部提供「手动记录电池数据」按钮，可随时强制记录一条；
  - 记录达到 2 条时展示「系统健康百分比趋势」与「满充容量变化」两张折线趋势图；
  - 点击记录可查看完整详情（健康与容量、温度、电压电流、内阻、生产周、电芯原装、累计工作时间、安全事件等）；
  - 支持左滑删除单条、右上角菜单清空全部。
- **关于**：开发者信息、版本号、支持系统范围、开源地址、数据来源、沙盒 Token 导入、开源许可与使用提示。
- **语言**：简体中文 / English，跟随系统语言自动切换。
- **界面**：系统分组列表、圆角卡片、SF Symbols、动态字体、深色模式与下拉刷新；在 iOS 26 及以上系统启用系统原生 Liquid Glass 外观（`UIDesignRequiresCompatibility = false`，并以 iOS 26 SDK 版本标记链接，使系统原生 TabBar、导航栏与工具栏自动呈现液态玻璃效果）。

## 安装

1. 从 Releases 下载 `BattAssist_*.ipa`（或按下方「构建」自行打包）。
2. 使用 Sideloadly / ESign / TrollStore 等工具**重新签名**后安装（内置签名仅为 ad-hoc）。
3. 要求 iOS 17.0 及以上、arm64 设备。Bundle ID：`com.rmqz.BattAssist`。

## 首次使用

1. 打开「设置 → 隐私与安全性 → 分析与改进 → 共享 iPhone 分析」，并保持系统已生成至少一天日志（刚开启时可能暂无数据）。
2. 首次打开应用会自动读取；失败时展开页面底部的「诊断日志」查看具体卡在哪一步。
3. 若当前签名没有 Siri 权限：在 [hotd0g 激活助手](https://github.com/lostfnm/hotd0g) 中激活并复制沙盒 Token → 回到 BattAssist「关于 → 沙盒 Token → 从剪贴板粘贴 Token」，应用会自动重新读取。
4. 下拉刷新或点右上角刷新按钮可重新解析；「概览」底部可导入 `.ips` 日志文件作为兜底。

## 读取原理

1. `Hotd0gShim` 通过 `com.apple.siri.VoiceShortcuts.xpc` 取得 `/private/var/mobile/Library` 的只读沙盒扩展（LocalStorage `fid=inode` / bookmark 路径）。
2. 扫描 `/private/var/mobile/Library/Logs/CrashReporter` 与 `Retired` 下的 `Analytics-20*.ips` / `.synced`（最近 45 天）。
3. 按字节定位含 `last_value_CycleCount` / `last_value_NominalChargeCapacity` 的行，整行解析 JSON 并提取 `last_value_*`。
4. 归一化温度、计算实际保持率，生成 `BatteryReport` 供界面使用。

## iOS 17+ 读取失败排查

应用本身没有 iOS 系统版本判断，`MinimumOSVersion 17.0` 只是安装门槛。读取失败几乎都出在 **hotd0g 的签名/授权环节**。打开「概览 → 诊断日志」对照最后几行：

| 诊断日志 | 含义 | 处理 |
|---|---|---|
| `signing: siri=absent ...` | 当前安装包的 `com.apple.developer.siri` 权限没有生效（免费 Apple ID、TrollStore 对无权限包的默认签名都会这样） | 换带 Siri 权限的证书签名；或走下面的 Token 方案 |
| `signing: ... bundleMatch=NO` | `application-identifier` 与 Bundle ID 不一致（共享证书 / 描述文件绑定的是别的 App ID） | 用与 `com.rmqz.BattAssist` 匹配且含 Siri 权限的描述文件重签，或走 Token 方案 |
| `grant failed: could not build the carrier bookmark` | 没拿到 Siri 权限，XPC 书签解析失败（BattLab issue #1 同款报错） | 同上 |
| `grant failed: ... 4097` / `interrupted` | XPC 连接被系统掐断 | 确认签名权限后重启 App 重试 |
| `未找到 Analytics 电池分析日志` | 权限正常，但没有日志 | 开启「共享 iPhone 分析」等 1 天；或点「导入日志」手动选择 `.ips` |

### Token 方案（没有 Siri 权限证书时）

hotd0g 的沙盒扩展令牌可以跨 App 复用：

1. 安装 [hotd0g](https://github.com/lostfnm/hotd0g) 激活助手（需要带 `com.apple.developer.siri` 权限的证书签名，Bundle ID 与描述文件一致）。
2. 在助手里点「激活并复制 Token」。
3. 回到 BattAssist →「关于 → 沙盒 Token → 从剪贴板粘贴 Token」，提示「Token 已导入并激活」后会自动重读。
4. Token 与设备、启动周期绑定，重启手机后需要重新激活并粘贴。

### 签名打包注意

- `entitlements.plist` 内置 `com.apple.developer.siri = true`，`application-identifier = TROLLTROLL.com.rmqz.BattAssist`（TrollStore 约定，便于 TrollStore 保留权限后直接授权）。
- 用 Sideloadly / ESign 重签时，描述文件本身必须包含 `com.apple.developer.siri` 且 App ID 匹配 `com.rmqz.BattAssist`（或该前缀的通配符），否则该权限会被剥离。
- 证书没有 Siri 权限时直接授权必然失败，这不是应用 Bug；请使用 Token 方案。

## 构建

### macOS + Xcode

```sh
brew install xcodegen
bash scripts/build_ipa.sh
```

脚本会生成未签名 IPA；自签工具重新签名后安装即可。仓库同时提供 GitHub Actions 工作流（`.github/workflows/ci.yml`），推送标签 `v*` 可自动构建并发布 Release。

### Linux 交叉编译

当前发布的 IPA 使用 Linux 端开源工具链产出，未依赖 Xcode：

- Swift 6.0.3 Linux 工具链（`-target arm64-apple-ios17.0`，Whole Module Optimization）
- iPhoneOS SDK（提供 Swift / Clang 头文件与链接 stub）
- `clang` 编译 Objective-C ARC 的 `Hotd0gShim.m`
- `ld64.lld` 链接 arm64 Mach-O，`-platform_version ios 17.0 26.0`
- `ldid` 以 `entitlements.plist` 做 ad-hoc 签名

> 说明：链接标记中的 `26.0` 只是写入 `LC_BUILD_VERSION` 的 SDK 版本，用于让 iOS 26 及以上系统对原生组件启用 Liquid Glass；实际最低系统仍为 iOS 17.0。

## 目录结构

```
BattAssist/
├── project.yml                     # XcodeGen 工程配置（iOS 17.0+，arm64）
├── Sources/
│   ├── App/
│   │   ├── BattAssistApp.swift
│   │   ├── BatteryViewModel.swift
│   │   ├── ContentView.swift       # 4 个 Tab：概览 / 详情 / 历史记录 / 关于
│   │   ├── OverviewView.swift
│   │   ├── DetailsView.swift       # 详情页底部进入原始数据
│   │   ├── HistoryView.swift       # 历史记录与记录详情
│   │   ├── RawDataView.swift
│   │   ├── AboutView.swift
│   │   ├── UIComponents.swift      # 卡片、指标磁贴、行、刷新按钮
│   │   └── Localization.swift
│   ├── Core/
│   │   ├── PowerlogReader.swift    # 日志解析（源自 BattLab）
│   │   └── BatteryHistoryStore.swift # 历史记录本地存储与去重
│   ├── Access/
│   │   ├── Hotd0gShim.{h,m}        # 沙盒扩展（hotd0g）
│   │   └── BattAssist-Bridging-Header.h
│   ├── Resources/
│   │   ├── AppIconInApp.png        # 应用内展示的图标
│   │   ├── en.lproj/               # 英文界面文案
│   │   └── zh-Hans.lproj/          # 简体中文界面文案
│   └── Assets.xcassets/            # App 图标与强调色
├── scripts/build_ipa.sh
├── docs/                           # 图标
└── .github/workflows/ci.yml
```

## 已知限制

- **日志是快照，不是实时值**：温度、电压、电流、功率均为日志最近一次记录；循环次数、容量等统计字段也可能滞后数小时到一天。
- **没有序列号、厂商、充电头协议/充电头信息**：这些字段日志里不存在，本应用不显示。
- **不能上架 App Store**：依赖 Siri 私有 XPC 与沙盒扩展，只适合自签 / 侧载；hotd0g 官方支持 iOS 15.0–27.3 RC，后续系统版本可能失效。
- **首次必须开共享分析**：未开启或刚开启时无日志可读。
- **屏幕亮屏时间、手机实时电量等不属于电池健康数据**，不计入历史记录变化判断。

## 开发者

- 开发者：**人民群众**
- GitHub 仓库：[rmqz-taogekeji/BattAssist](https://github.com/rmqz-taogekeji/BattAssist)

## 开源许可与致谢

- [BattLab](https://github.com/huami1314/BattLab) — 日志读取与字段解析思路（GPL-3.0）
- [hotd0g](https://github.com/lostfnm/hotd0g) — Simon Münch，沙盒扩展方案（GPL-3.0）
- 本工程以 **GPL-3.0** 许可发布，完整许可证见 `LICENSE`。修改、分发请遵循 GPL-3.0，并保留原作者署名与许可证。
