import XCTest
@testable import Core

final class FolderListTests: XCTestCase {
    private let fm = FileManager.default
    private var root: URL!
    private var list: FolderList!

    override func setUpWithError() throws {
        root = fm.temporaryDirectory.appendingPathComponent("lh-folders-\(UUID().uuidString)")
        try fm.createDirectory(at: root, withIntermediateDirectories: true)
        list = try FolderList(path: root.appendingPathComponent("db.sqlite").path)
    }

    override func tearDownWithError() throws {
        list = nil
        try? fm.removeItem(at: root)
    }

    @discardableResult
    private func folder(_ name: String) throws -> URL {
        let url = root.appendingPathComponent(name)
        try fm.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }

    private func names(_ entries: [FolderEntry]) -> [String] {
        entries.map { URL(fileURLWithPath: $0.path).lastPathComponent }
    }

    func testFavoritesKeepTheOrderTheyWereAddedIn() throws {
        for name in ["b", "a", "c"] { try list.addFavorite(folder(name)) }
        XCTAssertEqual(names(try list.favorites()), ["b", "a", "c"])
    }

    func testAddingTheSameFavoriteTwiceChangesNothing() throws {
        let a = try folder("a")
        try list.addFavorite(a); try list.addFavorite(a)
        XCTAssertEqual(try list.favorites().count, 1)
    }

    func testOnlyRealFoldersCanBeAdded() throws {
        let file = root.appendingPathComponent("plain.txt")
        try "x".write(to: file, atomically: true, encoding: .utf8)
        XCTAssertThrowsError(try list.addFavorite(file)) { XCTAssertEqual($0 as? FolderListError, .notAFolder(file.path)) }
        XCTAssertThrowsError(try list.addFavorite(root.appendingPathComponent("ghost")))
        XCTAssertThrowsError(try list.touchRecent(file))
        XCTAssertTrue(try list.favorites().isEmpty)
    }

    func testRemoveFavorite() throws {
        let a = try folder("a"), b = try folder("b")
        try list.addFavorite(a); try list.addFavorite(b)
        try list.removeFavorite(a)
        XCTAssertEqual(names(try list.favorites()), ["b"])
    }

    func testMoveFavoriteReorders() throws {
        for name in ["a", "b", "c"] { try list.addFavorite(folder(name)) }
        try list.moveFavorite(from: 2, to: 0)
        XCTAssertEqual(names(try list.favorites()), ["c", "a", "b"])
        try list.moveFavorite(from: 0, to: 1)
        XCTAssertEqual(names(try list.favorites()), ["a", "c", "b"])
    }

    func testMoveFavoriteRejectsBadPositions() throws {
        try list.addFavorite(folder("a"))
        XCTAssertThrowsError(try list.moveFavorite(from: 0, to: 5)) { XCTAssertEqual($0 as? FolderListError, .badPosition) }
        XCTAssertThrowsError(try list.moveFavorite(from: -1, to: 0))
    }

    func testRecentsAreNewestFirstAndTouchingMovesToTheTop() throws {
        let a = try folder("a"), b = try folder("b"), c = try folder("c")
        try list.touchRecent(a); try list.touchRecent(b); try list.touchRecent(c)
        XCTAssertEqual(names(try list.recents()), ["c", "b", "a"])
        try list.touchRecent(a)
        XCTAssertEqual(names(try list.recents()), ["a", "c", "b"])
    }

    func testRecentsKeepOnlyTheNewestTen() throws {
        for index in 1...12 { try list.touchRecent(folder("f\(index)")) }
        let recents = names(try list.recents(limit: 50))
        XCTAssertEqual(recents.count, FolderList.maxRecents)
        XCTAssertEqual(recents.first, "f12")
        XCTAssertFalse(recents.contains("f1") || recents.contains("f2"))
    }

    func testRecentsLimitParameter() throws {
        for name in ["a", "b", "c"] { try list.touchRecent(folder(name)) }
        XCTAssertEqual(names(try list.recents(limit: 2)), ["c", "b"])
    }

    func testAMissingFolderIsFlaggedNotRemoved() throws {
        let a = try folder("a"), b = try folder("b")
        try list.addFavorite(a); try list.addFavorite(b)
        try fm.removeItem(at: a)
        let favorites = try list.favorites()
        XCTAssertEqual(favorites.map(\.exists), [false, true])
        XCTAssertEqual(favorites.count, 2)
    }

    func testASecondConnectionSeesTheAppsWrites() throws {
        try list.addFavorite(folder("a"))
        let reader = try FolderList(path: root.appendingPathComponent("db.sqlite").path)
        XCTAssertEqual(names(try reader.favorites()), ["a"])
    }

    // MARK: read-only use by the Finder extension

    private var dbPath: String { root.appendingPathComponent("db.sqlite").path }

    func testReadOnlyOpenNeverCreatesTheDatabase() {
        let missing = root.appendingPathComponent("nope.sqlite").path
        XCTAssertThrowsError(try FolderList(readOnlyPath: missing))
        XCTAssertFalse(fm.fileExists(atPath: missing))
    }

    func testReadOnlyListSeesDataAndCannotWrite() throws {
        let a = try folder("a")
        try list.addFavorite(a); try list.touchRecent(a)
        let reader = try FolderList(readOnlyPath: dbPath)
        XCTAssertEqual(names(try reader.favorites()), ["a"])
        XCTAssertEqual(names(try reader.recents()), ["a"])
        XCTAssertThrowsError(try reader.addFavorite(try folder("b")))
        XCTAssertThrowsError(try reader.touchRecent(try folder("c")))
        XCTAssertEqual(names(try list.favorites()), ["a"])
    }

    func testExistenceCheckCanBeSkippedSoNoDiskAccessHappensPerFolder() throws {
        let a = try folder("a")
        try list.addFavorite(a)
        try fm.removeItem(at: a)
        XCTAssertEqual(try list.favorites().map(\.exists), [false])
        XCTAssertEqual(try list.favorites(checkingExistence: false).map(\.exists), [true], "unchecked entries are reported as existing")
        XCTAssertEqual(try list.recents(checkingExistence: false).count, 0)
    }

    func testReadOnlyListStillWorksAfterTheAppClosedItsConnection() throws {
        try list.addFavorite(folder("a"))
        list = nil   // the app quit: the WAL is checkpointed and its side files may be gone
        let reader = try FolderList(readOnlyPath: dbPath)
        XCTAssertEqual(names(try reader.favorites()), ["a"])
    }
}

