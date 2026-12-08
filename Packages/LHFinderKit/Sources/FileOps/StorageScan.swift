import Foundation

/// One file or folder with its size on disk. Folders carry their children, largest first, down to the scanned depth.
public struct StorageNode: Equatable {
    public let url: URL
    public let size: Int64
    public let isDirectory: Bool
    public let children: [StorageNode]
    public var name: String { url.lastPathComponent }
}

/// Measures where the space goes, for a treemap or sunburst. Read-only; never follows symlinks.
public enum StorageScan {
    /// - Parameter depth: levels of children to keep; deeper folders are summed into their ancestor's size.
    /// Honors task cancellation.
    public static func scan(_ folder: URL, depth: Int = 3) throws -> StorageNode {
        try node(folder, depth: depth)
    }

    private static let keys: Set<URLResourceKey> = [.isDirectoryKey, .isSymbolicLinkKey, .totalFileAllocatedSizeKey]

    private static func node(_ url: URL, depth: Int) throws -> StorageNode {
        try Task.checkCancellation()
        let values = try? url.resourceValues(forKeys: keys)
        let own = Int64(values?.totalFileAllocatedSize ?? 0)
        guard values?.isDirectory == true, values?.isSymbolicLink != true else {
            return StorageNode(url: url, size: own, isDirectory: false, children: [])
        }
        let entries = (try? FileManager.default.contentsOfDirectory(at: url, includingPropertiesForKeys: Array(keys))) ?? []
        if depth > 0 {
            let children = try entries.map { try node($0, depth: depth - 1) }.sorted { $0.size > $1.size }
            return StorageNode(url: url, size: own + children.reduce(0) { $0 + $1.size }, isDirectory: true, children: children)
        }
        var total = own
        for entry in entries { total += try node(entry, depth: 0).size }
        return StorageNode(url: url, size: total, isDirectory: true, children: [])
    }
}
