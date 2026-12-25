# BattAssist

<p align="center">
  <a href="README.md">简体中文</a> · <a href="README.en.md">English</a>
</p>

<p align="center">
  <img src="docs/icon.png" width="120" alt="BattAssist icon">
</p>

<p align="center">
  <b>An Apple-style iOS battery health &amp; low-level data viewer</b><br>
  Read-only · On-device parsing · No network · No upload · Open source (GPL-3.0)
</p>

<p align="center">
  <a href="https://github.com/rmqz-taogekeji/BattAssist">https://github.com/rmqz-taogekeji/BattAssist</a>
</p>

<p align="center">
  <img src="https://img.shields.io/badge/platform-iOS%2017.0%2B-blue" alt="iOS 17+">
  <img src="https://img.shields.io/badge/architecture-arm64-lightgrey" alt="arm64">
  <img src="https://img.shields.io/badge/license-GPL--3.0-green" alt="GPL-3.0">
</p>

## Introduction

BattAssist reads the Analytics logs that iPhone generates daily and shows low-level battery telemetry right on your phone: actual retention, system-reported health, cycle count, design capacity and current full-charge capacity, all-time peak FCC, temperature range, voltage/current extremes, weighted resistance, original-cell check, and more.

All data is parsed and stored locally on device. The app makes no network requests and uploads nothing.

## Preview

<p align="center">
  <img src="docs/ui-preview.png" width="100%" alt="BattAssist screenshots: Overview, Battery Details, History, trend charts and About">
</p>

## Features

- **Overview**: a unified two-column grid of metric cards — Battery Health (actual retention), System Health, Design Capacity, Full Charge Capacity, Cycle Count, Average Temperature; below it, original-cell check, peak charge power, weighted resistance, production week, and total operating time. Supports pull-to-refresh, diagnostics, and an "Import Log" fallback.
- **Details**: capacity (design / full charge / raw max / system max / FCC peak & min / NCC / Qmax), health & authenticity (cycles, retention, serial change, unexpected shutdowns, high-SOC days), temperature stats, voltage & current extremes, Ra resistance bar chart, safety events. A "Raw Data" entry sits at the bottom of the page.
- **Raw Data**: reachable from the bottom of Details; shows every `last_value_*` field in the log with search, text selection, and one-tap copy-all.
- **History**:
  - a battery snapshot is recorded automatically each time the app opens;
  - **reopening within 2 hours with unchanged battery data does not add a duplicate** (battery level and charging state are ignored);
  - a "Record Battery Data" button at the top lets you force a record at any time;
  - with 2 or more records, two line charts appear: **System Health Trend** and **Full Charge Capacity Trend**;
  - tap a record for full details (health & capacity, temperature, voltage/current, resistance, production week, original cell, operating time, safety events, etc.);
  - swipe left to delete a record, or clear all from the top-right menu.
- **About**: developer info, version, supported systems, source link, data sources, sandbox token import, license, and tips.
- **Language**: Simplified Chinese / English, following the system language automatically.
- **UI**: inset-grouped lists, rounded cards, SF Symbols, Dynamic Type, dark mode and pull-to-refresh; native Liquid Glass on iOS 26+ (`UIDesignRequiresCompatibility = false`, linked with the iOS 26 SDK version so the system TabBar, navigation bar and toolbars render Liquid Glass automatically).

## Installation

1. Download `BattAssist_*.ipa` from Releases (or build it yourself as described below).
2. **Re-sign** with Sideloadly / ESign / TrollStore and install (the bundled signature is ad-hoc only).
3. Requires iOS 17.0 or later on an arm64 device. Bundle ID: `com.rmqz.BattAssist`.

## First Run

