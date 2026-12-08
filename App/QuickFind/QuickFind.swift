import AppKit
import SwiftUI
import Carbon

/// Option+Space opens a small floating search box from anywhere; Return opens the top result, Escape closes it.
@MainActor
final class QuickFind {
    static let shared = QuickFind()
    private var hotKey: GlobalHotKey?
    private var panel: NSPanel?
    private weak var model: IndexSearchModel?

    /// Returns false if the shortcut is already taken by another app.
    @discardableResult
    func install(model: IndexSearchModel) -> Bool {
        self.model = model
        guard hotKey == nil else { return true }
        hotKey = GlobalHotKey(keyCode: UInt32(kVK_Space), modifiers: UInt32(optionKey)) { [weak self] in
            Task { @MainActor in self?.toggle() }
        }
        return hotKey != nil
    }

    func toggle() {
        if let panel, panel.isVisible { panel.orderOut(nil); return }
        guard let model else { return }
        let panel = self.panel ?? makePanel(model)
        self.panel = panel
        panel.center()
        panel.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }

    private func makePanel(_ model: IndexSearchModel) -> NSPanel {
        let panel = KeyPanel(contentRect: NSRect(x: 0, y: 0, width: 640, height: 420),
                             styleMask: [.titled, .fullSizeContentView, .nonactivatingPanel],
                             backing: .buffered, defer: false)
        panel.titleVisibility = .hidden
        panel.titlebarAppearsTransparent = true
        panel.isFloatingPanel = true
        panel.level = .floating
        panel.hidesOnDeactivate = true
        panel.contentView = NSHostingView(rootView: QuickFindView(model: model) { [weak panel] in panel?.orderOut(nil) })
        return panel
    }
}

private final class KeyPanel: NSPanel {
    override var canBecomeKey: Bool { true }
}
