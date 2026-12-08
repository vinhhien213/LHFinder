import Foundation

/// Finds a bundled helper binary (7zz, cwebp, ...). In the app they are copied to `Contents/Resources/Helpers`.
/// Extra folders can be given for tests and development. Returns nil if the helper is missing or not executable.
public enum HelperLocator {
    public static func url(for name: String, bundle: Bundle = .main, extraFolders: [URL] = []) -> URL? {
        var folders = extraFolders
        if let resources = bundle.resourceURL { folders.append(resources.appendingPathComponent("Helpers")) }
        for folder in folders {
            let candidate = folder.appendingPathComponent(name)
            if FileManager.default.isExecutableFile(atPath: candidate.path) { return candidate }
        }
        return nil
    }
}
