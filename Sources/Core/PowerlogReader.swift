// SPDX-License-Identifier: GPL-3.0-only
import Foundation

struct BatterySample: Identifiable, Equatable {
    let id = UUID()
    let date: Date
    let nominalMah: Double?
    let rawMaxMah: Double?
    let level: Double?
    let avgTempC: Double?
    let maxTempC: Double?
    let minTempC: Double?
    let cycleCount: Int?
    let dailyMinSoc: Int?
    let dailyMaxSoc: Int?
}

struct RaPoint: Identifiable, Equatable {
    let id: Int      // 1...15
    let resistanceMOhm: Int
}

struct BatteryReport: Equatable {
    let sourceName: String
    let daysCount: Int
    let timestamp: Date

    // Core health & capacity
    let cycleCount: Int?
    let designCapacity: Int?          // mAh
    let designInferred: Bool          // true = 由 NCC/健康度 反推，而非日志里直接给出
    let nominalCapacity: Int?         // mAh
    let rawMaxCapacity: Int?          // mAh
    let systemHealthPercent: Double?  // MaximumCapacityPercent
    let maxFCC: Int?
    let minFCC: Int?
    let nccMax: Int?
    let nccMin: Int?
    let qmaxCell0: Int?
    let maxQmax: Int?
    let minQmax: Int?
    let cycleCountLastQmax: Int?
    let chemID: Int?
    let gasGaugeFW: Int?

    // Authenticity & Safety Checkup
    let weekMfd: Int?                 // e.g. 632 -> 2026 Week 32
    let batterySerialChanged: Int?    // 0 = original
    let lifetimeUPOCount: Int?        // 0 = peak performance normal
    let kioskHighSocDays: Int?        // 0 = not a retail demo unit
    let safetyEventTotal: Int         // sum of SafetyEvent0..18
    let safetyEventCount: Int         // how many SafetyEvent keys checked

    // Internal Resistance (Ra Table)
    let weightedRa: Int?              // mOhm
    let chemicalWeightedRa: Int?      // mOhm
    let raTable: [RaPoint]            // RaTable_1 ... RaTable_15

    // Voltage & Current extremes
    let maxPackVoltageMV: Int?
    let minPackVoltageMV: Int?
    let maxChargeCurrentMA: Int?
    let maxDischargeCurrentMA: Int?

    // Thermal & Lifetime
    let avgTempC: Double?
    let maxTempC: Double?
    let minTempC: Double?
    let totalOperatingHours: Int?
    let dailyMaxSoc: Int?
    let dailyMinSoc: Int?
    let temperatureSamples: Int?

    // Time series & raw telemetry
    let samples: [BatterySample]
    let rawTelemetry: [RawTelemetryItem]

    struct RawTelemetryItem: Identifiable, Equatable {
        var id: String { key }
        let key: String
        let value: String
    }

    /// Actual retention relative to this cell's own peak capacity (max of design & MaximumFCC), always <= 100%.
    var actualRetentionPercent: Double? {
        guard let nom = nominalCapacity else { return nil }
        let baseline = max(designCapacity ?? 0, maxFCC ?? 0)
        guard baseline > 0 else { return nil }
        return min(100.0, (Double(nom) / Double(baseline)) * 100.0)
    }

    var nominalHealthPercent: Double? {
        guard let nom = nominalCapacity, let des = designCapacity, des > 0 else { return nil }
        return (Double(nom) / Double(des)) * 100.0
    }

    var rawHealthPercent: Double? {
        guard let raw = rawMaxCapacity, let des = designCapacity, des > 0 else { return nil }
        return (Double(raw) / Double(des)) * 100.0
    }

    var capacityDeltaMah: Int? {
        guard let nom = nominalCapacity, let des = designCapacity else { return nil }
        return nom - des
    }

    var peakChargePowerW: Double? {
        guard let v = maxPackVoltageMV, let a = maxChargeCurrentMA, v > 0, a > 0 else { return nil }
        return (Double(v) * Double(a)) / 1_000_000.0
    }

