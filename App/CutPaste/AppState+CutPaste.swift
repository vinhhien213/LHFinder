import AppKit
import Core
import FileOps
import CaptureKit
import UniformTypeIdentifiers

/// Cmd+X / Cmd+V in Finder (see docs/cut-paste-contract.md). Cut remembers the selection; paste moves it right away
/// into the front Finder folder with keep-both on clashes, all-or-nothing, and undoable from History.
extension AppState {
    func setCutPasteEnabled(_ on: Bool) {
        UserDefaults.standard.set(on, forKey: "lhfinder.cutPaste")
        cutPasteEnabled = on
        guard on else { cutPasteMonitor.stop(); cutBuffer.clear(); return }
        cutPasteMonitor.hasCut = { [weak self] in self?.cutBuffer.peek() != nil }
        cutPasteMonitor.onCut = { [weak self] in self?.cutSelection() }
        cutPasteMonitor.onPaste = { [weak self] in self?.pasteCut() }
        cutPasteMonitor.onCopy = { [weak self] in self?.cutBuffer.clear() }
        if !cutPasteMonitor.start() {
            cutPasteEnabled = false
            UserDefaults.standard.set(false, forKey: "lhfinder.cutPaste")
            status = "Cut/Paste cần quyền Trợ năng. Cấp trong mục Quyền truy cập rồi bật lại."
        }
    }

    private func cutSelection() {
        do {
            let paths = try FinderBridge.selection()
            guard cutBuffer.cut(paths) else {
                status = paths.isEmpty ? "Chưa chọn mục nào để cắt." : "Không cắt được: danh sách chọn không hợp lệ hoặc quá \(CutBuffer.maxItems) mục."
                return
            }
            status = "Đã cắt \(paths.count) mục. Mở thư mục đích trong Finder rồi bấm ⌘V."
        } catch {
            status = error.localizedDescription
        }
    }

    private func pasteCut() {
        guard !isTransferring, transferDraft == nil else {
            status = "Đang có thao tác chuyển file chưa xong."
            return
        }
        guard let paths = cutBuffer.peek() else { return }
        do {
            let destination = URL(fileURLWithPath: try FinderBridge.frontFolder())
            status = "Đang chuyển \(paths.count) mục vào “\(destination.lastPathComponent)”…"
            let sources = paths.map { URL(fileURLWithPath: $0) }
            let plan = try FileTransfer.plan(sources: sources, into: destination, kind: .move, onConflict: .keepBoth)
            guard !plan.items.isEmpty else { status = "Không có gì để chuyển."; return }
            cutBuffer.clear()   // one cut pastes once; cleared only once the plan is valid so a refused paste can be retried
            isTransferring = true
            Task {
                let outcome = await Task.detached(priority: .userInitiated) { Result { try FileTransfer.perform(plan) } }.value
                isTransferring = false
                switch outcome {
                case .success(let items): finishTransfer(plan: plan, items: items, destination: destination)
                case .failure(let error):
                    if case FileOpsError.rollbackIncomplete = error { status = error.localizedDescription }
                    else { status = "\(error.localizedDescription) Các mục đã làm trước đó đã được hoàn lại, file gốc còn nguyên." }
                }
            }
        } catch {
            status = "Không dán được: \(error.localizedDescription) (các mục đã cắt vẫn giữ để thử lại)."
        }
    }
}

/// Fallback for selections the Finder extension cannot see (for example iCloud Drive or other File Provider folders):
/// ask Finder itself for the selection through Apple Events and open the chosen action with it.
enum FinderSelectionAction { case rename, copy, move, tray, preview }

extension AppState {
    func useFinderSelection(for action: FinderSelectionAction) {
        do {
            let urls = try FinderBridge.selection()
                .filter { $0.hasPrefix("/") }
                .map { URL(fileURLWithPath: $0) }
                .filter { FileManager.default.fileExists(atPath: $0.path) }
            guard !urls.isEmpty else { status = "Finder chưa chọn mục nào."; return }
            switch action {
            case .rename: openRename(with: urls)
            case .copy: openTransfer(kind: .copy, sources: urls, destination: nil)
            case .move: openTransfer(kind: .move, sources: urls, destination: nil)
            case .tray:
                tray.append(contentsOf: urls.filter { !tray.contains($0) })
                section = .tray
            case .preview: openPreview(urls)
            }
            NSApp.activate(ignoringOtherApps: true)
        } catch {
            status = error.localizedDescription
        }
    }
}

extension AppState {
    /// Reads the text of the images selected in Finder (on this Mac, with Vision) and puts it on the clipboard.
    func copyTextFromFinderImages() {
        do {
            let images = try FinderBridge.selection().map { URL(fileURLWithPath: $0) }
                .filter { (try? $0.resourceValues(forKeys: [.contentTypeKey]).contentType)?.conforms(to: .image) == true }
            guard !images.isEmpty else { status = "Finder chưa chọn ảnh nào."; return }
            status = "Đang đọc chữ từ \(images.count) ảnh…"
            Task {
                let texts = await Task.detached(priority: .userInitiated) { images.compactMap { try? TextRecognizer.recognize($0) }.filter { !$0.isEmpty } }.value
                guard !texts.isEmpty else { status = "Không thấy chữ nào trong ảnh."; return }
                Tools.copy(texts.joined(separator: "\n\n"))
                status = "Đã chép chữ từ \(texts.count) ảnh vào clipboard."
            }
        } catch {
            status = error.localizedDescription
        }
    }
}
