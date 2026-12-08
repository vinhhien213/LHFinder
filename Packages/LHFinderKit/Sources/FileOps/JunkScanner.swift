import Foundation

public struct JunkItem: Equatable {
    public enum Category: String, Equatable { case dsStore, appleDouble, windowsThumbnail, cache, log }
    public let url: URL
    public let size: Int64
    public let category: Category
}

/// Finds junk the user can safely remove, and moves chosen items to the Trash. Scanning changes nothing.
public enum JunkScanner {
    /// Metadata files macOS and Windows leave inside folders: `.DS_Store`, `._*`, `Thumbs.db`, `desktop.ini`.
    /// Does not follow symlinks and does not enter bundles such as `.app`. Uses `readdir` because
    /// Foundation's enumerator and `contentsOfDirectory` hide the `._*` AppleDouble files.
    public static func scan(folder: URL) -> [JunkItem] {
        var items: [JunkItem] = []
        walk(folder) { url, isDirectory in
            guard !isDirectory, let category = fileCategory(url.lastPathComponent),
                  let values = try? url.resourceValues(forKeys: [.fileSizeKey]) else { return }
            items.append(JunkItem(url: url, size: Int64(values.fileSize ?? 0), category: category))
        }
        return items.sorted { $0.size > $1.size }
    }

    private static let bundleExtensions: Set<String> = [
        "app", "framework", "bundle", "photoslibrary", "xcodeproj", "xcworkspace", "pkg", "plugin", "kext", "appex", "rtfd"]

    private static func walk(_ folder: URL, visit: (URL, Bool) -> Void) {
        guard let handle = opendir(folder.path) else { return }
        defer { closedir(handle) }
        var subfolders: [URL] = []
        while let entry = readdir(handle) {
            let name = withUnsafePointer(to: &entry.pointee.d_name) {
                $0.withMemoryRebound(to: CChar.self, capacity: Int(NAME_MAX) + 1) { String(cString: $0) }
            }
            if name == "." || name == ".." { continue }
            let url = folder.appendingPathComponent(name)
            let isDirectory = entry.pointee.d_type == UInt8(DT_DIR)
            if isDirectory {
                if !bundleExtensions.contains(url.pathExtension.lowercased()) { subfolders.append(url) }
            } else if entry.pointee.d_type == UInt8(DT_REG) {
                visit(url, false)
            }
        }
        for subfolder in subfolders { walk(subfolder, visit: visit) }
    }

    /// One item per app folder inside `Library/Caches` and one per file inside `Library/Logs`.
    /// Pass the user's `~/Library`; tests pass a temporary one.
    public static func scanUserLibrary(_ library: URL) -> [JunkItem] {
        var items: [JunkItem] = []
        for (name, category) in [("Caches", JunkItem.Category.cache), ("Logs", .log)] {
            let folder = library.appendingPathComponent(name)
            let children = (try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil, options: [.skipsHiddenFiles])) ?? []
            for child in children { items.append(JunkItem(url: child, size: allocatedSize(of: child), category: category)) }
        }
        return items.sorted { $0.size > $1.size }
    }

    /// Moves the chosen items to the Trash. Each item is checked again first (right name for a metadata file,
    /// right parent folder for a cache or log), so a crafted item can never trash anything else.
    /// - Returns: where the items went, for undo.
    public static func trash(_ items: [JunkItem], trash: Trashing = SystemTrash()) throws -> [URL] {
        for item in items where !isStillJunk(item) {
            throw FileOpsError.failed(item.url, "Mục này không còn là rác nên không xóa.")
        }
        return try items.map { try trash.trash($0.url) }
    }

    static func fileCategory(_ name: String) -> JunkItem.Category? {
        if name == ".DS_Store" { return .dsStore }
        if name.hasPrefix("._"), name.count > 2 { return .appleDouble }
        if name == "Thumbs.db" || name == "desktop.ini" { return .windowsThumbnail }
        return nil
    }

    private static func isStillJunk(_ item: JunkItem) -> Bool {
        guard FileManager.default.fileExists(atPath: item.url.path) else { return false }
        switch item.category {
        case .dsStore, .appleDouble, .windowsThumbnail: return fileCategory(item.url.lastPathComponent) == item.category
        case .cache: return item.url.deletingLastPathComponent().lastPathComponent == "Caches"
        case .log: return item.url.deletingLastPathComponent().lastPathComponent == "Logs"
        }
    }

    private static func allocatedSize(of url: URL) -> Int64 {
        var total: Int64 = 0
        let keys: [URLResourceKey] = [.totalFileAllocatedSizeKey, .isRegularFileKey]
        if let values = try? url.resourceValues(forKeys: Set(keys)), values.isRegularFile == true {
            return Int64(values.totalFileAllocatedSize ?? 0)
        }
        let enumerator = FileManager.default.enumerator(at: url, includingPropertiesForKeys: keys)
        while let child = enumerator?.nextObject() as? URL {
            if let values = try? child.resourceValues(forKeys: Set(keys)), values.isRegularFile == true {
                total += Int64(values.totalFileAllocatedSize ?? 0)
            }
        }
        return total
    }
}
