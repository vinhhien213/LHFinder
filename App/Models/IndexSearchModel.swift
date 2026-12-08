import AppKit
import Core
import SearchKit

/// Owns the local search index. All index work runs inside one actor, so the SQLite connection is never shared across threads.
@MainActor
final class IndexSearchModel: ObservableObject {
    private actor Worker {
        private let index: FileIndex
        init(path: String) throws { index = try FileIndex(path: path) }
        func reindex(_ folders: [URL]) throws -> IndexReport { try index.index(folders: folders) }
        func search(_ query: String) throws -> IndexResults { try index.search(query) }
    }

    @Published private(set) var folders: [URL] = []
    @Published private(set) var results: IndexResults?
    @Published private(set) var busy = false
    @Published var message: String?
    /// Text from a lhfinder://search link; the view moves it into the search box once.
    @Published var prefill: String?
    private var worker: Worker?
    private static let key = "lhfinder.indexedFolders"

    init() {
        folders = (UserDefaults.standard.stringArray(forKey: Self.key) ?? []).map { URL(fileURLWithPath: $0) }
        do {
            let dir = try AppGroup.directory("data")
            worker = try Worker(path: dir.appendingPathComponent("search-index.sqlite").path)
        } catch { message = "Chưa mở được chỉ mục tìm kiếm: \(error.localizedDescription)" }
    }

    func addFolder() {
        guard let folder = FilePicker.folder(message: "Chọn thư mục cần đưa vào chỉ mục tìm kiếm"), !folders.contains(folder) else { return }
        folders.append(folder)
        save()
        reindex()
    }

    func removeFolder(_ folder: URL) {
        folders.removeAll { $0 == folder }
        save()
        message = "Đã bỏ thư mục khỏi danh sách. Các mục đã lập chỉ mục sẽ hết khỏi kết quả sau lần cập nhật tới."
    }

    func reindex() {
        guard let worker, !busy, !folders.isEmpty else { return }
        busy = true
        let targets = folders
        Task {
            do {
                let report = try await worker.reindex(targets)
                message = "Chỉ mục đã cập nhật: thêm \(report.added), sửa \(report.updated), bỏ \(report.removed)."
            } catch { message = error.localizedDescription }
            busy = false
        }
    }

    func search(_ query: String) {
        guard let worker else { return }
        Task {
            do { results = try await worker.search(query) } catch { message = error.localizedDescription }
        }
    }

    private func save() { UserDefaults.standard.set(folders.map(\.path), forKey: Self.key) }
}
