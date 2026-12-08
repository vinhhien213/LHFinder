import XCTest
@testable import Connections

private final class StubProtocol: URLProtocol {
    nonisolated(unsafe) static var handler: ((URLRequest, Data?) -> (Int, [String: Any]))?
    nonisolated(unsafe) static var seen: [(method: String, path: String, auth: String?)] = []
    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }
    override func startLoading() {
        var body: Data?
        if let stream = request.httpBodyStream {
            stream.open(); defer { stream.close() }
            var data = Data(); var buffer = [UInt8](repeating: 0, count: 4096)
            while stream.hasBytesAvailable { let n = stream.read(&buffer, maxLength: buffer.count); if n <= 0 { break }; data.append(buffer, count: n) }
            body = data
        } else { body = request.httpBody }
        Self.seen.append((request.httpMethod ?? "", request.url?.path ?? "", request.value(forHTTPHeaderField: "Authorization")))
        let (status, json) = Self.handler?(request, body) ?? (500, [:])
        let response = HTTPURLResponse(url: request.url!, statusCode: status, httpVersion: nil, headerFields: nil)!
        client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
        client?.urlProtocol(self, didLoad: try! JSONSerialization.data(withJSONObject: json))
        client?.urlProtocolDidFinishLoading(self)
    }
    override func stopLoading() {}
}

final class QuickShareClientTests: XCTestCase {
    private var dir: URL!
    private var session: URLSession!
    private let secret = UUID().uuidString + UUID().uuidString   // random per run

    override func setUpWithError() throws {
        dir = FileManager.default.temporaryDirectory.appendingPathComponent("lh-qs-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [StubProtocol.self]
        session = URLSession(configuration: configuration)
        StubProtocol.seen = []
    }
    override func tearDownWithError() throws { try? FileManager.default.removeItem(at: dir); StubProtocol.handler = nil }

    func testRefusesPlainHttpToARemoteHostAndShortSecrets() {
        XCTAssertThrowsError(try QuickShareClient(baseURL: URL(string: "http://share.example.com")!, secret: secret))
        XCTAssertThrowsError(try QuickShareClient(baseURL: URL(string: "https://share.example.com")!, secret: "short"))
        XCTAssertNoThrow(try QuickShareClient(baseURL: URL(string: "http://localhost:8787")!, secret: secret))
        XCTAssertNoThrow(try QuickShareClient(baseURL: URL(string: "https://share.example.com")!, secret: secret))
    }

    func testShareRunsCreateUploadCompleteInOrderWithTheSecretAndAChecksum() async throws {
        let file = dir.appendingPathComponent("a.txt")
        try "hello".write(to: file, atomically: true, encoding: .utf8)
        var declared: [String: Any] = [:]
        StubProtocol.handler = { request, body in
            switch (request.httpMethod!, request.url!.path) {
            case ("POST", "/v1/shares"):
                declared = ((try? JSONSerialization.jsonObject(with: body ?? Data())) as? [String: Any]) ?? [:]
                return (201, ["share_id": "abc", "uploads": [["index": 0, "path": "/v1/shares/abc/files/0"]]])
            case ("PUT", "/v1/shares/abc/files/0"): return (200, ["ok": true])
            case ("POST", "/v1/shares/abc/complete"): return (200, ["url": "https://share.example.com/s/tok"])
            default: return (404, [:])
            }
        }
        let client = try QuickShareClient(baseURL: URL(string: "https://share.example.com")!, secret: secret, session: session)
        let result = try await client.share([file])
        XCTAssertEqual(result.url.absoluteString, "https://share.example.com/s/tok")
        XCTAssertEqual(StubProtocol.seen.map(\.path), ["/v1/shares", "/v1/shares/abc/files/0", "/v1/shares/abc/complete"])
        XCTAssertTrue(StubProtocol.seen.allSatisfy { $0.auth == "Bearer \(secret)" })
        let files = declared["files"] as? [[String: Any]]
        XCTAssertEqual(files?.first?["sha256"] as? String, "2cf24dba5fb0a30e26e83b2ac5b9e29e1b161e5c1fa7425e73043362938b9824")
        XCTAssertEqual(files?.first?["size"] as? Int, 5)
    }

    func testWorkerErrorsAreShownAndALinkToAnotherHostIsRefused() async throws {
        let file = dir.appendingPathComponent("a.txt")
        try "x".write(to: file, atomically: true, encoding: .utf8)
        let client = try QuickShareClient(baseURL: URL(string: "https://share.example.com")!, secret: secret, session: session)
        StubProtocol.handler = { _, _ in (401, ["error": ["code": "unauthorized", "message": "Missing or wrong bearer secret."]]) }
        do { _ = try await client.share([file]); XCTFail("should throw") }
        catch { XCTAssertEqual(error as? ConnectionError, .uploadFailed("Missing or wrong bearer secret.")) }

        StubProtocol.handler = { request, _ in
            switch request.url!.path {
            case "/v1/shares": return (201, ["share_id": "abc", "uploads": [["index": 0, "path": "/v1/shares/abc/files/0"]]])
            case "/v1/shares/abc/files/0": return (200, [:])
            default: return (200, ["url": "https://evil.example.org/s/tok"])
            }
        }
        do { _ = try await client.share([file]); XCTFail("should throw") }
        catch { XCTAssertEqual(error as? ConnectionError, .uploadFailed("liên kết nhận về không đúng")) }
    }
}
