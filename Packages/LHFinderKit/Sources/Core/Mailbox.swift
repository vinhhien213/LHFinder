import Foundation

/// A request an extension leaves for the app. Extensions are sandboxed and
/// short-lived, so they only write a request; the app does the work.
public struct MailboxRequest: Codable, Equatable {
    public var id: String
    public var action: String
    public var paths: [String]
    /// Target folder for `copy-to` and `move-to`; nil for every other action.
    public var destination: String?
    public var createdAt: TimeInterval

    public init(id: String = UUID().uuidString, action: String, paths: [String],
                destination: String? = nil, createdAt: TimeInterval = Date().timeIntervalSince1970) {
        self.id = id
        self.action = action
        self.paths = paths
        self.destination = destination
        self.createdAt = createdAt
    }
}

public enum Mailbox {
    public static let notificationName = "com.lhfinder.app.mailbox"

    /// Limits for reading untrusted request files (see drain).
    public static let maxRequestFileBytes = 2_000_000
    public static let maxFilesPerDrain = 50

    public static func directory() throws -> URL {
        try AppGroup.directory("mailbox")
    }

    public enum PostError: Error, LocalizedError {
        case invalidRequestID
        public var errorDescription: String? { "Mã yêu cầu không hợp lệ." }
    }

    /// Request ids become file names, so only a short safe alphabet is allowed.
    static func isSafeID(_ id: String) -> Bool {
        !id.isEmpty && id.utf8.count <= 64
            && id.utf8.allSatisfy { ($0 >= 0x30 && $0 <= 0x39) || ($0 >= 0x41 && $0 <= 0x5A)
                                    || ($0 >= 0x61 && $0 <= 0x7A) || $0 == 0x2D }
    }

    /// Writes the request atomically as <id>.json, then wakes the app.
    public static func post(_ request: MailboxRequest, in directory: URL? = nil, notify: Bool = true) throws {
        guard isSafeID(request.id) else { throw PostError.invalidRequestID }
        let dir = try directory ?? Mailbox.directory()
        let data = try JSONEncoder().encode(request)
        try data.write(to: dir.appendingPathComponent("\(request.id).json"), options: .atomic)
        if notify { postDarwinNotification() }
    }

    /// Reads pending requests (oldest first) and removes every .json file it looked at.
    /// The folder is untrusted input, so: only regular files (no symlinks, no FIFOs),
    /// at most `maxRequestFileBytes` each, at most `maxFilesPerDrain` read per call;
    /// the rest are deleted unread. Anything unreadable is deleted so it cannot block the queue.
    public static func drain(in directory: URL? = nil) throws -> [MailboxRequest] {
        let dir = try directory ?? Mailbox.directory()
        let keys: Set<URLResourceKey> = [.isRegularFileKey, .isSymbolicLinkKey, .fileSizeKey]
        let files = try FileManager.default.contentsOfDirectory(at: dir, includingPropertiesForKeys: Array(keys))
            .filter { $0.pathExtension == "json" }
        var requests: [MailboxRequest] = []
        for (index, file) in files.enumerated() {
            // Removing a symlink removes the link, never its target.
            defer { try? FileManager.default.removeItem(at: file) }
            guard index < maxFilesPerDrain,
                  let values = try? file.resourceValues(forKeys: keys),
                  values.isSymbolicLink != true, values.isRegularFile == true,
                  let size = values.fileSize, size <= maxRequestFileBytes,
                  let data = try? Data(contentsOf: file),
                  let request = try? JSONDecoder().decode(MailboxRequest.self, from: data) else { continue }
            requests.append(request)
        }
        return requests.sorted { $0.createdAt < $1.createdAt }
    }

    // MARK: Darwin notification (cross-process wake-up)

    private final class Box { let handler: () -> Void; init(_ h: @escaping () -> Void) { handler = h } }

    public final class Observation {
        fileprivate let box: AnyObject
        fileprivate init(box: AnyObject) { self.box = box }
        deinit {
            CFNotificationCenterRemoveObserver(
                CFNotificationCenterGetDarwinNotifyCenter(),
                Unmanaged.passUnretained(box).toOpaque(),
                CFNotificationName(Mailbox.notificationName as CFString), nil)
        }
    }

    public static func postDarwinNotification() {
        CFNotificationCenterPostNotification(
            CFNotificationCenterGetDarwinNotifyCenter(),
            CFNotificationName(notificationName as CFString), nil, nil, true)
    }

    /// Keep the returned object alive for as long as you want callbacks.
    public static func observe(_ handler: @escaping () -> Void) -> Observation {
        let box = Box(handler)
        CFNotificationCenterAddObserver(
            CFNotificationCenterGetDarwinNotifyCenter(),
            Unmanaged.passUnretained(box).toOpaque(),
            { _, observer, _, _, _ in
                guard let observer else { return }
                let box = Unmanaged<Box>.fromOpaque(observer).takeUnretainedValue()
                DispatchQueue.main.async { box.handler() }
            },
            notificationName as CFString, nil, .deliverImmediately)
        return Observation(box: box)
    }
}
