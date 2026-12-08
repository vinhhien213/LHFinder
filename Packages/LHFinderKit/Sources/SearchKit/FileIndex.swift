import Foundation
import PDFKit
import SQLite3

public struct IndexReport: Equatable {
    public var added = 0, updated = 0, removed = 0
}

public struct IndexHit: Equatable {
    public let url: URL
    public let snippet: String
}

public struct IndexResults: Equatable {
    public let topHit: URL?
    public let foundInside: [IndexHit]
    public let nameMatches: [URL]
}

public enum FileIndexError: Error, LocalizedError, Equatable {
    case database(String)

    public var errorDescription: String? {
        switch self { case .database(let message): return "Lỗi chỉ mục tìm kiếm: \(message)" }
    }
}

/// A local full-text index of file names and the content of small text files and PDFs (SQLite FTS5).
/// Searches ignore case and diacritics, and every word must match. Nothing leaves the Mac.
public final class FileIndex {
    public static let maxFiles = 100_000
    private var db: OpaquePointer?

    public init(path: String) throws {
        guard sqlite3_open(path, &db) == SQLITE_OK else {
            let message = db.map { String(cString: sqlite3_errmsg($0)) } ?? "cannot open database"
            sqlite3_close(db)
            throw FileIndexError.database(message)
        }
        try exec("""
        create table if not exists files (id integer primary key, path text not null unique, mtime integer not null, size integer not null);
        create virtual table if not exists docs using fts5(name, content, tokenize = 'unicode61');
        """)
    }

    deinit { sqlite3_close(db) }

    /// Adds new files, re-reads changed ones (by modification date and size) and forgets deleted ones.
    @discardableResult
    public func index(folders: [URL]) throws -> IndexReport {
        var report = IndexReport()
        var seen = Set<String>()
        try exec("begin")
        do {
            for folder in folders {
                let enumerator = FileManager.default.enumerator(
                    at: folder, includingPropertiesForKeys: [.isRegularFileKey, .fileSizeKey, .contentModificationDateKey],
                    options: [.skipsHiddenFiles, .skipsPackageDescendants])
                while let found = enumerator?.nextObject() as? URL {
                    try Task.checkCancellation()
                    let url = found.resolvingSymlinksInPath()   // one canonical spelling of every path
                    guard seen.count < Self.maxFiles,
                          let values = try? found.resourceValues(forKeys: [.isRegularFileKey, .fileSizeKey, .contentModificationDateKey]),
                          values.isRegularFile == true else { continue }
                    seen.insert(url.path)
                    let mtime = Int64(((values.contentModificationDate?.timeIntervalSince1970 ?? 0) * 1000).rounded())   // exact integer, no float round trip
                    let size = Int64(values.fileSize ?? 0)
                    switch try existing(url.path) {
                    case let (id?, oldMtime, oldSize) where oldMtime == mtime && oldSize == size: _ = id
                    case let (id?, _, _):
                        try remove(id: id); try insert(url, mtime: mtime, size: size); report.updated += 1
                    default:
                        try insert(url, mtime: mtime, size: size); report.added += 1
                    }
                }
            }
            // Stored paths are resolved, so compare against resolved folder paths.
            let prefixes = folders.map { $0.resolvingSymlinksInPath().path + "/" }
            for (id, path) in try allFiles() where !seen.contains(path) && prefixes.contains(where: { path.hasPrefix($0) }) {
                try remove(id: id); report.removed += 1
            }
            try exec("commit")
        } catch {
            try? exec("rollback") // best effort: the original error is what the caller needs
            throw error
        }
        return report
    }

    public func search(_ query: String, limit: Int = 50) throws -> IndexResults {
        let words = Self.fold(query).split(whereSeparator: { !$0.isLetter && !$0.isNumber }).map(String.init)
        guard !words.isEmpty else { return IndexResults(topHit: nil, foundInside: [], nameMatches: []) }
        let match = words.map { "\"\($0)\"*" }.joined(separator: " AND ")
        let names = try rows("select f.path from docs d join files f on f.id = d.rowid where docs match ? order by bm25(docs, 10, 1) limit ?",
                             ["name : (\(match))"], limit: limit).map { URL(fileURLWithPath: $0[0]) }
        let inside = try rows("select f.path, snippet(docs, 1, '[', ']', '…', 12) from docs d join files f on f.id = d.rowid where docs match ? order by bm25(docs, 10, 1) limit ?",
                              ["content : (\(match))"], limit: limit, columns: 2)
            .map { IndexHit(url: URL(fileURLWithPath: $0[0]), snippet: $0[1]) }
        return IndexResults(topHit: names.first ?? inside.first?.url, foundInside: inside, nameMatches: names)
    }

