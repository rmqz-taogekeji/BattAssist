// SPDX-License-Identifier: GPL-3.0-only
import SwiftUI

@main
struct BattAssistApp: App {
    init() {
        _ = SandboxTokenStore.consumeSavedTokens()
    }

    var body: some Scene {
        WindowGroup {
            ContentView()
        }
    }
}
