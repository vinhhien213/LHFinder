import XCTest
@testable import Connections

private final class GoogleStub: URLProtocol {
    nonisolated(unsafe) static var seen: [(method: String, url: String, body: String)] = []
    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }
    override func startLoading() {
        var body = Data()
        if let stream = request.httpBodyStream {
            stream.open(); defer { stream.close() }
            var buffer = [UInt8](repeating: 0, count: 4096)
            while stream.hasBytesAvailable { let n = stream.read(&buffer, maxLength: buffer.count); if n <= 0 { break }; body.append(buffer, count: n) }
        } else { body = request.httpBody ?? Data() }
        let url = request.url!.absoluteString
        Self.seen.append((request.httpMethod ?? "", url, String(data: body, encoding: .utf8) ?? ""))
        var status = 200, json: [String: Any] = [:], headers: [String: String] = [:]
        if url.hasPrefix("https://oauth2.googleapis.com/token") {
            json = body.contains(Data("refresh_token=r-token".utf8)) ? ["access_token": "a-token"] : ["access_token": "a-token", "refresh_token": "r-token"]
        } else if url.contains("/drive/v3/files?q=") || url.contains("drive/v3/files?") && request.httpMethod == "GET" { json = ["files": [["id": "folder1"]]] }
        else if url.contains("uploadType=resumable") { headers["Location"] = "https://www.googleapis.com/upload/session/1" }
        let response = HTTPURLResponse(url: request.url!, statusCode: status, httpVersion: nil, headerFields: headers)!
        client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
        client?.urlProtocol(self, didLoad: try! JSONSerialization.data(withJSONObject: json))
        client?.urlProtocolDidFinishLoading(self)
        status = 200
    }
    override func stopLoading() {}
}

final class GoogleDriveTests: XCTestCase {
    private let clientID = "123-abc.apps.googleusercontent.com"
    private var session: URLSession!

    override func setUp() {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [GoogleStub.self]
        session = URLSession(configuration: configuration)
        GoogleStub.seen = []
    }

    func testPKCEMatchesTheRFC7636Example() {
        XCTAssertEqual(PKCE.challenge(for: "dBjftJeZ4CVP-mB92K27uhbUJU1p1r_wW1gFWFOEjXk"), "E9Melhoa2OwvFrEMTJguCHaoeK1t8URWbuGJSstw-cM")
        XCTAssertNotEqual(PKCE.verifier(), PKCE.verifier())
        XCTAssertGreaterThanOrEqual(PKCE.verifier().count, 43)
    }

    func testAuthorizationURLUsesLoopbackPKCEAndOnlyTheDriveFileScope() throws {
        let client = try GoogleDriveClient(clientID: clientID, session: session)
        let url = client.authorizationURL(redirectPort: 5555, state: "st", challenge: "ch")
        let items = Dictionary(uniqueKeysWithValues: URLComponents(url: url, resolvingAgainstBaseURL: false)!.queryItems!.map { ($0.name, $0.value!) })
        XCTAssertEqual(items["redirect_uri"], "http://127.0.0.1:5555")
        XCTAssertEqual(items["scope"], "https://www.googleapis.com/auth/drive.file")
        XCTAssertEqual(items["code_challenge_method"], "S256")
        XCTAssertEqual(items["state"], "st")
        XCTAssertThrowsError(try GoogleDriveClient(clientID: "not-a-google-id"))
    }

    func testCallbackParserRefusesWrongStateAndErrors() throws {
        XCTAssertEqual(try OAuthCallbackParser.parse(requestLine: "GET /?code=abc&state=s1 HTTP/1.1", expectedState: "s1").code, "abc")
        XCTAssertThrowsError(try OAuthCallbackParser.parse(requestLine: "GET /?code=abc&state=other HTTP/1.1", expectedState: "s1"))
        XCTAssertThrowsError(try OAuthCallbackParser.parse(requestLine: "GET /?error=access_denied&state=s1 HTTP/1.1", expectedState: "s1"))
        XCTAssertThrowsError(try OAuthCallbackParser.parse(requestLine: "POST / HTTP/1.1", expectedState: "s1"))
    }

    func testLoopbackServerIgnoresAWrongStateAndAcceptsTheRightOne() async throws {
        let server = try OAuthLoopbackServer(state: "good")
        let port = try await server.start()
        async let result = server.waitForCallback(timeout: 10)
        try await Task.sleep(nanoseconds: 200_000_000)
        _ = try? await URLSession.shared.data(from: URL(string: "http://127.0.0.1:\(port)/?code=bad&state=wrong")!)
        _ = try await URLSession.shared.data(from: URL(string: "http://127.0.0.1:\(port)/?code=real&state=good")!)
        let callback = try await result
        XCTAssertEqual(callback.code, "real")
    }

    func testUploadRefreshesTheTokenFindsTheFolderAndPutsTheFile() async throws {
        let file = FileManager.default.temporaryDirectory.appendingPathComponent("lh-g-\(UUID().uuidString).txt")
        try "hi".write(to: file, atomically: true, encoding: .utf8)
        defer { try? FileManager.default.removeItem(at: file) }
        var client = try GoogleDriveClient(clientID: clientID, refreshToken: "r-token", session: session)
        let names = try await client.upload([file])
        XCTAssertEqual(names, [file.lastPathComponent])
        let urls = GoogleStub.seen.map(\.url)
        XCTAssertTrue(urls[0].hasPrefix("https://oauth2.googleapis.com/token"))
        XCTAssertTrue(GoogleStub.seen[0].body.contains("grant_type=refresh_token"))
        XCTAssertTrue(urls.contains { $0.contains("uploadType=resumable") })
        XCTAssertEqual(urls.last, "https://www.googleapis.com/upload/session/1")
        XCTAssertTrue(GoogleStub.seen.contains { $0.body.contains("folder1") })   // the file goes into the found folder
    }

    func testGoogleErrorDescriptionIsShownInsteadOfTheBareCode() throws {
        let body = Data(#"{"error":"invalid_request","error_description":"client_secret is missing."}"#.utf8)
        let response = HTTPURLResponse(url: URL(string: "https://oauth2.googleapis.com/token")!, statusCode: 400, httpVersion: nil, headerFields: nil)!
        XCTAssertThrowsError(try GoogleDriveClient.finish((body, response))) {
            XCTAssertEqual($0 as? ConnectionError, .uploadFailed("client_secret is missing."))
        }
    }

    func testUploadWithoutSignInFails() async throws {
        var client = try GoogleDriveClient(clientID: clientID, session: session)
        do { _ = try await client.upload([]); XCTFail("should throw") }
        catch { XCTAssertEqual(error as? ConnectionError, .uploadFailed("chưa đăng nhập Google")) }
    }
}
