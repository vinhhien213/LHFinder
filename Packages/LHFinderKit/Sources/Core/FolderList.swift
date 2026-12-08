import Foundation
import SQLite3

public struct FolderEntry: Equatable {
    public var path: String
    /// False when the folder is gone (deleted, unmounted); shown greyed out, never removed silently.
    public var exists: Bool
}

public enum FolderListError: Error, Equatable, LocalizedError {
    case notAFolder(String)
    case badPosition
    case database(String)

    public var errorDescription: String? {
        switch self {
        case .notAFolder(let path): return "\(URL(fileURLWithPath: path).lastPathComponent) không phải là thư mục có thật."
        case .badPosition: return "Vị trí sắp xếp không hợp lệ."
        case .database(let message): return "Lỗi cơ sở dữ liệu: \(message)"
        }
    }
}

/// Favorite and recent folders for Copy To / Move To.
/// Tables match replica/schema-local.sql. The app writes; the Finder extension only reads.
public final class FolderList {
    public static let maxRecents = 10
    private var db: OpaquePointer?

    /// Read-write, creates the tables. For the app only.
    public convenience init(path: String) throws {
        try self.init(path: path, readOnly: false)
    }

    /// Read-only: never creates a file, a table or a pragma change, and waits at most 0.2 s on a lock.
    /// For the Finder extension, which must never block or write. Fails if the database does not exist yet.
    public convenience init(readOnlyPath path: String) throws {
        try self.init(path: path, readOnly: true)
    }

    private init(path: String, readOnly: Bool) throws {
        let flags = readOnly ? SQLITE_OPEN_READONLY : (SQLITE_OPEN_READWRITE | SQLITE_OPEN_CREATE)
        guard sqlite3_open_v2(path, &db, flags, nil) == SQLITE_OK else {
            let message = db.map { String(cString: sqlite3_errmsg($0)) } ?? "cannot open database"
            sqlite3_close(db)
            throw FolderListError.database(message)
        }
        sqlite3_busy_timeout(db, readOnly ? 200 : 2000)
        if readOnly { return }
        try exec("pragma journal_mode = wal;")
        try exec("""
        create table if not exists favorite_folders (
          id integer primary key,
          path text not null unique,
          bookmark blob,
          sort_order integer not null default 0,
          created_at integer not null default (unixepoch())
        );
        create table if not exists recent_folders (
          id integer primary key,
          path text not null unique,
          last_used_at integer not null default (unixepoch())
        );
        create index if not exists recent_folders_used on recent_folders (last_used_at desc);
        """)
    }

    deinit { sqlite3_close(db) }

    // MARK: favorites

    /// - Parameter checkingExistence: when false no file system call is made and every entry reports
    ///   `exists == true` (unchecked). The Finder extension uses this so a disconnected network volume
    ///   cannot stall the menu; the app validates the destination later.
    public func favorites(checkingExistence: Bool = true) throws -> [FolderEntry] {
        try paths("select path from favorite_folders order by sort_order, id").map { entry($0, check: checkingExistence) }
    }

    /// Adds at the end. Adding a folder that is already a favorite changes nothing.
    public func addFavorite(_ url: URL) throws {
        let path = try existingFolderPath(url)
        try run("insert or ignore into favorite_folders (path, sort_order) values (?, (select coalesce(max(sort_order), 0) + 1 from favorite_folders))", [path])
    }

    public func removeFavorite(_ url: URL) throws {
        try run("delete from favorite_folders where path = ?", [url.standardizedFileURL.path])
    }

    public func moveFavorite(from: Int, to: Int) throws {
        var list = try paths("select path from favorite_folders order by sort_order, id")
        guard list.indices.contains(from), list.indices.contains(to) else { throw FolderListError.badPosition }
        list.insert(list.remove(at: from), at: to)
        try exec("begin")
        do {
            for (position, path) in list.enumerated() {
                try run("update favorite_folders set sort_order = ? where path = ?", [String(position + 1), path])
            }
            try exec("commit")
        } catch {
            try? exec("rollback") // best effort: the original error is what the caller needs
            throw error
        }
    }

    // MARK: recents

    /// Newest first.
    public func recents(limit: Int = FolderList.maxRecents, checkingExistence: Bool = true) throws -> [FolderEntry] {
        try paths("select path from recent_folders order by last_used_at desc, id desc limit \(max(0, limit))")
            .map { entry($0, check: checkingExistence) }
    }

    /// Marks a folder as just used and keeps only the newest `maxRecents`.
    public func touchRecent(_ url: URL) throws {
        let path = try existingFolderPath(url)
        // Strictly newer than every row, so order stays right even within one second.
        try run("""
            insert into recent_folders (path, last_used_at)
            values (?, max(unixepoch(), (select coalesce(max(last_used_at), 0) + 1 from recent_folders)))
            on conflict(path) do update set last_used_at = excluded.last_used_at
            """, [path])
        try run("""
            delete from recent_folders where id not in
            (select id from recent_folders order by last_used_at desc, id desc limit \(Self.maxRecents))
            """, [])
    }

    // MARK: helpers

    private func entry(_ path: String, check: Bool = true) -> FolderEntry {
        guard check else { return FolderEntry(path: path, exists: true) }
        var isDirectory: ObjCBool = false
        let exists = FileManager.default.fileExists(atPath: path, isDirectory: &isDirectory) && isDirectory.boolValue
        return FolderEntry(path: path, exists: exists)
    }

    private func existingFolderPath(_ url: URL) throws -> String {
        let path = url.standardizedFileURL.path
        guard entry(path).exists else { throw FolderListError.notAFolder(path) }
        return path
    }

    private func exec(_ sql: String) throws {
        guard sqlite3_exec(db, sql, nil, nil, nil) == SQLITE_OK else { throw FolderListError.database(lastError()) }
    }

    private func run(_ sql: String, _ values: [String]) throws {
        let stmt = try prepare(sql)
        defer { sqlite3_finalize(stmt) }
        bind(stmt, values)
        guard sqlite3_step(stmt) == SQLITE_DONE else { throw FolderListError.database(lastError()) }
    }

    private func paths(_ sql: String) throws -> [String] {
        let stmt = try prepare(sql)
        defer { sqlite3_finalize(stmt) }
        var rows: [String] = []
        while sqlite3_step(stmt) == SQLITE_ROW {
            if let text = sqlite3_column_text(stmt, 0) { rows.append(String(cString: text)) }
        }
        return rows
    }

    private func prepare(_ sql: String) throws -> OpaquePointer? {
        var stmt: OpaquePointer?
        guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK else { throw FolderListError.database(lastError()) }
        return stmt
    }

    private func bind(_ stmt: OpaquePointer?, _ values: [String]) {
        let transient = unsafeBitCast(-1, to: sqlite3_destructor_type.self)
        for (index, value) in values.enumerated() { sqlite3_bind_text(stmt, Int32(index + 1), value, -1, transient) }
    }

    private func lastError() -> String { db.map { String(cString: sqlite3_errmsg($0)) } ?? "unknown error" }
}
