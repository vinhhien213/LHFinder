import Foundation
import Security

/// Where passwords live. The app uses the Keychain; tests use memory.
public protocol SecretStore: AnyObject {
    func password(for id: UUID) throws -> String?
    func setPassword(_ password: String, for id: UUID) throws
    func removePassword(for id: UUID) throws
}

public final class KeychainSecretStore: SecretStore {
    private let service: String
    public init(service: String = "com.lhfinder.connections") { self.service = service }

    private func query(_ id: UUID) -> [String: Any] {
        [kSecClass as String: kSecClassGenericPassword, kSecAttrService as String: service, kSecAttrAccount as String: id.uuidString]
    }

    public func password(for id: UUID) throws -> String? {
        var request = query(id)
        request[kSecReturnData as String] = true
        request[kSecMatchLimit as String] = kSecMatchLimitOne
        var result: CFTypeRef?
        let status = SecItemCopyMatching(request as CFDictionary, &result)
        if status == errSecItemNotFound { return nil }
        guard status == errSecSuccess, let data = result as? Data else { throw ConnectionError.keychain(status) }
        return String(data: data, encoding: .utf8)
    }

    public func setPassword(_ password: String, for id: UUID) throws {
        try removePassword(for: id)
        var item = query(id)
        item[kSecValueData as String] = Data(password.utf8)
        item[kSecAttrAccessible as String] = kSecAttrAccessibleWhenUnlockedThisDeviceOnly
        let status = SecItemAdd(item as CFDictionary, nil)
        guard status == errSecSuccess else { throw ConnectionError.keychain(status) }
    }

    public func removePassword(for id: UUID) throws {
        let status = SecItemDelete(query(id) as CFDictionary)
        guard status == errSecSuccess || status == errSecItemNotFound else { throw ConnectionError.keychain(status) }
    }
}

public final class MemorySecretStore: SecretStore {
    private var values: [UUID: String] = [:]
    public init() {}
    public func password(for id: UUID) throws -> String? { values[id] }
    public func setPassword(_ password: String, for id: UUID) throws { values[id] = password }
    public func removePassword(for id: UUID) throws { values[id] = nil }
}

/// Saved connections as a JSON file, passwords in a `SecretStore`. Never writes a password to disk.
public final class ConnectionStore {
    private let fileURL: URL
    private let secrets: SecretStore
    public private(set) var connections: [Connection] = []

    public init(fileURL: URL, secrets: SecretStore) throws {
        self.fileURL = fileURL
        self.secrets = secrets
        if let data = try? Data(contentsOf: fileURL) {
            connections = (try? JSONDecoder().decode([Connection].self, from: data)) ?? []
        }
    }

    /// Adds or replaces by id. A nil password keeps the one already stored.
    public func save(_ connection: Connection, password: String?) throws {
        try connection.validate()
        if let password { try secrets.setPassword(password, for: connection.id) }
        if let index = connections.firstIndex(where: { $0.id == connection.id }) { connections[index] = connection } else { connections.append(connection) }
        try persist()
    }

    public func remove(_ id: UUID) throws {
        guard connections.contains(where: { $0.id == id }) else { throw ConnectionError.notFound }
        try secrets.removePassword(for: id)
        connections.removeAll { $0.id == id }
        try persist()
    }

    public func password(for id: UUID) throws -> String? { try secrets.password(for: id) }

    private func persist() throws {
        do {
            try FileManager.default.createDirectory(at: fileURL.deletingLastPathComponent(), withIntermediateDirectories: true)
            try JSONEncoder().encode(connections).write(to: fileURL, options: .atomic)
        } catch { throw ConnectionError.storage(error.localizedDescription) }
    }
}
