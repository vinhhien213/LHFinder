import Foundation

/// One finished operation as the history stores it.
public struct UndoEntry: Equatable {
    public enum Operation: Equatable { case rename, move, copy }
    public let operation: Operation
    /// Where the file was before (for a copy: the original, which stays).
    public let source: URL
    /// Where the operation put it.
    public let destination: URL

    public init(operation: Operation, source: URL, destination: URL) {
        self.operation = operation
        self.source = source
        self.destination = destination
    }
}

/// Undoes a batch recorded in the operation history, long after the operation ran.
public enum HistoryUndo {
    /// Renames and moves go back through the two-phase rename (so swaps work and nothing is overwritten);
    /// copies go to the Trash (before the renames, so a replaced file can return). Every result must still exist, checked before anything changes.
    /// - Throws: `.sourceMissing` for a result that is gone, or the rename's own error when an original name is taken again.
    public static func undo(_ entries: [UndoEntry], trash: Trashing = SystemTrash()) throws {
        for entry in entries where !FileTransfer.exists(entry.destination) {
            throw FileOpsError.sourceMissing(entry.destination)
        }
        // Copies first: when a copy replaced a file, the copy must leave before the old file can come back.
        for entry in entries where entry.operation == .copy {
            _ = try trash.trash(entry.destination)
        }
        let back = entries.filter { $0.operation != .copy }.map { RenamePair(from: $0.destination, to: $0.source) }
        _ = try BatchRename.rename(back)
    }
}
