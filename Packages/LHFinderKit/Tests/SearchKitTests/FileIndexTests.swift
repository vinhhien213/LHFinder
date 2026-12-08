import XCTest
@testable import SearchKit

final class FileIndexTests: XCTestCase {
    private let fm = FileManager.default
    private var root: URL!, data: URL!, index: FileIndex!

    override func setUpWithError() throws {
        root = fm.temporaryDirectory.appendingPathComponent("lh-index-\(UUID().uuidString)")
        data = root.appendingPathComponent("data")
        try fm.createDirectory(at: data, withIntermediateDirectories: true)
        index = try FileIndex(path: root.appendingPathComponent("index.sqlite").path)
    }

    override func tearDownWithError() throws { index = nil; try? fm.removeItem(at: root) }

    @discardableResult
    private func file(_ path: String, _ text: String) throws -> URL {
        let url = data.appendingPathComponent(path)
        try fm.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try text.write(to: url, atomically: true, encoding: .utf8)
        return url
    }

    func testFindsByNameWithoutDiacritics() throws {
        try file("Hợp đồng thuê nhà.txt", "x")
        try index.index(folders: [data])
        XCTAssertEqual(try index.search("hop dong").nameMatches.map(\.lastPathComponent), ["Hợp đồng thuê nhà.txt"])
    }

    func testFindsInsideTextFilesWithASnippet() throws {
        try file("notes.md", "Cuộc họp về ngân sách quý ba, cần duyệt trước thứ sáu")
        try index.index(folders: [data])
        let result = try index.search("ngan sach")
        XCTAssertEqual(result.foundInside.map(\.url.lastPathComponent), ["notes.md"])
        XCTAssertTrue(result.foundInside[0].snippet.contains("[ngan]"), "matched words are marked; the stored text is the folded form: \(result.foundInside[0].snippet)")
    }

    func testTheTopHitPrefersANameMatch() throws {
        try file("budget.txt", "nothing relevant")
        try file("other.txt", "the budget is here")
        try index.index(folders: [data])
        let result = try index.search("budget")
        XCTAssertEqual(result.topHit?.lastPathComponent, "budget.txt")
        XCTAssertEqual(result.foundInside.map(\.url.lastPathComponent), ["other.txt"])
    }

    func testAllWordsMustMatch() throws {
        try file("a.txt", "red apple"); try file("b.txt", "red car")
        try index.index(folders: [data])
        XCTAssertEqual(try index.search("red apple").foundInside.map(\.url.lastPathComponent), ["a.txt"])
    }

    func testReindexingPicksUpEditsAndDeletions() throws {
        let a = try file("a.txt", "alpha"), b = try file("b.txt", "beta")
        try index.index(folders: [data])
        try "gamma".write(to: a, atomically: true, encoding: .utf8)
        try fm.setAttributes([.modificationDate: Date().addingTimeInterval(60)], ofItemAtPath: a.path)
        try fm.removeItem(at: b)
        let report = try index.index(folders: [data])
        XCTAssertEqual(report.updated, 1)
        XCTAssertEqual(report.removed, 1)
        XCTAssertTrue(try index.search("alpha").foundInside.isEmpty)
        XCTAssertEqual(try index.search("gamma").foundInside.count, 1)
        XCTAssertTrue(try index.search("beta").foundInside.isEmpty)
    }

    func testUnchangedFilesAreNotReadAgain() throws {
        try file("a.txt", "alpha")
        XCTAssertEqual(try index.index(folders: [data]).added, 1)
        let second = try index.index(folders: [data])
        XCTAssertEqual([second.added, second.updated, second.removed], [0, 0, 0])
    }

    func testHiddenFilesBinaryContentAndEmptyQueriesAreIgnored() throws {
        try file(".secret.txt", "hidden needle")
        try file("image.png", "needle in a binary file")
        try index.index(folders: [data])
        XCTAssertTrue(try index.search("needle").foundInside.isEmpty)
        XCTAssertEqual(try index.search("image").nameMatches.map(\.lastPathComponent), ["image.png"], "the name is indexed, not the content")
        XCTAssertNil(try index.search("   ").topHit)
    }

    func testQuotesAndOperatorsInTheQueryDoNotBreakTheSearch() throws {
        try file("a.txt", "plain text")
        try index.index(folders: [data])
        XCTAssertNoThrow(try index.search("\"plain\" OR NOT ( * ^ -"))
    }
}
