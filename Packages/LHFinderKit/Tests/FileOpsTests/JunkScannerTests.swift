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

final class JunkScannerTests: XCTestCase {
    private let fm = FileManager.default
    private var root: URL!, trashDir: URL!

    override func setUpWithError() throws {
        root = fm.temporaryDirectory.appendingPathComponent("lh-junk-\(UUID().uuidString)")
        trashDir = root.appendingPathComponent("trash-fake")
        try fm.createDirectory(at: trashDir, withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws { try? fm.removeItem(at: root) }

    @discardableResult
    private func file(_ path: String, _ text: String = "x") throws -> URL {
        let url = root.appendingPathComponent(path)
        try fm.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try text.write(to: url, atomically: true, encoding: .utf8)
        return url
    }

    func testFindsMetadataFilesAndLeavesRealFilesAlone() throws {
        try file("work/.DS_Store"); try file("work/sub/._photo.jpg"); try file("work/Thumbs.db"); try file("work/desktop.ini")
        try file("work/report.docx"); try file("work/.hidden-real-file"); try file("work/._")
        let items = JunkScanner.scan(folder: root.appendingPathComponent("work"))
        XCTAssertEqual(Set(items.map(\.url.lastPathComponent)), [".DS_Store", "._photo.jpg", "Thumbs.db", "desktop.ini"])
        XCTAssertEqual(Set(items.map(\.category)), [.dsStore, .appleDouble, .windowsThumbnail])
    }

    func testUserLibraryListsCacheFoldersAndLogsWithSizes() throws {
        try file("Library/Caches/com.app.a/blob1", String(repeating: "a", count: 5000))
        try file("Library/Caches/com.app.a/blob2", String(repeating: "a", count: 5000))
        try file("Library/Caches/com.app.b/blob", "tiny")
        try file("Library/Logs/old.log", "log")
        try file("Library/Preferences/keep.plist")
        let items = JunkScanner.scanUserLibrary(root.appendingPathComponent("Library"))
        XCTAssertEqual(items.map(\.url.lastPathComponent), ["com.app.a", "com.app.b", "old.log"].sorted { a, b in
            items.first { $0.url.lastPathComponent == a }!.size > items.first { $0.url.lastPathComponent == b }!.size })
        XCTAssertGreaterThanOrEqual(items.first { $0.url.lastPathComponent == "com.app.a" }?.size ?? 0, 10_000)
        XCTAssertFalse(items.contains { $0.url.lastPathComponent == "keep.plist" })
    }

    func testFilesInsideBundlesAndBehindSymlinksAreNotScanned() throws {
        try file("work/Some.app/Contents/.DS_Store")
        let outside = try file("elsewhere/.DS_Store")
        try fm.createSymbolicLink(at: root.appendingPathComponent("work/link"), withDestinationURL: outside.deletingLastPathComponent())
        XCTAssertTrue(JunkScanner.scan(folder: root.appendingPathComponent("work")).isEmpty)
    }

    func testScanningChangesNothing() throws {
        let junk = try file("work/.DS_Store")
        _ = JunkScanner.scan(folder: root.appendingPathComponent("work"))
        XCTAssertTrue(fm.fileExists(atPath: junk.path))
    }

    func testTrashMovesChosenItemsOnly() throws {
        let a = try file("work/.DS_Store"), keep = try file("work/sub/.DS_Store")
        let items = JunkScanner.scan(folder: root.appendingPathComponent("work")).filter { $0.url.resolvingSymlinksInPath().path == a.resolvingSymlinksInPath().path }
        _ = try JunkScanner.trash(items, trash: TrashFake(dir: trashDir))
        XCTAssertFalse(fm.fileExists(atPath: a.path))
        XCTAssertTrue(fm.fileExists(atPath: keep.path))
    }

    func testACraftedItemPointingAtARealFileIsRefused() throws {
        let precious = try file("work/thesis.docx")
        let crafted = JunkItem(url: precious, size: 1, category: .dsStore)
        XCTAssertThrowsError(try JunkScanner.trash([crafted], trash: TrashFake(dir: trashDir)))
        XCTAssertTrue(fm.fileExists(atPath: precious.path))
    }

    func testACraftedCacheItemOutsideACachesFolderIsRefused() throws {
        let folder = root.appendingPathComponent("Documents"); try fm.createDirectory(at: folder, withIntermediateDirectories: true)
        let crafted = JunkItem(url: folder, size: 1, category: .cache)
        XCTAssertThrowsError(try JunkScanner.trash([crafted], trash: TrashFake(dir: trashDir)))
        XCTAssertTrue(fm.fileExists(atPath: folder.path))
    }

    func testNothingIsTrashedWhenOneItemIsRefused() throws {
        let good = try file("work/.DS_Store"), precious = try file("work/thesis.docx")
        let items = [JunkItem(url: good, size: 1, category: .dsStore), JunkItem(url: precious, size: 1, category: .dsStore)]
        XCTAssertThrowsError(try JunkScanner.trash(items, trash: TrashFake(dir: trashDir)))
        XCTAssertTrue(fm.fileExists(atPath: good.path))
    }
}
