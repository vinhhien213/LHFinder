import SwiftUI
import AppKit
import ProductivityKit

/// The menu bar launcher: open any tool in the main window, quick Keep Awake, recent snippets.
struct MenuBarContent: View {
    @EnvironmentObject private var state: AppState
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        Text("Khay tạm: \(state.tray.count) mục")
        Divider()
        ForEach(AppSection.allCases.filter { $0 != .dashboard }) { section in
            Button(LocalizedStringKey(section.rawValue), systemImage: section.icon) { open(section) }
        }
        Divider()
        Menu("Giữ máy thức", systemImage: "moon.zzz") {
            ForEach([30, 60, 120], id: \.self) { minutes in
                Button("\(minutes) phút") { state.productivity.keepAwake(minutes: minutes) }
            }
            Button("Mãi mãi") { state.productivity.keepAwake(minutes: nil) }
            Button("Tắt") { state.productivity.stopKeepAwake() }.disabled(!state.productivity.isAwake)
        }
        Button("Xem trước cửa sổ đang mở", systemImage: "macwindow.on.rectangle") { state.switcher.toggleAll() }
        Toggle("Xem trước cửa sổ khi rê chuột vào icon Dock", isOn: Binding(get: { state.dockPreview.isOn }, set: { state.dockPreview.setOn($0) }))
        Menu("Lấy file đang chọn trong Finder", systemImage: "cursorarrow.click.2") {
            Button("Đổi tên hàng loạt…") { state.useFinderSelection(for: .rename); openMain() }
            Button("Copy To…") { state.useFinderSelection(for: .copy); openMain() }
            Button("Move To…") { state.useFinderSelection(for: .move); openMain() }
            Button("Thêm vào Khay tạm") { state.useFinderSelection(for: .tray); openMain() }
            Button("Xem trước") { state.useFinderSelection(for: .preview); openMain() }
        }
        Button("Chép chữ từ ảnh đang chọn trong Finder", systemImage: "text.viewfinder") { state.copyTextFromFinderImages() }
        Toggle("Cut/Paste file trong Finder (⌘X, ⌘V)", isOn: Binding(get: { state.cutPasteEnabled }, set: { state.setCutPasteEnabled($0) }))
        if state.cutBuffer.count > 0 { Text("Đã cắt \(state.cutBuffer.count) mục") }
        Menu("Xếp cửa sổ đang mở", systemImage: "rectangle.split.2x2") {
            ForEach(WindowLayout.allCases, id: \.self) { layout in
                Button(LocalizedStringKey(layout.title)) {
                    do { try WindowMover.place(layout) } catch { state.status = error.localizedDescription }
                }
            }
        }
        Toggle("Kéo cửa sổ vào cạnh để xếp (Snap Areas)", isOn: Binding(get: { state.snapAreas.isOn }, set: { state.snapAreas.setOn($0) }))
        Toggle("Ẩn icon thanh menu sau mũi tên (kéo icon sang trái vạch ngăn)", isOn: Binding(get: { state.menuBarHider.isOn }, set: { state.menuBarHider.setOn($0) }))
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

    private func openMain() {
        openWindow(id: "main")
        NSApp.activate(ignoringOtherApps: true)
    }

    private func open(_ section: AppSection) {
        state.section = section
        openWindow(id: "main")
        NSApp.activate(ignoringOtherApps: true)
    }
}

extension WindowLayout {
    var title: String {
        switch self {
        case .leftHalf: return "Nửa trái"
        case .rightHalf: return "Nửa phải"
        case .topHalf: return "Nửa trên"
        case .bottomHalf: return "Nửa dưới"
        case .topLeft: return "Góc trên trái"
        case .topRight: return "Góc trên phải"
        case .bottomLeft: return "Góc dưới trái"
        case .bottomRight: return "Góc dưới phải"
        case .leftThird: return "Một phần ba trái"
        case .centerThird: return "Một phần ba giữa"
        case .rightThird: return "Một phần ba phải"
        case .maximize: return "Phóng to"
        case .center: return "Căn giữa"
        }
    }
}
