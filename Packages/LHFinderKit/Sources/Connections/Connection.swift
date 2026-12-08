import Foundation

public enum ConnectionKind: String, Codable, CaseIterable, Sendable {
    case sftp, ftp, ftps, smb

    public var defaultPort: Int? {
        switch self {
        case .sftp: return 22
        case .ftp, .ftps: return 21
        case .smb: return nil
        }
    }
}

/// A saved server. Holds no secret: the password is in the Keychain under `id`.
public struct Connection: Codable, Equatable, Identifiable, Sendable {
    public var id: UUID
    public var name: String
    public var kind: ConnectionKind
    public var host: String
    public var port: Int?
    public var username: String
    /// Folder on the server (for SMB: the share name followed by an optional path).
    public var remotePath: String

    public init(id: UUID = UUID(), name: String, kind: ConnectionKind, host: String, port: Int? = nil, username: String, remotePath: String = "") {
        self.id = id
        self.name = name
        self.kind = kind
        self.host = host
        self.port = port
        self.username = username
        self.remotePath = remotePath
    }
}

public enum ConnectionError: Error, Equatable, LocalizedError {
    case invalid(String)
    case notFound
    case uploadFailed(String)
    case keychain(Int32)
    case storage(String)

    public var errorDescription: String? {
        switch self {
        case .invalid(let reason): return "Thông tin kết nối chưa hợp lệ: \(reason)"
        case .notFound: return "Không tìm thấy kết nối này."
        case .uploadFailed(let reason): return "Tải lên thất bại: \(reason)"
        case .keychain(let code): return "Không truy cập được Keychain (mã \(code))."
        case .storage(let reason): return "Không lưu được danh sách kết nối: \(reason)"
        }
    }
}

public extension Connection {
    /// Rejects anything that could change what a URL means: empty or odd hosts, control characters, bad ports.
    func validate() throws {
        guard !name.trimmingCharacters(in: .whitespaces).isEmpty else { throw ConnectionError.invalid("thiếu tên") }
        let hostOK = !host.isEmpty && host.count <= 253 && host.unicodeScalars.allSatisfy { CharacterSet.alphanumerics.union(CharacterSet(charactersIn: ".-:[]")).contains($0) }
        guard hostOK else { throw ConnectionError.invalid("máy chủ không hợp lệ") }
        if let port, !(1...65535).contains(port) { throw ConnectionError.invalid("cổng không hợp lệ") }
        for text in [username, remotePath, name] where text.unicodeScalars.contains(where: { CharacterSet.controlCharacters.contains($0) }) {
            throw ConnectionError.invalid("có ký tự điều khiển")
        }
        if kind != .smb, username.isEmpty { throw ConnectionError.invalid("thiếu tên đăng nhập") }
        if remotePath.split(separator: "/").contains("..") { throw ConnectionError.invalid("đường dẫn chứa ..") }
    }

    /// `smb://user@host/share/path` without a password; macOS asks for it and keeps it in the Keychain.
    var smbURL: URL? {
        guard kind == .smb else { return nil }
        var parts = URLComponents()
        parts.scheme = "smb"
        parts.host = host
        parts.port = port
        if !username.isEmpty { parts.user = username }
        parts.path = "/" + remotePath.trimmingCharacters(in: CharacterSet(charactersIn: "/"))
        return parts.url
    }
}
