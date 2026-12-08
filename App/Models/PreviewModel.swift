import Foundation
import AppKit

/// Files opened in the Preview screen. Nothing here changes a file; it only reads.
@MainActor
final class PreviewModel: ObservableObject {
    @Published private(set) var files: [URL] = []
    @Published var selected: URL?

    /// Adds files that exist (folders are skipped) and selects the first new one.
    func add(_ urls: [URL]) {
        var isDirectory: ObjCBool = false
        let usable = urls.filter {
            FileManager.default.fileExists(atPath: $0.path, isDirectory: &isDirectory) && !isDirectory.boolValue
        }
        let fresh = usable.filter { !files.contains($0) }
        files.append(contentsOf: fresh)
        if let first = fresh.first ?? usable.first { selected = first }
    }

    func remove(_ url: URL) {
        files.removeAll { $0 == url }
        if selected == url { selected = files.first }
    }

    func clear() {
        files = []
        selected = nil
    }

    func choose() {
        let panel = NSOpenPanel()
        panel.allowsMultipleSelection = true
        panel.canChooseDirectories = false
        if panel.runModal() == .OK { add(panel.urls) }
    }
}
