import AppKit
import ApplicationServices
import ProductivityKit

/// Hover a Dock icon to see that app's windows. Uses a global mouse-moved monitor and the Accessibility API to read the Dock item
/// under the pointer, so it needs the Accessibility permission. Off until the user turns it on.
@MainActor
final class DockPreview: ObservableObject {
    @Published private(set) var isOn = UserDefaults.standard.bool(forKey: "lhfinder.dockPreview")
    private var monitor: Any?
    private var lastCheck = Date.distantPast
    private var shownFor = ""
    private let switcher: WindowSwitcher

    init(switcher: WindowSwitcher) {
        self.switcher = switcher
        if isOn { start() }
    }

    func setOn(_ on: Bool) {
        isOn = on
        UserDefaults.standard.set(on, forKey: "lhfinder.dockPreview")
        on ? start() : stop()
    }

    private func start() {
        guard monitor == nil else { return }
        monitor = NSEvent.addGlobalMonitorForEvents(matching: .mouseMoved) { [weak self] _ in
            Task { @MainActor in self?.moved() }
        }
    }

    private func stop() {
        if let monitor { NSEvent.removeMonitor(monitor) }
        monitor = nil
        switcher.hide()
    }

    private func moved() {
        guard Date().timeIntervalSince(lastCheck) > 0.12, AXIsProcessTrusted() else { return }
        lastCheck = Date()
        let mouse = NSEvent.mouseLocation
        let height = NSScreen.screens.first?.frame.height ?? 0
        var element: AXUIElement?
        guard AXUIElementCopyElementAtPosition(AXUIElementCreateSystemWide(), Float(mouse.x), Float(height - mouse.y), &element) == .success,
              let element, let title = dockItemTitle(element) else {
            // Left the Dock icons: hide unless the pointer is over the preview panel itself.
            if shownFor != "", !NSScreen.screens.contains(where: { $0.frame.contains(mouse) && mouse.y < $0.frame.minY + 300 }) { hideNow() }
            return
        }
        guard title != shownFor else { return }
        let groups = WindowCatalog.current(excludingPID: ProcessInfo.processInfo.processIdentifier)
        let entries = WindowCatalog.windows(forDockTitle: title, in: groups)
        shownFor = entries.isEmpty ? "" : title
        entries.isEmpty ? switcher.hide() : switcher.show(entries: entries, heading: title, near: mouse)
    }

    private func hideNow() {
        shownFor = ""
        switcher.hide()
    }

    /// The title of an application icon in the Dock, nil for anything else.
    private func dockItemTitle(_ element: AXUIElement) -> String? {
        var subrole: CFTypeRef?
        guard AXUIElementCopyAttributeValue(element, kAXSubroleAttribute as CFString, &subrole) == .success,
              (subrole as? String) == "AXApplicationDockItem" else { return nil }
        var title: CFTypeRef?
        guard AXUIElementCopyAttributeValue(element, kAXTitleAttribute as CFString, &title) == .success else { return nil }
        return title as? String
    }
}
