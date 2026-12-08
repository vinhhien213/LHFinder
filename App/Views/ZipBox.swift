import SwiftUI
import AppKit
import FileOps

/// Compress files into a ZIP, or extract a ZIP into a folder. Never overwrites.
struct ZipBox: View {
    @EnvironmentObject private var state: AppState
    @State private var busy = false

    var body: some View {
        GroupBox("ZIP: nén và giải nén") {
            HStack {
                Button("Nén file hoặc thư mục…", systemImage: "doc.zipper") { compress() }
                Button("Giải nén ZIP…", systemImage: "arrow.up.bin") { extract() }
                if busy { ProgressView().controlSize(.small) }
            }
            .disabled(busy)
            .padding(8)
        }
    }

    private func compress() {
        let items = FilePicker.files(message: "Chọn các file hoặc thư mục cần nén")
        guard !items.isEmpty else { return }
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.zip]
        panel.nameFieldStringValue = (items.count == 1 ? items[0].deletingPathExtension().lastPathComponent : "Archive") + ".zip"
        guard panel.runModal() == .OK, let output = panel.url else { return }
        run(success: "Đã nén thành \(output.lastPathComponent).") {
            if FileManager.default.fileExists(atPath: output.path) { try FileManager.default.trashItem(at: output, resultingItemURL: nil) }
            try ZipArchiver.compress(items, to: output)
            NSWorkspace.shared.activateFileViewerSelecting([output])
        }
    }

    private func extract() {
        guard let zip = FilePicker.files(types: [.zip], message: "Chọn file ZIP").first else { return }
        let folder = zip.deletingLastPathComponent().appendingPathComponent(zip.deletingPathExtension().lastPathComponent)
        guard !FileManager.default.fileExists(atPath: folder.path) else {
            state.status = "Thư mục \(folder.lastPathComponent) đã tồn tại; đổi tên hoặc xóa nó trước."
            return
        }
        run(success: "Đã giải nén vào \(folder.lastPathComponent).") {
            try ZipArchiver.extract(zip, to: folder)
            NSWorkspace.shared.activateFileViewerSelecting([folder])
        }
    }

    private func run(success: String, _ work: @escaping () throws -> Void) {
        busy = true
        Task {
            defer { busy = false }
            do { try await Task.detached { try work() }.value; state.status = success }
            catch { state.status = error.localizedDescription }
        }
    }
}
