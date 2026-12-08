import XCTest
@testable import FileOps

final class BatchRenameTests: XCTestCase {
    private var dir: URL!

    override func setUpWithError() throws {
        dir = FileManager.default.temporaryDirectory.appendingPathComponent("lh-rename-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: dir)
    }

    private func make(_ name: String, _ content: String) throws -> URL {
        let url = dir.appendingPathComponent(name)
        try content.write(to: url, atomically: true, encoding: .utf8)
        return url
    }

    func testPreviewUsesCounterNameAndKeepsExtension() throws {
        let a = dir.appendingPathComponent("anh.jpg"), b = dir.appendingPathComponent("note")
        let pairs = BatchRename.preview(files: [a, b], pattern: "Trip-{n}-{name}", start: 5)
        XCTAssertEqual(pairs.map { $0.to.lastPathComponent }, ["Trip-5-anh.jpg", "Trip-6-note"])
    }

    func testPreviewReplacesSlashAndColonAndFallsBackWhenEmpty() {
        let a = dir.appendingPathComponent("x.txt")
        XCTAssertEqual(BatchRename.preview(files: [a], pattern: "a/b:c", start: 1)[0].to.lastPathComponent, "a-b-c.txt")
        XCTAssertEqual(BatchRename.preview(files: [a], pattern: "  ", start: 3)[0].to.lastPathComponent, "File-3.txt")
        XCTAssertEqual(BatchRename.preview(files: [a], pattern: "..", start: 4)[0].to.lastPathComponent, "File-4.txt")
    }

    func testSwappingTwoNamesDoesNotOverwrite() throws {
        let a = try make("a.txt", "A"), b = try make("b.txt", "B")
        _ = try BatchRename.rename([RenamePair(from: a, to: b), RenamePair(from: b, to: a)])
        XCTAssertEqual(try String(contentsOf: a, encoding: .utf8), "B")
        XCTAssertEqual(try String(contentsOf: b, encoding: .utf8), "A")
    }

    func testExistingUnrelatedFileIsNeverOverwritten() throws {
        let a = try make("a.txt", "A"), taken = try make("taken.txt", "T")
        XCTAssertThrowsError(try BatchRename.rename([RenamePair(from: a, to: taken)]))
        XCTAssertEqual(try String(contentsOf: taken, encoding: .utf8), "T")
        XCTAssertTrue(FileManager.default.fileExists(atPath: a.path))
    }

    func testDuplicateDestinationsAreRejectedBeforeAnythingMoves() throws {
        let a = try make("a.txt", "A"), b = try make("b.txt", "B")
        let target = dir.appendingPathComponent("same.txt")
        XCTAssertThrowsError(try BatchRename.rename([RenamePair(from: a, to: target), RenamePair(from: b, to: target)]))
        XCTAssertTrue(FileManager.default.fileExists(atPath: a.path))
        XCTAssertTrue(FileManager.default.fileExists(atPath: b.path))
    }

    func testUndoByReversingPairs() throws {
        let a = try make("a.txt", "A")
        let b = dir.appendingPathComponent("b.txt")
        let done = try BatchRename.rename([RenamePair(from: a, to: b)])
        _ = try BatchRename.rename(done.map { RenamePair(from: $0.to, to: $0.from) })
        XCTAssertTrue(FileManager.default.fileExists(atPath: a.path))
        XCTAssertFalse(FileManager.default.fileExists(atPath: b.path))
    }

    func testMissingSourceInTheMiddleRollsTheWholeBatchBack() throws {
        let a = try make("a.txt", "A"), b = try make("b.txt", "B")
        let ghost = dir.appendingPathComponent("ghost.txt")
        XCTAssertThrowsError(try BatchRename.rename([
            RenamePair(from: a, to: dir.appendingPathComponent("a2.txt")),
            RenamePair(from: ghost, to: dir.appendingPathComponent("g2.txt")),
            RenamePair(from: b, to: dir.appendingPathComponent("b2.txt"))
        ]))
        XCTAssertEqual(try String(contentsOf: a, encoding: .utf8), "A")
        XCTAssertEqual(try String(contentsOf: b, encoding: .utf8), "B")
        XCTAssertFalse(FileManager.default.fileExists(atPath: dir.appendingPathComponent("a2.txt").path))
        let leftovers = try FileManager.default.contentsOfDirectory(atPath: dir.path).filter { $0.hasPrefix(".lhfinder-") }
        XCTAssertTrue(leftovers.isEmpty, "no temporary files may be left behind")
    }
}
