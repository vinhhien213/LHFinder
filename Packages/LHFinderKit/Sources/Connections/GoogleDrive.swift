import Foundation

/// Google Drive upload with the customer's own Google account. Scope `drive.file`: the app sees only files it created.
/// The client id identifies the app (public); the refresh token is kept in the Keychain by the caller.
public struct GoogleDriveClient {
    public static let scope = "https://www.googleapis.com/auth/drive.file"
    static let authEndpoint = "https://accounts.google.com/o/oauth2/v2/auth"
    static let tokenEndpoint = "https://oauth2.googleapis.com/token"

    private let clientID: String
    private let clientSecret: String?
    private let session: URLSession
    public var refreshToken: String?
    private var accessToken: String?

    public init(clientID: String, clientSecret: String? = nil, refreshToken: String? = nil, session: URLSession = .shared) throws {
        guard clientID.hasSuffix(".apps.googleusercontent.com") else { throw ConnectionError.invalid("client id Google") }
        self.clientID = clientID
        self.clientSecret = clientSecret?.isEmpty == true ? nil : clientSecret
        self.refreshToken = refreshToken
        self.session = session
    }

    public var isSignedIn: Bool { refreshToken != nil }

    public func authorizationURL(redirectPort: UInt16, state: String, challenge: String) -> URL {
        var parts = URLComponents(string: Self.authEndpoint)!
        parts.queryItems = [
            .init(name: "client_id", value: clientID), .init(name: "redirect_uri", value: "http://127.0.0.1:\(redirectPort)"),
            .init(name: "response_type", value: "code"), .init(name: "scope", value: Self.scope),
            .init(name: "state", value: state), .init(name: "code_challenge", value: challenge), .init(name: "code_challenge_method", value: "S256"),
            .init(name: "access_type", value: "offline"), .init(name: "prompt", value: "consent"),
        ]
        return parts.url!
    }

    /// Opens the browser sign-in and stores the refresh token. `open` shows the URL to the user (NSWorkspace in the app).
    public mutating func signIn(open: (URL) -> Void) async throws {
        let state = PKCE.verifier(), verifier = PKCE.verifier()
        let server = try OAuthLoopbackServer(state: state)
        let port = try await server.start()
        defer { server.stop() }
        open(authorizationURL(redirectPort: port, state: state, challenge: PKCE.challenge(for: verifier)))
        let callback = try await server.waitForCallback()
        let reply = try await token(["grant_type": "authorization_code", "code": callback.code, "code_verifier": verifier, "redirect_uri": "http://127.0.0.1:\(port)"])
        guard let refresh = reply["refresh_token"] as? String else { throw ConnectionError.uploadFailed("Google không trả refresh token") }
        refreshToken = refresh
        accessToken = reply["access_token"] as? String
    }

    private mutating func validAccessToken() async throws -> String {
        if let accessToken { return accessToken }
        guard let refreshToken else { throw ConnectionError.uploadFailed("chưa đăng nhập Google") }
        let reply = try await token(["grant_type": "refresh_token", "refresh_token": refreshToken])
        guard let value = reply["access_token"] as? String else { throw ConnectionError.uploadFailed("Google không trả access token") }
        accessToken = value
        return value
    }

    private func token(_ fields: [String: String]) async throws -> [String: Any] {
        var all = fields
        all["client_id"] = clientID
        if let clientSecret { all["client_secret"] = clientSecret }
        var request = URLRequest(url: URL(string: Self.tokenEndpoint)!)
        request.httpMethod = "POST"
        request.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
        var allowed = CharacterSet.alphanumerics
        allowed.insert(charactersIn: "-._~")
        request.httpBody = Data(all.map { "\($0.key)=\($0.value.addingPercentEncoding(withAllowedCharacters: allowed) ?? "")" }.joined(separator: "&").utf8)
        return try await Self.finish(try await session.data(for: request))
    }

    /// Uploads into a "LHFinder" folder (created when missing). Drive allows equal names, so nothing is overwritten.
    public mutating func upload(_ files: [URL]) async throws -> [String] {
        let access = try await validAccessToken()
        let folder = try await folderID(access)
        var names: [String] = []
        for file in files {
            var start = URLRequest(url: URL(string: "https://www.googleapis.com/upload/drive/v3/files?uploadType=resumable")!)
            start.httpMethod = "POST"
            start.setValue("Bearer \(access)", forHTTPHeaderField: "Authorization")
            start.setValue("application/json; charset=UTF-8", forHTTPHeaderField: "Content-Type")
            start.httpBody = try JSONSerialization.data(withJSONObject: ["name": file.lastPathComponent, "parents": [folder]])
            let (data, response) = try await session.data(for: start)
            _ = try Self.finish((data, response), allowEmpty: true)
            guard let location = (response as? HTTPURLResponse)?.value(forHTTPHeaderField: "Location"), let target = URL(string: location),
                  target.scheme == "https", target.host?.hasSuffix(".googleapis.com") == true else { throw ConnectionError.uploadFailed("Google không trả địa chỉ tải lên") }
            var put = URLRequest(url: target)
            put.httpMethod = "PUT"
            _ = try Self.finish(try await session.upload(for: put, fromFile: file))
            names.append(file.lastPathComponent)
        }
        return names
    }

    private func folderID(_ access: String) async throws -> String {
        var list = URLComponents(string: "https://www.googleapis.com/drive/v3/files")!
        list.queryItems = [.init(name: "q", value: "name = 'LHFinder' and mimeType = 'application/vnd.google-apps.folder' and trashed = false"), .init(name: "fields", value: "files(id)")]
        var request = URLRequest(url: list.url!)
        request.setValue("Bearer \(access)", forHTTPHeaderField: "Authorization")
        let found = try await Self.finish(try await session.data(for: request))
        if let id = (found["files"] as? [[String: Any]])?.first?["id"] as? String { return id }
        var create = URLRequest(url: URL(string: "https://www.googleapis.com/drive/v3/files?fields=id")!)
        create.httpMethod = "POST"
        create.setValue("Bearer \(access)", forHTTPHeaderField: "Authorization")
        create.setValue("application/json", forHTTPHeaderField: "Content-Type")
        create.httpBody = try JSONSerialization.data(withJSONObject: ["name": "LHFinder", "mimeType": "application/vnd.google-apps.folder"])
        guard let id = try await Self.finish(try await session.data(for: create))["id"] as? String else { throw ConnectionError.uploadFailed("không tạo được thư mục LHFinder") }
        return id
    }

    static func finish(_ output: (Data, URLResponse), allowEmpty: Bool = false) throws -> [String: Any] {
        let (data, response) = output
        let object = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] ?? [:]
        guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode) else {
            let error = object["error"]
            let message = (error as? [String: Any])?["message"] as? String ?? object["error_description"] as? String ?? (error as? String)
            throw ConnectionError.uploadFailed(message ?? "Google trả mã \((response as? HTTPURLResponse)?.statusCode ?? 0)")
        }
        return object
    }
}
