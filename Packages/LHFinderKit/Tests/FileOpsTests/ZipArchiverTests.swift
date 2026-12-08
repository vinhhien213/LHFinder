import XCTest
import Core
@testable import FileOps

final class ZipArchiverTests: XCTestCase {
    private var dir: URL!
    private let fm = FileManager.default

    override func setUpWithError() throws {
        dir = fm.temporaryDirectory.appendingPathComponent("lh-ziparch-\(UUID().uuidString)")
        try fm.createDirectory(at: dir.appendingPathComponent("a"), withIntermediateDirectories: true)
        try fm.createDirectory(at: dir.appendingPathComponent("b"), withIntermediateDirectories: true)
        try "one".write(to: dir.appendingPathComponent("a/one.txt"), atomically: true, encoding: .utf8)
        try "two".write(to: dir.appendingPathComponent("b/one.txt"), atomically: true, encoding: .utf8)
        try fm.createDirectory(at: dir.appendingPathComponent("folder"), withIntermediateDirectories: true)
        try "inner".write(to: dir.appendingPathComponent("folder/inner.txt"), atomically: true, encoding: .utf8)
    }

    override func tearDownWithError() throws { try? fm.removeItem(at: dir) }

    func testCompressAndExtractRoundTripFilesAndFolders() throws {
        let zip = dir.appendingPathComponent("out.zip")
        try ZipArchiver.compress([dir.appendingPathComponent("a/one.txt"), dir.appendingPathComponent("folder")], to: zip)
        let paths = try ZipListing.entries(at: zip).map(\.path)
        XCTAssertTrue(paths.contains("one.txt"), "\(paths)")
        XCTAssertTrue(paths.contains("folder/inner.txt"), "\(paths)")
        let out = dir.appendingPathComponent("extracted")
        try ZipArchiver.extract(zip, to: out)
        XCTAssertEqual(try String(contentsOf: out.appendingPathComponent("one.txt"), encoding: .utf8), "one")
        XCTAssertEqual(try String(contentsOf: out.appendingPathComponent("folder/inner.txt"), encoding: .utf8), "inner")
    }

    func testSameNamesFromDifferentFoldersAreBothKept() throws {
        let zip = dir.appendingPathComponent("out.zip")
        try ZipArchiver.compress([dir.appendingPathComponent("a/one.txt"), dir.appendingPathComponent("b/one.txt")], to: zip)
        XCTAssertEqual(try ZipListing.entries(at: zip).filter { !$0.isDirectory }.count, 2)
    }

    func testAnExistingZipIsNeverOverwritten() throws {
        let zip = dir.appendingPathComponent("out.zip")
        try "keep".write(to: zip, atomically: true, encoding: .utf8)
        XCTAssertThrowsError(try ZipArchiver.compress([dir.appendingPathComponent("a/one.txt")], to: zip)) { XCTAssertEqual($0 as? ZipError, .outputExists(zip)) }
        XCTAssertEqual(try String(contentsOf: zip, encoding: .utf8), "keep")
        XCTAssertThrowsError(try ZipArchiver.compress([], to: dir.appendingPathComponent("none.zip"))) { XCTAssertEqual($0 as? ZipError, .nothingToCompress) }
    }

    func testAnArchiveWithAParentPathIsRefusedAndNothingIsWritten() throws {
        // Build a ZIP with a "../evil.txt" entry by hand (stored, no compression).
        let name = Array("../evil.txt".utf8)
        func le16(_ v: Int) -> [UInt8] { [UInt8(v & 255), UInt8(v >> 8 & 255)] }
        func le32(_ v: Int) -> [UInt8] { le16(v & 0xFFFF) + le16(v >> 16) }
        let content = Array("x".utf8)
        var local: [UInt8] = le32(0x04034b50) + le16(20) + le16(0) + le16(0) + le16(0) + le16(0) + le32(0) + le32(1) + le32(1) + le16(name.count) + le16(0)
        local += name + content
        var central: [UInt8] = le32(0x02014b50) + le16(20) + le16(20) + le16(0) + le16(0) + le16(0) + le16(0) + le32(0) + le32(1) + le32(1) + le16(name.count) + le16(0) + le16(0) + le16(0) + le16(0) + le32(0) + le32(0)
        central += name
        let eocd: [UInt8] = le32(0x06054b50) + le16(0) + le16(0) + le16(1) + le16(1) + le32(central.count) + le32(local.count) + le16(0)
        let zip = dir.appendingPathComponent("evil.zip")
        try Data(local + central + eocd).write(to: zip)
        let out = dir.appendingPathComponent("target/inner")
        XCTAssertThrowsError(try ZipArchiver.extract(zip, to: out)) { XCTAssertEqual($0 as? ZipError, .unsafeEntry("../evil.txt")) }
        XCTAssertFalse(fm.fileExists(atPath: dir.appendingPathComponent("target/evil.txt").path))
        XCTAssertFalse(fm.fileExists(atPath: out.path))
    }

    private func zipWithSymlink() throws -> URL {
        let src = dir.appendingPathComponent("link-src")
        try fm.createDirectory(at: src, withIntermediateDirectories: true)
        try fm.createSymbolicLink(atPath: src.appendingPathComponent("escape").path, withDestinationPath: "/etc")
        let zip = dir.appendingPathComponent("link.zip")
        let p = Process()
        p.executableURL = URL(fileURLWithPath: "/usr/bin/zip")
        p.arguments = ["-y", "-r", "-q", zip.path, "escape"]
        p.currentDirectoryURL = src
        try p.run(); p.waitUntilExit()
        return zip
    }

    func testSymlinkEntriesAreFlaggedAndRefusedOnExtract() throws {
        let zip = try zipWithSymlink()
        XCTAssertEqual(try ZipListing.entries(at: zip).first?.isSymlink, true)
        let out = dir.appendingPathComponent("out-link")
        XCTAssertThrowsError(try ZipArchiver.extract(zip, to: out)) { XCTAssertEqual($0 as? ZipError, .unsafeEntry("escape")) }
        XCTAssertFalse(fm.fileExists(atPath: out.path))
    }

    func testFullListingDoesNotTruncateAndRefusesTooManyEntries() throws {
        let many = dir.appendingPathComponent("many")
        try fm.createDirectory(at: many, withIntermediateDirectories: true)
        for n in 0..<5 { try "x".write(to: many.appendingPathComponent("f\(n).txt"), atomically: true, encoding: .utf8) }
        let zip = dir.appendingPathComponent("many.zip")
        try ZipArchiver.compress([many], to: zip)
        XCTAssertEqual(try ZipListing.allEntries(at: zip, maxCount: 100).count, 6)
        XCTAssertThrowsError(try ZipListing.allEntries(at: zip, maxCount: 3)) { XCTAssertEqual($0 as? ZipListingError, .tooManyEntries) }
    }
}
