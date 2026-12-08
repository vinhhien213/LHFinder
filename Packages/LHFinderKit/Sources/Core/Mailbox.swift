import Foundation

/// A request an extension leaves for the app. Extensions are sandboxed and
/// short-lived, so they only write a request; the app does the work.
public struct MailboxRequest: Codable, Equatable {
    public var id: String
    public var action: String
    public var paths: [String]
    public var createdAt: TimeInterval

    public init(id: String = UUID().uuidString, action: String, paths: [String],
                createdAt: TimeInterval = Date().timeIntervalSince1970) {
        self.id = id
        self.action = action
        self.paths = paths
        self.createdAt = createdAt
    }
}

public enum Mailbox {
    public static let notificationName = "com.lhfinder.app.mailbox"

    public static func directory() throws -> URL {
        try AppGroup.directory("mailbox")
    }

    /// Writes the request atomically as <id>.json, then wakes the app.
    public static func post(_ request: MailboxRequest, in directory: URL? = nil, notify: Bool = true) throws {
        let dir = try directory ?? Mailbox.directory()
        let data = try JSONEncoder().encode(request)
        try data.write(to: dir.appendingPathComponent("\(request.id).json"), options: .atomic)
        if notify { postDarwinNotification() }
    }

    /// Reads every pending request (oldest first) and deletes the files it read.
    /// Unreadable files are deleted too so one bad file cannot block the queue.
    public static func drain(in directory: URL? = nil) throws -> [MailboxRequest] {
        let dir = try directory ?? Mailbox.directory()
        let files = try FileManager.default.contentsOfDirectory(at: dir, includingPropertiesForKeys: nil)
            .filter { $0.pathExtension == "json" }
        var requests: [MailboxRequest] = []
        for file in files {
            if let data = try? Data(contentsOf: file),
               let request = try? JSONDecoder().decode(MailboxRequest.self, from: data) {
                requests.append(request)
            }
            try? FileManager.default.removeItem(at: file)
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