    var peakDischargePowerW: Double? {
        guard let v = maxPackVoltageMV, let a = maxDischargeCurrentMA, v > 0, a != 0 else { return nil }
        return (Double(v) * Double(abs(a))) / 1_000_000.0
    }

}

enum PowerlogError: LocalizedError {
    case accessDenied(String)
    case noDatabase(String)

    var errorDescription: String? {
        switch self {
        case .accessDenied(let s): return Lf("无法获取系统日志权限：%@", s)
        case .noDatabase(let s): return Lf("未找到电池数据：%@", s)
        }
    }
}

extension Notification.Name {
    static let battLabSandboxTokenUpdated = Notification.Name("BattAssist.sandboxTokenUpdated")
}

enum SandboxTokenStore {
    private static let defaultsKey = "BattAssist.sandboxTokens.v1"
    private static let lock = NSLock()
    private static var consumedRoots: Set<String> = []

    static var activeTokenPaths: [String] {
        lock.lock()
        defer { lock.unlock() }
        return consumedRoots.sorted()
    }

    private static var savedTokens: [String] {
        UserDefaults.standard.stringArray(forKey: defaultsKey) ?? []
    }

    private static func normalizePath(_ path: String) -> String {
        var p = path.trimmingCharacters(in: .whitespacesAndNewlines)
        while p.count > 1 && p.hasSuffix("/") { p.removeLast() }
        if p.hasPrefix("/var/") { p = "/private" + p }
        return p
    }

    private static func extractPath(from token: String) -> String? {
        guard let last = token.split(separator: ";").last else { return nil }
        let p = String(last).trimmingCharacters(in: .whitespacesAndNewlines)
        return p.hasPrefix("/") ? p : nil
    }

    @discardableResult
    static func consumeSavedTokens() -> [String] {
        let saved = savedTokens
        guard !saved.isEmpty else { return activeTokenPaths }
        var okRoots: Set<String> = []
        for raw in saved {
            if hd_consume_token(raw) >= 0, let p = extractPath(from: raw) {
                okRoots.insert(normalizePath(p))
            }
        }
        lock.lock()
        consumedRoots.formUnion(okRoots)
        let all = consumedRoots.sorted()
        lock.unlock()
        return all
    }

    @discardableResult
    static func importTokens(_ raw: String) -> (consumed: Int, paths: [String]) {
        let candidates = raw
            .components(separatedBy: .newlines)
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
        var valid = savedTokens
        var count = 0
        var added: [String] = []
        for tok in candidates {
            if hd_consume_token(tok) >= 0 {
                count += 1
                if let p = extractPath(from: tok) {
                    let norm = normalizePath(p)
                    lock.lock()
                    consumedRoots.insert(norm)
                    lock.unlock()
                    added.append(norm)
                }
                if !valid.contains(tok) { valid.append(tok) }
            }
        }
        if count > 0 {
            UserDefaults.standard.set(valid, forKey: defaultsKey)
            NotificationCenter.default.post(name: .battLabSandboxTokenUpdated, object: nil)
        }
        return (count, added)
    }

    static func clearImportedTokens() {
        UserDefaults.standard.removeObject(forKey: defaultsKey)
        lock.lock()
        consumedRoots.removeAll()
        lock.unlock()
    }
}

final class PowerlogReader {
    static let crashReporterDir = "/private/var/mobile/Library/Logs/CrashReporter"

    struct LoadOutcome {
        let report: BatteryReport?
        let error: String?
        let logs: [String]
    }

