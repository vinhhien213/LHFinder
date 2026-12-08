import XCTest
@testable import Connections

final class ConnectionsTests: XCTestCase {
    private var dir: URL!
    override func setUpWithError() throws {
        dir = FileManager.default.temporaryDirectory.appendingPathComponent("lh-conn-\(UUID().uuidString)")
    }
    override func tearDownWithError() throws { try? FileManager.default.removeItem(at: dir) }

    private func sample(_ kind: ConnectionKind = .sftp) -> Connection {
        Connection(name: "Server", kind: kind, host: "files.example.com", port: 2222, username: "hien", remotePath: "/inbox/my docs")
    }

    func testStoreKeepsPasswordsOutOfTheFile() throws {
        let secrets = MemorySecretStore()
        let store = try ConnectionStore(fileURL: dir.appendingPathComponent("c.json"), secrets: secrets)
        let c = sample()
        try store.save(c, password: "s3cret-pw")
        let text = try String(contentsOf: dir.appendingPathComponent("c.json"), encoding: .utf8)
        XCTAssertFalse(text.contains("s3cret-pw"))
        XCTAssertEqual(try store.password(for: c.id), "s3cret-pw")
        let reopened = try ConnectionStore(fileURL: dir.appendingPathComponent("c.json"), secrets: secrets)
        XCTAssertEqual(reopened.connections, [c])
        try reopened.remove(c.id)
        XCTAssertNil(try reopened.password(for: c.id))
        XCTAssertThrowsError(try reopened.remove(c.id)) { XCTAssertEqual($0 as? ConnectionError, .notFound) }
    }

    func testNilPasswordKeepsTheStoredOne() throws {
        let store = try ConnectionStore(fileURL: dir.appendingPathComponent("c.json"), secrets: MemorySecretStore())
        var c = sample()
        try store.save(c, password: "pw")
        c.name = "Renamed"
        try store.save(c, password: nil)
        XCTAssertEqual(try store.password(for: c.id), "pw")
        XCTAssertEqual(store.connections.count, 1)
    }

    func testValidationRefusesRiskyInput() {
        var c = sample()
        c.host = "evil.com/../x"
        XCTAssertThrowsError(try c.validate())
        c = sample(); c.port = 70000
        XCTAssertThrowsError(try c.validate())
        c = sample(); c.remotePath = "/a/../b"
        XCTAssertThrowsError(try c.validate())
        c = sample(); c.username = "a\nb"
        XCTAssertThrowsError(try c.validate())
        XCTAssertNoThrow(try sample().validate())
    }

    func testRemoteURLEncodesNamesAndNeverContainsCredentials() {
        let url = CurlUploader.remoteURL(sample(), name: "Báo cáo #1.pdf")
        XCTAssertTrue(url.hasPrefix("sftp://files.example.com:2222/inbox/my%20docs/"))
        XCTAssertTrue(url.hasSuffix("B%C3%A1o%20c%C3%A1o%20%231.pdf"))
        XCTAssertFalse(url.contains("@"))
        XCTAssertTrue(CurlUploader.remoteURL(sample(.ftp), name: nil).hasSuffix("/my%20docs/"))
    }

    func testConfigEscapesQuotesAndLineBreaksSoAPasswordCannotAddOptions() {
        let text = CurlUploader.config(url: "ftp://h/", username: "u", password: "a\"\nupload-file = \"/etc/passwd\"\\", extra: [])
        let lines = text.split(separator: "\n", omittingEmptySubsequences: false)
        XCTAssertEqual(lines.count, 3)   // url, user, trailing empty
        XCTAssertEqual(lines[1], #"user = "u:a\"\nupload-file = \"/etc/passwd\"\\""#)
    }

    func testFtpsRequiresTLSAndUniqueNamesKeepBoth() {
        XCTAssertTrue(CurlUploader.baseOptions(sample(.ftps)).contains("--ssl-reqd"))
        XCTAssertFalse(CurlUploader.baseOptions(sample(.ftp)).contains("--ssl-reqd"))
        XCTAssertEqual(CurlUploader.uniqueName("a.txt", existing: []), "a.txt")
        XCTAssertEqual(CurlUploader.uniqueName("a.txt", existing: ["a.txt", "a 2.txt"]), "a 3.txt")
        XCTAssertEqual(CurlUploader.uniqueName("README", existing: ["README"]), "README 2")
    }

    func testSMBURLHasNoPassword() throws {
        var c = Connection(name: "NAS", kind: .smb, host: "nas.local", username: "hien", remotePath: "share/docs")
        try c.validate()
        XCTAssertEqual(c.smbURL?.absoluteString, "smb://hien@nas.local/share/docs")
        c.kind = .sftp
        XCTAssertNil(c.smbURL)
    }
}
