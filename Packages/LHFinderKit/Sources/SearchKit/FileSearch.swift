import Foundation

/// Searches a folder by file name and by the content of small text files.
/// Moved unchanged from the MVP's `Tools.search`.
public enum FileSearch {
    public static let maxScanned = 5000
    public static let maxResults = 200
    public static let maxTextFileBytes = 1_000_000
    static let textExtensions: Set<String> = ["txt", "md", "swift", "json", "csv", "log", "html", "css", "js", "php"]

    /// Lowercases and strips diacritics. `đ` has no decomposition, so it is folded by hand.
    static func fold(_ text: String) -> String {
        text.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: nil)
            .replacingOccurrences(of: "đ", with: "d")
    }

    /// Case- and diacritic-insensitive (so `duong` finds `Đường`) match on the name, or on the content of text files under 1 MB.
    /// Hidden files and package contents are skipped; scanning stops after `maxScanned`
    /// items or `maxResults` results.
    public static func search(folder: URL, query: String) -> [URL] {
        var results: [URL] = []
        var scanned = 0
        let needle = fold(query)
        let enumerator = FileManager.default.enumerator(
            at: folder,
            includingPropertiesForKeys: [.isRegularFileKey, .fileSizeKey],
            options: [.skipsHiddenFiles, .skipsPackageDescendants]
        )
        while let item = enumerator?.nextObject() as? URL {
            scanned += 1
            if scanned > maxScanned || results.count >= maxResults { break }
            if fold(item.lastPathComponent).contains(needle) {
                results.append(item)
                continue
            }
            let ext = item.pathExtension.lowercased()
            guard textExtensions.contains(ext),
                  let values = try? item.resourceValues(forKeys: [.fileSizeKey]),
                  (values.fileSize ?? 0) < maxTextFileBytes,
                  let text = try? String(contentsOf: item, encoding: .utf8),
                  fold(text).contains(needle)
            else { continue }
            results.append(item)
        }
        return results
    }
}
