// SPDX-License-Identifier: GPL-3.0-only
import SwiftUI

struct RawDataView: View {
    @ObservedObject var vm: BatteryViewModel
    @State private var query = ""
    @State private var copied = false

    var body: some View {
        Group {
            if let report = vm.report, !report.rawTelemetry.isEmpty {
                list(report)
            } else {
                ContentUnavailableView(
                    "暂无原始数据",
                    systemImage: "curlybraces",
                    description: Text("成功读取系统分析日志后，这里会列出全部电池原始字段。")
                )
            }
        }
        .navigationTitle("原始数据")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func list(_ report: BatteryReport) -> some View {
        let items = filtered(report.rawTelemetry)

        return List {
            Section {
                if items.isEmpty {
                    Text("没有匹配的字段")
                        .foregroundStyle(.secondary)
                } else {
                    ForEach(items) { item in
                        HStack(alignment: .firstTextBaseline, spacing: 12) {
                            Text(item.key)
                                .font(.footnote.monospaced())
                                .foregroundStyle(.secondary)
                            Spacer(minLength: 12)
                            Text(item.value)
                                .font(.footnote.monospacedDigit())
                                .multilineTextAlignment(.trailing)
                                .textSelection(.enabled)
                        }
                    }
                }
            } header: {
                Text(Lf("%lld / %lld 个字段", items.count, report.rawTelemetry.count))
            } footer: {
                Text("字段来自日志里的 last_value_* 键；点按数值可选中，右上角可一次复制全部。")
            }
        }
        .listStyle(.insetGrouped)
        .searchable(text: $query, prompt: "搜索字段名或数值")
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    UIPasteboard.general.string = report.rawTelemetry
                        .map { "\($0.key)=\($0.value)" }
                        .joined(separator: "\n")
                    copied = true
                    DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) { copied = false }
                } label: {
                    Image(systemName: copied ? "checkmark" : "doc.on.doc")
                }
                .accessibilityLabel("复制全部字段")
            }
        }
    }

    private func filtered(_ items: [BatteryReport.RawTelemetryItem]) -> [BatteryReport.RawTelemetryItem] {
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !q.isEmpty else { return items }
        return items.filter {
            $0.key.lowercased().contains(q) || $0.value.lowercased().contains(q)
        }
    }
}
