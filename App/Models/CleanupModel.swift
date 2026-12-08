import Foundation
import Core
import FileOps

/// Duplicates, junk and storage: scan first (read-only), then the user chooses, then items go to the Trash.
@MainActor
final class CleanupModel: ObservableObject {
    @Published var duplicateGroups: [DuplicateGroup] = []
    @Published var keepers: [Int: URL] = [:]            // group index -> file to keep
    @Published var junk: [JunkItem] = []
    @Published var selectedJunk: Set<URL> = []
    @Published var storage: StorageNode?
    @Published var busy = false
    @Published var message: String?
    private var history: OperationHistory?

    func attach(_ history: OperationHistory?) { self.history = history }

    // MARK: duplicates

    func scanDuplicates(in folder: URL) async {
        busy = true; defer { busy = false }
        let outcome = await Task.detached(priority: .userInitiated) { Result { try DuplicateFinder.scan([folder]) } }.value
        switch outcome {
        case .success(let groups):
            duplicateGroups = groups
            keepers = Dictionary(uniqueKeysWithValues: groups.enumerated().compactMap { index, group in group.files.first.map { (index, $0) } })
            message = groups.isEmpty ? "Không có file trùng nội dung." : "Tìm thấy \(groups.count) nhóm file trùng. Chọn file giữ lại rồi bấm dọn."
        case .failure(let error): message = "Không quét được: \(error.localizedDescription)"
        }
    }

    func trashDuplicates(groupIndex: Int) {
        guard duplicateGroups.indices.contains(groupIndex), let keeper = keepers[groupIndex] else { return }
        let group = duplicateGroups[groupIndex]
        do {
            let trashed = try DuplicateFinder.trashExtras(of: group, keeping: keeper)
            let extras = group.files.filter { $0.resolvingSymlinksInPath().path != keeper.resolvingSymlinksInPath().path }
            record(zip(extras, trashed).map { ($0, $1) })
            message = "Đã đưa \(trashed.count) file trùng vào Thùng rác. Hoàn tác trong mục Lịch sử."
            duplicateGroups.remove(at: groupIndex)
            keepers = [:]
        } catch {
            message = "Không dọn được: \(error.localizedDescription)"
        }
    }

    // MARK: junk

    func scanJunk(in folder: URL?) async {
        busy = true; defer { busy = false }
        let library = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Library")
        junk = await Task.detached(priority: .userInitiated) {
            (folder.map { JunkScanner.scan(folder: $0) } ?? []) + JunkScanner.scanUserLibrary(library)
        }.value
        selectedJunk = []
        message = junk.isEmpty ? "Không thấy file rác." : "Tìm thấy \(junk.count) mục. Tick những mục muốn đưa vào Thùng rác."
    }

    func trashSelectedJunk() {
        let chosen = junk.filter { selectedJunk.contains($0.url) }
        guard !chosen.isEmpty else { return }
        do {
            let trashed = try JunkScanner.trash(chosen)
            record(zip(chosen.map(\.url), trashed).map { ($0, $1) })
            junk.removeAll { selectedJunk.contains($0.url) }
            selectedJunk = []
            message = "Đã đưa \(trashed.count) mục vào Thùng rác. Hoàn tác trong mục Lịch sử."
        } catch {
            message = "Không dọn được: \(error.localizedDescription)"
        }
    }

    // MARK: storage

    func scanStorage(_ folder: URL) async {
        busy = true; defer { busy = false }
        let outcome = await Task.detached(priority: .userInitiated) { Result { try StorageScan.scan(folder, depth: 2) } }.value
        switch outcome {
        case .success(let tree): storage = tree; message = nil
        case .failure(let error): message = "Không quét được: \(error.localizedDescription)"
        }
    }

    /// Trashed files are recorded so the History screen can bring them back (best effort).
    private func record(_ moves: [(URL, URL)]) {
        let batch = UUID().uuidString
        for (source, trashed) in moves {
            try? history?.record(kind: .deleteToTrash, batchID: batch, src: source.path, dst: trashed.path) // best effort: already trashed
        }
    }
}