    static func loadFromSystem() -> LoadOutcome {
        var logs: [String] = []
        func log(_ s: String) { logs.append(s) }

        #if targetEnvironment(simulator)
        return LoadOutcome(report: simulatorSampleReport(), error: nil, logs: ["simulator sample data"])
        #endif

        let fm = FileManager.default
        if let info = hd_signing_info() as? [String: Any], let summary = info["summary"] as? String {
            log("signing: \(summary)")
        }

        if !fm.isReadableFile(atPath: crashReporterDir) {
            let res = hd_grant_path("/private/var/mobile/Library") as? [String: Any]
            if res?["ok"] as? Bool == true {
                log("grant ok: /private/var/mobile/Library")
            } else {
                let err = (res?["detail"] as? String) ?? "unknown"
                log("grant failed: \(err)")
                return LoadOutcome(report: nil, error: PowerlogError.accessDenied(err).localizedDescription, logs: logs)
            }
        } else {
            log("direct read available")
        }

        if let report = scanCrashReporter(log: log) {
            return LoadOutcome(report: report, error: nil, logs: logs)
        }

        return LoadOutcome(
            report: nil,
            error: PowerlogError.noDatabase(L("未找到 Analytics 电池分析日志（请确认「设置 → 隐私与安全性 → 分析与改进 → 共享 iPhone 分析」已开启至少 1 天，或用下方按钮手动导入）")).localizedDescription,
            logs: logs
        )
    }

    static func loadFromImportedFile(_ url: URL) -> LoadOutcome {
        var logs: [String] = ["import: \(url.lastPathComponent)"]
        let accessed = url.startAccessingSecurityScopedResource()
        defer { if accessed { url.stopAccessingSecurityScopedResource() } }

        guard let m = extractAnalyticsBatteryMetrics(atPath: url.path) else {
            return LoadOutcome(report: nil, error: L("未在导入文件中找到电池数据"), logs: logs)
        }
        let report = buildReport(latest: m, latestDate: Date(), sourceName: url.lastPathComponent, daysCount: 1, samples: [])
        return LoadOutcome(report: report, error: nil, logs: logs)
    }

    private static func scanCrashReporter(log: (String) -> Void) -> BatteryReport? {
        let fm = FileManager.default
        let dirs = [
            crashReporterDir,
            (crashReporterDir as NSString).appendingPathComponent("Retired"),
        ]
        var analyticsFiles: [String] = []

        for dir in dirs {
            if let entries = try? fm.contentsOfDirectory(atPath: dir) {
                let matched = entries.filter {
                    $0.hasPrefix("Analytics-20") && ($0.contains(".ips") || $0.hasSuffix(".synced"))
                }
                log("\(dir): \(matched.count) daily Analytics")
                for e in matched {
                    analyticsFiles.append((dir as NSString).appendingPathComponent(e))
                }
            }
        }
        guard !analyticsFiles.isEmpty else { return nil }

        analyticsFiles.sort { ($0 as NSString).lastPathComponent < ($1 as NSString).lastPathComponent }
        let recentFiles = Array(analyticsFiles.suffix(45))

        let t0 = CFAbsoluteTimeGetCurrent()
        var results = Array<AnalyticsMetrics?>(repeating: nil, count: recentFiles.count)
        let lock = NSLock()
        DispatchQueue.concurrentPerform(iterations: recentFiles.count) { idx in
            let parsed = extractAnalyticsBatteryMetrics(atPath: recentFiles[idx])
            lock.lock()
            results[idx] = parsed
            lock.unlock()
        }
        let elapsedMs = Int((CFAbsoluteTimeGetCurrent() - t0) * 1000)
        log("parsed \(recentFiles.count) files in \(elapsedMs) ms")

        let df = DateFormatter()
        df.dateFormat = "yyyy-MM-dd"
        df.locale = Locale(identifier: "en_US_POSIX")

        var byDay: [String: (Date, String, AnalyticsMetrics)] = [:]
        for (idx, path) in recentFiles.enumerated() {
            guard let m = results[idx] else { continue }
            let name = (path as NSString).lastPathComponent
            let comps = name.split(separator: "-")
            let dayKey = comps.count >= 4 ? "\(comps[1])-\(comps[2])-\(comps[3])" : name
            let date = (comps.count >= 4 ? df.date(from: dayKey) : nil) ?? Date()
            byDay[dayKey] = (date, name, m)
        }

        let sortedDays = byDay.keys.sorted()
        var samples: [BatterySample] = []
        var latestMetrics: AnalyticsMetrics?
        var latestDate = Date()
        var latestName = ""

        for day in sortedDays {
            guard let (date, name, m) = byDay[day] else { continue }
            latestMetrics = m
            latestDate = date
            latestName = name
            samples.append(BatterySample(
                date: date,
                nominalMah: m.nominalCapacity.map(Double.init),
                rawMaxMah: m.rawMaxCapacity.map(Double.init),
                level: m.maxCapacityPercent,
                avgTempC: m.avgTempC,
                maxTempC: m.maxTempC,
                minTempC: m.minTempC,
                cycleCount: m.cycleCount,
                dailyMinSoc: m.dailyMinSoc,
                dailyMaxSoc: m.dailyMaxSoc
            ))
        }

        guard let latest = latestMetrics else { return nil }
        log("matched \(samples.count) days · cycle=\(latest.cycleCount ?? -1) · Ra=\(latest.weightedRa ?? -1)mΩ")
        return buildReport(latest: latest, latestDate: latestDate, sourceName: latestName, daysCount: samples.count, samples: samples)
    }

