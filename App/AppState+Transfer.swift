import AppKit
import Core
import FileOps

/// A Copy To / Move To the user is about to confirm.
struct TransferDraft: Identifiable {
    let id = UUID()
    var kind: TransferKind
    var sources: [URL]
    var destination: URL?
    var policy: ConflictPolicy = .keepBoth
    /// True when the request came through the mailbox (any same-user process can write there).
    var fromFinder = false
}

struct FinishedTransfer {
    var kind: TransferKind
    var items: [TransferItem]
    var batchID: String
}

/// Copy To / Move To flow. The work is in `FileOps.FileTransfer`; this only asks, runs it off the
/// main thread, records history and reports. Nothing runs until the user presses Apply in the sheet.
extension AppState {
    func openTransfer(kind: TransferKind, sources: [URL], destination: URL?, fromFinder: Bool = false) {
        // Never replace a sheet the user is looking at, or one that is running: they could press
        // Apply on content that changed under them.
        guard transferDraft == nil, !isTransferring else {
            status = "Bỏ qua một yêu cầu Copy / Move To mới vì đang có thao tác chưa xong."
            return
        }
        transferDraft = TransferDraft(kind: kind, sources: sources, destination: destination, fromFinder: fromFinder)
        NSApp.activate(ignoringOtherApps: true)   // the user just chose this in Finder on purpose
    }

    func chooseTransferFiles(kind: TransferKind) {
        let urls = FilePicker.files(message: kind == .copy ? "Chọn file cần chép" : "Chọn file cần chuyển")
        if !urls.isEmpty { openTransfer(kind: kind, sources: urls, destination: nil) }
    }

    func chooseTransferDestination() {
        if let folder = FilePicker.folder(message: "Chọn thư mục đích") { transferDraft?.destination = folder }
    }

    /// Preview for the sheet; touches nothing.
    func transferPlan() -> Result<TransferPlan, Error>? {
        guard let draft = transferDraft, let destination = draft.destination else { return nil }
        return Result { try FileTransfer.plan(sources: draft.sources, into: destination, kind: draft.kind, onConflict: draft.policy) }
    }

    func runTransfer() {
        guard !isTransferring, let draft = transferDraft, let destination = draft.destination,
              case .success(let plan)? = transferPlan(), !plan.items.isEmpty else { return }
        isTransferring = true
        Task {
            let outcome = await Task.detached(priority: .userInitiated) { Result { try FileTransfer.perform(plan) } }.value
            isTransferring = false
            transferDraft = nil
            switch outcome {
            case .success(let items): finishTransfer(plan: plan, items: items, destination: destination)
            case .failure(let error):
                if case FileOpsError.rollbackIncomplete = error {
                    status = error.localizedDescription   // says exactly what is left; never claim a clean rollback
                } else {
                    status = "\(error.localizedDescription) Các mục đã làm trước đó đã được hoàn lại, file gốc còn nguyên."
                }
            }
        }
    }

    func undoTransfer() {
        guard !isTransferring, let last = lastTransfer else { return }
        isTransferring = true
        Task {
            let outcome = await Task.detached(priority: .userInitiated) { Result { try FileTransfer.undo(last.items, kind: last.kind) } }.value
            isTransferring = false
            switch outcome {
            case .success:
                try? history?.markBatch(last.batchID, as: .undone) // best effort: undo already done
                status = "Đã hoàn tác \(last.items.count) mục."
                lastTransfer = nil
            case .failure(let error):
                status = "Không hoàn tác được: \(error.localizedDescription)"
            }
        }
    }

    func addFavoriteFolder() {
        guard let folder = FilePicker.folder(message: "Chọn thư mục để thêm vào danh sách yêu thích") else { return }
        perform("thêm thư mục yêu thích") { try folders?.addFavorite(folder) }
    }

    func removeFavoriteFolder(_ entry: FolderEntry) {
        perform("xóa thư mục yêu thích") { try folders?.removeFavorite(URL(fileURLWithPath: entry.path)) }
    }

    func moveFavoriteFolder(from: Int, to: Int) {
        perform("sắp xếp thư mục yêu thích") { try folders?.moveFavorite(from: from, to: to) }
    }

    func refreshFolders() {
        do {
            favoriteFolders = try folders?.favorites() ?? []
            recentFolders = try folders?.recents() ?? []
        } catch {
            status = "Không đọc được danh sách thư mục: \(error.localizedDescription)"
        }
    }

    private func perform(_ what: String, _ change: () throws -> Void) {
        do { try change() } catch { status = "Không \(what) được: \(error.localizedDescription)" }
        refreshFolders()
    }

    private func finishTransfer(plan: TransferPlan, items: [TransferItem], destination: URL) {
        let batchID = UUID().uuidString
        for item in items {
            // best effort: the files are already transferred
            try? history?.record(kind: plan.kind == .copy ? .copy : .move, batchID: batchID, src: item.source.path, dst: item.destination.path)
            if let trashed = item.replacedTrashURL {
                try? history?.record(kind: .deleteToTrash, batchID: batchID, src: item.destination.path, dst: trashed.path) // best effort
            }
        }
        perform("lưu thư mục gần đây") { try folders?.touchRecent(destination) }
        lastTransfer = FinishedTransfer(kind: plan.kind, items: items, batchID: batchID)
        let verb = plan.kind == .copy ? "chép" : "chuyển"
        let skipped = plan.skipped.isEmpty ? "" : " Bỏ qua \(plan.skipped.count) mục trùng tên."
        status = "Đã \(verb) \(items.count) mục vào \(destination.lastPathComponent).\(skipped) Có thể hoàn tác trong mục Copy / Move To."
        NSWorkspace.shared.activateFileViewerSelecting(items.map(\.destination))
    }
}
