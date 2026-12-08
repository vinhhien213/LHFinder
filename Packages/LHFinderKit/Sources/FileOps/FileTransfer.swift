import Foundation

/// Copy To / Move To. `plan` previews, `perform` runs all-or-nothing, `undo` reverses.
/// Never overwrites and never deletes: displaced and rolled-back files go to the Trash.
public enum FileTransfer {
    /// Preview only; touches nothing. Fails the whole batch when any source is missing,
    /// the destination is not a writable folder, a folder would go into itself, or a move
    /// targets the folder the item already lives in.
    public static func plan(sources: [URL], into folder: URL, kind: TransferKind,
                            onConflict policy: ConflictPolicy = .keepBoth) throws -> TransferPlan {
        var isDirectory: ObjCBool = false
        guard FileManager.default.fileExists(atPath: folder.path, isDirectory: &isDirectory), isDirectory.boolValue else {
            throw FileOpsError.destinationNotAFolder(folder)
        }
        guard FileManager.default.isWritableFile(atPath: folder.path) else {
            throw FileOpsError.destinationNotWritable(folder)
        }
        let folderPath = folder.resolvingSymlinksInPath().path
        var taken = Set<String>()
        var seen = Set<String>()
        var items: [TransferItem] = []
        var skipped: [URL] = []

        for source in sources where seen.insert(source.standardizedFileURL.path).inserted {
            guard let attributes = try? FileManager.default.attributesOfItem(atPath: source.path) else {
                throw FileOpsError.sourceMissing(source)
            }
            if kind == .move, isProtected(source) { throw FileOpsError.protectedItem(source) }
            if attributes[.type] as? FileAttributeType == .typeDirectory {
                let own = source.resolvingSymlinksInPath().path
                if folderPath == own || folderPath.hasPrefix(own + "/") { throw FileOpsError.insideItself(source) }
            }
            if kind == .move, source.deletingLastPathComponent().resolvingSymlinksInPath().path == folderPath {
                throw FileOpsError.sameFolder(source)
            }
            let name = source.lastPathComponent
            let target = folder.appendingPathComponent(name)
            let onDisk = exists(target)
            // Copying a file onto itself must never reach `.replace`: that would Trash the source.
            let isSource = onDisk && sameFile(target, source)
            if onDisk, policy == .skip {
                skipped.append(source)
                continue
            }
            // A name already used inside this batch always gets a new name, even with .replace.
            let inBatch = taken.contains(name)
            let finalName = (onDisk && policy == .keepBoth) || isSource || inBatch ? uniqueName(for: name, in: folder, avoiding: taken) : name
            taken.insert(finalName)
            items.append(TransferItem(source: source, destination: folder.appendingPathComponent(finalName)))
        }
        return TransferPlan(kind: kind, policy: policy, items: items, skipped: skipped)
    }

    /// Folders a move must never touch: the system, volume roots and the top-level folders of the home directory.
    static func isProtected(_ url: URL) -> Bool {
        let path = url.resolvingSymlinksInPath().standardizedFileURL.path
        let home = FileManager.default.homeDirectoryForCurrentUser.resolvingSymlinksInPath().path
        let fixed: Set<String> = ["/", "/System", "/Library", "/Applications", "/Users", "/Volumes", "/private", "/usr", "/bin", "/sbin",
                                  "/etc", "/var", "/opt", "/cores", "/dev", "/tmp", "/Network", "/private/var", "/private/etc", "/private/tmp"]
        let homeChildren = ["Library", "Desktop", "Documents", "Downloads", "Movies", "Music", "Pictures", "Public", "Applications"]
        if fixed.contains(path) || path == home { return true }
        if homeChildren.contains(where: { path == home + "/" + $0 }) { return true }
        // A volume root such as /Volumes/Backup.
        let parts = path.split(separator: "/")
        return parts.count == 2 && parts[0] == "Volumes"
    }

    private static func sameFile(_ a: URL, _ b: URL) -> Bool {
        guard let x = try? a.resourceValues(forKeys: [.fileResourceIdentifierKey]).fileResourceIdentifier,
              let y = try? b.resourceValues(forKeys: [.fileResourceIdentifierKey]).fileResourceIdentifier
        else { return false }
        return x.isEqual(y)
    }

    static func exists(_ url: URL) -> Bool {
        (try? FileManager.default.attributesOfItem(atPath: url.path)) != nil
    }

    /// `a.txt` -> `a 2.txt`, `a 3.txt`, ...; a name without extension -> `docs 2`.
    private static func uniqueName(for name: String, in folder: URL, avoiding taken: Set<String>) -> String {
        let ext = (name as NSString).pathExtension
        let base = (name as NSString).deletingPathExtension
        var number = 2
        while true {
            let candidate = ext.isEmpty ? "\(base) \(number)" : "\(base) \(number).\(ext)"
            if !taken.contains(candidate), !exists(folder.appendingPathComponent(candidate)) { return candidate }
            number += 1
        }
    }
}
