import Cocoa
import FinderSync
import Core

/// Finder toolbar button and context menu. The extension only reads the
/// selection and leaves a request in the App Group mailbox; the app does the work.
final class FinderSync: FIFinderSync {
    override init() {
        super.init()
        // Watch everything so the context menu appears in any folder.
        FIFinderSyncController.default().directoryURLs = [URL(fileURLWithPath: "/")]
    }

    override var toolbarItemName: String { "LHFinder" }
    override var toolbarItemToolTip: String { "LHFinder: công cụ cho các mục đang chọn" }
    override var toolbarItemImage: NSImage {
        NSImage(systemSymbolName: "tray.full", accessibilityDescription: "LHFinder") ?? NSImage()
    }

    override func menu(for menuKind: FIMenuKind) -> NSMenu {
        let menu = NSMenu(title: "LHFinder")
        // Items only make sense when something is selected.
        if menuKind == .contextualMenuForItems || menuKind == .toolbarItemMenu {
            let rename = NSMenuItem(title: "Đổi tên hàng loạt…", action: #selector(renameSelection(_:)), keyEquivalent: "")
            rename.target = self
            menu.addItem(rename)
        }
        return menu
    }

    @objc private func renameSelection(_ sender: Any?) {
        send(.rename)
    }

    private func send(_ action: MailboxAction) {
        let paths = (FIFinderSyncController.default().selectedItemURLs() ?? []).map(\.path)
        guard !paths.isEmpty else { return }   // nothing selected: nothing to do
        do {
            try Mailbox.post(MailboxRequest(action: action.rawValue, paths: paths))
        } catch {
            // Never crash or block Finder; log the reason only, not the paths.
            NSLog("LHFinder FinderSync: cannot write mailbox request: %@", error.localizedDescription)
        }
    }
}
