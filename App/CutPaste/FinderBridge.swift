import Foundation

/// Reads Finder's selection and front window folder through Apple Events. Needs the Automation permission for Finder;
/// macOS asks the first time it runs. Results are plain absolute paths, validated by the caller.
@MainActor
enum FinderBridge {
    enum BridgeError: Error, LocalizedError {
        case failed(String)
        var errorDescription: String? {
            if case .failed(let reason) = self { return "Không đọc được Finder (cần quyền Tự động hóa cho Finder): \(reason)" }
            return nil
        }
    }

    static func selection() throws -> [String] {
        let script = """
        tell application "Finder"
            set output to {}
            repeat with item_ in (get selection)
                set end of output to POSIX path of (item_ as text)
            end repeat
            return output
        end tell
        """
        let result = try run(script)
        guard result.numberOfItems > 0 else { return [] }
        let paths = (1...result.numberOfItems).compactMap { result.atIndex($0)?.stringValue }
        // The path must be the item itself: a symbolic link could point at a protected folder, so refuse it.
        for path in paths {
            var info = stat()
            if lstat(path, &info) == 0, info.st_mode & S_IFMT == S_IFLNK { throw BridgeError.failed("mục \((path as NSString).lastPathComponent) là liên kết tượng trưng (symlink)") }
        }
        return paths
    }

    /// The folder shown in the front Finder window, or the Desktop when no window is open.
    static func frontFolder() throws -> String {
        let script = """
        tell application "Finder"
            if (count of Finder windows) > 0 then
                return POSIX path of (target of front Finder window as alias)
            else
                return POSIX path of (path to desktop folder)
            end if
        end tell
        """
        guard let path = try run(script).stringValue else { throw BridgeError.failed("không có thư mục") }
        return path
    }

    private static func run(_ source: String) throws -> NSAppleEventDescriptor {
        var error: NSDictionary?
        guard let script = NSAppleScript(source: source) else { throw BridgeError.failed("không tạo được script") }
        let result = script.executeAndReturnError(&error)
        if let error {
            throw BridgeError.failed(error[NSAppleScript.errorMessage] as? String ?? "lỗi không rõ")
        }
        return result
    }
}
