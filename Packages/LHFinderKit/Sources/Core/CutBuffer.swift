import Foundation

/// The files the user "cut" with Cmd+X, waiting for a Cmd+V. Pure state: the clock is passed in, nothing touches the disk.
public struct CutBuffer: Equatable, Sendable {
    public static let maxItems = 500
    public static let defaultLifetime: TimeInterval = 10 * 60

    public private(set) var paths: [String] = []
    private var cutAt: Date?
    public let lifetime: TimeInterval

    public init(lifetime: TimeInterval = CutBuffer.defaultLifetime) { self.lifetime = lifetime }

    public var count: Int { paths.count }

    /// Replaces the buffer. Relative paths, duplicates and empty lists are rejected (the buffer is cleared) and more than
    /// `maxItems` items is refused. Returns whether anything is now waiting.
    @discardableResult
    public mutating func cut(_ newPaths: [String], now: Date = Date()) -> Bool {
        var seen = Set<String>()
        let clean = newPaths.filter { $0.hasPrefix("/") && seen.insert($0).inserted }
        guard !clean.isEmpty, clean.count == newPaths.count, clean.count <= Self.maxItems else { clear(); return false }
        paths = clean
        cutAt = now
        return true
    }

    /// The waiting paths, or nil when nothing is waiting or the cut has expired (an expired buffer is cleared).
    public mutating func peek(now: Date = Date()) -> [String]? {
        guard let cutAt, !paths.isEmpty else { return nil }
        guard now.timeIntervalSince(cutAt) <= lifetime else { clear(); return nil }
        return paths
    }

    /// Takes the waiting paths for a paste and empties the buffer, so one cut can be pasted once.
    public mutating func take(now: Date = Date()) -> [String]? {
        guard let waiting = peek(now: now) else { return nil }
        clear()
        return waiting
    }

    public mutating func clear() {
        paths = []
        cutAt = nil
    }
}
