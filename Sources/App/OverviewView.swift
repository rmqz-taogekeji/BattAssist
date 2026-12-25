// SPDX-License-Identifier: GPL-3.0-only
import SwiftUI
import UniformTypeIdentifiers

struct OverviewView: View {
    @ObservedObject var vm: BatteryViewModel

    @State private var showDiagnostics = false
    @State private var copiedDiagnostics = false
    @State private var showImporter = false

    var body: some View {
        NavigationStack {
            ScrollView {
                LazyVStack(spacing: 16) {
                    if vm.loading && vm.report == nil {
                        loadingCard
                    }

                    if let error = vm.errorMessage, vm.report == nil {
                        errorCard(error)
                    }

                    if let report = vm.report {
                        metricGrid(report)
                        statusCard(report)
                        footer(report)
                    }

                    diagnosticsCard
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 12)
            }
            .background(Color(uiColor: .systemGroupedBackground))
            .navigationTitle("BattAssist")
            .toolbar { ToolbarItem(placement: .topBarTrailing) { RefreshButton(vm: vm) } }
            .refreshable { await vm.refresh() }
            .fileImporter(
                isPresented: $showImporter,
                allowedContentTypes: [.data, .item],
                allowsMultipleSelection: false
            ) { result in
                if case .success(let urls) = result, let url = urls.first {
                    Task { await vm.importFile(url) }
                }
            }
        }
    }

    // MARK: - 状态卡片

    private var loadingCard: some View {
        CardBox {
            HStack(spacing: 12) {
                ProgressView()
                Text("正在解析系统分析日志…")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                Spacer()
            }
        }
    }

