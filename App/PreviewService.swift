import AppKit

/// Target of the Services menu entry "Open with LHFinder Preview" (declared in Info.plist NSServices).
/// The pasteboard comes from another app, so it is untrusted: only existing files are taken.
@MainActor
final class PreviewService: NSObject {
    private weak var state: AppState?

    init(state: AppState) {
        self.state = state
        super.init()
    }

    @objc func openWithPreview(_ pasteboard: NSPasteboard, userData: String, error: AutoreleasingUnsafeMutablePointer<NSString>) {
        let urls = (pasteboard.readObjects(forClasses: [NSURL.self], options: [.urlReadingFileURLsOnly: true]) as? [URL]) ?? []
        guard !urls.isEmpty, let state else {
            error.pointee = "Không có file nào để xem trước."
            return
        }
        state.openPreview(Array(urls.prefix(500)))
    }

    @objc func openActions(_ pasteboard: NSPasteboard, userData: String, error: AutoreleasingUnsafeMutablePointer<NSString>) {
        let urls = ((pasteboard.readObjects(forClasses: [NSURL.self], options: [.urlReadingFileURLsOnly: true]) as? [URL]) ?? [])
            .filter { FileManager.default.fileExists(atPath: $0.path) }
        guard !urls.isEmpty, let state else {
            error.pointee = "Không có file nào."
            return
        }
        state.actionsFiles = Array(urls.prefix(500))
        NSApp.activate(ignoringOtherApps: true)
    }
}
