import Foundation

public struct RenamePair: Identifiable, Equatable {
    public let from: URL
    public let to: URL
    public var id: String { from.path + "->" + to.path }

    public init(from: URL, to: URL) {
        self.from = from
        self.to = to
    }
}

/// Batch rename: logic moved unchanged from the MVP's AppState/Tools.
public enum BatchRename {
    /// Pattern tokens: {n} (counter) and {name} (original name without extension).
    public static func preview(files: [URL], pattern: String, start: Int) -> [RenamePair] {
        files.enumerated().map { index, url in
            let number = start + index
            var base = pattern
                .replacingOccurrences(of: "{n}", with: String(number))
                .replacingOccurrences(of: "{name}", with: url.deletingPathExtension().lastPathComponent)
            base = base
                .replacingOccurrences(of: "/", with: "-")
                .replacingOccurrences(of: ":", with: "-")
                .trimmingCharacters(in: .whitespaces)
            if base.isEmpty || base == "." || base == ".." {
                base = "File-\(number)"
            }
            let ext = url.pathExtension
            let name = ext.isEmpty ? base : "\(base).\(ext)"
            return RenamePair(from: url, to: url.deletingLastPathComponent().appendingPathComponent(name))
        }
    }

    /// Two-phase rename: move everything to a temporary name first, so
    /// swapping names inside the same batch cannot overwrite another file.
    /// Returns the pairs that actually changed.
    public static func rename(_ pairs: [RenamePair]) throws -> [RenamePair] {
        let fm = FileManager.default
        let changing = pairs.filter { $0.from != $0.to }
        let destinations = changing.map { $0.to.path }
        guard Set(destinations).count == destinations.count else {
            throw NSError(domain: "LHFinder", code: 1,
                          userInfo: [NSLocalizedDescriptionKey: "Có tên mới bị trùng nhau. Anh sửa mẫu tên rồi thử lại."])
        }
        let sources = Set(changing.map { $0.from.path })
        for pair in changing where fm.fileExists(atPath: pair.to.path) && !sources.contains(pair.to.path) {
            throw NSError(domain: "LHFinder", code: 2,
                          userInfo: [NSLocalizedDescriptionKey: "Tên \(pair.to.lastPathComponent) đã tồn tại. Không ghi đè file nào."])
        }

        var staged: [(temp: URL, pair: RenamePair)] = []
        do {
            for pair in changing {
                let temp = pair.from.deletingLastPathComponent()
                    .appendingPathComponent(".lhfinder-\(UUID().uuidString)")
                try fm.moveItem(at: pair.from, to: temp)
                staged.append((temp, pair))
            }
            for item in staged {
                try fm.moveItem(at: item.temp, to: item.pair.to)
            }
        } catch {
            // Best-effort rollback: files already at their new name go back
            // first, then anything still at a temporary name.
            for item in staged where !fm.fileExists(atPath: item.temp.path)
                && fm.fileExists(atPath: item.pair.to.path)
                && !fm.fileExists(atPath: item.pair.from.path) {
                try? fm.moveItem(at: item.pair.to, to: item.pair.from)
            }
            for item in staged where fm.fileExists(atPath: item.temp.path) {
                try? fm.moveItem(at: item.temp, to: item.pair.from)
            }
            throw error
        }
        return changing
    }
}
