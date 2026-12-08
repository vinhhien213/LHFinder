import XCTest
@testable import Core

final class CoreTests: XCTestCase {
    private var dir: URL!

    override func setUpWithError() throws {
        dir = FileManager.default.temporaryDirectory.appendingPathComponent("lh-core-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        AppGroup.testingRoot = dir
    }

    override func tearDownWithError() throws {
        AppGroup.testingRoot = nil
        try? FileManager.default.removeItem(at: dir)
    }

    func testMailboxDrainReturnsOldestFirstAndEmptiesTheQueue() throws {
        try Mailbox.post(MailboxRequest(id: "b", action: "rename", paths: ["/b"], createdAt: 2), notify: false)
        try Mailbox.post(MailboxRequest(id: "a", action: "rename", paths: ["/a"], createdAt: 1), notify: false)
        XCTAssertEqual(try Mailbox.drain().map(\.id), ["a", "b"])
        XCTAssertTrue(try Mailbox.drain().isEmpty)
    }

    func testMailboxDropsUnreadableFilesInsteadOfBlocking() throws {
        let box = try Mailbox.directory()
        try "not json".write(to: box.appendingPathComponent("bad.json"), atomically: true, encoding: .utf8)
        try Mailbox.post(MailboxRequest(id: "ok", action: "x", paths: []), notify: false)
        XCTAssertEqual(try Mailbox.drain().map(\.id), ["ok"])
        XCTAssertTrue(try FileManager.default.contentsOfDirectory(atPath: box.path).isEmpty)
    }

    func testOperationHistoryRecordsAndMarksUndone() throws {
        let history = try OperationHistory(path: dir.appendingPathComponent("h.sqlite").path)
        try history.record(kind: .rename, batchID: "b1", src: "/a", dst: "/b")
        try history.record(kind: .rename, batchID: "b1", src: "/c", dst: "/d")
        try history.markBatch("b1", as: .undone)
        let rows = try history.recent()
        XCTAssertEqual(rows.count, 2)
        XCTAssertTrue(rows.allSatisfy { $0.status == .undone })
        XCTAssertEqual(rows.first?.dstPath, "/d")
    }

    func testSharedSettingsDefaultsToSystemLanguage() {
        let suite = "lh-test-\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }
        let settings = SharedSettings(defaults: defaults)
        XCTAssertEqual(settings.language, .system)
        settings.language = .vi
        XCTAssertEqual(settings.language, .vi)
    }

    func testAppGroupWithoutIdentifierFailsClearly() {
        AppGroup.testingRoot = nil
        XCTAssertThrowsError(try AppGroup.rootURL())
    }
}
