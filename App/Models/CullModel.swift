import AppKit
import Core
import FileOps
import ImageTools

@MainActor
final class CullModel: ObservableObject {
    @Published private(set) var session: CullSession?
    @Published var compare = false
    @Published var grid = false
    @Published var message: String?
    private var history: OperationHistory?

    func attach(_ history: OperationHistory?) { self.history = history }

    func choose() {
        let urls = FilePicker.files(types: [.image], message: "Chọn các ảnh cần lọc")
        guard !urls.isEmpty else { return }
        session = CullSession(photos: urls)
        message = "Phím: P giữ, X loại, 1-5 chấm sao, ← → chuyển ảnh. Chưa có file nào bị đụng tới."
    }

    func mark(_ decision: CullSession.Decision) { session?.mark(decision) }
    func stars(_ value: Int) { session?.setStars(value) }
    func next() { session?.next() }
    func previous() { session?.previous() }
    func jump(_ position: Int) { session?.jump(to: position); grid = false }

    func applyRejects() {
        guard var working = session, !working.rejected.isEmpty else { return }
        do {
            let moved = try working.applyRejects { try SystemTrash().trash($0) }
            let batch = UUID().uuidString
            for (source, trashed) in moved {
                try? history?.record(kind: .deleteToTrash, batchID: batch, src: source.path, dst: trashed.path) // best effort: already trashed
            }
            message = "Đã đưa \(moved.count) ảnh loại vào Thùng rác. Hoàn tác trong mục Lịch sử."
        } catch {
            message = "Không đưa vào Thùng rác được: \(error.localizedDescription)"
        }
        session = working   // photos already trashed are gone from the session even after a failure
    }
}
