import Cocoa
import FinderSync
import Core

/// Milestone 0 spike: a toolbar button and a context-menu item that leave a
/// request in the App Group mailbox. The app does the real work.
final class FinderSync: FIFinderSync {
    override init() {
        super.init()
        // Watch everything so the context menu appears in any folder.
        FIFinderSyncController.default().directoryURLs = [URL(fileURLWithPath: "/")]
    }

    override var toolbarItemName: String { "LHFinder" }
    override var toolbarItemToolTip: String { "LHFinder: gửi mục đang chọn sang ứng dụng" }
    override var toolbarItemImage: NSImage {
        NSImage(systemSymbolName: "tray.full", accessibilityDescription: "LHFinder") ?? NSImage()
    }

    override func menu(for menuKind: FIMenuKind) -> NSMenu {
        let menu = NSMenu(title: "LHFinder")
        let item = NSMenuItem(title: "Gửi sang LHFinder", action: #selector(sendSelection(_:)), keyEquivalent: "")
        item.target = self
        menu.addItem(item)
        return menu
    }

    @objc private func sendSelection(_ sender: Any?) {
        let paths = (FIFinderSyncController.default().selectedItemURLs() ?? []).map(\.path)
        let target = FIFinderSyncController.default().targetedURL()?.path
        let request = MailboxRequest(action: "spike-ping", paths: paths.isEmpty ? (target.map { [$0] } ?? []) : paths)
        do {
            try Mailbox.post(request)
        } catch {
            NSLog("LHFinder FinderSync: cannot write mailbox request: %@", error.localizedDescription)
        }
    }
}
