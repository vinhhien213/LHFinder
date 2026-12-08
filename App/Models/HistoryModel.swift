import Foundation
import Core
import FileOps

/// One batch of the operation history, as the History screen shows it.
struct HistoryBatch: Identifiable {
    let id: String
    let kind: OperationHistory.Kind
    let records: [OperationHistory.Record]
    let createdAt: Date
    let status: OperationHistory.Status
    /// Renames, moves, copies and replaced files can be undone; sync and overwrite batches cannot (yet).
    var canUndo: Bool {
        status == .done && records.allSatisfy { [.rename, .move, .copy, .deleteToTrash].contains($0.kind) }
    }
}

@MainActor
final class HistoryModel: ObservableObject {
    @Published private(set) var batches: [HistoryBatch] = []
    @Published var message: String?
    private var history: OperationHistory?

    func attach(_ history: OperationHistory?) {
        self.history = history
        reload()
    }

    func reload() {
        guard let history else { batches = []; message = "Chưa có lịch sử: kho dữ liệu của app chưa sẵn sàng."; return }
        do {
            let records = try history.recent(limit: 500)
            var order: [String] = [], grouped: [String: [OperationHistory.Record]] = [:]
            for record in records {
                if grouped[record.batchID] == nil { order.append(record.batchID) }
                grouped[record.batchID, default: []].append(record)
            }
            batches = order.compactMap { id in
                guard let rows = grouped[id]?.sorted(by: { $0.id < $1.id }), let first = rows.first else { return nil }
                let main = rows.first { $0.kind != .deleteToTrash } ?? first
                return HistoryBatch(id: id, kind: main.kind, records: rows,
                                    createdAt: Date(timeIntervalSince1970: TimeInterval(first.createdAt)), status: first.status)
            }
            message = nil
        } catch {
            message = "Không đọc được lịch sử: \(error.localizedDescription)"
        }
    }

    func undo(_ batch: HistoryBatch) async -> String {
        guard batch.canUndo else { return "Lần thao tác này không hoàn tác được." }
        let entries = batch.records.compactMap(Self.entry)
        let outcome = await Task.detached(priority: .userInitiated) { Result { try HistoryUndo.undo(entries) } }.value
        switch outcome {
        case .success:
            try? history?.markBatch(batch.id, as: .undone) // best effort: the files are already back
            reload()
            return "Đã hoàn tác \(entries.count) mục."
        case .failure(let error):
            return "Không hoàn tác được: \(error.localizedDescription)"
        }
    }

    private static func entry(_ record: OperationHistory.Record) -> UndoEntry? {
        guard let destination = record.dstPath else { return nil }
        let operation: UndoEntry.Operation
        switch record.kind {
        case .rename: operation = .rename
        case .move, .deleteToTrash: operation = .move   // a trashed file goes back like a move
        case .copy: operation = .copy
        default: return nil
        }
        return UndoEntry(operation: operation, source: URL(fileURLWithPath: record.srcPath), destination: URL(fileURLWithPath: destination))
    }
}
