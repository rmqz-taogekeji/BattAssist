// SPDX-License-Identifier: GPL-3.0-only
import SwiftUI
import UIKit

struct AboutView: View {
    /// 应用内图标直接从 App 包内读取，避免资产目录缺失时显示空白。
    private var appIcon: UIImage? {
        if let url = Bundle.main.url(forResource: "AppIconInApp", withExtension: "png"),
           let data = try? Data(contentsOf: url),
           let image = UIImage(data: data) {
            return image
        }
        return UIImage(named: "AppIconInApp")
    }

    private var appVersion: String {
        let info = Bundle.main.infoDictionary
        let short = info?["CFBundleShortVersionString"] as? String ?? "1.0.0"
        let build = info?["CFBundleVersion"] as? String ?? "1"
        return "\(short) (\(build))"
    }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    VStack(spacing: 10) {
                        Group {
                            if let icon = appIcon {
                                Image(uiImage: icon)
                                    .resizable()
                                    .scaledToFill()
                            } else {
                                Image(systemName: "battery.100percent.bolt")
                                    .font(.system(size: 42, weight: .semibold))
                                    .foregroundStyle(.green)
                            }
                        }
                        .frame(width: 86, height: 86)
                        .background(
                            Color(uiColor: .secondarySystemGroupedBackground),
                            in: RoundedRectangle(cornerRadius: 20, style: .continuous)
                        )
                        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
                        .shadow(color: .black.opacity(0.12), radius: 10, y: 4)
                        .accessibilityHidden(true)
                        Text("BattAssist")
                            .font(.title2.bold())
                        Text("读取系统分析日志里的底层电池遥测。\n只读、本地解析，不上传任何数据。")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                            .multilineTextAlignment(.center)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 8)
                    .listRowBackground(Color.clear)
                }

                Section("关于应用") {
                    LabeledContent("开发者", value: L("人民群众"))
                    LabeledContent("版本", value: appVersion)
                    LabeledContent("支持系统", value: "iOS 17.0 – iOS 27")
                    Link(destination: URL(string: "https://github.com/rmqz-taogekeji/BattAssist")!) {
                        LabeledContent("开源地址", value: "rmqz-taogekeji/BattAssist")
                    }
                }

                Section("数据来源") {
                    LabeledContent("日志位置", value: "CrashReporter/Analytics")
                    LabeledContent("读取方式", value: L("只读 · 本地解析"))
                    LabeledContent("沙盒扩展", value: "hotd0g")
                }

                Section {
                    NavigationLink {
                        SandboxTokenView()
                    } label: {
                        Label("沙盒 Token", systemImage: "key.horizontal")
                    }
                } header: {
                    Text("访问权限")
                } footer: {
                    Text("系统分析日志位于应用沙盒之外。若当前签名没有 com.apple.developer.siri 权限，hotd0g 会授权失败；此时可在 hotd0g 中激活并复制沙盒 Token，再粘贴到这里。")
                }

                Section("开源许可") {
                    LabeledContent("许可证", value: "GPL-3.0")
                    Link("BattLab（读取层参考）", destination: URL(string: "https://github.com/huami1314/BattLab")!)
                    Link("hotd0g（沙盒扩展）", destination: URL(string: "https://github.com/lostfnm/hotd0g")!)
                    Text("本应用基于 GPL-3.0 许可发布，日志读取逻辑参考 BattLab，沙盒扩展组件来自 hotd0g，特此致谢。")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }

                Section("使用提示") {
                    Text("分析日志是系统按天生成的快照，数据可能有数小时到一天的延迟；瞬时电压、电流与充电状态来自系统公开 API，与日志不是同一口径。")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }
            .navigationTitle("关于")
        }
    }
}


struct SandboxTokenView: View {
    @State private var paths: [String] = SandboxTokenStore.activeTokenPaths
    @State private var statusMessage: String?

    var body: some View {
        List {
            Section {
                Link(destination: URL(string: "https://github.com/lostfnm/hotd0g")!) {
                    Label("hotd0g 激活助手（GitHub）", systemImage: "link")
                }
                Button {
                    pasteFromClipboard()
                } label: {
                    Label("从剪贴板粘贴 Token", systemImage: "doc.on.clipboard")
                }
                if !paths.isEmpty {
                    Button(role: .destructive) {
                        SandboxTokenStore.clearImportedTokens()
                        paths = []
                        statusMessage = L("已清除导入的 Token。")
                    } label: {
                        Label("清除已导入 Token", systemImage: "trash")
                    }
                }
            } header: {
                Text("激活助手")
            } footer: {
                Text("粘贴从 hotd0g 激活助手复制的沙盒 Token，即可让 BattAssist 直接访问 /private/var/mobile/Library，不需要当前签名本身带 com.apple.developer.siri 权限。")
            }

            if !paths.isEmpty {
                Section("已生效路径") {
                    ForEach(paths, id: \.self) { p in
                        Text(p)
                            .font(.caption.monospaced())
                            .foregroundStyle(.secondary)
                    }
                }
            }

            Section("适用条件") {
                VStack(alignment: .leading, spacing: 6) {
                    Text("1. Token 与设备、系统启动周期绑定，重启手机后需要重新激活并粘贴。")
                    Text("2. 仍需先开启「设置 → 隐私与安全性 → 分析与改进 → 共享 iPhone 分析」，并至少有一天日志。")
                    Text("3. 如果「诊断日志」里是 siri=present 且 bundleMatch=yes，说明当前签名已可直接授权，无需 Token。")
                }
                .font(.footnote)
                .foregroundStyle(.secondary)
            }
        }
        .navigationTitle("沙盒 Token")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear { paths = SandboxTokenStore.activeTokenPaths }
        .alert("BattAssist", isPresented: Binding(
            get: { statusMessage != nil },
            set: { if !$0 { statusMessage = nil } }
        )) {
            Button("好") { statusMessage = nil }
        } message: {
            Text(statusMessage ?? "")
        }
    }

    private func pasteFromClipboard() {
        guard let raw = UIPasteboard.general.string?.trimmingCharacters(in: .whitespacesAndNewlines),
              !raw.isEmpty else {
            statusMessage = L("剪贴板为空。")
            return
        }
        let result = SandboxTokenStore.importTokens(raw)
        paths = SandboxTokenStore.activeTokenPaths
        if result.consumed > 0 {
            statusMessage = L("Token 已导入并激活。")
        } else {
            statusMessage = L("无效或已失效的沙盒 Token。")
        }
    }
}
