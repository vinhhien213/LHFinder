import AppKit
import Core
import os

/// Requests left by the Finder extension (see docs/api-spec.md section 1).
extension AppState {
    private static let log = Logger(subsystem: "com.lhfinder.app", category: "mailbox")

    /// Requests left by the Finder extension. Every request is untrusted input:
    /// it is validated first, and nothing is renamed until the user presses Apply.
    func handleMailbox() {
        let requests: [MailboxRequest]
        do {
            requests = try Mailbox.drain()
        } catch {
            Self.log.error("cannot read mailbox: \(error.localizedDescription, privacy: .public)")
            return
        }
        for request in requests {
            do {
                let valid = try MailboxValidator.validate(request)
                switch valid.action {
                case .rename:
                    openRename(with: valid.urls)
                case .copyTo:
                    openTransfer(kind: .copy, sources: valid.urls, destination: valid.destination, fromFinder: true)
                case .moveTo:
                    openTransfer(kind: .move, sources: valid.urls, destination: valid.destination, fromFinder: true)
                case .preview:
                    openPreview(valid.urls)
                case .spikePing:
                    status = "Nhận từ Finder: ping, \(valid.urls.count) mục."
                }
                Self.log.info("mailbox request accepted, items=\(valid.urls.count)")
            } catch {
                // Report the reason only; never echo paths or action text from the request.
                status = "Bỏ qua yêu cầu từ Finder: \(error.localizedDescription)"
                Self.log.error("mailbox request rejected: \(error.localizedDescription, privacy: .public)")
            }
        }
    }

    /// Loads the Finder selection into Batch Rename. It never renames anything, and it keeps
    /// the undo of the previous batch (lastRename) so a request can never take that away.
    func openRename(with urls: [URL]) {
        renameFiles = urls
        section = .rename
        status = lastRename.isEmpty
            ? "Nhận \(urls.count) mục từ Finder. Xem trước tên mới rồi bấm Áp dụng đổi tên."
            : "Nhận \(urls.count) mục từ Finder. Nút Hoàn tác vẫn áp dụng cho lần đổi tên trước."
        NSApp.activate(ignoringOtherApps: true)   // the user just chose this in Finder on purpose
    }
}

/// lhfinder:// links (see Core.DeepLink): they only open a screen or fill the search box.
extension AppState {
    func handle(url: URL) {
        guard let link = DeepLink.parse(url) else {
            status = "Bỏ qua liên kết lhfinder:// không hợp lệ."
            return
        }
        switch link {
        case .open(let screen):
            if let target = AppSection.allCases.first(where: { $0.slug == screen }) { section = target }
        case .search(let query):
            indexSearch.prefill = query
            section = .quickFind
        }
        NSApp.activate(ignoringOtherApps: true)
    }
}

extension AppState {
    /// Opens files in the Preview screen (from the Services menu or a drop).
    func openPreview(_ urls: [URL]) {
        preview.add(urls)
        section = .preview
        NSApp.activate(ignoringOtherApps: true)
    }
}
