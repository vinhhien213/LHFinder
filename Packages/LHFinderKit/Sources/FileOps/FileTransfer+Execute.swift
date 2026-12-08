import Foundation

extension FileTransfer {
    /// Runs the plan item by item. If any item fails, or the task is cancelled, the items already
    /// done are rolled back (copies to the Trash, moves moved back), so a batch is all-or-nothing.
    /// - Returns: the items as done, with what `undo` needs.
    public static func perform(_ plan: TransferPlan, trash: Trashing = SystemTrash(),
                               onItemDone: (TransferItem) -> Void = { _ in }) throws -> [TransferItem] {
        var done: [TransferItem] = []
        do {
            for planned in plan.items {
                try Task.checkCancellation()
                let item = try execute(planned, plan: plan, trash: trash)
                done.append(item)
                onItemDone(item)
            }
        } catch {
            var leftBehind: [URL] = []
            for item in done.reversed() {
                do { try revert(item, kind: plan.kind, trash: trash) } catch { leftBehind.append(item.destination) }
            }
            // The caller must know when the rollback did not finish, so it never claims "everything is back".
            throw leftBehind.isEmpty ? error : FileOpsError.rollbackIncomplete(leftBehind)
        }
        return done
    }

    /// Reverses a finished transfer. Refuses, before changing anything, when a created file
    /// was edited or removed since, or when an original location is occupied again.
    public static func undo(_ done: [TransferItem], kind: TransferKind, trash: Trashing = SystemTrash()) throws {
        for item in done {
            guard exists(item.destination), item.fingerprint == nil || fingerprint(item.destination) == item.fingerprint else {
                throw FileOpsError.changedSinceTransfer(item.destination)
            }
            if kind == .move, exists(item.source) {
                throw FileOpsError.failed(item.source, "Vị trí gốc đã có file khác nên không đưa lại được.")
            }
        }
        for item in done.reversed() {
            do { try revert(item, kind: kind, trash: trash) } catch {
                throw FileOpsError.failed(item.destination, error.localizedDescription)
            }
        }
    }

    private static func execute(_ planned: TransferItem, plan: TransferPlan, trash: Trashing) throws -> TransferItem {
        let fm = FileManager.default
        var item = planned
        guard exists(item.source) else { throw FileOpsError.sourceMissing(item.source) }
        if exists(item.destination) {
            guard plan.policy == .replace else {
                throw FileOpsError.failed(item.destination, "Tên này đã tồn tại trong thư mục đích.")
            }
            item.replacedTrashURL = try trash.trash(item.destination)
        }
        do {
            switch plan.kind {
            case .copy:
                try fm.copyItem(at: item.source, to: item.destination)
            case .move where sameVolume(item.source, item.destination):
                try fm.moveItem(at: item.source, to: item.destination)
            case .move:
                try fm.copyItem(at: item.source, to: item.destination)
                item.trashedSourceURL = try trash.trash(item.source)
            }
        } catch {
            // Best effort cleanup of this item; earlier items are rolled back by the caller.
            if exists(item.destination) { _ = try? trash.trash(item.destination) }
            if let old = item.replacedTrashURL { try? fm.moveItem(at: old, to: item.destination) }
            throw FileOpsError.failed(item.source, error.localizedDescription)
        }
        item.fingerprint = fingerprint(item.destination)
        return item
    }

    private static func revert(_ item: TransferItem, kind: TransferKind, trash: Trashing) throws {
        let fm = FileManager.default
        if let trashedSource = item.trashedSourceURL {
            try fm.moveItem(at: trashedSource, to: item.source)
            _ = try trash.trash(item.destination)
        } else if kind == .move {
            try fm.moveItem(at: item.destination, to: item.source)
        } else {
            _ = try trash.trash(item.destination)
        }
        if let old = item.replacedTrashURL { try fm.moveItem(at: old, to: item.destination) }
    }

    /// Size and modification date; enough to notice that someone edited the file.
    private static func fingerprint(_ url: URL) -> String? {
        guard let attributes = try? FileManager.default.attributesOfItem(atPath: url.path) else { return nil }
        let size = (attributes[.size] as? NSNumber)?.int64Value ?? 0
        let modified = (attributes[.modificationDate] as? Date)?.timeIntervalSince1970 ?? 0
        return "\(size)-\(modified)"
    }

    /// Unknown volumes count as the same one: a plain move is tried and its error is reported.
    private static func sameVolume(_ source: URL, _ destination: URL) -> Bool {
        guard let a = try? source.resourceValues(forKeys: [.volumeIdentifierKey]).volumeIdentifier,
              let b = try? destination.deletingLastPathComponent().resourceValues(forKeys: [.volumeIdentifierKey]).volumeIdentifier
        else { return true }
        return a.isEqual(b)
    }
}
