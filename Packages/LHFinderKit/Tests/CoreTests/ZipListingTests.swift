import XCTest
@testable import Core

final class ZipListingTests: XCTestCase {
    private var dir: URL!

    override func setUpWithError() throws {
        dir = FileManager.default.temporaryDirectory.appendingPathComponent("lh-zip-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: dir.appendingPathComponent("src/sub"), withIntermediateDirectories: true)
        try "hello hello hello".write(to: dir.appendingPathComponent("src/a.txt"), atomically: true, encoding: .utf8)
        try "x".write(to: dir.appendingPathComponent("src/sub/Báo cáo.txt"), atomically: true, encoding: .utf8)
    }

    override func tearDownWithError() throws { try? FileManager.default.removeItem(at: dir) }

    private func makeZip() throws -> URL {
        let zip = dir.appendingPathComponent("a.zip")
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/zip")
        process.currentDirectoryURL = dir.appendingPathComponent("src")
        process.arguments = ["-r", "-q", zip.path, "."]
        try process.run(); process.waitUntilExit()
        XCTAssertEqual(process.terminationStatus, 0)
        return zip
    }

    func testListsFilesFoldersAndSizes() throws {
        let entries = try ZipListing.entries(at: try makeZip())
        let paths = entries.map(\.path)
        XCTAssertTrue(paths.contains("a.txt"), "\(paths)")
        XCTAssertTrue(paths.contains("sub/"))
        XCTAssertEqual(entries.first { $0.path == "a.txt" }?.size, 17)
        XCTAssertTrue(entries.first { $0.path == "sub/" }?.isDirectory == true)
    }

    func testVietnameseNamesSurvive() throws {
        XCTAssertTrue(try ZipListing.entries(at: try makeZip()).map { $0.path.precomposedStringWithCanonicalMapping }.contains("sub/Báo cáo.txt"))
    }

    func testNonZipAndMissingFilesAreRefused() throws {
        let text = dir.appendingPathComponent("t.zip")
        try String(repeating: "not a zip ", count: 20).write(to: text, atomically: true, encoding: .utf8)
        XCTAssertThrowsError(try ZipListing.entries(at: text)) { XCTAssertEqual($0 as? ZipListingError, .notAZip) }
        XCTAssertThrowsError(try ZipListing.entries(at: dir.appendingPathComponent("none.zip"))) { XCTAssertEqual($0 as? ZipListingError, .cannotRead) }
    }

    func testTruncatedZipDoesNotCrash() throws {
        let data = try Data(contentsOf: try makeZip())
        let cut = dir.appendingPathComponent("cut.zip")
        try data.prefix(data.count - 30).write(to: cut)
        XCTAssertThrowsError(try ZipListing.entries(at: cut))
    }

    func testPageEscapesNamesAndHandlesBadFiles() throws {
        let hostile = dir.appendingPathComponent("<b>.zip")
        try "junk".write(to: hostile, atomically: true, encoding: .utf8)
        let page = ZipListing.page(for: hostile)
        XCTAssertFalse(page.contains("<b>"))
        XCTAssertTrue(ZipListing.page(for: try makeZip()).contains("a.txt"))
    }
}
