import Foundation

public enum TransferKind: Equatable, Sendable { case copy, move }

public enum ConflictPolicy: Equatable, Sendable { case keepBoth, skip, replace }

/// One resolved operation. The optional fields are filled in by `FileTransfer.perform`
/// and are what `undo` needs to put everything back.
public struct TransferItem: Equatable, Sendable {
    public var source: URL
    public var destination: URL
    /// Where the file that `.replace` displaced now lives in the Trash.
    public var replacedTrashURL: URL?
    /// Cross-volume moves copy first and then Trash the source; this is its Trash location.
    public var trashedSourceURL: URL?
    /// Size and modification date of the created file, to detect later edits before undo.
    public var fingerprint: String?

    public init(source: URL, destination: URL) {
        self.source = source
        self.destination = destination
    }
}

/// What will happen. Shown to the user before anything runs.
public struct TransferPlan: Equatable, Sendable {
    public var kind: TransferKind
    public var policy: ConflictPolicy
    public var items: [TransferItem]
    /// Sources left out because of `.skip`.
    public var skipped: [URL]
}

public enum FileOpsError: Error, Equatable, LocalizedError {
    case sourceMissing(URL)
    case destinationNotAFolder(URL)
    case destinationNotWritable(URL)
    case insideItself(URL)
    case sameFolder(URL)
    /// A system or top-level user folder that must never be moved.
    case protectedItem(URL)
    case changedSinceTransfer(URL)
    case failed(URL, String)
    /// A batch failed and putting the earlier items back failed too; these created files are still there.
    case rollbackIncomplete([URL])

    public var errorDescription: String? {
        switch self {
        case .sourceMissing(let url): return "Không tìm thấy \(url.lastPathComponent). Nó có thể đã bị đổi tên hoặc xóa."
        case .destinationNotAFolder(let url): return "\(url.lastPathComponent) không phải là thư mục. Hãy chọn một thư mục khác."
        case .destinationNotWritable(let url): return "Không có quyền ghi vào \(url.lastPathComponent). Hãy chọn thư mục khác."
        case .insideItself(let url): return "Không thể đưa thư mục \(url.lastPathComponent) vào chính nó hoặc thư mục con của nó."
        case .protectedItem(let url): return "\(url.lastPathComponent) là thư mục hệ thống hoặc thư mục gốc của người dùng nên không thể di chuyển."
        case .sameFolder(let url): return "\(url.lastPathComponent) đã nằm sẵn trong thư mục này."
        case .changedSinceTransfer(let url): return "\(url.lastPathComponent) đã bị sửa sau khi chuyển nên không hoàn tác tự động. Hãy xử lý thủ công."
        case .rollbackIncomplete(let urls):
            let first = urls.first?.lastPathComponent ?? ""
            return "Có lỗi và việc hoàn lại cũng chưa xong: còn \(urls.count) mục ở thư mục đích (ví dụ \(first)) cần anh kiểm tra và xử lý thủ công."
        case .failed(let url, let reason): return "Không xử lý được \(url.lastPathComponent): \(reason)"
        }
    }
}

/// Moves items to the Trash. A protocol so tests never touch the real Trash.
public protocol Trashing {
    /// - Returns: where the item ended up.
    func trash(_ url: URL) throws -> URL
}

public struct SystemTrash: Trashing {
    public init() {}

    public func trash(_ url: URL) throws -> URL {
        var result: NSURL?
        try FileManager.default.trashItem(at: url, resultingItemURL: &result)
        return (result as URL?) ?? url
    }
}
