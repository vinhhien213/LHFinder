import Foundation

public struct ZipEntry: Equatable, Sendable {
    public let path: String
    public let compressedSize: UInt64
    public let size: UInt64
    /// True when the entry is marked as a symbolic link (Unix host, mode S_IFLNK).
    public let isSymlink: Bool
    public var isDirectory: Bool { path.hasSuffix("/") }

    public init(path: String, compressedSize: UInt64, size: UInt64, isSymlink: Bool = false) {
        self.path = path
        self.compressedSize = compressedSize
        self.size = size
        self.isSymlink = isSymlink
    }
}

public enum ZipListingError: Error, Equatable, LocalizedError {
    case cannotRead, notAZip, tooManyEntries

    public var errorDescription: String? {
        switch self {
        case .cannotRead: return "Không đọc được file."
        case .notAZip: return "Không phải file ZIP hợp lệ."
        case .tooManyEntries: return "File ZIP có quá nhiều mục; không giải nén."
        }
    }
}

/// Reads the central directory of a ZIP file without extracting or running anything. Read-only and bounded:
/// at most `maxEntries` entries are returned. ZIP64 archives are reported as `notAZip` for now.
public enum ZipListing {
    public static let maxEntries = 5000

    /// Every entry, for safety checks before extraction. Throws `tooManyEntries` instead of truncating.
    public static func allEntries(at url: URL, maxCount: Int) throws -> [ZipEntry] {
        try read(url, limit: maxCount, truncate: false)
    }

    /// First `maxEntries` entries, for display.
    public static func entries(at url: URL) throws -> [ZipEntry] {
        try read(url, limit: maxEntries, truncate: true)
    }

    private static func read(_ url: URL, limit: Int, truncate: Bool) throws -> [ZipEntry] {
        guard let handle = try? FileHandle(forReadingFrom: url) else { throw ZipListingError.cannotRead }
        defer { try? handle.close() }
        let fileSize = (try? handle.seekToEnd()) ?? 0
        guard fileSize >= 22 else { throw ZipListingError.notAZip }

        // The end-of-central-directory record is within the last 22 + 65535 bytes.
        let tailLength = min(fileSize, 22 + 65535)
        try handle.seek(toOffset: fileSize - tailLength)
        guard let tail = try handle.read(upToCount: Int(tailLength)), tail.count >= 22,
              let eocd = (0...(tail.count - 22)).reversed().first(where: { tail.u32($0) == 0x06054b50 })
        else { throw ZipListingError.notAZip }

        let count = Int(tail.u16(eocd + 10))
        let directorySize = UInt64(tail.u32(eocd + 12)), directoryOffset = UInt64(tail.u32(eocd + 16))
        guard count != 0xFFFF, directorySize != 0xFFFF_FFFF, directoryOffset != 0xFFFF_FFFF,
              directoryOffset + directorySize <= fileSize, directorySize <= 64 * 1024 * 1024 else { throw ZipListingError.notAZip }

        if !truncate, count > limit { throw ZipListingError.tooManyEntries }
        try handle.seek(toOffset: directoryOffset)
        guard let directory = try handle.read(upToCount: Int(directorySize)), directory.count == Int(directorySize) else { throw ZipListingError.notAZip }
        var entries: [ZipEntry] = []
        var position = 0
        while position + 46 <= directory.count, entries.count < min(count, limit) {
            guard directory.u32(position) == 0x02014b50 else { throw ZipListingError.notAZip }
            let nameLength = Int(directory.u16(position + 28)), extraLength = Int(directory.u16(position + 30)), commentLength = Int(directory.u16(position + 32))
            let nameStart = position + 46
            guard nameStart + nameLength <= directory.count else { throw ZipListingError.notAZip }
            let nameData = directory.subdata(in: directory.startIndex + nameStart ..< directory.startIndex + nameStart + nameLength)
            // UTF-8 first; legacy code pages fall back to Latin-1 so something readable is shown.
            let name = String(data: nameData, encoding: .utf8) ?? String(data: nameData, encoding: .isoLatin1) ?? ""
            let host = directory[directory.startIndex + position + 5], external = directory.u32(position + 38)
            let isSymlink = host == 3 && (external >> 16) & 0xF000 == 0xA000
            entries.append(ZipEntry(path: name, compressedSize: UInt64(directory.u32(position + 20)), size: UInt64(directory.u32(position + 24)), isSymlink: isSymlink))
            position = nameStart + nameLength + extraLength + commentLength
        }
        return entries
    }

    /// HTML page for Quick Look: a table of the entries, all text escaped.
    public static func page(for url: URL) -> String {
        let title = MarkdownHTML.escape(url.lastPathComponent)
        guard let entries = try? entries(at: url) else {
            return "<!doctype html><meta charset=\"utf-8\"><body style=\"font:15px -apple-system\"><p>Không đọc được nội dung \(title).</p>"
        }
        let rows = entries.map { entry -> String in
            let size = entry.isDirectory ? "" : ByteCountFormatter.string(fromByteCount: Int64(min(entry.size, UInt64(Int64.max))), countStyle: .file)
            return "<tr><td>\(MarkdownHTML.escape(entry.path))</td><td style=\"text-align:right\">\(size)</td></tr>"
        }.joined(separator: "\n")
        return """
        <!doctype html><html><head><meta charset="utf-8"><meta name="color-scheme" content="light dark">
        <style>body{font:14px -apple-system,sans-serif;margin:20px}td{padding:2px 12px 2px 0;font-family:ui-monospace,Menlo,monospace}</style></head>
        <body><h3>\(title)</h3><p>\(entries.count) mục</p><table>\(rows)</table></body></html>
        """
    }
}

private extension Data {
    func u16(_ offset: Int) -> UInt16 {
        UInt16(self[startIndex + offset]) | UInt16(self[startIndex + offset + 1]) << 8
    }

    func u32(_ offset: Int) -> UInt32 {
        UInt32(u16(offset)) | UInt32(u16(offset + 2)) << 16
    }
}
