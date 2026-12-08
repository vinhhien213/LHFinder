import XCTest
import Core
@testable import FileOps

final class SevenZipArchiverTests: XCTestCase {
    private var dir: URL!
    private var helper: URL!
    private let fm = FileManager.default

    override func setUpWithError() throws {
        // Tests/FileOpsTests/<file> -> repo root is five levels up from the file.
        var root = URL(fileURLWithPath: #filePath)
        for _ in 0..<5 { root.deleteLastPathComponent() }
        helper = try XCTUnwrap(HelperLocator.url(for: "7zz", extraFolders: [root.appendingPathComponent("Helpers")]), "Helpers/7zz is missing")
        dir = fm.temporaryDirectory.appendingPathComponent("lh-7z-\(UUID().uuidString)")
        try fm.createDirectory(at: dir.appendingPathComponent("folder"), withIntermediateDirectories: true)
        try "one".write(to: dir.appendingPathComponent("one.txt"), atomically: true, encoding: .utf8)
        try "Báo cáo".write(to: dir.appendingPathComponent("folder/Báo cáo.txt"), atomically: true, encoding: .utf8)
    }

    override func tearDownWithError() throws { try? fm.removeItem(at: dir) }

    func testRoundTrip() throws {
        let archive = dir.appendingPathComponent("a.7z")
        try SevenZipArchiver.compress([dir.appendingPathComponent("one.txt"), dir.appendingPathComponent("folder")], to: archive, helper: helper)
        XCTAssertTrue(try SevenZipArchiver.entries(of: archive, helper: helper).contains("one.txt"))
        let out = dir.appendingPathComponent("out")
        try SevenZipArchiver.extract(archive, to: out, helper: helper)
        XCTAssertEqual(try String(contentsOf: out.appendingPathComponent("one.txt"), encoding: .utf8), "one")
        XCTAssertEqual(fm.contents(atPath: out.appendingPathComponent("folder").path + "/Báo cáo.txt").flatMap { String(data: $0, encoding: .utf8) }, "Báo cáo")
    }

    func testExistingArchiveIsNeverOverwrittenAndEmptyInputIsRefused() throws {
        let archive = dir.appendingPathComponent("a.7z")
        try "keep".write(to: archive, atomically: true, encoding: .utf8)
        XCTAssertThrowsError(try SevenZipArchiver.compress([dir.appendingPathComponent("one.txt")], to: archive, helper: helper)) { XCTAssertEqual($0 as? ZipError, .outputExists(archive)) }
        XCTAssertEqual(try String(contentsOf: archive, encoding: .utf8), "keep")
        XCTAssertThrowsError(try SevenZipArchiver.compress([], to: dir.appendingPathComponent("n.7z"), helper: helper)) { XCTAssertEqual($0 as? ZipError, .nothingToCompress) }
    }

    func testNotAnArchiveFailsWithoutCreatingTheFolder() throws {
        let bad = dir.appendingPathComponent("bad.7z")
        try "not an archive".write(to: bad, atomically: true, encoding: .utf8)
        let out = dir.appendingPathComponent("never")
        XCTAssertThrowsError(try SevenZipArchiver.extract(bad, to: out, helper: helper))
        XCTAssertFalse(fm.fileExists(atPath: out.path))
    }

    func testSymlinkEntriesAreRefusedOnExtract() throws {
        let src = dir.appendingPathComponent("link-src")
        try fm.createDirectory(at: src, withIntermediateDirectories: true)
        try fm.createSymbolicLink(atPath: src.appendingPathComponent("escape").path, withDestinationPath: "/etc")
        let archive = dir.appendingPathComponent("link.7z")
        let p = Process()
        p.executableURL = helper
        p.arguments = ["a", "-t7z", "-snl", "-bd", "-y", archive.path, "escape"]
        p.currentDirectoryURL = src
        p.standardOutput = FileHandle.nullDevice
        try p.run(); p.waitUntilExit()
        XCTAssertEqual(try SevenZipArchiver.items(of: archive, helper: helper).first?.isSymlink, true)
        let out = dir.appendingPathComponent("out-link")
        XCTAssertThrowsError(try SevenZipArchiver.extract(archive, to: out, helper: helper)) { XCTAssertEqual($0 as? ZipError, .unsafeEntry("escape")) }
        XCTAssertFalse(fm.fileExists(atPath: out.path))
    }

    func testRegularFilesAreNotFlaggedAsLinks() throws {
        let archive = dir.appendingPathComponent("a.7z")
        try SevenZipArchiver.compress([dir.appendingPathComponent("one.txt"), dir.appendingPathComponent("folder")], to: archive, helper: helper)
        XCTAssertTrue(try SevenZipArchiver.items(of: archive, helper: helper).allSatisfy { !$0.isSymlink })
    }
}