    // MARK: content

    static func fold(_ text: String) -> String {
        text.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: nil).replacingOccurrences(of: "đ", with: "d")
    }

    private static let textExtensions: Set<String> = ["txt", "md", "swift", "json", "csv", "log", "html", "css", "js", "php", "py", "yml", "yaml", "xml", "rtf"]

    private func content(of url: URL, size: Int64) -> String {
        let ext = url.pathExtension.lowercased()
        if Self.textExtensions.contains(ext), size < 1_000_000 { return (try? String(contentsOf: url, encoding: .utf8)) ?? "" }
        if ext == "pdf", size < 30_000_000, let document = PDFDocument(url: url) { return String((document.string ?? "").prefix(500_000)) }
        return ""
    }

    private func insert(_ url: URL, mtime: Int64, size: Int64) throws {
        try run("insert into files (path, mtime, size) values (?, ?, ?)", [url.path, String(mtime), String(size)])
        let id = sqlite3_last_insert_rowid(db)
        try run("insert into docs (rowid, name, content) values (?, ?, ?)", [String(id), Self.fold(url.lastPathComponent), Self.fold(content(of: url, size: size))])
    }

    private func remove(id: Int64) throws {
        try run("delete from docs where rowid = ?", [String(id)])
        try run("delete from files where id = ?", [String(id)])
    }

    // MARK: SQLite helpers

    private func existing(_ path: String) throws -> (Int64?, Int64, Int64) {
        let found = try rows("select id, mtime, size from files where path = ?", [path], limit: 1, columns: 3)
        guard let row = found.first else { return (nil, 0, 0) }
        return (Int64(row[0]), Int64(row[1]) ?? 0, Int64(row[2]) ?? 0)
    }

    private func allFiles() throws -> [(Int64, String)] {
        try rows("select id, path from files", [], limit: Int.max, columns: 2).compactMap { row in
            Int64(row[0]).map { ($0, row[1]) }
        }
    }

    private func exec(_ sql: String) throws {
        guard sqlite3_exec(db, sql, nil, nil, nil) == SQLITE_OK else { throw FileIndexError.database(lastError()) }
    }

    private func run(_ sql: String, _ values: [String]) throws {
        let stmt = try prepare(sql); defer { sqlite3_finalize(stmt) }
        bind(stmt, values)
        guard sqlite3_step(stmt) == SQLITE_DONE else { throw FileIndexError.database(lastError()) }
    }

    /// Runs a query whose parameters are `values` followed by `limit` (the SQL must end with `limit ?` or have a trailing placeholder-free tail).
    private func rows(_ sql: String, _ values: [String], limit: Int, columns: Int = 1) throws -> [[String]] {
        let stmt = try prepare(sql); defer { sqlite3_finalize(stmt) }
        bind(stmt, values)
        if sql.hasSuffix("limit ?") { sqlite3_bind_int64(stmt, Int32(values.count + 1), Int64(min(limit, Int(Int32.max)))) }
        var result: [[String]] = []
        while sqlite3_step(stmt) == SQLITE_ROW {
            result.append((0..<columns).map { sqlite3_column_text(stmt, Int32($0)).map { String(cString: $0) } ?? "" })
            if result.count >= limit { break }
        }
        return result
    }

    private func prepare(_ sql: String) throws -> OpaquePointer? {
        var stmt: OpaquePointer?
        guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK else { throw FileIndexError.database(lastError()) }
        return stmt
    }

    private func bind(_ stmt: OpaquePointer?, _ values: [String]) {
        let transient = unsafeBitCast(-1, to: sqlite3_destructor_type.self)
        for (i, value) in values.enumerated() { sqlite3_bind_text(stmt, Int32(i + 1), value, -1, transient) }
    }

    private func lastError() -> String { db.map { String(cString: sqlite3_errmsg($0)) } ?? "unknown error" }
}