    private static func buildReport(
        latest m: AnalyticsMetrics,
        latestDate: Date,
        sourceName: String,
        daysCount: Int,
        samples: [BatterySample]
    ) -> BatteryReport {
        var designWasInferred = false
        let inferredDesign: Int? = {
            if let d = m.designCapacity, d > 0 { return d }
            designWasInferred = true
            if let nom = m.nominalCapacity, let pct = m.maxCapacityPercent, pct > 10 {
                return Int((Double(nom) / (pct / 100.0)).rounded())
            }
            return m.maxFCC
        }()

        return BatteryReport(
            sourceName: sourceName,
            daysCount: daysCount,
            timestamp: latestDate,
            cycleCount: m.cycleCount,
            designCapacity: inferredDesign,
            designInferred: designWasInferred,
            nominalCapacity: m.nominalCapacity,
            rawMaxCapacity: m.rawMaxCapacity,
            systemHealthPercent: m.maxCapacityPercent,
            maxFCC: m.maxFCC,
            minFCC: m.minFCC,
            nccMax: m.nccMax,
            nccMin: m.nccMin,
            qmaxCell0: m.qmaxCell0,
            maxQmax: m.maxQmax,
            minQmax: m.minQmax,
            cycleCountLastQmax: m.cycleCountLastQmax,
            chemID: m.chemID,
            gasGaugeFW: m.gasGaugeFW,
            weekMfd: m.weekMfd,
            batterySerialChanged: m.batterySerialChanged,
            lifetimeUPOCount: m.lifetimeUPOCount,
            kioskHighSocDays: m.kioskHighSocDays,
            safetyEventTotal: m.safetyEventTotal,
            safetyEventCount: m.safetyEventCount,
            weightedRa: m.weightedRa,
            chemicalWeightedRa: m.chemicalWeightedRa,
            raTable: m.raTable,
            maxPackVoltageMV: m.maxPackVoltageMV,
            minPackVoltageMV: m.minPackVoltageMV,
            maxChargeCurrentMA: m.maxChargeCurrentMA,
            maxDischargeCurrentMA: m.maxDischargeCurrentMA,
            avgTempC: m.avgTempC,
            maxTempC: m.maxTempC,
            minTempC: m.minTempC,
            totalOperatingHours: m.totalOperatingHours,
            dailyMaxSoc: m.dailyMaxSoc,
            dailyMinSoc: m.dailyMinSoc,
            temperatureSamples: m.temperatureSamples,
            samples: samples,
            rawTelemetry: m.rawItems
        )
    }

    // MARK: - Fast Zero-Copy Byte Scanner

