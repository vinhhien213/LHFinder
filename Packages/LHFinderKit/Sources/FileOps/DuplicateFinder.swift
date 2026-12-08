import Foundation
import CryptoKit

/// A set of files with identical content.
public struct DuplicateGroup: Equatable {
    public let size: Int64
    public let files: [URL]
}

/// Finds files with identical content, and moves the extras to the Trash after the user chose what to keep.
public enum DuplicateFinder {
    public static let maxFilesScanned = 50_000

    /// Groups regular files by size first, then by SHA-256 of the content, so only files that share a size are read.
    /// Skips hidden files, package contents, symlinks and empty files. Checks `Task.isCancelled` between files.
    /// - Returns: groups of two or more files, largest files first.
    public static func scan(_ folders: [URL]) throws -> [DuplicateGroup] {
        var bySize: [Int64: [URL]] = [:]
        var scanned = 0
        outer: for folder in folders {
            let enumerator = FileManager.default.enumerator(
                at: folder, includingPropertiesForKeys: [.isRegularFileKey, .fileSizeKey],
                options: [.skipsHiddenFiles, .skipsPackageDescendants])
            while let url = enumerator?.nextObject() as? URL {
                scanned += 1
                if scanned > maxFilesScanned { break outer }
                guard let values = try? url.resourceValues(forKeys: [.isRegularFileKey, .fileSizeKey]),
                      values.isRegularFile == true, let size = values.fileSize, size > 0 else { continue }
                bySize[Int64(size), default: []].append(url)
            }
        }
        var groups: [DuplicateGroup] = []
        for (size, urls) in bySize where urls.count > 1 {
            var byHash: [String: [URL]] = [:]
            for url in urls {
                try Task.checkCancellation()
                if let hash = try? sha256(of: url) { byHash[hash, default: []].append(url) }
            }
            for files in byHash.values where files.count > 1 {
                groups.append(DuplicateGroup(size: size, files: files.sorted { $0.path < $1.path }))
            }
        }
        return groups.sorted { ($0.size, $1.files[0].path) > ($1.size, $0.files[0].path) }
    }

    /// Moves every file of the group except `keeper` to the Trash.
    /// - Throws: `FileOpsError.failed` if `keeper` is not in the group (so nothing can be trashed by mistake).
    /// - Returns: where the trashed files went, for undo.
    public static func trashExtras(of group: DuplicateGroup, keeping keeper: URL, trash: Trashing = SystemTrash()) throws -> [URL] {
        let keeperPath = keeper.resolvingSymlinksInPath().path
        guard group.files.contains(where: { $0.resolvingSymlinksInPath().path == keeperPath }) else {
            throw FileOpsError.failed(keeper, "File giữ lại không nằm trong nhóm trùng.")
        }
        var trashed: [URL] = []
        for file in group.files where file.resolvingSymlinksInPath().path != keeperPath {
            trashed.append(try trash.trash(file))
        }
        return trashed
    }

    private static func sha256(of url: URL) throws -> String {
        let handle = try FileHandle(forReadingFrom: url)
        defer { try? handle.close() }
        var hasher = SHA256()
        while let chunk = try handle.read(upToCount: 1 << 20), !chunk.isEmpty { hasher.update(data: chunk) }
        return hasher.finalize().map { String(format: "%02x", $0) }.joined()
    }
}
