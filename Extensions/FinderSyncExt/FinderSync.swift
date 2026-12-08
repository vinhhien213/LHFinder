import Cocoa
import FinderSync
import Core
import UniformTypeIdentifiers

/// Finder toolbar button and context menu. The extension only reads the
/// selection and leaves a request in the App Group mailbox; the app does the work.
final class FinderSync: FIFinderSync {
    override init() {
        super.init()
        updateWatchedFolders()
        // Drives mounted or unmounted later (USB, network shares) must be watched too.
        let center = NSWorkspace.shared.notificationCenter
        for name in [NSWorkspace.didMountNotification, NSWorkspace.didUnmountNotification] {
            center.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in self?.updateWatchedFolders() }
        }
    }

    /// Watch the whole disk plus every mounted volume (external, network, cloud) so the
    /// context menu appears everywhere. Volume listing is a mount-table read, not a disk scan.
    private func updateWatchedFolders() {
        let volumes = FileManager.default.mountedVolumeURLs(includingResourceValuesForKeys: nil, options: [.skipHiddenVolumes]) ?? []
        var roots = [URL(fileURLWithPath: "/")]
        roots.append(contentsOf: volumes.filter { $0.path != "/" })
        FIFinderSyncController.default().directoryURLs = Set(roots)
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
            // Read-only and opened once for both submenus; the extension never writes this database.
            let list = try? FolderList(readOnlyPath: AppGroup.directory("data").appendingPathComponent("lhfinder.sqlite").path)
            menu.addItem(transferMenuItem("Copy To", action: .copyTo, list: list))
            menu.addItem(transferMenuItem("Move To", action: .moveTo, list: list))
            menu.addItem(copyAsMenuItem())
            if let title = previewTitle(for: FIFinderSyncController.default().selectedItemURLs() ?? []) {
                let preview = NSMenuItem(title: title, action: #selector(previewSelection(_:)), keyEquivalent: "")
                preview.target = self
                menu.addItem(preview)
            }
        }
        return menu
    }

    /// What a Copy To / Move To menu entry sends. `destination == nil` means "ask me in the app".
    private final class TransferChoice: NSObject {
        let action: MailboxAction
        let destination: String?
        init(action: MailboxAction, destination: String?) {
            self.action = action
            self.destination = destination
        }
    }

    /// Submenu of favorite folders, then up to 5 recent ones, then "choose another folder".
    /// A missing database or folder just means a shorter menu; the menu must never fail.
    private func transferMenuItem(_ title: String, action: MailboxAction, list: FolderList?) -> NSMenuItem {
        let item = NSMenuItem(title: title, action: nil, keyEquivalent: "")
        let submenu = NSMenu(title: title)
        // No file system check here: a disconnected network volume must not stall Finder's menu.
        // The app validates the destination when the request arrives.
        let favorites = ((try? list?.favorites(checkingExistence: false)) ?? []).map(\.path)
        let recents = ((try? list?.recents(limit: 5, checkingExistence: false)) ?? []).map(\.path).filter { !favorites.contains($0) }
        for group in [favorites, recents] where !group.isEmpty {
            if submenu.items.isEmpty == false { submenu.addItem(.separator()) }
            for path in group {
                submenu.addItem(choiceItem(URL(fileURLWithPath: path).lastPathComponent, action: action, destination: path))
            }
        }
        if submenu.items.isEmpty == false { submenu.addItem(.separator()) }
        submenu.addItem(choiceItem("Chọn thư mục khác…", action: action, destination: nil))
        item.submenu = submenu
        return item
    }

    private func choiceItem(_ title: String, action: MailboxAction, destination: String?) -> NSMenuItem {
        let item = NSMenuItem(title: title, action: #selector(transferSelection(_:)), keyEquivalent: "")
        item.target = self
        item.representedObject = TransferChoice(action: action, destination: destination)
        return item
    }

    @objc private func transferSelection(_ sender: NSMenuItem) {
        guard let choice = sender.representedObject as? TransferChoice else { return }
        send(choice.action, destination: choice.destination)
    }

    /// A "preview" entry that names what the selection is, or nil when the selection has no kind LHFinder can show
    /// (mixed kinds get the generic title). Uses the file extension only, never opens the files.
    private func previewTitle(for urls: [URL]) -> String? {
        let types = urls.compactMap { UTType(filenameExtension: $0.pathExtension.lowercased()) }
        guard !urls.isEmpty, types.count == urls.count else { return nil }
        func all(_ parent: UTType) -> Bool { types.allSatisfy { $0.conforms(to: parent) } }
        if all(.image) { return "Xem và sửa ảnh trong LHFinder" }
        if all(.pdf) { return "Xem PDF trong LHFinder" }
        if all(.movie) || all(.audio) { return "Xem video/âm thanh trong LHFinder" }
        if all(.text) || all(.sourceCode) { return "Xem văn bản trong LHFinder" }
        let previewable = types.allSatisfy { $0.conforms(to: .image) || $0.conforms(to: .pdf) || $0.conforms(to: .movie) || $0.conforms(to: .audio) || $0.conforms(to: .text) }
        return previewable ? "Xem trước trong LHFinder" : nil
    }

    @objc private func previewSelection(_ sender: Any?) {
        send(.preview)
    }

    /// "Copy As" submenu: the selection's paths in several text forms, put straight on the pasteboard (no app round trip).
    private func copyAsMenuItem() -> NSMenuItem {
        let item = NSMenuItem(title: "Copy As", action: nil, keyEquivalent: "")
        let submenu = NSMenu(title: "Copy As")
        let formats: [(String, Int)] = [("Đường dẫn", 0), ("Tên file", 1), ("Đường dẫn (thoát ký tự)", 2), ("Lệnh cd", 3)]
        for (title, tag) in formats {
            let entry = NSMenuItem(title: title, action: #selector(copySelectionAs(_:)), keyEquivalent: "")
            entry.target = self
            entry.tag = tag
            submenu.addItem(entry)
        }
        item.submenu = submenu
        return item
    }

    @objc private func copySelectionAs(_ sender: NSMenuItem) {
        let urls = FIFinderSyncController.default().selectedItemURLs() ?? []
        guard !urls.isEmpty else { return }
        let text: String
        switch sender.tag {
        case 1: text = PathFormats.lines(urls, PathFormats.name)
        case 2: text = PathFormats.lines(urls, PathFormats.escapedPath)
        case 3: text = PathFormats.lines(urls, PathFormats.cdCommand)
        default: text = PathFormats.lines(urls, PathFormats.path)
        }
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(text, forType: .string)
    }

    @objc private func renameSelection(_ sender: Any?) {
        send(.rename)
    }

    private func send(_ action: MailboxAction, destination: String? = nil) {
        let paths = (FIFinderSyncController.default().selectedItemURLs() ?? []).map(\.path)
        guard !paths.isEmpty else { return }   // nothing selected: nothing to do
        do {
            try Mailbox.post(MailboxRequest(action: action.rawValue, paths: paths, destination: destination))
        } catch {
            // Never crash or block Finder; log the reason only, not the paths.
            NSLog("LHFinder FinderSync: cannot write mailbox request: %@", error.localizedDescription)
        }
    }
}