    private struct AnalyticsMetrics {
        var cycleCount: Int?
        var designCapacity: Int?
        var nominalCapacity: Int?
        var rawMaxCapacity: Int?
        var maxCapacityPercent: Double?
        var maxFCC: Int?
        var minFCC: Int?
        var nccMax: Int?
        var nccMin: Int?
        var qmaxCell0: Int?
        var maxQmax: Int?
        var minQmax: Int?
        var cycleCountLastQmax: Int?
        var chemID: Int?
        var gasGaugeFW: Int?
        var weekMfd: Int?
        var batterySerialChanged: Int?
        var lifetimeUPOCount: Int?
        var kioskHighSocDays: Int?
        var safetyEventTotal = 0
        var safetyEventCount = 0
        var weightedRa: Int?
        var chemicalWeightedRa: Int?
        var raTable: [RaPoint] = []
        var maxPackVoltageMV: Int?
        var minPackVoltageMV: Int?
        var maxChargeCurrentMA: Int?
        var maxDischargeCurrentMA: Int?
        var avgTempC: Double?
        var maxTempC: Double?
        var minTempC: Double?
        var totalOperatingHours: Int?
        var dailyMaxSoc: Int?
        var dailyMinSoc: Int?
        var temperatureSamples: Int?
        var rawItems: [BatteryReport.RawTelemetryItem] = []
    }

    private static let needleCycle = Data("last_value_CycleCount".utf8)
    private static let needleNominal = Data("last_value_NominalChargeCapacity".utf8)
    private static let newlineByte: UInt8 = 0x0A

    private static func normTemp(_ raw: Double?) -> Double? {
        guard let t = raw else { return nil }
        if t > 2000 { return t / 100.0 }
        if t > 100 { return t / 10.0 }
        return t
    }

