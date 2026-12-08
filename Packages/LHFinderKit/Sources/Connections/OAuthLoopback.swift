import Foundation
import CryptoKit
import Network

/// OAuth 2.0 authorization code flow with PKCE for a desktop app (RFC 7636, RFC 8252): the browser signs the user in,
/// Google redirects to a one-shot server on 127.0.0.1 that only accepts the first valid callback.
public enum PKCE {
    public static func verifier() -> String { base64url(Data((0..<32).map { _ in UInt8.random(in: 0...255) })) }

    public static func challenge(for verifier: String) -> String { base64url(Data(SHA256.hash(data: Data(verifier.utf8)))) }

    static func base64url(_ data: Data) -> String {
        data.base64EncodedString().replacingOccurrences(of: "+", with: "-").replacingOccurrences(of: "/", with: "_").replacingOccurrences(of: "=", with: "")
    }
}

public struct OAuthCallback: Equatable { public let code: String }

public enum OAuthCallbackParser {
    /// Reads the request line of the redirect (`GET /?code=...&state=... HTTP/1.1`). Refuses a wrong state or an error.
    public static func parse(requestLine: String, expectedState: String) throws -> OAuthCallback {
        let parts = requestLine.split(separator: " ")
        guard parts.count >= 2, parts[0] == "GET", let components = URLComponents(string: "http://127.0.0.1" + parts[1]) else {
            throw ConnectionError.invalid("phản hồi đăng nhập không hợp lệ")
        }
        let items = Dictionary((components.queryItems ?? []).map { ($0.name, $0.value ?? "") }, uniquingKeysWith: { first, _ in first })
        if let error = items["error"] { throw ConnectionError.uploadFailed("đăng nhập bị từ chối (\(error))") }
        guard items["state"] == expectedState else { throw ConnectionError.invalid("phản hồi đăng nhập sai mã state") }
        guard let code = items["code"], !code.isEmpty else { throw ConnectionError.invalid("thiếu mã đăng nhập") }
        return OAuthCallback(code: code)
    }
}

/// Listens on 127.0.0.1 for exactly one redirect. Anything that is not the expected state is answered and ignored,
/// so a stray local request cannot end the sign-in with a wrong code.
public final class OAuthLoopbackServer: @unchecked Sendable {
    private let listener: NWListener
    private let state: String
    private let queue = DispatchQueue(label: "lh.oauth.loopback")
    private var continuation: CheckedContinuation<OAuthCallback, Error>?
    private var finished = false
    public private(set) var port: UInt16 = 0

    public init(state: String) throws {
        self.state = state
        let parameters = NWParameters.tcp
        parameters.requiredInterfaceType = .loopback
        listener = try NWListener(using: parameters, on: .any)
    }

    /// Starts listening and returns the port once it is ready.
    public func start() async throws -> UInt16 {
        try await withCheckedThrowingContinuation { (ready: CheckedContinuation<UInt16, Error>) in
            var answered = false
            listener.stateUpdateHandler = { [weak self] newState in
                guard let self, !answered else { return }
                switch newState {
                case .ready: answered = true; self.port = self.listener.port?.rawValue ?? 0; ready.resume(returning: self.port)
                case .failed(let error): answered = true; ready.resume(throwing: error)
                default: break
                }
            }
            listener.newConnectionHandler = { [weak self] connection in self?.handle(connection) }
            listener.start(queue: queue)
        }
    }

    /// Waits for the callback, or fails after `timeout` seconds.
    public func waitForCallback(timeout: TimeInterval = 300) async throws -> OAuthCallback {
        queue.asyncAfter(deadline: .now() + timeout) { [weak self] in self?.finish(.failure(ConnectionError.uploadFailed("hết thời gian chờ đăng nhập"))) }
        return try await withCheckedThrowingContinuation { continuation in queue.async { self.continuation = continuation } }
    }

    public func stop() { listener.cancel() }

    private func handle(_ connection: NWConnection) {
        connection.start(queue: queue)
        connection.receive(minimumIncompleteLength: 1, maximumLength: 8192) { [weak self] data, _, _, _ in
            guard let self, let data, let text = String(data: data, encoding: .utf8) else { connection.cancel(); return }
            let line = text.components(separatedBy: "\r\n").first ?? ""
            let result = Result { try OAuthCallbackParser.parse(requestLine: line, expectedState: self.state) }
            let body = "<!doctype html><meta charset=\"utf-8\"><body style=\"font:16px -apple-system;margin:40px\"><h3>" + ((try? result.get()) != nil ? "Đã đăng nhập xong. Anh có thể đóng tab này." : "Đăng nhập chưa hoàn tất.") + "</h3>"
            let response = "HTTP/1.1 200 OK\r\nContent-Type: text/html; charset=utf-8\r\nContent-Length: \(body.utf8.count)\r\nConnection: close\r\nCache-Control: no-store\r\n\r\n" + body
            connection.send(content: Data(response.utf8), completion: .contentProcessed { _ in connection.cancel() })
            // Only a good callback or a user denial ends the flow; a wrong state is ignored.
            switch result {
            case .success: self.finish(result)
            case .failure(let error):
                if case ConnectionError.uploadFailed = error { self.finish(result) }
            }
        }
    }

    private func finish(_ result: Result<OAuthCallback, Error>) {
        guard !finished, let continuation else { return }
        finished = true
        self.continuation = nil
        listener.cancel()
        continuation.resume(with: result)
    }
}
