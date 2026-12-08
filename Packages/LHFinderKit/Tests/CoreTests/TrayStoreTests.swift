import XCTest
@testable import Core

final class TrayStoreTests: XCTestCase {
    private var suite: String!
    private var defaults: UserDefaults!
    private var dir: URL!

    override func setUpWithError() throws {
        suite = "lh-tray-\(UUID().uuidString)"
        defaults = UserDefaults(suiteName: suite)
        dir = FileManager.default.temporaryDirectory.appendingPathComponent(suite)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        defaults.removePersistentDomain(forName: suite)
        try? FileManager.default.removeItem(at: dir)
    }

    private func file(_ name: String) throws -> URL {
        let url = dir.appendingPathComponent(name)
        try "x".write(to: url, atomically: true, encoding: .utf8)
        return url
    }

    func testSavedItemsComeBackInOrder() throws {
        let a = try file("a.txt"), b = try file("b.txt")
        let store = TrayStore(defaults: defaults)
        store.save([b, a])
        XCTAssertEqual(store.load().map(\.lastPathComponent), ["b.txt", "a.txt"])
    }

    func testFilesThatNoLongerExistDropOut() throws {
        let a = try file("a.txt"), b = try file("b.txt")
        let store = TrayStore(defaults: defaults)
        store.save([a, b])
        try FileManager.default.removeItem(at: a)
        XCTAssertEqual(store.load().map(\.lastPathComponent), ["b.txt"])
    }

    func testDuplicatesAreListedOnceAndAnEmptyStoreLoadsEmpty() throws {
        let a = try file("a.txt")
        let store = TrayStore(defaults: defaults)
        XCTAssertTrue(store.load().isEmpty)
        store.save([a, a])
        XCTAssertEqual(store.load().count, 1)
    }

    func testClearingTheTrayClearsTheStore() throws {
        let store = TrayStore(defaults: defaults)
        store.save([try file("a.txt")])
        store.save([])
        XCTAssertTrue(store.load().isEmpty)
    }
}
