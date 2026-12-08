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

    /// Entry names inside the archive.
    public static func entries(of archive: URL, helper: URL) throws -> [String] {
        let output = try run(helper, ["l", "-slt", "-ba", archive.path], cwd: nil)
        return output.split(separator: "\n").compactMap { line in
            line.hasPrefix("Path = ") ? String(line.dropFirst("Path = ".count)) : nil
        }
    }

    public static func extract(_ archive: URL, to folder: URL, helper: URL) throws {
        for name in try entries(of: archive, helper: helper) {
            if name.hasPrefix("/") || name.split(separator: "/", omittingEmptySubsequences: false).contains("..") { throw ZipError.unsafeEntry(name) }
        }
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        _ = try run(helper, ["x", "-aos", "-bd", "-y", "-o" + folder.path, archive.path], cwd: nil)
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
