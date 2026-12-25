// SPDX-License-Identifier: GPL-3.0-only
import Foundation

/// 一次「打开 App 时」的电池数据快照。
struct BatteryHistoryEntry: Codable, Identifiable, Equatable {
    let id: UUID
    let date: Date

    // 健康与容量
    let healthPercent: Double?
    let systemHealthPercent: Double?
    let cycleCount: Int?
    let nominalCapacity: Int?
    let designCapacity: Int?
    let rawMaxCapacity: Int?
    let maxFCC: Int?
    let minFCC: Int?

    // 温度
    let avgTempC: Double?
    let maxTempC: Double?
    let minTempC: Double?

    // 充电与内阻
    let weightedRa: Int?
    let peakChargePowerW: Double?
    let maxPackVoltageMV: Int?
    let minPackVoltageMV: Int?
    let maxChargeCurrentMA: Int?
    let maxDischargeCurrentMA: Int?

    // 其他
    let weekMfd: Int?
    let batterySerialChanged: Int?
    let totalOperatingHours: Int?
    let safetyEventTotal: Int?

    init(
        id: UUID = UUID(),
        date: Date,
        healthPercent: Double?,
        systemHealthPercent: Double?,
        cycleCount: Int?,
        nominalCapacity: Int?,
        designCapacity: Int?,
        rawMaxCapacity: Int?,
        maxFCC: Int?,
        minFCC: Int?,
        avgTempC: Double?,
        maxTempC: Double?,
        minTempC: Double?,
        weightedRa: Int?,
        peakChargePowerW: Double?,
        maxPackVoltageMV: Int?,
        minPackVoltageMV: Int?,
        maxChargeCurrentMA: Int?,
        maxDischargeCurrentMA: Int?,
        weekMfd: Int?,
        batterySerialChanged: Int?,
        totalOperatingHours: Int?,
        safetyEventTotal: Int?
    ) {
        self.id = id
        self.date = date
        self.healthPercent = healthPercent
        self.systemHealthPercent = systemHealthPercent
        self.cycleCount = cycleCount
        self.nominalCapacity = nominalCapacity
        self.designCapacity = designCapacity
        self.rawMaxCapacity = rawMaxCapacity
        self.maxFCC = maxFCC
        self.minFCC = minFCC
        self.avgTempC = avgTempC
        self.maxTempC = maxTempC
        self.minTempC = minTempC
        self.weightedRa = weightedRa
        self.peakChargePowerW = peakChargePowerW
        self.maxPackVoltageMV = maxPackVoltageMV
        self.minPackVoltageMV = minPackVoltageMV
        self.maxChargeCurrentMA = maxChargeCurrentMA
        self.maxDischargeCurrentMA = maxDischargeCurrentMA
        self.weekMfd = weekMfd
        self.batterySerialChanged = batterySerialChanged
        self.totalOperatingHours = totalOperatingHours
        self.safetyEventTotal = safetyEventTotal
    }

    /// 用于判断「电池数据是否发生变化」的指纹（不含时间、id，也不参考手机电量与充电状态）。
    var signature: String {
        func f(_ v: Double?) -> String {
            v.map { String(format: "%.1f", $0) } ?? "-"
        }
        func i(_ v: Int?) -> String {
            v.map { String($0) } ?? "-"
        }
        var parts: [String] = []
        parts.append(f(healthPercent))
        parts.append(f(systemHealthPercent))
        parts.append(i(cycleCount))
        parts.append(i(nominalCapacity))
        parts.append(i(designCapacity))
        parts.append(i(rawMaxCapacity))
        parts.append(i(maxFCC))
        parts.append(i(minFCC))
        parts.append(f(avgTempC))
        parts.append(f(maxTempC))
        parts.append(f(minTempC))
        parts.append(i(weightedRa))
        parts.append(f(peakChargePowerW))
        parts.append(i(maxPackVoltageMV))
        parts.append(i(minPackVoltageMV))
        parts.append(i(maxChargeCurrentMA))
        parts.append(i(maxDischargeCurrentMA))
        parts.append(i(weekMfd))
        parts.append(i(batterySerialChanged))
        parts.append(i(totalOperatingHours))
        parts.append(i(safetyEventTotal))
        return parts.joined(separator: "|")
    }
}

/// 本地持久化的打开记录，按时间升序保存。
enum BatteryHistoryStore {
    static let defaultsKey = "BattAssist.batteryHistory.v1"
    static let maxEntries = 300
    /// 「短时间」窗口：2 小时内重复打开且电池数据没有变化时不再写入。
    static let dedupeWindow: TimeInterval = 2 * 60 * 60

    static func load() -> [BatteryHistoryEntry] {
        guard let data = UserDefaults.standard.data(forKey: defaultsKey),
              let entries = try? JSONDecoder().decode([BatteryHistoryEntry].self, from: data) else {
            return []
        }
        return entries.sorted { $0.date < $1.date }
    }

    static func save(_ entries: [BatteryHistoryEntry]) {
        guard let data = try? JSONEncoder().encode(entries) else { return }
        UserDefaults.standard.set(data, forKey: defaultsKey)
    }

    /// 写入一条快照；若 2 小时内重复打开且电池数据未变化，则跳过。manual 为 true 时强制写入。
    @discardableResult
    static func record(_ entry: BatteryHistoryEntry, force: Bool = false) -> Bool {
        var entries = load()
        if !force, let last = entries.last,
           last.signature == entry.signature,
           entry.date.timeIntervalSince(last.date) < dedupeWindow {
            return false
        }
        entries.append(entry)
        if entries.count > maxEntries {
            entries.removeFirst(entries.count - maxEntries)
        }
        save(entries)
        return true
    }

    static func remove(ids: Set<UUID>) {
        var entries = load()
        entries.removeAll { ids.contains($0.id) }
        save(entries)
    }

    static func clear() {
        UserDefaults.standard.removeObject(forKey: defaultsKey)
    }
}
