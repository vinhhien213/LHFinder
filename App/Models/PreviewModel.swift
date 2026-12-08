import Foundation
import AppKit
import ImageTools

/// Files opened in the Preview screen. Nothing here changes a file; it only reads.
@MainActor
final class PreviewModel: ObservableObject {
    @Published private(set) var files: [URL] = []
    @Published var selected: URL? { didSet { pendingEdits = [] } }
    @Published private(set) var pendingEdits: [ImageEdit] = []
    @Published var message: String?
    @Published private(set) var slideshow = false
    private var slideshowTimer: Timer?

    /// Adds files that exist (folders are skipped) and selects the first new one.
    func add(_ urls: [URL]) {
        var isDirectory: ObjCBool = false
        let usable = urls.prefix(500).filter {
            FileManager.default.fileExists(atPath: $0.path, isDirectory: &isDirectory) && !isDirectory.boolValue
        }
        let fresh = usable.filter { !files.contains($0) }
        files.append(contentsOf: fresh)
        if let first = fresh.first ?? usable.first { selected = first }
    }

    func remove(_ url: URL) {
        files.removeAll { $0 == url }
        if selected == url { selected = files.first }
    }

    func clear() {
        slideshowTimer?.invalidate(); slideshow = false
        files = []
        selected = nil
    }

    func choose() {
        let panel = NSOpenPanel()
        panel.allowsMultipleSelection = true
        panel.canChooseDirectories = false
        if panel.runModal() == .OK { add(panel.urls) }
    }

    var canEdit: Bool {
        guard let ext = selected?.pathExtension.lowercased() else { return false }
        return ["png", "jpg", "jpeg", "heic", "tiff", "gif", "bmp"].contains(ext)
    }

    /// Steps through the files every few seconds; stops by itself at the last one.
    func toggleSlideshow(interval: TimeInterval = 3) {
        slideshowTimer?.invalidate()
        guard !slideshow, files.count > 1 else { slideshow = false; return }
        slideshow = true
        if selected == nil || selected == files.last { selected = files.first }
        slideshowTimer = Timer.scheduledTimer(withTimeInterval: interval, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.advance() }
        }
    }

    private func advance() {
        guard let current = selected, let index = files.firstIndex(of: current), index + 1 < files.count else {
            slideshowTimer?.invalidate(); slideshow = false; return
        }
        selected = files[index + 1]
    }

    func queue(_ edit: ImageEdit) { pendingEdits.append(edit) }
    func discardEdits() { pendingEdits = [] }

    /// Saves the edited picture as a new file next to the original.
    func saveCopy() {
        guard let url = selected, !pendingEdits.isEmpty else { return }
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.png, .jpeg]
        panel.nameFieldStringValue = url.deletingPathExtension().lastPathComponent + "-edited.png"
        guard panel.runModal() == .OK, let output = panel.url else { return }
        do {
            if FileManager.default.fileExists(atPath: output.path) { try FileManager.default.trashItem(at: output, resultingItemURL: nil) }
            try ImageEditor.apply(pendingEdits, to: url, output: output)
            message = "Đã lưu \(output.lastPathComponent). Ảnh gốc giữ nguyên."
            pendingEdits = []
            add([output])
        } catch { message = error.localizedDescription }
    }

    /// Replaces the original: the edited picture is written first, then the old file goes to the Trash (recoverable).
    func overwriteOriginal() {
        guard let url = selected, !pendingEdits.isEmpty else { return }
        let temp = url.deletingLastPathComponent().appendingPathComponent(".lhfinder-\(UUID().uuidString)." + url.pathExtension)
        do {
            try ImageEditor.apply(pendingEdits, to: url, output: temp)
            try FileManager.default.trashItem(at: url, resultingItemURL: nil)
            try FileManager.default.moveItem(at: temp, to: url)
            message = "Đã ghi đè \(url.lastPathComponent). Bản cũ nằm trong Thùng rác."
            let current = url
            pendingEdits = []
            selected = nil
            selected = current
        } catch {
            try? FileManager.default.removeItem(at: temp)
            message = error.localizedDescription
        }
    }
}
