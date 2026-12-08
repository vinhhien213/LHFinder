import Foundation

/// Uploads one file to FTP, FTPS or SFTP with the system `curl`. The password goes through curl's config on stdin,
/// never in the argument list (other users can read arguments with `ps`). Never overwrites: a taken name gets `name 2.ext`.
public enum CurlUploader {
    static func remoteURL(_ connection: Connection, name: String?) -> String {
        let scheme = connection.kind == .sftp ? "sftp" : "ftp"
        var path = connection.remotePath.split(separator: "/").map { String($0) }
        if let name { path.append(name) }
        let allowed = CharacterSet.urlPathAllowed.subtracting(CharacterSet(charactersIn: "/"))
        let encoded = path.map { $0.addingPercentEncoding(withAllowedCharacters: allowed) ?? "" }.joined(separator: "/")
        let host = connection.host.contains(":") && !connection.host.hasPrefix("[") ? "[\(connection.host)]" : connection.host
        let port = connection.port.map { ":\($0)" } ?? ""
        return "\(scheme)://\(host)\(port)/\(encoded)" + (name == nil ? "/" : "")
    }

    /// Escapes a value for a double-quoted curl config string; line breaks become `\n` so a value cannot add an option line.
    static func escape(_ s: String) -> String {
        var out = ""
        for ch in s.unicodeScalars {
            switch ch {
            case "\\": out += "\\\\"
            case "\"": out += "\\\""
            case "\n": out += "\\n"
            case "\r": out += "\\r"
            case "\t": out += "\\t"
            default: out.unicodeScalars.append(ch)
            }
        }
        return out
    }

    /// Config text fed to `curl -K -`. Quotes and backslashes are escaped so a password cannot add options.
    static func config(url: String, username: String, password: String, extra: [String]) -> String {
        func esc(_ s: String) -> String { CurlUploader.escape(s) }
        var lines = ["url = \"\(esc(url))\"", "user = \"\(esc(username)):\(esc(password))\""]
        lines += extra
        return lines.joined(separator: "\n") + "\n"
    }

    static func baseOptions(_ connection: Connection) -> [String] {
        var options = ["--silent", "--show-error", "--fail", "--connect-timeout 20", "--max-time 3600"]
        if connection.kind == .ftps { options.append("ssl-reqd") }   // refuse a plain-text fallback
        return options.map { $0.hasPrefix("-") ? $0 : "--" + $0 }
    }

    /// `name`, or `name 2.ext`, `name 3.ext`... when the folder already has it.
    public static func uniqueName(_ name: String, existing: Set<String>) -> String {
        guard existing.contains(name) else { return name }
        let ext = (name as NSString).pathExtension, stem = (name as NSString).deletingPathExtension
        var n = 2
        while true {
            let candidate = ext.isEmpty ? "\(stem) \(n)" : "\(stem) \(n).\(ext)"
            if !existing.contains(candidate) { return candidate }
            n += 1
        }
    }

    public static func list(_ connection: Connection, password: String) throws -> Set<String> {
        let config = config(url: remoteURL(connection, name: nil), username: connection.username, password: password,
                            extra: baseOptions(connection) + ["list-only"])
        let output = try run(config: config, arguments: [])
        return Set(output.split(separator: "\n").map { $0.trimmingCharacters(in: .whitespacesAndNewlines) })
    }

    /// Uploads and returns the name used on the server.
    @discardableResult
    public static func upload(_ file: URL, to connection: Connection, password: String) throws -> String {
        try connection.validate()
        guard FileManager.default.isReadableFile(atPath: file.path) else { throw ConnectionError.uploadFailed("không đọc được \(file.lastPathComponent)") }
        let name = uniqueName(file.lastPathComponent, existing: try list(connection, password: password))
        let config = config(url: remoteURL(connection, name: name), username: connection.username, password: password,
                            extra: baseOptions(connection) + ["upload-file = \"\(escape(file.path))\"", "ftp-create-dirs"])
        _ = try run(config: config, arguments: [])
        return name
    }

    private static func run(config: String, arguments: [String]) throws -> String {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/curl")
        process.arguments = ["-K", "-"] + arguments
        let input = Pipe(), out = Pipe(), err = Pipe()
        process.standardInput = input
        process.standardOutput = out
        process.standardError = err
        do { try process.run() } catch { throw ConnectionError.uploadFailed(error.localizedDescription) }
        input.fileHandleForWriting.write(Data(config.utf8))
        try? input.fileHandleForWriting.close()
        var errorData = Data()
        let group = DispatchGroup()
        group.enter()
        DispatchQueue.global().async { errorData = err.fileHandleForReading.readDataToEndOfFile(); group.leave() }
        let data = out.fileHandleForReading.readDataToEndOfFile()
        group.wait()
        process.waitUntilExit()
        guard process.terminationStatus == 0 else {
            let message = String(data: errorData, encoding: .utf8)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            throw ConnectionError.uploadFailed(String(message.prefix(300)))
        }
        return String(data: data, encoding: .utf8) ?? ""
    }
}
