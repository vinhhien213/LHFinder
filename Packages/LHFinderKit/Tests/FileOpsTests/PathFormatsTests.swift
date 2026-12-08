import XCTest
@testable import FileOps

final class PathFormatsTests: XCTestCase {
    private var dir: URL!

    override func setUpWithError() throws {
        dir = FileManager.default.temporaryDirectory.appendingPathComponent("lh-paths-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws { try? FileManager.default.removeItem(at: dir) }

    func testPathAndName() {
        let url = URL(fileURLWithPath: "/Users/me/Báo cáo.txt")
        XCTAssertEqual(PathFormats.path(url), "/Users/me/Báo cáo.txt")
        XCTAssertEqual(PathFormats.name(url), "Báo cáo.txt")
    }

    func testEscapedPathEscapesSpacesQuotesAndShellCharacters() {
        let url = URL(fileURLWithPath: "/tmp/a b/it's (1) $x&y;z.txt")
        XCTAssertEqual(PathFormats.escapedPath(url), "/tmp/a\\ b/it\\'s\\ \\(1\\)\\ \\$x\\&y\\;z.txt")
    }

    func testPlainPathsAreLeftAlone() {
        XCTAssertEqual(PathFormats.escapedPath(URL(fileURLWithPath: "/usr/local/bin/tool-1.2_x")), "/usr/local/bin/tool-1.2_x")
    }

    func testCdCommandForAFileEntersItsParent() throws {
        let file = dir.appendingPathComponent("a.txt")
        try "x".write(to: file, atomically: true, encoding: .utf8)
        XCTAssertEqual(PathFormats.cdCommand(file), "cd '\(dir.path)'")
    }

    func testCdCommandForAFolderEntersTheFolderAndEscapesQuotes() throws {
        let folder = dir.appendingPathComponent("it's here")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        XCTAssertEqual(PathFormats.cdCommand(folder), "cd '\(dir.path)/it'\\''s here'")
    }

    func testLinesJoinsOneItemPerLine() {
        let urls = [URL(fileURLWithPath: "/a/one"), URL(fileURLWithPath: "/a/two")]
        XCTAssertEqual(PathFormats.lines(urls, PathFormats.name), "one\ntwo")
    }
}
