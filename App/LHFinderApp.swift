import SwiftUI
import AppKit

@main
struct LHFinderApp: App {
    @StateObject private var state = AppState()

    var body: some Scene {
        WindowGroup("LHFinder", id: "main") {
            ContentView()
                .environmentObject(state)
                .frame(minWidth: 980, minHeight: 640)
                .onOpenURL { state.handle(url: $0) }
        }
        .windowStyle(.titleBar)

        MenuBarExtra("LHFinder", systemImage: "tray.full") {
            MenuBarContent().environmentObject(state)
        }
    }
}