1. Enable Settings → Privacy & Security → Analytics & Improvements → Share iPhone Analytics, and let the system collect at least one day of logs (there may be no data right after enabling).
2. The app reads automatically on first launch; if it fails, expand "Diagnostics" at the bottom to see which step stopped.
3. If your signature lacks the Siri entitlement: activate and copy a sandbox token in the [hotd0g](https://github.com/lostfnm/hotd0g) activation helper → return to BattAssist → About → Sandbox Token → Paste Token from Clipboard; the app re-reads automatically.
4. Pull to refresh or tap the top-right refresh button to re-parse; you can also import an `.ips` log from the bottom of Overview as a fallback.

## How It Reads Data

1. `Hotd0gShim` obtains a read-only sandbox extension for `/private/var/mobile/Library` through `com.apple.siri.VoiceShortcuts.xpc` (LocalStorage `fid=inode` / bookmark path).
2. Scans `Analytics-20*.ips` / `.synced` under `/private/var/mobile/Library/Logs/CrashReporter` and `Retired` (last 45 days).
3. Locates lines containing `last_value_CycleCount` / `last_value_NominalChargeCapacity` byte-by-byte, parses the full JSON line, and extracts `last_value_*`.
4. Normalizes temperature, computes actual retention, and builds `BatteryReport` for the UI.

## Troubleshooting (iOS 17+)

The app has no iOS version check; `MinimumOSVersion 17.0` is only the install threshold. Read failures almost always come from **hotd0g signing/authorization**. Open Overview → Diagnostics and check the last few lines:

| Diagnostics | Meaning | Fix |
|---|---|---|
| `signing: siri=absent ...` | The `com.apple.developer.siri` entitlement is not active in this build (free Apple ID or TrollStore default signing on an unsigned build will do this) | Sign with a Siri-enabled certificate, or use the Token option below |
| `signing: ... bundleMatch=NO` | `application-identifier` doesn't match the Bundle ID (a shared certificate/profile bound to another App ID) | Re-sign with a profile matching `com.rmqz.BattAssist` that includes the Siri entitlement, or use the Token option |
| `grant failed: could not build the carrier bookmark` | No Siri entitlement, so the XPC bookmark cannot be resolved (same error as BattLab issue #1) | Same as above |
| `grant failed: ... 4097` / `interrupted` | XPC connection was cut by the system | Verify the signing entitlement, then restart the app |
| `未找到 Analytics 电池分析日志` | Permission is fine, but no logs exist | Enable Share iPhone Analytics and wait one day; or tap "Import Log" to pick an `.ips` manually |

### Token Option (no Siri-enabled certificate)

Sandbox extension tokens from hotd0g can be reused across apps:

1. Install the [hotd0g](https://github.com/lostfnm/hotd0g) activation helper (must be signed with a certificate including `com.apple.developer.siri`, with a matching Bundle ID and provisioning profile).
2. Tap "Activate and Copy Token" in the helper.
3. Return to BattAssist → About → Sandbox Token → Paste Token from Clipboard. Once "Token imported and activated" appears, the app re-reads automatically.
4. Tokens are bound to the device and boot session; re-activate and paste again after restarting.

### Signing Notes

- `entitlements.plist` includes `com.apple.developer.siri = true` and `application-identifier = TROLLTROLL.com.rmqz.BattAssist` (TrollStore convention so TrollStore preserves the entitlement).
- When re-signing with Sideloadly / ESign, the provisioning profile itself must include `com.apple.developer.siri` and match App ID `com.rmqz.BattAssist` (or a wildcard for that prefix); otherwise the entitlement is stripped.
- Without a Siri-enabled certificate, direct authorization will inevitably fail — that is not an app bug; use the Token option.

## Build

### macOS + Xcode

```sh
brew install xcodegen
bash scripts/build_ipa.sh
```

The script produces an unsigned IPA; re-sign with your sideloading tool and install. The repo also includes a GitHub Actions workflow (`.github/workflows/ci.yml`) that builds and publishes a Release when a `v*` tag is pushed.

### Linux cross-compilation

The published IPA is produced with open-source Linux tooling, without Xcode:

- Swift 6.0.3 Linux toolchain (`-target arm64-apple-ios17.0`, Whole Module Optimization)
- iPhoneOS SDK (provides Swift / Clang headers and link stubs)
- `clang` compiles the Objective-C ARC `Hotd0gShim.m`
- `ld64.lld` links the arm64 Mach-O with `-platform_version ios 17.0 26.0`
- `ldid` applies the ad-hoc signature using `entitlements.plist`

> Note: `26.0` in the link platform version only sets the SDK version in `LC_BUILD_VERSION`, so iOS 26+ enables Liquid Glass for native components; the actual minimum OS is still iOS 17.0.

## Project Structure

```
BattAssist/
├── project.yml                     # XcodeGen config (iOS 17.0+, arm64)
├── Sources/
│   ├── App/
│   │   ├── BattAssistApp.swift
│   │   ├── BatteryViewModel.swift
│   │   ├── ContentView.swift       # 4 tabs: Overview / Details / History / About
│   │   ├── OverviewView.swift
│   │   ├── DetailsView.swift       # raw data entry at the bottom
│   │   ├── HistoryView.swift       # history list & record details
│   │   ├── RawDataView.swift
│   │   ├── AboutView.swift
│   │   ├── UIComponents.swift      # cards, metric tiles, rows, refresh button
│   │   └── Localization.swift
│   ├── Core/
│   │   ├── PowerlogReader.swift    # log parsing (from BattLab)
│   │   └── BatteryHistoryStore.swift # history storage & dedupe
│   ├── Access/
│   │   ├── Hotd0gShim.{h,m}        # sandbox extension (hotd0g)
│   │   └── BattAssist-Bridging-Header.h
│   ├── Resources/
│   │   ├── AppIconInApp.png        # in-app icon
│   │   ├── en.lproj/               # English UI strings
│   │   └── zh-Hans.lproj/          # Simplified Chinese UI strings
│   └── Assets.xcassets/            # App icon & accent color
├── scripts/build_ipa.sh
├── docs/                           # icon & preview
└── .github/workflows/ci.yml
```

## Known Limitations

- **Logs are snapshots, not real-time values**: temperature, voltage, current and power reflect the last logged record; cycle count, capacity and other statistics may lag by hours to a day.
- **No serial number, vendor, charger protocol or charger info**: these fields don't exist in the logs, so the app doesn't show them.
- **Not eligible for the App Store**: it relies on Siri private XPC and a sandbox extension, so it is for self-signing / sideloading only. hotd0g officially supports iOS 15.0–27.3 RC; later versions may break it.
- **Share Analytics must be enabled first**: with it off, or right after turning it on, there are no logs to read.
- **Screen-on time and live battery level are not battery-health data**, so they don't count when deciding whether history changed.

## Developer

- Developer: **人民群众** (Renmin Qunzhong)
- GitHub: [rmqz-taogekeji/BattAssist](https://github.com/rmqz-taogekeji/BattAssist)

## License & Credits

- [BattLab](https://github.com/huami1314/BattLab) — log reading and field-parsing approach (GPL-3.0)
- [hotd0g](https://github.com/lostfnm/hotd0g) — Simon Münch, sandbox extension solution (GPL-3.0)
- This project is released under **GPL-3.0**; see `LICENSE` for the full text. Modifications and distributions must follow GPL-3.0 and keep the original authors' attribution and license.
