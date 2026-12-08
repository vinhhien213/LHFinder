import XCTest
@testable import SearchKit

final class FileSearchTests: XCTestCase {
    private var dir: URL!

    override func setUpWithError() throws {
        dir = FileManager.default.temporaryDirectory.appendingPathComponent("lh-search-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: dir)
    }

    @discardableResult
    private func write(_ name: String, _ text: String = "x") throws -> URL {
        let url = dir.appendingPathComponent(name)
        try text.write(to: url, atomically: true, encoding: .utf8)
        return url
    }

    private func names(_ query: String) -> Set<String> {
        Set(FileSearch.search(folder: dir, query: query).map { $0.lastPathComponent })
    }

    func testMatchesFileNameIgnoringCase() throws {
        try write("Invoice-2026.pdf")
        XCTAssertEqual(names("invoice"), ["Invoice-2026.pdf"])
    }

    func testMatchesContentOfTextFiles() throws {
        try write("notes.md", "meeting about the Budget")
        XCTAssertEqual(names("budget"), ["notes.md"])
    }

    func testDoesNotReadContentOfNonTextExtensions() throws {
        try write("data.bin", "secret-word")
        XCTAssertTrue(names("secret-word").isEmpty)
    }

    func testSkipsContentOfTextFilesOverOneMegabyte() throws {
        try write("big.txt", String(repeating: "a", count: FileSearch.maxTextFileBytes) + "needle")
        XCTAssertTrue(names("needle").isEmpty)
    }

    func testSkipsHiddenFiles() throws {
        try write(".hidden-needle.txt")
        XCTAssertTrue(names("needle").isEmpty)
    }

    func testStopsAtResultLimit() throws {
        for i in 0..<(FileSearch.maxResults + 20) { try write("hit-\(i).txt") }
        XCTAssertEqual(FileSearch.search(folder: dir, query: "hit").count, FileSearch.maxResults)
    }

    func testFindsFilesInSubfolders() throws {
        let sub = dir.appendingPathComponent("sub")
        try FileManager.default.createDirectory(at: sub, withIntermediateDirectories: true)
        try "x".write(to: sub.appendingPathComponent("deep-target.txt"), atomically: true, encoding: .utf8)
        XCTAssertEqual(names("deep-target"), ["deep-target.txt"])
    }

    // MARK: Vietnamese

    func testNameMatchesWithoutDiacritics() throws {
        try write("Đường đi Đà Nẵng.txt")
        XCTAssertEqual(names("duong di da nang"), ["Đường đi Đà Nẵng.txt"])
    }

    func testQueryWithDiacriticsMatchesPlainNames() throws {
        try write("Duong di Da Nang.txt")
        XCTAssertEqual(names("Đường đi Đà Nẵng"), ["Duong di Da Nang.txt"])
    }

    func testDStrokeFoldsInBothDirections() throws {
        try write("đ.txt"); try write("Đ-upper.txt")
        XCTAssertEqual(names("d"), ["đ.txt", "Đ-upper.txt"])
    }

    func testContentMatchesWithoutDiacritics() throws {
        try write("ghi-chu.md", "Hợp đồng thuê nhà số 5")
        XCTAssertEqual(names("hop dong thue nha"), ["ghi-chu.md"])
    }
}

