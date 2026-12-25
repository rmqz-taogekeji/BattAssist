// SPDX-License-Identifier: GPL-3.0-only
import SwiftUI

// MARK: - 卡片容器

struct CardBox<Content: View>: View {
    private let content: Content

    init(@ViewBuilder content: () -> Content) {
        self.content = content()
    }

    var body: some View {
        content
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                Color(uiColor: .secondarySystemGroupedBackground),
                in: RoundedRectangle(cornerRadius: 20, style: .continuous)
            )
    }
}

// MARK: - 指标磁贴

struct MetricTile: View {
    let icon: String
    let tint: Color
    let title: LocalizedStringKey
    let value: String
    let unit: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Image(systemName: icon)
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(tint)
                .frame(width: 34, height: 34)
                .background(tint.opacity(0.12), in: Circle())

            Text(title)
                .font(.caption)
                .foregroundStyle(.secondary)

            HStack(alignment: .firstTextBaseline, spacing: 3) {
                Text(value)
                    .font(.title2.weight(.semibold))
                    .monospacedDigit()
                    .minimumScaleFactor(0.65)
                    .lineLimit(1)
                if let unit {
                    Text(unit)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            Color(uiColor: .secondarySystemGroupedBackground),
            in: RoundedRectangle(cornerRadius: 20, style: .continuous)
        )
        .accessibilityElement(children: .combine)
    }
}

// MARK: - 行

struct InfoRow: View {
    let title: LocalizedStringKey
    let value: String?

    private var isEmpty: Bool {
        value == nil || value == "--"
    }

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 12) {
            Text(title)
            Spacer(minLength: 12)
            Text(value ?? "--")
                .foregroundStyle(isEmpty ? Color.secondary : Color.primary)
                .multilineTextAlignment(.trailing)
                .monospacedDigit()
        }
        .accessibilityElement(children: .combine)
    }
}

// MARK: - 刷新按钮

struct RefreshButton: View {
    @ObservedObject var vm: BatteryViewModel

    var body: some View {
        Button {
            Task { await vm.refresh() }
        } label: {
            if vm.loading {
                ProgressView()
            } else {
                Image(systemName: "arrow.clockwise")
            }
        }
        .disabled(vm.loading)
        .accessibilityLabel("刷新电池数据")
    }
}

// MARK: - 格式化工具

enum BatteryFormat {
    static func mAh(_ v: Int?) -> String? {
        guard let v else { return nil }
        return "\(v) mAh"
    }

    static func percent(_ v: Double?) -> String? {
        guard let v else { return nil }
        return String(format: "%.0f%%", v)
    }

    static func temp(_ v: Double?) -> String? {
        guard let v else { return nil }
        return String(format: "%.1f°C", v)
    }

    static func voltage(_ mv: Int?) -> String? {
        guard let mv, mv > 0 else { return nil }
        let v = Double(mv) > 20000 ? Double(mv) / 1_000_000.0 : Double(mv) / 1000.0
        guard v >= 1.5, v <= 30 else { return nil }
        return String(format: "%.3f V", v)
    }

    static func current(_ ma: Int?) -> String? {
        guard let ma, ma != 0 else { return nil }
        return "\(abs(ma)) mA"
    }

    static func watts(_ w: Double?) -> String? {
        guard let w, w > 0 else { return nil }
        return String(format: "%.1f W", w)
    }

    static func hours(_ h: Int?) -> String? {
        guard let h, h > 0 else { return nil }
        if h >= 24 {
            return Lf("%lld 小时（%.1f 天）", h, Double(h) / 24.0)
        }
        return Lf("%lld 小时", h)
    }

    static func week(_ w: Int?) -> String? {
        guard let w, w > 0 else { return nil }
        let yy = w / 100
        let year = yy < 20 ? 2020 + yy : 2000 + yy
        return Lf("%lld 年第 %lld 周", year, w % 100)
    }

    static func resistance(_ r: Int?) -> String? {
        guard let r else { return nil }
        return "\(r) mΩ"
    }
}
