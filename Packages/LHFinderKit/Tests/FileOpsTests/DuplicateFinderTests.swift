import XCTest
@testable import FileOps

private final class TrashFake: Trashing {
    let dir: URL
    init(dir: URL) { self.dir = dir }
    func trash(_ url: URL) throws -> URL {
        let target = dir.appendingPathComponent(UUID().uuidString + "-" + url.lastPathComponent)
        try FileManager.default.moveItem(at: url, to: target)
        return target
    }
}

final class DuplicateFinderTests: XCTestCase {
    private let fm = FileManager.default
    private var root: URL!, trashDir: URL!

    override func setUpWithError() throws {
        root = fm.temporaryDirectory.appendingPathComponent("lh-dupes-\(UUID().uuidString)")
        trashDir = root.appendingPathComponent("trash-fake")
        try fm.createDirectory(at: trashDir, withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws { try? fm.removeItem(at: root) }

    @discardableResult
    private func file(_ path: String, _ text: String) throws -> URL {
        let url = root.appendingPathComponent("data").appendingPathComponent(path)
        try fm.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try text.write(to: url, atomically: true, encoding: .utf8)
        return url
    }

    private var data: URL { root.appendingPathComponent("data") }

    func testIdenticalFilesInDifferentFoldersAreGrouped() throws {
        try file("a/x.txt", "same content"); try file("b/y.txt", "same content"); try file("c/z.txt", "other content")
        let groups = try DuplicateFinder.scan([data])
        XCTAssertEqual(groups.count, 1)
        XCTAssertEqual(groups[0].files.map(\.lastPathComponent), ["x.txt", "y.txt"])
    }

    func testSameSizeButDifferentContentIsNotADuplicate() throws {
        try file("a.txt", "aaaa"); try file("b.txt", "bbbb")
        XCTAssertTrue(try DuplicateFinder.scan([data]).isEmpty)
    }

    func testEmptyFilesHiddenFilesAndSymlinksAreIgnored() throws {
        try file("e1.txt", ""); try file("e2.txt", "")
        try file(".h1", "hidden same"); try file(".h2", "hidden same")
        let real = try file("real.txt", "linked content")
        try fm.createSymbolicLink(at: data.appendingPathComponent("link.txt"), withDestinationURL: real)
        XCTAssertTrue(try DuplicateFinder.scan([data]).isEmpty)
    }

    func testLargerGroupsComeFirstAndThreeCopiesFormOneGroup() throws {
        for name in ["1", "2", "3"] { try file("big\(name).txt", String(repeating: "x", count: 500)) }
        try file("s1.txt", "ss"); try file("s2.txt", "ss")
        let groups = try DuplicateFinder.scan([data])
        XCTAssertEqual(groups.map(\.files.count), [3, 2])
        XCTAssertEqual(groups.map(\.size), [500, 2])
    }

    func testTrashExtrasKeepsTheChosenFileAndTrashesTheRest() throws {
        let a = try file("a.txt", "dup"), b = try file("b.txt", "dup"), c = try file("c.txt", "dup")
        let group = try XCTUnwrap(try DuplicateFinder.scan([data]).first)
        let trashed = try DuplicateFinder.trashExtras(of: group, keeping: b, trash: TrashFake(dir: trashDir))
        XCTAssertEqual(trashed.count, 2)
        XCTAssertTrue(fm.fileExists(atPath: b.path))
        XCTAssertFalse(fm.fileExists(atPath: a.path) || fm.fileExists(atPath: c.path))
    }

    func testAKeeperOutsideTheGroupTrashesNothing() throws {
        let a = try file("a.txt", "dup"), b = try file("b.txt", "dup")
        let group = try XCTUnwrap(try DuplicateFinder.scan([data]).first)
        let stranger = root.appendingPathComponent("elsewhere.txt")
        XCTAssertThrowsError(try DuplicateFinder.trashExtras(of: group, keeping: stranger, trash: TrashFake(dir: trashDir)))
        XCTAssertTrue(fm.fileExists(atPath: a.path) && fm.fileExists(atPath: b.path))
    }

    func testScanningNeverModifiesAnything() throws {
        let a = try file("a.txt", "dup"); try file("b.txt", "dup")
        let before = try Data(contentsOf: a)
        _ = try DuplicateFinder.scan([data])
        XCTAssertEqual(try Data(contentsOf: a), before)
        XCTAssertEqual(try fm.contentsOfDirectory(atPath: data.path).sorted(), ["a.txt", "b.txt"])
    }
}
