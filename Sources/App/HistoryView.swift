// SPDX-License-Identifier: GPL-3.0-only
import Charts
import SwiftUI

struct HistoryView: View {
    @ObservedObject var vm: BatteryViewModel
    @State private var showClearConfirmation = false
    @State private var recordMessage: String?

    private var entriesNewestFirst: [BatteryHistoryEntry] {
        Array(vm.history.reversed())
    }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    Button {
                        let ok = vm.recordHistoryNow()
                        recordMessage = ok ? L("已手动记录当前电池数据。") : L("暂无可记录的电池数据，请先等待读取完成。")
                    } label: {
                        HStack(spacing: 6) {
                            Image(systemName: "plus.circle.fill")
                            Text("手动记录电池数据")
                        }
                        .font(.subheadline.weight(.semibold))
                        .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(.green)
                    .controlSize(.large)
                    .listRowInsets(EdgeInsets(top: 6, leading: 16, bottom: 6, trailing: 16))
                    .listRowBackground(Color.clear)
                    .listRowSeparator(.hidden)
                }

                if vm.history.isEmpty {
                    Section {
                        ContentUnavailableView(
                            "暂无历史记录",
                            systemImage: "clock.arrow.circlepath",
                            description: Text("每次打开 BattAssist 会自动记录一次电池数据。\n2 小时内重复打开且电池数据没有变化时，不会重复写入。")
                        )
                        .listRowBackground(Color.clear)
                        .listRowSeparator(.hidden)
                    }
                } else {
                    historySections
                }
            }
            .listStyle(.insetGrouped)
            .navigationTitle("历史记录")
            .toolbar {
                ToolbarItemGroup(placement: .topBarTrailing) {
                    RefreshButton(vm: vm)
                    if !vm.history.isEmpty {
                        Menu {
                            Button(role: .destructive) {
                                showClearConfirmation = true
                            } label: {
                                Label("清空历史记录", systemImage: "trash")
                            }
                        } label: {
                            Image(systemName: "ellipsis.circle")
                        }
                        .accessibilityLabel("更多操作")
                    }
                }
            }
            .confirmationDialog("清空全部历史记录？", isPresented: $showClearConfirmation, titleVisibility: .visible) {
                Button("清空", role: .destructive) { vm.clearHistory() }
                Button("取消", role: .cancel) {}
            } message: {
                Text("此操作不可撤销。")
            }
            .refreshable { await vm.refresh() }
            .onAppear { vm.reloadHistory() }
            .alert("电池记录", isPresented: Binding(
                get: { recordMessage != nil },
                set: { if !$0 { recordMessage = nil } }
            )) {
                Button("好") { recordMessage = nil }
            } message: {
                Text(recordMessage ?? "")
            }
        }
    }

    @ViewBuilder
    private var historySections: some View {
        let rows = entriesNewestFirst
        let capacityPoints = vm.history.filter { $0.nominalCapacity != nil }
        let systemHealthPoints = vm.history.filter { $0.systemHealthPercent != nil }

        if systemHealthPoints.count >= 2 {
            Section("系统健康百分比趋势") {
                Chart(systemHealthPoints) { entry in
                    LineMark(
                        x: .value("时间", entry.date),
                        y: .value("系统健康度", entry.systemHealthPercent ?? 0)
                    )
                    .interpolationMethod(.catmullRom)
                    .foregroundStyle(.teal)

                    AreaMark(
                        x: .value("时间", entry.date),
                        y: .value("系统健康度", entry.systemHealthPercent ?? 0)
                    )
                    .interpolationMethod(.catmullRom)
                    .foregroundStyle(
                        LinearGradient(
                            colors: [.teal.opacity(0.25), .teal.opacity(0.02)],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
                }
                .chartYScale(domain: .automatic(includesZero: false))
                .frame(height: 140)
                .padding(.vertical, 8)
                .accessibilityLabel("系统健康百分比趋势图")
            }
        }

        if capacityPoints.count >= 2 {
            Section("满充容量变化") {
                Chart(capacityPoints) { entry in
                    LineMark(
                        x: .value("时间", entry.date),
                        y: .value("满充容量", entry.nominalCapacity ?? 0)
                    )
                    .interpolationMethod(.catmullRom)
                    .foregroundStyle(.green)

                    AreaMark(
                        x: .value("时间", entry.date),
                        y: .value("满充容量", entry.nominalCapacity ?? 0)
                    )
                    .interpolationMethod(.catmullRom)
                    .foregroundStyle(
                        LinearGradient(
                            colors: [.green.opacity(0.25), .green.opacity(0.02)],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
                }
                .chartYScale(domain: .automatic(includesZero: false))
                .frame(height: 140)
                .padding(.vertical, 8)
                .accessibilityLabel("满充容量变化图")
            }
        }

        Section {
            ForEach(rows) { entry in
                NavigationLink {
                    HistoryDetailView(entry: entry)
                } label: {
                    HistoryRow(entry: entry)
                }
                .swipeActions(edge: .trailing, allowsFullSwipe: true) {
                    Button(role: .destructive) {
                        vm.deleteHistory(ids: [entry.id])
                    } label: {
                        Label("删除", systemImage: "trash")
                    }
                }
            }
        } header: {
            Text(Lf("记录（%lld 条）", vm.history.count))
        } footer: {
            Text("每次打开 App 记录一次电池快照；2 小时内重复打开且电池数据没有变化时不会重复记录（手机电量与充电状态变化不计入判断）。也可点上方按钮手动记录；点击记录可查看完整内容，左滑可删除。")
        }
    }
}

private struct HistoryRow: View {
    let entry: BatteryHistoryEntry

    var body: some View {
        HStack(alignment: .center, spacing: 12) {
            Image(systemName: "battery.75percent")
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(.green)
                .frame(width: 34, height: 34)
                .background(Color.green.opacity(0.12), in: Circle())

            VStack(alignment: .leading, spacing: 4) {
                Text(entry.date.formatted(date: .abbreviated, time: .shortened))
                    .font(.subheadline.weight(.medium))

                HStack(spacing: 6) {
                    if let health = entry.healthPercent {
                        Text(Lf("健康 %.0f%%", health))
                    }
                    if let system = entry.systemHealthPercent {
                        Text(Lf("系统 %.0f%%", system))
                    }
                    if let cycle = entry.cycleCount {
                        Text(Lf("循环 %lld 次", cycle))
                    }
                }
                .font(.caption)
                .foregroundStyle(.secondary)
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.8)

                HStack(spacing: 6) {
                    if let design = entry.designCapacity {
                        Text(Lf("设计 %lld mAh", design))
                    }
                    if let nominal = entry.nominalCapacity {
                        Text(Lf("满充 %lld mAh", nominal))
                    }
                }
                .font(.caption)
                .foregroundStyle(.secondary)
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.8)

                HStack(spacing: 6) {
                    if let temp = entry.avgTempC {
                        Text(Lf("温度 %.1f°C", temp))
                    }
                    if let power = entry.peakChargePowerW {
                        Text(Lf("峰值 %.1f W", power))
                    }
                    if let ra = entry.weightedRa {
                        Text(Lf("内阻 %lld mΩ", ra))
                    }
                }
                .font(.caption)
                .foregroundStyle(.secondary)
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.8)
            }
        }
        .padding(.vertical, 2)
        .accessibilityElement(children: .combine)
    }
}

