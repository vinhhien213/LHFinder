import XCTest
@testable import Core

final class MailboxTransferValidationTests: XCTestCase {
    private var dir: URL!, file: URL!, folder: URL!

    override func setUpWithError() throws {
        dir = FileManager.default.temporaryDirectory.appendingPathComponent("lh-xfer-\(UUID().uuidString)")
        folder = dir.appendingPathComponent("target")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        file = dir.appendingPathComponent("a.txt")
        try "x".write(to: file, atomically: true, encoding: .utf8)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: dir)
    }

    private func request(_ action: String, paths: [String]? = nil, destination: String?) -> MailboxRequest {
        MailboxRequest(action: action, paths: paths ?? [file.path], destination: destination)
    }

    func testCopyToAndMoveToAreAcceptedWithAFolderDestination() throws {
        for (name, action) in [("copy-to", MailboxAction.copyTo), ("move-to", .moveTo)] {
            let valid = try MailboxValidator.validate(request(name, destination: folder.path))
            XCTAssertEqual(valid.action, action)
            XCTAssertEqual(valid.destination?.path, folder.standardizedFileURL.path)
            XCTAssertEqual(valid.urls.map(\.lastPathComponent), ["a.txt"])
        }
    }

    func testDestinationIsRequiredForTransfers() {
        XCTAssertThrowsError(try MailboxValidator.validate(request("copy-to", destination: nil))) {
            XCTAssertEqual($0 as? MailboxValidationError, .invalidDestination)
        }
    }

    func testDestinationMustBeAnExistingFolder() throws {
        let missing = dir.appendingPathComponent("ghost").path
        for bad in [missing, file.path, "relative/dir", "", folder.path + "\0x", "/" + String(repeating: "a", count: 1100)] {
            XCTAssertThrowsError(try MailboxValidator.validate(request("move-to", destination: bad))) {
                XCTAssertEqual($0 as? MailboxValidationError, .invalidDestination, "destination: \(bad.prefix(30))")
            }
        }
    }

    func testTransfersNeedAtLeastOnePath() {
        XCTAssertThrowsError(try MailboxValidator.validate(request("copy-to", paths: [], destination: folder.path))) {
            XCTAssertEqual($0 as? MailboxValidationError, .noPaths)
        }
    }

    func testOtherActionsRejectADestination() {
        XCTAssertThrowsError(try MailboxValidator.validate(request("rename", destination: folder.path))) {
            XCTAssertEqual($0 as? MailboxValidationError, .invalidDestination)
        }
    }

    func testRenameStillWorksWithoutADestination() throws {
        XCTAssertNil(try MailboxValidator.validate(request("rename", destination: nil)).destination)
    }

    func testOldRequestJSONWithoutADestinationStillDecodes() throws {
        let json = #"{"id":"abc","action":"rename","paths":["/tmp/x"],"createdAt":1}"#
        let decoded = try JSONDecoder().decode(MailboxRequest.self, from: Data(json.utf8))
        XCTAssertNil(decoded.destination)
    }

    func testErrorMessageDoesNotEchoTheDestination() {
        XCTAssertFalse((MailboxValidationError.invalidDestination.errorDescription ?? "").contains("/"))
    }
}
