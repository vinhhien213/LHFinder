import XCTest
@testable import Core

/// Security review findings for milestone 1: the mailbox is a trust boundary.
final class MailboxHardeningTests: XCTestCase {
    private var dir: URL!

    override func setUpWithError() throws {
        dir = FileManager.default.temporaryDirectory.appendingPathComponent("lh-hard-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: dir)
    }

    private func writeRequest(named name: String, id: String = UUID().uuidString) throws {
        let data = try JSONEncoder().encode(MailboxRequest(id: id, action: "rename", paths: ["/tmp"]))
        try data.write(to: dir.appendingPathComponent("\(name).json"))
    }

    func testDrainSkipsSymlinksAndRemovesOnlyTheLink() throws {
        let target = dir.appendingPathComponent("target.txt")   // not .json, so never read as a request itself
        try JSONEncoder().encode(MailboxRequest(action: "rename", paths: ["/tmp"])).write(to: target)
        try FileManager.default.createSymbolicLink(at: dir.appendingPathComponent("link.json"), withDestinationURL: target)
        XCTAssertTrue(try Mailbox.drain(in: dir).isEmpty)
        XCTAssertTrue(FileManager.default.fileExists(atPath: target.path), "the link's target must survive")
        XCTAssertFalse(FileManager.default.fileExists(atPath: dir.appendingPathComponent("link.json").path))
    }

    func testDrainDoesNotBlockOnAFifo() throws {
        let fifo = dir.appendingPathComponent("fifo.json").path
        XCTAssertEqual(mkfifo(fifo, 0o600), 0)
        let started = Date()
        XCTAssertTrue(try Mailbox.drain(in: dir).isEmpty)
        XCTAssertLessThan(Date().timeIntervalSince(started), 2, "drain must not hang on a FIFO")
    }

    func testDrainIgnoresOversizedFilesEvenWhenTheyAreValidJSON() throws {
        var big = try JSONEncoder().encode(MailboxRequest(id: "big", action: "rename", paths: ["/tmp"]))
        big.append(Data(repeating: 0x20, count: Mailbox.maxRequestFileBytes))   // valid JSON + padding
        try big.write(to: dir.appendingPathComponent("big.json"))
        try writeRequest(named: "ok", id: "ok")
        XCTAssertEqual(try Mailbox.drain(in: dir).map(\.id), ["ok"])
        XCTAssertTrue(try FileManager.default.contentsOfDirectory(atPath: dir.path).isEmpty)
    }

    func testDrainReadsAtMostTheLimitAndClearsTheRest() throws {
        for index in 0..<(Mailbox.maxFilesPerDrain + 10) { try writeRequest(named: "r\(index)") }
        XCTAssertEqual(try Mailbox.drain(in: dir).count, Mailbox.maxFilesPerDrain)
        XCTAssertTrue(try FileManager.default.contentsOfDirectory(atPath: dir.path).isEmpty)
    }

    func testPostRejectsIdsThatCouldEscapeTheMailboxFolder() {
        for bad in ["../evil", "a/b", "", String(repeating: "a", count: 65), "x y", "a.b"] {
            XCTAssertThrowsError(try Mailbox.post(MailboxRequest(id: bad, action: "rename", paths: []), in: dir, notify: false),
                                 "id: \(bad.debugDescription)")
        }
        XCTAssertNoThrow(try Mailbox.post(MailboxRequest(action: "rename", paths: []), in: dir, notify: false))
    }
}
