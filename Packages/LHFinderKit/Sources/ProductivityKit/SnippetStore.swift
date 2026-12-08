import Foundation

public struct Snippet: Codable, Equatable, Identifiable {
    public var id: UUID
    public var title: String
    public var text: String
    public var folder: String

    public init(id: UUID = UUID(), title: String, text: String, folder: String = "") {
        self.id = id
        self.title = title
        self.text = text
        self.folder = folder
    }
}

public enum SnippetError: Error, LocalizedError, Equatable {
    case unreadableStore
    case emptyText
    case nothingToImport
    case notFound

    public var errorDescription: String? {
        switch self {
        case .unreadableStore: return "Không đọc được kho snippet. File vẫn còn nguyên, em không ghi đè nó."
        case .emptyText: return "Nội dung snippet đang trống."
        case .nothingToImport: return "File không có snippet nào để nhập."
        case .notFound: return "Không tìm thấy snippet này."
        }
    }
}

/// Saved text snippets in folders, kept in one JSON file. A corrupt file is never overwritten.
public final class SnippetStore {
    private let fileURL: URL
    public private(set) var snippets: [Snippet] = []

    public init(fileURL: URL) throws {
        self.fileURL = fileURL
        guard FileManager.default.fileExists(atPath: fileURL.path) else { return }
        guard let data = try? Data(contentsOf: fileURL), let loaded = try? JSONDecoder().decode([Snippet].self, from: data) else {
            throw SnippetError.unreadableStore
        }
        snippets = loaded
    }

    public var folders: [String] { Array(Set(snippets.map(\.folder))).sorted() }

    @discardableResult
    public func add(title: String, text: String, folder: String = "") throws -> Snippet {
        guard !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { throw SnippetError.emptyText }
        let snippet = Snippet(title: title.isEmpty ? String(text.prefix(40)) : title, text: text, folder: folder)
        snippets.append(snippet)
        try save()
        return snippet
    }

    public func update(_ snippet: Snippet) throws {
        guard let index = snippets.firstIndex(where: { $0.id == snippet.id }) else { throw SnippetError.notFound }
        guard !snippet.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { throw SnippetError.emptyText }
        snippets[index] = snippet
        try save()
    }

    public func delete(_ id: UUID) throws {
        guard snippets.contains(where: { $0.id == id }) else { throw SnippetError.notFound }
        snippets.removeAll { $0.id == id }
        try save()
    }

    /// Case- and diacritic-insensitive match on title, text or folder; empty query returns everything.
    public func matching(_ query: String) -> [Snippet] {
        let needle = Self.fold(query)
        guard !needle.isEmpty else { return snippets }
        return snippets.filter { Self.fold($0.title + "\n" + $0.text + "\n" + $0.folder).contains(needle) }
    }

    static func fold(_ text: String) -> String {
        text.trimmingCharacters(in: .whitespacesAndNewlines)
            .folding(options: [.caseInsensitive, .diacriticInsensitive], locale: nil)
            .replacingOccurrences(of: "đ", with: "d")
    }

    private func save() throws {
        let data = try JSONEncoder().encode(snippets)
        try FileManager.default.createDirectory(at: fileURL.deletingLastPathComponent(), withIntermediateDirectories: true)
        try data.write(to: fileURL, options: .atomic)
    }
}
