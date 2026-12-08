import XCTest
@testable import Core

final class MailboxValidatorTests: XCTestCase {
    private var dir: URL!
    private var file: URL!

    override func setUpWithError() throws {
        dir = FileManager.default.temporaryDirectory.appendingPathComponent("lh-val-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        file = dir.appendingPathComponent("a.txt")
        try "x".write(to: file, atomically: true, encoding: .utf8)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: dir)
    }

    private func request(_ action: String = "rename", _ paths: [String]? = nil,
                         at time: TimeInterval = Date().timeIntervalSince1970) -> MailboxRequest {
        MailboxRequest(action: action, paths: paths ?? [file.path], createdAt: time)
    }

    func testValidRenameRequestIsAccepted() throws {
        let valid = try MailboxValidator.validate(request())
        XCTAssertEqual(valid.action, .rename)
        XCTAssertEqual(valid.urls.map(\.lastPathComponent), ["a.txt"])
    }

    func testPreviewIsAKnownActionThatNeedsItemsAndRejectsADestination() throws {
        let valid = try MailboxValidator.validate(request("preview"))
        XCTAssertEqual(valid.action, .preview)
        XCTAssertThrowsError(try MailboxValidator.validate(request("preview", [])))
        XCTAssertThrowsError(try MailboxValidator.validate(MailboxRequest(action: "preview", paths: [file.path], destination: dir.path)))
    }

    func testUnknownActionIsRejected() {
        XCTAssertThrowsError(try MailboxValidator.validate(request("rm -rf"))) {
            XCTAssertEqual($0 as? MailboxValidationError, .unknownAction)
        }
    }

    func testRenameWithoutPathsIsRejectedButPingMayBeEmpty() throws {
        XCTAssertThrowsError(try MailboxValidator.validate(request("rename", [])))
        XCTAssertNoThrow(try MailboxValidator.validate(request("spike-ping", [])))
    }

    func testRelativeEmptyAndNulPathsAreRejected() {
        for bad in ["relative/path.txt", "", "/tmp/a\0b"] {
            XCTAssertThrowsError(try MailboxValidator.validate(request("rename", [file.path, bad]))) {
                XCTAssertEqual($0 as? MailboxValidationError, .invalidPath(index: 1), "path: \(bad.debugDescription)")
            }
        }
    }

    func testOverlongPathIsRejected() {
        let long = "/" + String(repeating: "a", count: MailboxValidator.maxPathBytes)
        XCTAssertThrowsError(try MailboxValidator.validate(request("rename", [long]))) {
            XCTAssertEqual($0 as? MailboxValidationError, .invalidPath(index: 0))
        }
    }

    func testMissingItemRejectsTheWholeRequest() {
        let ghost = dir.appendingPathComponent("ghost.txt").path
        XCTAssertThrowsError(try MailboxValidator.validate(request("rename", [file.path, ghost]))) {
            XCTAssertEqual($0 as? MailboxValidationError, .missingItem(index: 1))
        }
    }

    func testTooManyPathsAreRejected() {
        let many = Array(repeating: file.path, count: MailboxValidator.maxPaths + 1)
        XCTAssertThrowsError(try MailboxValidator.validate(request("rename", many))) {
            XCTAssertEqual($0 as? MailboxValidationError, .tooManyPaths(MailboxValidator.maxPaths))
        }
    }

    func testDuplicatesAreDroppedAndDotDotIsResolved() throws {
        let sneaky = dir.appendingPathComponent("sub/../a.txt").path
        let valid = try MailboxValidator.validate(request("rename", [file.path, sneaky]))
        XCTAssertEqual(valid.urls.count, 1)
        XCTAssertFalse(valid.urls[0].path.contains(".."))
    }

    func testStaleRequestIsRejectedAndFreshOneIsNot() {
        let old = Date().timeIntervalSince1970 - MailboxValidator.maxAge - 5
        XCTAssertThrowsError(try MailboxValidator.validate(request("rename", nil, at: old))) {
            XCTAssertEqual($0 as? MailboxValidationError, .stale)
        }
        XCTAssertNoThrow(try MailboxValidator.validate(request("rename", nil, at: Date().timeIntervalSince1970 - 30)))
    }

    func testRequestDatedFarInTheFutureIsRejected() {
        XCTAssertThrowsError(try MailboxValidator.validate(request("rename", nil, at: 1e12))) {
            XCTAssertEqual($0 as? MailboxValidationError, .stale)
        }
        XCTAssertNoThrow(try MailboxValidator.validate(request("rename", nil, at: Date().timeIntervalSince1970 + 5)))
    }

    func testPathLengthIsMeasuredInBytesNotCharacters() {
        // 700 two-byte characters: 700 "characters" but 1400 bytes, over PATH_MAX (1024).
        let wide = "/" + String(repeating: "é", count: 700)
        XCTAssertThrowsError(try MailboxValidator.validate(request("rename", [wide]))) {
            XCTAssertEqual($0 as? MailboxValidationError, .invalidPath(index: 0))
        }
    }

    func testErrorMessagesDoNotEchoRequestText() {
        let samplePath = "/very/private/folder/name.txt"
        let message = MailboxValidationError.missingItem(index: 0).localizedDescription
        XCTAssertFalse(message.contains(samplePath))
        XCTAssertFalse(MailboxValidationError.unknownAction.localizedDescription.contains("rm"))
    }
}
