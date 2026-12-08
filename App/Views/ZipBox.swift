import SwiftUI
import AppKit
import FileOps
import Core
import UniformTypeIdentifiers

/// Compress files into a ZIP, or extract a ZIP into a folder. Never overwrites.
struct ZipBox: View {
    @EnvironmentObject private var state: AppState
    @State private var busy = false

    var body: some View {
        GroupBox("ZIP và 7z: nén và giải nén") {
            HStack {
                Button("Nén file hoặc thư mục…", systemImage: "doc.zipper") { compress() }
                Button("Nén thành 7z…", systemImage: "doc.zipper") { compress(sevenZip: true) }
                Button("Giải nén ZIP hoặc 7z…", systemImage: "arrow.up.bin") { extract() }
                if busy { ProgressView().controlSize(.small) }
            }
            .disabled(busy)
            .padding(8)
        }
    }

    private func compress(sevenZip: Bool = false) {
        let items = FilePicker.files(message: "Chọn các file hoặc thư mục cần nén")
        guard !items.isEmpty else { return }
        let panel = NSSavePanel()
        panel.allowedContentTypes = sevenZip ? [UTType(filenameExtension: "7z")].compactMap { $0 } : [.zip]
        panel.nameFieldStringValue = (items.count == 1 ? items[0].deletingPathExtension().lastPathComponent : "Archive") + (sevenZip ? ".7z" : ".zip")
        guard panel.runModal() == .OK, let output = panel.url else { return }
        run(success: "Đã nén thành \(output.lastPathComponent).") {
            if FileManager.default.fileExists(atPath: output.path) { try FileManager.default.trashItem(at: output, resultingItemURL: nil) }
            if sevenZip {
                guard let helper = HelperLocator.url(for: "7zz") else { throw ZipError.failed("không tìm thấy 7zz đi kèm app") }
                try SevenZipArchiver.compress(items, to: output, helper: helper)
            } else {
                try ZipArchiver.compress(items, to: output)
            }
            NSWorkspace.shared.activateFileViewerSelecting([output])
        }
    }

    private func extract() {
        guard let zip = FilePicker.files(types: [.zip, UTType(filenameExtension: "7z")].compactMap { $0 }, message: "Chọn file ZIP hoặc 7z").first else { return }
        let folder = zip.deletingLastPathComponent().appendingPathComponent(zip.deletingPathExtension().lastPathComponent)
        guard !FileManager.default.fileExists(atPath: folder.path) else {
            state.status = "Thư mục \(folder.lastPathComponent) đã tồn tại; đổi tên hoặc xóa nó trước."
            return
        }
        run(success: "Đã giải nén vào \(folder.lastPathComponent).") {
            if zip.pathExtension.lowercased() == "7z" {
                guard let helper = HelperLocator.url(for: "7zz") else { throw ZipError.failed("không tìm thấy 7zz đi kèm app") }
                try SevenZipArchiver.extract(zip, to: folder, helper: helper)
            } else {
                try ZipArchiver.extract(zip, to: folder)
            }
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
