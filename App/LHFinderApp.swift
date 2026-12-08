import SwiftUI
import AppKit

@main
struct LHFinderApp: App {
    @StateObject private var state = AppState()

    var body: some Scene {
        WindowGroup("LHFinder") {
            ContentView()
                .environmentObject(state)
                .frame(minWidth: 980, minHeight: 640)
        }
        .windowStyle(.titleBar)

        MenuBarExtra("LHFinder", systemImage: "tray.full") {
            Text("Khay tạm: \(state.tray.count) mục")
            Divider()
            Button("Chụp vùng màn hình vào clipboard") {
                Tools.screenshotToClipboard()
            }
            Button("Tạo file ghi chú mới…") {
                state.createNote()
            }
            Divider()
            Button("Thoát LHFinder") {
                NSApplication.shared.terminate(nil)
            }
        }
    }
}
