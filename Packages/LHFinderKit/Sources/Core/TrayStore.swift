import Foundation

/// Remembers what is in the Drop Tray between launches. Only paths are stored, never file contents.
public struct TrayStore {
    private let defaults: UserDefaults
    private let key: String

    public init(defaults: UserDefaults = .standard, key: String = "lhfinder.tray") {
        self.defaults = defaults
        self.key = key
    }

    public func save(_ urls: [URL]) {
        defaults.set(urls.map(\.path), forKey: key)
    }

    /// The saved items that still exist; files deleted or moved while the app was closed drop out.
    public func load(fileManager: FileManager = .default) -> [URL] {
        var seen = Set<String>()
        return (defaults.stringArray(forKey: key) ?? [])
            .filter { seen.insert($0).inserted && fileManager.fileExists(atPath: $0) }
            .map { URL(fileURLWithPath: $0) }
    }
}
