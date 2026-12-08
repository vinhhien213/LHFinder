import SwiftUI
import AppKit

/// The menu bar launcher: open any tool in the main window, quick Keep Awake, recent snippets.
struct MenuBarContent: View {
    @EnvironmentObject private var state: AppState
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        Text("Khay tạm: \(state.tray.count) mục")
        Divider()
        ForEach(AppSection.allCases.filter { $0 != .dashboard }) { section in
            Button(section.rawValue, systemImage: section.icon) { open(section) }
        }
        Divider()
        Menu("Giữ máy thức", systemImage: "moon.zzz") {
            ForEach([30, 60, 120], id: \.self) { minutes in
                Button("\(minutes) phút") { state.productivity.keepAwake(minutes: minutes) }
            }
            Button("Mãi mãi") { state.productivity.keepAwake(minutes: nil) }
            Button("Tắt") { state.productivity.stopKeepAwake() }.disabled(!state.productivity.isAwake)
        }
        if !state.productivity.snippets.isEmpty {
            Menu("Snippets", systemImage: "text.quote") {
                ForEach(state.productivity.snippets.prefix(15)) { snippet in
                    Button(snippet.title) { state.productivity.copy(snippet) }
                }
            }
        }
        Divider()
        Button("Chụp vùng màn hình vào clipboard") { Tools.screenshotToClipboard() }
        Button("Tạo file ghi chú mới…") { state.createNote() }
        Divider()
        Button("Thoát LHFinder") { NSApplication.shared.terminate(nil) }
    }

    private func open(_ section: AppSection) {
        state.section = section
        openWindow(id: "main")
        NSApp.activate(ignoringOtherApps: true)
    }
}