struct HistoryDetailView: View {
    let entry: BatteryHistoryEntry

    var body: some View {
        List {
            Section("记录时间") {
                row("时间", entry.date.formatted(date: .long, time: .shortened))
            }

            Section("健康与容量") {
                row("电池健康", BatteryFormat.percent(entry.healthPercent))
                row("系统显示健康度", BatteryFormat.percent(entry.systemHealthPercent))
                row("循环次数", entry.cycleCount.map { Lf("%lld 次", $0) })
                row("设计容量", BatteryFormat.mAh(entry.designCapacity))
                row("当前满充容量", BatteryFormat.mAh(entry.nominalCapacity))
                row("原始最大容量", BatteryFormat.mAh(entry.rawMaxCapacity))
                row("历史峰值 FCC", BatteryFormat.mAh(entry.maxFCC))
                row("历史最低 FCC", BatteryFormat.mAh(entry.minFCC))
            }

            Section("温度（日志快照）") {
                row("平均温度", BatteryFormat.temp(entry.avgTempC))
                row("最高温度", BatteryFormat.temp(entry.maxTempC))
                row("最低温度", BatteryFormat.temp(entry.minTempC))
            }

            Section("电压与电流（历史极值）") {
                row("峰值充电功率", BatteryFormat.watts(entry.peakChargePowerW))
                row("电池组最高电压", BatteryFormat.voltage(entry.maxPackVoltageMV))
                row("电池组最低电压", BatteryFormat.voltage(entry.minPackVoltageMV))
                row("最大充电电流", BatteryFormat.current(entry.maxChargeCurrentMA))
                row("最大放电电流", BatteryFormat.current(entry.maxDischargeCurrentMA))
                row("加权内阻", BatteryFormat.resistance(entry.weightedRa))
            }

            Section("其他") {
                row("电芯原装", authenticityText)
                row("电池生产周", BatteryFormat.week(entry.weekMfd))
                row("累计工作时间", BatteryFormat.hours(entry.totalOperatingHours))
                row("安全事件合计", (entry.safetyEventTotal ?? 0) > 0 ? "\(entry.safetyEventTotal ?? 0)" : nil)
            }
        }
        .listStyle(.insetGrouped)
        .navigationTitle("记录详情")
        .navigationBarTitleDisplayMode(.inline)
    }

    private var authenticityText: String? {
        guard let changed = entry.batterySerialChanged else { return nil }
        return changed == 0 ? L("是") : L("否（序列号已变更）")
    }

    private func row(_ title: LocalizedStringKey, _ value: String?) -> some View {
        LabeledContent(title) {
            Text(value ?? "--")
                .foregroundStyle(value == nil ? Color.secondary : Color.primary)
                .monospacedDigit()
                .multilineTextAlignment(.trailing)
        }
    }
}
