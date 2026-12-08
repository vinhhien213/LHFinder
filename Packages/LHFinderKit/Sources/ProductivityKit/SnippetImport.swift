import Foundation

extension SnippetStore {
    /// Imports from a `.json` file (an array of `{title, text, folder}`) or a text/markdown file in which
    /// blocks are separated by a line containing only `---`; the first line of a block is its title.
    /// The folder is `folder`, unless the JSON gives one. Blocks without text are skipped.
    /// - Returns: the number of snippets added.
    @discardableResult
    public func importFile(_ url: URL, into folder: String = "") throws -> Int {
        let data = try Data(contentsOf: url)
        var incoming: [(String, String, String)] = []
        if url.pathExtension.lowercased() == "json" {
            struct Item: Decodable { var title: String?; var text: String; var folder: String? }
            guard let items = try? JSONDecoder().decode([Item].self, from: data) else { throw SnippetError.nothingToImport }
            incoming = items.map { ($0.title ?? "", $0.text, $0.folder ?? folder) }
        } else {
            guard let text = String(data: data, encoding: .utf8) else { throw SnippetError.nothingToImport }
            for block in text.components(separatedBy: "\n---\n") {
                let lines = block.trimmingCharacters(in: .whitespacesAndNewlines).split(separator: "\n", maxSplits: 1, omittingEmptySubsequences: false)
                guard let title = lines.first.map(String.init), lines.count == 2 else { continue }
                incoming.append((title, String(lines[1]).trimmingCharacters(in: .whitespacesAndNewlines), folder))
            }
        }
        let usable = incoming.filter { !$0.1.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
        guard !usable.isEmpty else { throw SnippetError.nothingToImport }
        for (title, text, target) in usable { try add(title: title, text: text, folder: target) }
        return usable.count
    }
}
