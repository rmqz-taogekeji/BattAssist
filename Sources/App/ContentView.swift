// SPDX-License-Identifier: GPL-3.0-only
import Combine
import SwiftUI

struct ContentView: View {
    @StateObject private var vm = BatteryViewModel()
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        TabView {
            OverviewView(vm: vm)
                .tabItem { Label("概览", systemImage: "battery.100percent") }

            DetailsView(vm: vm)
                .tabItem { Label("详情", systemImage: "list.bullet.rectangle") }

            HistoryView(vm: vm)
                .tabItem { Label("历史记录", systemImage: "clock.arrow.circlepath") }

            AboutView()
                .tabItem { Label("关于", systemImage: "info.circle") }
        }
        .tint(.green)
        .task {
            await vm.loadIfNeeded()
            vm.recordHistoryIfNeeded()
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active {
                vm.recordHistoryIfNeeded()
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: .battLabSandboxTokenUpdated)) { _ in
            Task { await vm.refresh() }
        }
    }
}