    private static func extractAnalyticsBatteryMetrics(atPath path: String) -> AnalyticsMetrics? {
        guard let data = try? Data(contentsOf: URL(fileURLWithPath: path), options: .mappedIfSafe) else {
            return nil
        }
        var m = AnalyticsMetrics()
        var found = false
        var rawDict: [String: String] = [:]
        var searchStart = data.startIndex

        while searchStart < data.endIndex {
            let range = data.range(of: needleCycle, in: searchStart..<data.endIndex)
                ?? data.range(of: needleNominal, in: searchStart..<data.endIndex)
            guard let hit = range else { break }

            var lineStart = hit.lowerBound
            while lineStart > data.startIndex && data[data.index(before: lineStart)] != newlineByte {
                lineStart = data.index(before: lineStart)
            }
            var lineEnd = hit.upperBound
            while lineEnd < data.endIndex && data[lineEnd] != newlineByte {
                lineEnd = data.index(after: lineEnd)
            }
            searchStart = lineEnd < data.endIndex ? data.index(after: lineEnd) : data.endIndex

            let lineData = data.subdata(in: lineStart..<lineEnd)
            guard let obj = try? JSONSerialization.jsonObject(with: lineData) as? [String: Any] else { continue }
            let payload = (obj["message"] as? [String: Any]) ?? obj

            func intVal(_ keys: [String]) -> Int? {
                for k in keys {
                    if let n = payload[k] as? NSNumber { return n.intValue }
                }
                return nil
            }
            func dblVal(_ keys: [String]) -> Double? {
                for k in keys {
                    if let n = payload[k] as? NSNumber { return n.doubleValue }
                }
                return nil
            }

            if let v = intVal(["last_value_CycleCount"]) { m.cycleCount = v; found = true }
            if let v = intVal(["last_value_DesignCapacity"]) { m.designCapacity = v; found = true }
            if let v = intVal(["last_value_NominalChargeCapacity"]) { m.nominalCapacity = v; found = true }
            if let v = intVal(["last_value_AppleRawMaxCapacity"]) { m.rawMaxCapacity = v; found = true }
            if let v = dblVal(["last_value_MaximumCapacityPercent"]) { m.maxCapacityPercent = v; found = true }
            if let v = intVal(["last_value_MaximumFCC"]) { m.maxFCC = v }
            if let v = intVal(["last_value_MinimumFCC"]) { m.minFCC = v }
            if let v = intVal(["last_value_NCCMax"]) { m.nccMax = v }
            if let v = intVal(["last_value_NCCMin"]) { m.nccMin = v }
            if let v = intVal(["last_value_QmaxCell0"]) { m.qmaxCell0 = v }
            if let v = intVal(["last_value_MaximumQmax"]) { m.maxQmax = v }
            if let v = intVal(["last_value_MinimumQmax"]) { m.minQmax = v }
            if let v = intVal(["last_value_CycleCountLastQmax"]) { m.cycleCountLastQmax = v }
            if let v = intVal(["last_value_ChemID", "ChemID"]) { m.chemID = v }
            if let v = intVal(["last_value_GasGaugeFirmwareVersion"]) { m.gasGaugeFW = v }
            if let v = intVal(["last_value_WeekMfd"]) { m.weekMfd = v }
            if let v = intVal(["last_value_BatterySerialChanged"]) { m.batterySerialChanged = v }
            if let v = intVal(["last_value_LifetimeUPOCount"]) { m.lifetimeUPOCount = v }
            if let v = intVal(["last_value_KioskModeHighSocDays"]) { m.kioskHighSocDays = v }
            if let v = intVal(["last_value_WeightedRa"]) { m.weightedRa = v }
            if let v = intVal(["last_value_ChemicalWeightedRa"]) { m.chemicalWeightedRa = v }
            if let v = intVal(["last_value_MaximumPackVoltage"]) { m.maxPackVoltageMV = v }
            if let v = intVal(["last_value_MinimumPackVoltage"]) { m.minPackVoltageMV = v }
            if let v = intVal(["last_value_MaximumChargeCurrent"]) { m.maxChargeCurrentMA = v }
            if let v = intVal(["last_value_MaximumDischargeCurrent"]) { m.maxDischargeCurrentMA = v }
            if let v = normTemp(dblVal(["last_value_AverageTemperature"])) { m.avgTempC = v }
            if let v = normTemp(dblVal(["last_value_MaximumTemperature", "last_value_MaximumPackTemperature"])) { m.maxTempC = v }
            if let v = normTemp(dblVal(["last_value_MinimumTemperature", "last_value_MinimumPackTemperature"])) { m.minTempC = v }
            if let v = intVal(["last_value_TotalOperatingTime"]) { m.totalOperatingHours = v }
            if let v = intVal(["last_value_DailyMaxSoc"]) { m.dailyMaxSoc = v }
            if let v = intVal(["last_value_DailyMinSoc"]) { m.dailyMinSoc = v }
            if let v = intVal(["last_value_TemperatureSamples"]) { m.temperatureSamples = v }

            // Parse RaTable_1 ... RaTable_15 (skip extreme cutoff bucket #15 when charting if desired)
            var ra: [RaPoint] = []
            for idx in 1...15 {
                if let v = intVal(["last_value_RaTable_\(idx)"]) {
                    ra.append(RaPoint(id: idx, resistanceMOhm: v))
                }
            }
            if !ra.isEmpty { m.raTable = ra }

            // Parse SafetyEvent0 ... SafetyEvent18
            var seTotal = 0
            var seCount = 0
            for idx in 0...18 {
                if let v = intVal(["last_value_SafetyEvent\(idx)"]) {
                    seTotal += v
                    seCount += 1
                }
            }
            if seCount > 0 {
                m.safetyEventTotal = seTotal
                m.safetyEventCount = seCount
            }

            for (k, val) in payload where !(val is NSNull) {
                let cleanKey = k.hasPrefix("last_value_") ? String(k.dropFirst("last_value_".count)) : k
                rawDict[cleanKey] = "\(val)"
            }
            if m.cycleCount != nil && m.nominalCapacity != nil { break }
        }

        m.rawItems = rawDict.keys.sorted().map { BatteryReport.RawTelemetryItem(key: $0, value: rawDict[$0] ?? "") }
        return found ? m : nil
    }

