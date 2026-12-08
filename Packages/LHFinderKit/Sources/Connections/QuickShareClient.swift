import Foundation
import CryptoKit

/// Client of the self-hosted Quick Share Worker (docs/api-spec.md section 2). The secret goes only in the
/// Authorization header of requests to the Worker URL the user entered.
public struct QuickShareClient {
    public let baseURL: URL
    private let secret: String
    private let session: URLSession

    public init(baseURL: URL, secret: String, session: URLSession = .shared) throws {
        guard let scheme = baseURL.scheme?.lowercased(), baseURL.host != nil else { throw ConnectionError.invalid("địa chỉ Worker") }
        // The secret must never travel in clear text; plain http is allowed only for a local test server.
        let local = ["localhost", "127.0.0.1"].contains(baseURL.host ?? "")
        guard scheme == "https" || (scheme == "http" && local) else { throw ConnectionError.invalid("địa chỉ Worker phải bắt đầu bằng https://") }
        guard secret.count >= 16 else { throw ConnectionError.invalid("mã bí mật quá ngắn (tối thiểu 16 ký tự)") }
        self.baseURL = baseURL
        self.secret = secret
        self.session = session
    }

    public struct Result: Equatable { public let url: URL; public let shareID: String }

    static func sha256(of file: URL) throws -> String {
        let handle = try FileHandle(forReadingFrom: file)
        defer { try? handle.close() }
        var hasher = SHA256()
        while let chunk = try handle.read(upToCount: 1 << 20), !chunk.isEmpty { hasher.update(data: chunk) }
        return hasher.finalize().map { String(format: "%02x", $0) }.joined()
    }

    /// Uploads the files and returns the public link. Nothing is public until the Worker has verified every file.
    public func share(_ files: [URL], expiresInDays days: Int = 7) async throws -> Result {
        guard !files.isEmpty else { throw ConnectionError.invalid("chưa chọn file") }
        var descriptions: [[String: Any]] = []
        for file in files {
            var isDirectory: ObjCBool = false
            guard FileManager.default.fileExists(atPath: file.path, isDirectory: &isDirectory), !isDirectory.boolValue else {
                throw ConnectionError.uploadFailed("\(file.lastPathComponent) không phải là file")
            }
            let size = (try FileManager.default.attributesOfItem(atPath: file.path)[.size] as? NSNumber)?.intValue ?? 0
            descriptions.append(["name": file.lastPathComponent, "size": size, "sha256": try Self.sha256(of: file)])
        }
        let created = try await send("POST", "v1/shares", json: ["files": descriptions, "expires_in": days * 86400])
        guard let id = created["share_id"] as? String, let uploads = created["uploads"] as? [[String: Any]], uploads.count == files.count else {
            throw ConnectionError.uploadFailed("Worker trả về dữ liệu không đúng")
        }
        for (index, file) in files.enumerated() {
            guard let path = uploads[index]["path"] as? String, path == "/v1/shares/\(id)/files/\(index)" else { throw ConnectionError.uploadFailed("đường tải lên không đúng") }
            _ = try await send("PUT", String(path.dropFirst()), upload: file)
        }
        let done = try await send("POST", "v1/shares/\(id)/complete", json: [:])
        guard let text = done["url"] as? String, let url = URL(string: text), url.scheme == baseURL.scheme, url.host == baseURL.host else {
            throw ConnectionError.uploadFailed("liên kết nhận về không đúng")
        }
        return Result(url: url, shareID: id)
    }

    public func revoke(_ shareID: String) async throws {
        _ = try await send("PATCH", "v1/shares/\(shareID)", json: ["revoke": true])
    }

    private func request(_ method: String, _ path: String) -> URLRequest {
        var request = URLRequest(url: baseURL.appendingPathComponent(path))
        request.httpMethod = method
        request.setValue("Bearer \(secret)", forHTTPHeaderField: "Authorization")
        return request
    }

    private func send(_ method: String, _ path: String, json: [String: Any]) async throws -> [String: Any] {
        var request = request(method, path)
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try JSONSerialization.data(withJSONObject: json)
        return try await finish(try await session.data(for: request))
    }

    private func send(_ method: String, _ path: String, upload file: URL) async throws -> [String: Any] {
        var request = request(method, path)
        request.setValue("application/octet-stream", forHTTPHeaderField: "Content-Type")
        return try await finish(try await session.upload(for: request, fromFile: file))
    }

    private func finish(_ output: (Data, URLResponse)) async throws -> [String: Any] {
        let (data, response) = output
        let object = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] ?? [:]
        guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode) else {
            let message = (object["error"] as? [String: Any])?["message"] as? String
            throw ConnectionError.uploadFailed(message ?? "máy chủ trả mã \((response as? HTTPURLResponse)?.statusCode ?? 0)")
        }
        return object
    }
}
