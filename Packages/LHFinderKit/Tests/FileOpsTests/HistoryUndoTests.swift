import XCTest
@testable import FileOps

private final class TrashFake: Trashing {
    let dir: URL
    private(set) var trashed: [URL] = []
    init(dir: URL) { self.dir = dir }
    func trash(_ url: URL) throws -> URL {
        let target = dir.appendingPathComponent(UUID().uuidString + "-" + url.lastPathComponent)
        try FileManager.default.moveItem(at: url, to: target)
        trashed.append(target)
        return target
    }
}

final class HistoryUndoTests: XCTestCase {
    private let fm = FileManager.default
    private var root: URL!, trashDir: URL!, trash: TrashFake!

    override func setUpWithError() throws {
        root = fm.temporaryDirectory.appendingPathComponent("lh-undo-\(UUID().uuidString)")
        trashDir = root.appendingPathComponent("trash-fake")
        try fm.createDirectory(at: trashDir, withIntermediateDirectories: true)
        trash = TrashFake(dir: trashDir)
    }

    override func tearDownWithError() throws { try? fm.removeItem(at: root) }

    @discardableResult
    private func file(_ path: String, _ text: String = "x") throws -> URL {
        let url = root.appendingPathComponent(path)
        try fm.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try text.write(to: url, atomically: true, encoding: .utf8)
        return url
    }

    private func exists(_ url: URL) -> Bool { fm.fileExists(atPath: url.path) }

    func testUndoOfARenameRestoresTheOldName() throws {
        let old = root.appendingPathComponent("a.txt"), new = try file("b.txt", "data")
        try HistoryUndo.undo([UndoEntry(operation: .rename, source: old, destination: new)], trash: trash)
        XCTAssertEqual(try String(contentsOf: old, encoding: .utf8), "data")
        XCTAssertFalse(exists(new))
    }

    func testUndoOfASwapWorks() throws {
        let a = try file("a.txt", "A"), b = try file("b.txt", "B")
        // After the swap a.txt holds what was b.txt and the other way round.
        try HistoryUndo.undo([UndoEntry(operation: .rename, source: b, destination: a),
                              UndoEntry(operation: .rename, source: a, destination: b)], trash: trash)
        XCTAssertEqual(try String(contentsOf: a, encoding: .utf8), "B")
        XCTAssertEqual(try String(contentsOf: b, encoding: .utf8), "A")
    }

    func testUndoOfAMoveBringsTheFileBackToItsFolder() throws {
        let original = root.appendingPathComponent("src/a.txt"), moved = try file("dst/a.txt", "data")
        try fm.createDirectory(at: original.deletingLastPathComponent(), withIntermediateDirectories: true)
        try HistoryUndo.undo([UndoEntry(operation: .move, source: original, destination: moved)], trash: trash)
        XCTAssertEqual(try String(contentsOf: original, encoding: .utf8), "data")
        XCTAssertFalse(exists(moved))
    }

    func testUndoOfACopyTrashesTheCopyAndKeepsTheOriginal() throws {
        let original = try file("src/a.txt", "data"), copy = try file("dst/a.txt", "data")
        try HistoryUndo.undo([UndoEntry(operation: .copy, source: original, destination: copy)], trash: trash)
        XCTAssertTrue(exists(original))
        XCTAssertFalse(exists(copy))
        XCTAssertEqual(trash.trashed.count, 1)
    }

    func testAMissingResultFailsBeforeAnythingChanges() throws {
        let kept = try file("dst/keep.txt"), ghost = root.appendingPathComponent("dst/ghost.txt")
        let entries = [UndoEntry(operation: .copy, source: root.appendingPathComponent("o1"), destination: kept),
                       UndoEntry(operation: .move, source: root.appendingPathComponent("o2"), destination: ghost)]
        XCTAssertThrowsError(try HistoryUndo.undo(entries, trash: trash)) {
            XCTAssertEqual($0 as? FileOpsError, .sourceMissing(ghost))
        }
        XCTAssertTrue(exists(kept))
        XCTAssertTrue(trash.trashed.isEmpty)
    }

    func testAnOccupiedOriginalLocationRefusesAndChangesNothing() throws {
        let original = try file("a.txt", "someone else's"), moved = try file("b.txt", "mine")
        XCTAssertThrowsError(try HistoryUndo.undo([UndoEntry(operation: .rename, source: original, destination: moved)], trash: trash))
        XCTAssertEqual(try String(contentsOf: original, encoding: .utf8), "someone else's")
        XCTAssertEqual(try String(contentsOf: moved, encoding: .utf8), "mine")
    }

    func testUndoOfAReplacingCopyTrashesTheNewFileThenRestoresTheOldOne() throws {
        let original = try file("src/a.txt", "new"), target = try file("dst/a.txt", "new")
        let oldInTrash = try file("trash-fake/old-a.txt", "old")
        let entries = [UndoEntry(operation: .copy, source: original, destination: target),
                       UndoEntry(operation: .move, source: target, destination: oldInTrash)]
        try HistoryUndo.undo(entries, trash: trash)
        XCTAssertEqual(try String(contentsOf: target, encoding: .utf8), "old")
        XCTAssertEqual(try String(contentsOf: original, encoding: .utf8), "new")
    }
}

