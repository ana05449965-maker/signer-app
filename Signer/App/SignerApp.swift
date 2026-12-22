import SwiftUI

@main
struct SignerApp: App {
    @StateObject private var state = AppState()
    @StateObject private var installer = LocalInstallServer()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(state)
                .environmentObject(installer)
                .environment(\.layoutDirection, .rightToLeft)
        }
    }
}
