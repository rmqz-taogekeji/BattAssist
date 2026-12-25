// SPDX-License-Identifier: GPL-3.0-only
import Charts
import SwiftUI

struct DetailsView: View {
    @ObservedObject var vm: BatteryViewModel

    var body: some View {
        NavigationStack {
            Group {
                if let report = vm.report {
                    List {
                        capacitySection(report)
                        healthSection(report)
                        thermalSection(report)
                        powerSection(report)
                        resistanceSection(report)
                        safetySection(report)
                        rawDataSection
                    }
                    .listStyle(.insetGrouped)
                } else if vm.loading {
                    ProgressView("正在读取电池数据…")
                } else {
                    ContentUnavailableView(
                        "暂无电池数据",
                        systemImage: "battery.0percent",
                        description: Text(vm.errorMessage ?? L("请先开启「共享 iPhone 分析」，并等待系统生成日志。"))
                    )
                }
            }
            .navigationTitle("电池详情")
            .toolbar { ToolbarItem(placement: .topBarTrailing) { RefreshButton(vm: vm) } }
            .refreshable { await vm.refresh() }
        }
    }

    // MARK: - 分区

    private func capacitySection(_ r: BatteryReport) -> some View {
        Section("容量") {
            row("设计容量", BatteryFormat.mAh(r.designCapacity))
            row("当前满充容量", BatteryFormat.mAh(r.nominalCapacity))
            row("原始最大容量", BatteryFormat.mAh(r.rawMaxCapacity))
            row("系统最大容量", BatteryFormat.percent(r.systemHealthPercent))
            row("历史峰值 FCC", BatteryFormat.mAh(r.maxFCC))
            row("历史最低 FCC", BatteryFormat.mAh(r.minFCC))
            row("NCC 最大值", BatteryFormat.mAh(r.nccMax))
            row("NCC 最小值", BatteryFormat.mAh(r.nccMin))
            row("Qmax 电芯 0", BatteryFormat.mAh(r.qmaxCell0))
            row("Qmax 最大 / 最小", qmaxText(r))
        }
    }

    private func healthSection(_ r: BatteryReport) -> some View {
        Section {
            row("循环次数", r.cycleCount.map { Lf("%lld 次", $0) })
            row("实际保持率", BatteryFormat.percent(r.actualRetentionPercent))
            row("标称健康度", BatteryFormat.percent(r.nominalHealthPercent))
            row("原始健康度", BatteryFormat.percent(r.rawHealthPercent))
            row("生产周", BatteryFormat.week(r.weekMfd))
            row("电芯原装", authenticityText(r))
            row("意外关机计数", r.lifetimeUPOCount.map { "\($0)" })
            row("高电量停留天数", r.kioskHighSocDays.map { "\($0)" })
        } header: {
            Text("健康与验机")
        } footer: {
            Text("实际保持率为当前满充容量与历史峰值的比值，避免被系统 100% 上限掩盖衰减。")
        }
    }

    private func thermalSection(_ r: BatteryReport) -> some View {
        Section("温度（日志快照）") {
            row("平均温度", BatteryFormat.temp(r.avgTempC))
            row("最高温度", BatteryFormat.temp(r.maxTempC))
            row("最低温度", BatteryFormat.temp(r.minTempC))
            row("采样点数", r.temperatureSamples.map { "\($0)" })
        }
    }

    private func powerSection(_ r: BatteryReport) -> some View {
        Section("电压与电流（历史极值）") {
            row("电池组最高电压", BatteryFormat.voltage(r.maxPackVoltageMV))
            row("电池组最低电压", BatteryFormat.voltage(r.minPackVoltageMV))
            row("最大充电电流", BatteryFormat.current(r.maxChargeCurrentMA))
            row("最大放电电流", BatteryFormat.current(r.maxDischargeCurrentMA))
            row("峰值充电功率", BatteryFormat.watts(r.peakChargePowerW))
            row("峰值放电功率", BatteryFormat.watts(r.peakDischargePowerW))
        }
    }

    private func resistanceSection(_ r: BatteryReport) -> some View {
        Section("内阻") {
            row("加权内阻", BatteryFormat.resistance(r.weightedRa))
            row("化学加权内阻", BatteryFormat.resistance(r.chemicalWeightedRa))
            if !r.raTable.isEmpty {
                Chart(r.raTable) { point in
                    BarMark(
                        x: .value("电芯", point.id),
                        y: .value("内阻", point.resistanceMOhm)
                    )
                    .foregroundStyle(Color.orange.gradient)
                    .cornerRadius(3)
                }
                .chartXAxis {
                    AxisMarks(values: .automatic(desiredCount: 5))
                }
                .frame(height: 150)
                .padding(.vertical, 8)
                .accessibilityLabel("Ra 内阻分布图")
            }
        }
    }

    private func safetySection(_ r: BatteryReport) -> some View {
        Section {
            row("安全事件合计", r.safetyEventTotal > 0 ? "\(r.safetyEventTotal)" : nil)
            row("已检查事件项", r.safetyEventCount > 0 ? Lf("%lld 项", r.safetyEventCount) : nil)
        } header: {
            Text("安全事件")
        } footer: {
            Text("全部为 0 或未出现时显示 --，表示日志未报告异常。")
        }
    }

    private var rawDataSection: some View {
        Section {
            NavigationLink {
                RawDataView(vm: vm)
            } label: {
                Label("原始数据", systemImage: "curlybraces")
            }
        } header: {
            Text("更多")
        } footer: {
            Text("查看日志里的全部 last_value_* 字段，可搜索、选中并一键复制。")
        }
    }

    // MARK: - 辅助

    @ViewBuilder
    private func row(_ title: LocalizedStringKey, _ value: String?) -> some View {
        LabeledContent(title) {
            Text(value ?? "--")
                .foregroundStyle(value == nil ? Color.secondary : Color.primary)
                .monospacedDigit()
                .multilineTextAlignment(.trailing)
        }
    }

    private func qmaxText(_ r: BatteryReport) -> String? {
        guard r.maxQmax != nil || r.minQmax != nil else { return nil }
        let maxText = r.maxQmax.map { "\($0)" } ?? "--"
        let minText = r.minQmax.map { "\($0)" } ?? "--"
        return "\(maxText) / \(minText) mAh"
    }

    private func authenticityText(_ r: BatteryReport) -> String? {
        guard let changed = r.batterySerialChanged else { return nil }
        return changed == 0 ? L("是") : L("否（序列号已变更）")
    }
}
