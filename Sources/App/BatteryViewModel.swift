// SPDX-License-Identifier: GPL-3.0-only
import Foundation
import SwiftUI

@MainActor
final class BatteryViewModel: ObservableObject {
    @Published var report: BatteryReport?
    @Published var errorMessage: String?
    @Published var logs: [String] = []
    @Published var loading = false
    @Published var lastUpdated: Date?
    @Published var history: [BatteryHistoryEntry] = BatteryHistoryStore.load()

    /// 首次进入时自动读取；之后由用户下拉刷新或点工具栏按钮。
    func loadIfNeeded() async {
        guard report == nil, !loading else { return }
        await refresh()
    }

    func refresh() async {
        guard !loading else { return }
        loading = true
        errorMessage = nil

        let outcome = await Task.detached(priority: .userInitiated) {
            PowerlogReader.loadFromSystem()
        }.value

        report = outcome.report
        errorMessage = outcome.error
        logs = outcome.logs
        if outcome.report != nil {
            lastUpdated = Date()
            recordHistoryIfNeeded()
        }
        loading = false
    }

    /// 从「文件」App 或 AirDrop 导入一份 Analytics 日志（没有权限时的兜底）。
    func importFile(_ url: URL) async {
        guard !loading else { return }
        loading = true
        errorMessage = nil
        let outcome = await Task.detached(priority: .userInitiated) {
            PowerlogReader.loadFromImportedFile(url)
        }.value
        report = outcome.report
        errorMessage = outcome.error
        logs = outcome.logs
        if outcome.report != nil {
            lastUpdated = Date()
            recordHistoryIfNeeded()
        }
        loading = false
    }

    // MARK: - 历史记录

    /// 打开 App / 回到前台时记录一次电池数据快照。
    /// 2 小时内重复调用且电池数据没有变化时不会重复写入。
    func recordHistoryIfNeeded() {
        guard let report = report else { return }
        if BatteryHistoryStore.record(makeHistoryEntry(report)) {
            history = BatteryHistoryStore.load()
        }
    }

    /// 手动记录：不参与 2 小时去重，点一次就记一条。
    @discardableResult
    func recordHistoryNow() -> Bool {
        guard let report = report else { return false }
        let added = BatteryHistoryStore.record(makeHistoryEntry(report), force: true)
        if added {
            history = BatteryHistoryStore.load()
        }
        return added
    }

    private func makeHistoryEntry(_ report: BatteryReport) -> BatteryHistoryEntry {
        BatteryHistoryEntry(
            date: Date(),
            healthPercent: report.actualRetentionPercent,
            systemHealthPercent: report.systemHealthPercent,
            cycleCount: report.cycleCount,
            nominalCapacity: report.nominalCapacity,
            designCapacity: report.designCapacity,
            rawMaxCapacity: report.rawMaxCapacity,
            maxFCC: report.maxFCC,
            minFCC: report.minFCC,
            avgTempC: report.avgTempC,
            maxTempC: report.maxTempC,
            minTempC: report.minTempC,
            weightedRa: report.weightedRa,
            peakChargePowerW: report.peakChargePowerW,
            maxPackVoltageMV: report.maxPackVoltageMV,
            minPackVoltageMV: report.minPackVoltageMV,
            maxChargeCurrentMA: report.maxChargeCurrentMA,
            maxDischargeCurrentMA: report.maxDischargeCurrentMA,
            weekMfd: report.weekMfd,
            batterySerialChanged: report.batterySerialChanged,
            totalOperatingHours: report.totalOperatingHours,
            safetyEventTotal: report.safetyEventTotal
        )
    }

    func reloadHistory() {
        history = BatteryHistoryStore.load()
    }

    func deleteHistory(ids: Set<UUID>) {
        BatteryHistoryStore.remove(ids: ids)
        history = BatteryHistoryStore.load()
    }

    func clearHistory() {
        BatteryHistoryStore.clear()
        history = []
    }
}
