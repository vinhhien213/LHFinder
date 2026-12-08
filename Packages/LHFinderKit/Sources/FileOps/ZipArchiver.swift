import Foundation
import Core

public enum ZipError: Error, Equatable, LocalizedError {
    case outputExists(URL), nothingToCompress, unsafeEntry(String), tooLarge, failed(String)

    public var errorDescription: String? {
        switch self {
        case .outputExists(let url): return "\(url.lastPathComponent) đã tồn tại; chọn tên khác."
        case .nothingToCompress: return "Không có gì để nén."
        case .unsafeEntry(let name): return "File ZIP chứa đường dẫn không an toàn (\(name)); không giải nén."
        case .tooLarge: return "File ZIP quá lớn khi giải nén (quá nhiều mục hoặc dung lượng); không giải nén."
        case .failed(let reason): return "Thao tác ZIP thất bại: \(reason)"
        }
    }
}

/// ZIP with the system `zip` and `ditto` tools (no extra binary). Never overwrites; extraction first checks every
/// entry so an archive cannot write outside the chosen folder.
public enum ZipArchiver {
    /// Compresses the items into one ZIP, keeping each item's name at the top level.
    public static func compress(_ items: [URL], to zip: URL) throws {
        guard !items.isEmpty else { throw ZipError.nothingToCompress }
        guard !FileManager.default.fileExists(atPath: zip.path) else { throw ZipError.outputExists(zip) }
        // Items from different folders are staged through symlinks in a temporary folder so names stay flat.
        let stage = FileManager.default.temporaryDirectory.appendingPathComponent("lh-zip-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: stage, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: stage) }
        var used = Set<String>()
        for item in items {
            var name = item.lastPathComponent, n = 2
            while !used.insert(name).inserted { name = "\(item.deletingPathExtension().lastPathComponent) \(n).\(item.pathExtension)"; n += 1 }
            try FileManager.default.createSymbolicLink(at: stage.appendingPathComponent(name), withDestinationURL: item)
        }
        // zip follows the staging symlinks (no -y), so the archive holds the real contents under flat names.
        do { try run("/usr/bin/zip", ["-r", "-q", zip.path] + used.sorted(), cwd: stage) }
        catch { try? FileManager.default.removeItem(at: zip); throw error }   // never leave a half-written archive
        if !FileManager.default.fileExists(atPath: zip.path) { throw ZipError.failed("không tạo được file") }
    }

    public static let maxExtractEntries = 100_000
    public static let maxExtractBytes: UInt64 = 50 * 1024 * 1024 * 1024

    /// Extracts into `folder` (created if needed). Checks every entry first: refuses absolute or `..` paths,
    /// symbolic links, too many entries and too large a declared size. A failed extraction removes what it created.
    public static func extract(_ zip: URL, to folder: URL) throws {
        let entries: [ZipEntry]
        do { entries = try ZipListing.allEntries(at: zip, maxCount: maxExtractEntries) }
        catch ZipListingError.tooManyEntries { throw ZipError.tooLarge }
        var total: UInt64 = 0
        for entry in entries {
            let parts = entry.path.split(separator: "/", omittingEmptySubsequences: false)
            if entry.path.hasPrefix("/") || parts.contains("..") || entry.isSymlink || entry.path.contains("\\") {
                throw ZipError.unsafeEntry(entry.path)
            }
            total += entry.size
            if total > maxExtractBytes { throw ZipError.tooLarge }
        }
        let existed = FileManager.default.fileExists(atPath: folder.path)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        do { try run("/usr/bin/ditto", ["-x", "-k", zip.path, folder.path], cwd: nil) }
        catch {
            if !existed { try? FileManager.default.removeItem(at: folder) }   // only the folder this call created
            throw error
        }
    }

    private static func run(_ tool: String, _ arguments: [String], cwd: URL?) throws {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: tool)
        process.arguments = arguments
        process.currentDirectoryURL = cwd
        let error = Pipe()
        process.standardError = error
        process.standardOutput = FileHandle.nullDevice
        do { try process.run() } catch { throw ZipError.failed(error.localizedDescription) }
        let message = error.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()
        guard process.terminationStatus == 0 else {
            throw ZipError.failed(String(data: message, encoding: .utf8)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? "mã \(process.terminationStatus)")
        }
    }
}
