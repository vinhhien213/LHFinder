import Foundation

/// 7z archives through the bundled 7-Zip helper (`7zz`). Never overwrites; extraction first lists the archive
/// and refuses absolute or `..` entries, so an archive cannot write outside the chosen folder.
public enum SevenZipArchiver {
    public static func compress(_ items: [URL], to archive: URL, helper: URL) throws {
        guard !items.isEmpty else { throw ZipError.nothingToCompress }
        guard !FileManager.default.fileExists(atPath: archive.path) else { throw ZipError.outputExists(archive) }
        let stage = FileManager.default.temporaryDirectory.appendingPathComponent("lh-7z-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: stage, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: stage) }
        var used = Set<String>()
        for item in items {
            var name = item.lastPathComponent, n = 2
            while !used.insert(name).inserted { name = "\(item.deletingPathExtension().lastPathComponent) \(n).\(item.pathExtension)"; n += 1 }
            try FileManager.default.createSymbolicLink(at: stage.appendingPathComponent(name), withDestinationURL: item)
        }
        do { _ = try run(helper, ["a", "-t7z", "-snl-", "-bd", "-y", archive.path] + used.sorted(), cwd: stage) }   // follow the staging links
        catch { try? FileManager.default.removeItem(at: archive); throw error }
    }

    struct Item: Equatable { let path: String; let size: UInt64; let isSymlink: Bool }

    /// Entry names inside the archive.
    public static func entries(of archive: URL, helper: URL) throws -> [String] {
        try items(of: archive, helper: helper).map(\.path)
    }

    /// Parses `7zz l -slt -ba` by blocks (separated by blank lines). Anything ambiguous is refused, never guessed:
    /// a line that is not `Key = Value` (a name with a newline), a block without a path, or a backslash in a name.
    static func items(of archive: URL, helper: URL) throws -> [Item] {
        let output = try run(helper, ["l", "-slt", "-ba", archive.path], cwd: nil)
        var result: [Item] = []
        for block in output.components(separatedBy: "\n\n") where !block.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            var fields: [String: String] = [:]
            for line in block.split(separator: "\n", omittingEmptySubsequences: true) {
                guard let range = line.range(of: " = ") ?? (line.hasSuffix(" =") ? line.range(of: " =") : nil) else {
                    throw ZipError.unsafeEntry(String(line.prefix(80)))
                }
                let key = String(line[line.startIndex..<range.lowerBound])
                if fields[key] != nil { throw ZipError.unsafeEntry(key) }   // duplicate key: ambiguous
                fields[key] = String(line[range.upperBound...])
            }
            guard let path = fields["Path"], !path.isEmpty else { throw ZipError.unsafeEntry("(không có tên)") }
            if path.contains("\\") { throw ZipError.unsafeEntry(path) }
            let attributes = fields["Attributes"] ?? ""
            let unixMode = attributes.split(separator: " ").last.map(String.init) ?? ""
            let isSymlink = unixMode.hasPrefix("l") || attributes.contains("REPARSE")
            result.append(Item(path: path, size: UInt64(fields["Size"] ?? "") ?? 0, isSymlink: isSymlink))
        }
        return result
    }

    /// Refuses absolute or `..` paths, symbolic links, too many entries and too large a declared size.
    /// A failed extraction removes the folder this call created.
    public static func extract(_ archive: URL, to folder: URL, helper: URL) throws {
        let items = try items(of: archive, helper: helper)
        guard items.count <= ZipArchiver.maxExtractEntries else { throw ZipError.tooLarge }
        var total: UInt64 = 0
        for item in items {
            let name = item.path
            if name.hasPrefix("/") || name.split(separator: "/", omittingEmptySubsequences: false).contains("..") || item.isSymlink {
                throw ZipError.unsafeEntry(name)
            }
            total += item.size
            if total > ZipArchiver.maxExtractBytes { throw ZipError.tooLarge }
        }
        let existed = FileManager.default.fileExists(atPath: folder.path)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        do { _ = try run(helper, ["x", "-aos", "-bd", "-y", "-o" + folder.path, archive.path], cwd: nil) }
        catch {
            if !existed { try? FileManager.default.removeItem(at: folder) }
            throw error
        }
    }

    private static func run(_ tool: URL, _ arguments: [String], cwd: URL?) throws -> String {
        let process = Process()
        process.executableURL = tool
        process.arguments = arguments
        process.currentDirectoryURL = cwd
        let out = Pipe(), err = Pipe()
        process.standardOutput = out
        process.standardError = err
        do { try process.run() } catch { throw ZipError.failed(error.localizedDescription) }
        // Read both pipes before waiting so a chatty tool cannot block on a full pipe.
        var errorData = Data()
        let errorReader = DispatchQueue(label: "lh.7z.err")
        let group = DispatchGroup()
        group.enter(); errorReader.async { errorData = err.fileHandleForReading.readDataToEndOfFile(); group.leave() }
        let data = out.fileHandleForReading.readDataToEndOfFile()
        group.wait()
        process.waitUntilExit()
        guard process.terminationStatus == 0 else {
            throw ZipError.failed(String(data: errorData, encoding: .utf8)?.trimmingCharacters(in: .whitespacesAndNewlines).prefix(300).description ?? "mã \(process.terminationStatus)")
        }
        return String(data: data, encoding: .utf8) ?? ""
    }
}
