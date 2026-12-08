import Foundation

/// Text forms of a path for copying: plain path, name, shell-escaped path, `cd` command.
/// Pure string work; touches nothing.
public enum PathFormats {
    public static func path(_ url: URL) -> String { url.path }

    public static func name(_ url: URL) -> String { url.lastPathComponent }

    /// Backslash-escapes every character the shell would treat specially, for pasting without quotes.
    public static func escapedPath(_ url: URL) -> String {
        var result = ""
        for character in url.path {
            if !(character.isLetter || character.isNumber || "/._-+,:@%=~".contains(character)) { result.append("\\") }
            result.append(character)
        }
        return result
    }

    /// `cd '<folder>'` with single quotes escaped. A folder is entered itself; a file's parent is entered.
    public static func cdCommand(_ url: URL) -> String {
        var isDirectory: ObjCBool = false
        let target = FileManager.default.fileExists(atPath: url.path, isDirectory: &isDirectory) && isDirectory.boolValue
            ? url : url.deletingLastPathComponent()
        return "cd '\(target.path.replacingOccurrences(of: "'", with: "'\\''"))'"
    }

    /// One item per line, for several selected files.
    public static func lines(_ urls: [URL], _ format: (URL) -> String) -> String {
        urls.map(format).joined(separator: "\n")
    }
}
