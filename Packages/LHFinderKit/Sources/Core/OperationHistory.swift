import Foundation
import SQLite3

/// Every file operation is recorded here so it can be undone or reviewed.
/// Table layout matches replica/schema-local.sql (operation_history).
public final class OperationHistory {
    public enum Kind: String { case rename, move, copy, overwrite, deleteToTrash = "delete_to_trash", sync }
    public enum Status: String { case done, undone, failed }

    public struct Record: Equatable {
        public var id: Int64
        public var kind: Kind
        public var batchID: String
        public var srcPath: String
        public var dstPath: String?
        public var status: Status
        public var createdAt: Int64
    }

    public struct DBError: Error, LocalizedError {
        public let message: String
        public var errorDescription: String? { message }
    }

    private var db: OpaquePointer?

    public init(path: String) throws {
        guard sqlite3_open(path, &db) == SQLITE_OK else {
            let message = db.map { String(cString: sqlite3_errmsg($0)) } ?? "cannot open database"
            sqlite3_close(db)
            throw DBError(message: message)
        }
        try exec("pragma journal_mode = wal; pragma foreign_keys = on;")
        try exec("""
        create table if not exists operation_history (
          id integer primary key,
          kind text not null check (kind in ('rename','move','copy','overwrite','delete_to_trash','sync')),
          batch_id text not null,
          src_path text not null,
          dst_path text,
          backup_path text,
          status text not null default 'done' check (status in ('done','undone','failed')),
          error text,
          created_at integer not null default (unixepoch()),
          updated_at integer not null default (unixepoch())
        );
        create index if not exists operation_history_batch on operation_history (batch_id);
        create index if not exists operation_history_created on operation_history (created_at desc);
        """)
    }

    deinit { sqlite3_close(db) }

    @discardableResult
    public func record(kind: Kind, batchID: String, src: String, dst: String? = nil) throws -> Int64 {
        let stmt = try prepare("insert into operation_history (kind, batch_id, src_path, dst_path) values (?,?,?,?)")
        defer { sqlite3_finalize(stmt) }
        bind(stmt, 1, kind.rawValue); bind(stmt, 2, batchID); bind(stmt, 3, src); bind(stmt, 4, dst)
        guard sqlite3_step(stmt) == SQLITE_DONE else { throw DBError(message: lastError()) }
        return sqlite3_last_insert_rowid(db)
    }

    public func markBatch(_ batchID: String, as status: Status) throws {
        let stmt = try prepare("update operation_history set status = ?, updated_at = unixepoch() where batch_id = ?")
        defer { sqlite3_finalize(stmt) }
        bind(stmt, 1, status.rawValue); bind(stmt, 2, batchID)
        guard sqlite3_step(stmt) == SQLITE_DONE else { throw DBError(message: lastError()) }
    }

    public func recent(limit: Int = 50) throws -> [Record] {
        let stmt = try prepare("""
            select id, kind, batch_id, src_path, dst_path, status, created_at
            from operation_history order by id desc limit ?
            """)
        defer { sqlite3_finalize(stmt) }
        sqlite3_bind_int64(stmt, 1, Int64(limit))
        var rows: [Record] = []
        while sqlite3_step(stmt) == SQLITE_ROW {
            rows.append(Record(
                id: sqlite3_column_int64(stmt, 0),
                kind: Kind(rawValue: text(stmt, 1) ?? "") ?? .rename,
                batchID: text(stmt, 2) ?? "",
                srcPath: text(stmt, 3) ?? "",
                dstPath: text(stmt, 4),
                status: Status(rawValue: text(stmt, 5) ?? "") ?? .done,
                createdAt: sqlite3_column_int64(stmt, 6)))
        }
        return rows
    }

    // MARK: SQLite helpers

    private func exec(_ sql: String) throws {
        guard sqlite3_exec(db, sql, nil, nil, nil) == SQLITE_OK else { throw DBError(message: lastError()) }
    }

    private func prepare(_ sql: String) throws -> OpaquePointer? {
        var stmt: OpaquePointer?
        guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK else { throw DBError(message: lastError()) }
        return stmt
    }

    private func lastError() -> String { db.map { String(cString: sqlite3_errmsg($0)) } ?? "unknown error" }

    private let transient = unsafeBitCast(-1, to: sqlite3_destructor_type.self)

    private func bind(_ stmt: OpaquePointer?, _ index: Int32, _ value: String?) {
        if let value { sqlite3_bind_text(stmt, index, value, -1, transient) } else { sqlite3_bind_null(stmt, index) }
    }

    private func text(_ stmt: OpaquePointer?, _ column: Int32) -> String? {
        sqlite3_column_text(stmt, column).map { String(cString: $0) }
    }
}