    private func errorCard(_ message: String) -> some View {
        CardBox {
            VStack(alignment: .leading, spacing: 12) {
                Label("未能读取电池日志", systemImage: "exclamationmark.triangle.fill")
                    .font(.headline)
                    .foregroundStyle(.orange)
                Text(message)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                Text("请确认「设置 → 隐私与安全性 → 分析与改进 → 共享 iPhone 分析」已开启，并等待系统至少生成一天日志。")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                if let hint = permissionHint {
                    Text(hint)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                HStack(spacing: 12) {
                    Button {
                        Task { await vm.refresh() }
                    } label: {
                        Label("重新读取", systemImage: "arrow.clockwise")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(.green)

                    Button {
                        showImporter = true
                    } label: {
                        Label("导入日志", systemImage: "doc.badge.plus")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.bordered)
                }
            }
        }
    }

    // MARK: - 诊断

    private var diagnosticsCard: some View {
        CardBox {
            DisclosureGroup(isExpanded: $showDiagnostics) {
                VStack(alignment: .leading, spacing: 10) {
                    if vm.logs.isEmpty {
                        Text("暂无诊断信息")
                            .font(.caption2.monospaced())
                            .foregroundStyle(.secondary)
                    } else {
                        Text(vm.logs.joined(separator: "\n"))
                            .font(.caption2.monospaced())
                            .foregroundStyle(.secondary)
                            .textSelection(.enabled)
                            .fixedSize(horizontal: false, vertical: true)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    Button {
                        UIPasteboard.general.string = vm.logs.joined(separator: "\n")
                        copiedDiagnostics = true
                        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) { copiedDiagnostics = false }
                    } label: {
                        Label(copiedDiagnostics ? L("已复制") : L("复制诊断日志"), systemImage: copiedDiagnostics ? "checkmark" : "doc.on.doc")
                            .font(.footnote)
                    }
                    .disabled(vm.logs.isEmpty)
                }
                .padding(.top, 8)
            } label: {
                Label("诊断日志（纯只读 · 零风险）", systemImage: "stethoscope")
                    .font(.subheadline.weight(.medium))
            }
        }
    }

    /// 根据 hotd0g 的诊断行给出针对性的权限提示。
    private var permissionHint: String? {
        let joined = vm.logs.joined(separator: "\n")
        if joined.contains("siri=absent") || joined.contains("bundleMatch=NO") {
            return L("诊断显示当前安装包没有生效 com.apple.developer.siri 权限，或 Bundle ID 与签名描述文件不一致。请换用带该权限的证书签名，或先用 hotd0g 生成沙盒 Token，再到「关于 → 沙盒 Token」粘贴。")
        }
        if joined.contains("grant failed") || joined.contains("could not build the carrier") {
            return L("沙盒扩展授权失败。请到「关于 → 沙盒 Token」粘贴有效 Token，或换用包含 com.apple.developer.siri 的签名。")
        }
        return nil
    }

    // MARK: - 指标网格

    private func metricGrid(_ report: BatteryReport) -> some View {
        LazyVGrid(
            columns: [
                GridItem(.flexible(), spacing: 12),
                GridItem(.flexible(), spacing: 12)
            ],
            spacing: 12
        ) {
            MetricTile(
                icon: "heart.text.square.fill",
                tint: healthTint(report),
                title: "电池健康",
                value: report.actualRetentionPercent.map { String(format: "%.0f", $0) } ?? "--",
                unit: report.actualRetentionPercent == nil ? nil : "%"
            )
            MetricTile(
                icon: "battery.100percent",
                tint: .teal,
                title: "系统显示健康度",
                value: report.systemHealthPercent.map { String(format: "%.0f", $0) } ?? "--",
                unit: report.systemHealthPercent == nil ? nil : "%"
            )
            MetricTile(
                icon: "ruler.fill",
                tint: .indigo,
                title: "设计容量",
                value: report.designCapacity.map { "\($0)" } ?? "--",
                unit: report.designCapacity == nil ? nil : "mAh"
            )
            MetricTile(
                icon: "bolt.batteryblock.fill",
                tint: .green,
                title: "当前满充容量",
                value: report.nominalCapacity.map { "\($0)" } ?? "--",
                unit: report.nominalCapacity == nil ? nil : "mAh"
            )
            MetricTile(
                icon: "arrow.triangle.2.circlepath",
                tint: .blue,
                title: "循环次数",
                value: report.cycleCount.map { "\($0)" } ?? "--",
                unit: report.cycleCount == nil ? nil : L("次")
            )
            MetricTile(
                icon: "thermometer.medium",
                tint: .orange,
                title: "平均温度",
                value: report.avgTempC.map { String(format: "%.1f", $0) } ?? "--",
                unit: report.avgTempC == nil ? nil : "°C"
            )
        }
    }

    // MARK: - 状态卡片

    private func statusCard(_ report: BatteryReport) -> some View {
        CardBox {
            VStack(spacing: 12) {
                InfoRow(title: "电芯原装", value: authenticityText(report))
                Divider()
                InfoRow(title: "峰值充电功率", value: BatteryFormat.watts(report.peakChargePowerW))
                Divider()
                InfoRow(title: "加权内阻", value: BatteryFormat.resistance(report.weightedRa))
                Divider()
                InfoRow(title: "电池生产周", value: BatteryFormat.week(report.weekMfd))
                Divider()
                InfoRow(title: "累计工作时间", value: BatteryFormat.hours(report.totalOperatingHours))
            }
        }
    }

    private func footer(_ report: BatteryReport) -> some View {
        VStack(spacing: 4) {
            if let updated = vm.lastUpdated {
                Text(Lf("更新于 %@", updated.formatted(date: .omitted, time: .shortened)))
            }
            Text("数据来自系统分析日志快照，并非实时电压或电流。")
            if !report.sourceName.isEmpty {
                Text(Lf("来源：%@", report.sourceName))
            }
        }
        .font(.caption2)
        .foregroundStyle(.tertiary)
        .multilineTextAlignment(.center)
        .frame(maxWidth: .infinity)
        .padding(.top, 4)
    }

    // MARK: - 文案

    private func healthTint(_ report: BatteryReport) -> Color {
        guard let retention = report.actualRetentionPercent else { return .gray }
        switch retention {
        case 90...: return .green
        case 80..<90: return .yellow
        default: return .orange
        }
    }

    private func authenticityText(_ report: BatteryReport) -> String? {
        guard let changed = report.batterySerialChanged else { return nil }
        return changed == 0 ? L("是") : L("否（序列号已变更）")
    }

}