    #if targetEnvironment(simulator)
    /// 仅模拟器：用真实字段 + 合成多天序列填充界面，便于预览 / 截图。真机包不含此路径。
    static func simulatorSampleReport() -> BatteryReport {
        var m = AnalyticsMetrics()
        m.cycleCount = 154
        m.nominalCapacity = 5439
        m.rawMaxCapacity = 5506
        m.maxCapacityPercent = 101
        m.maxFCC = 5552
        m.minFCC = 5320
        m.nccMax = 5506
        m.nccMin = 5363
        m.qmaxCell0 = 5604
        m.maxQmax = 5608
        m.minQmax = 5507
        m.cycleCountLastQmax = 113
        m.chemID = 1019783217
        m.gasGaugeFW = 209210031
        m.weekMfd = 632
        m.batterySerialChanged = 0
        m.lifetimeUPOCount = 0
        m.kioskHighSocDays = 0
        m.safetyEventTotal = 0
        m.safetyEventCount = 19
        m.weightedRa = 40
        m.chemicalWeightedRa = 40
        m.raTable = [30, 28, 27, 29, 38, 47, 63, 57, 54, 53, 64, 62, 75, 324, 4602]
            .enumerated().map { RaPoint(id: $0.offset + 1, resistanceMOhm: $0.element) }
        m.maxPackVoltageMV = 4517
        m.minPackVoltageMV = 3193
        m.maxChargeCurrentMA = 11801
        m.maxDischargeCurrentMA = -8586
        m.avgTempC = 35
        m.maxTempC = 57.7
        m.minTempC = 18.1
        m.totalOperatingHours = 2069
        m.dailyMaxSoc = 100
        m.dailyMinSoc = 3
        m.temperatureSamples = 7450380

        let raw: [(String, String)] = [
            ("CycleCount", "154"), ("NominalChargeCapacity", "5439"), ("AppleRawMaxCapacity", "5506"),
            ("MaximumCapacityPercent", "101"), ("MaximumFCC", "5552"), ("MinimumFCC", "5320"),
            ("QmaxCell0", "5604"), ("BatterySerialChanged", "0"), ("LifetimeUPOCount", "0"),
            ("KioskModeHighSocDays", "0"), ("WeightedRa", "40"), ("WeekMfd", "632"),
            ("MaximumChargeCurrent", "11801"), ("MaximumDischargeCurrent", "-8586"),
            ("MaximumPackVoltage", "4517"), ("MinimumPackVoltage", "3193"),
            ("MaximumTemperature", "577"), ("MinimumTemperature", "181"), ("TotalOperatingTime", "2069"),
        ]
        m.rawItems = raw.sorted { $0.0 < $1.0 }.map { BatteryReport.RawTelemetryItem(key: $0.0, value: $0.1) }

        var samples: [BatterySample] = []
        let cal = Calendar.current
        for i in stride(from: 11, through: 0, by: -1) {
            let date = cal.date(byAdding: .day, value: -i, to: Date()) ?? Date()
            let ncc = 5455.0 - Double(11 - i) * 1.4
            let minSoc = [8, 12, 5, 20, 3, 15, 25, 9, 18, 6, 22, 14][i]
            let maxSoc = [96, 100, 92, 100, 88, 100, 95, 100, 90, 100, 97, 100][i]
            samples.append(BatterySample(
                date: date, nominalMah: ncc, rawMaxMah: ncc + 60, level: 101,
                avgTempC: 35, maxTempC: 57.7, minTempC: 18.1, cycleCount: 154 - i,
                dailyMinSoc: minSoc, dailyMaxSoc: maxSoc))
        }

        return buildReport(latest: m, latestDate: Date(), sourceName: "SampleData", daysCount: samples.count, samples: samples)
    }
    #endif
}
