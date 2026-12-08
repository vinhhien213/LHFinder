import Foundation

/// Locates the App Group container shared by the app and its extensions.
/// The group id is NOT hard-coded: it comes from the `LHAppGroupID` key that
/// project.yml writes into every Info.plist (team prefix + bundle id).
public enum AppGroup {
    public static let infoKey = "LHAppGroupID"

    /// Tests set this to a temporary folder so no real container is needed.
    public static var testingRoot: URL?

    public static var identifier: String? {
        Bundle.main.object(forInfoDictionaryKey: infoKey) as? String
    }

    public enum Failure: Error, LocalizedError {
        case noIdentifier
        case containerUnavailable(String)

        public var errorDescription: String? {
            switch self {
            case .noIdentifier:
                return "Info.plist has no \(AppGroup.infoKey)."
            case .containerUnavailable(let id):
                return "App Group container \(id) is not available. Check signing and entitlements."
            }
        }
    }

    public static func rootURL() throws -> URL {
        if let testingRoot { return testingRoot }
        guard let id = identifier else { throw Failure.noIdentifier }
        guard let url = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: id) else {
            throw Failure.containerUnavailable(id)
        }
        return url
    }

    /// A subfolder of the container, created on demand.
    public static func directory(_ name: String) throws -> URL {
        let url = try rootURL().appendingPathComponent(name, isDirectory: true)
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }
}
