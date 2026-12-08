import AppKit
import ProductivityKit

/// Drag a window to a screen edge or corner and release to tile it. Off until the user turns it on.
/// Uses a global mouse monitor (no Accessibility needed to watch the mouse); moving the window needs Accessibility.
@MainActor
final class SnapAreas: ObservableObject {
    @Published private(set) var isOn = UserDefaults.standard.bool(forKey: "lhfinder.snapAreas")
    private var monitors: [Any] = []
    private var overlay: NSWindow?
    private var pending: WindowLayout?
    var onError: ((String) -> Void)?

    init() { if isOn { start() } }

    func setOn(_ on: Bool) {
        isOn = on
        UserDefaults.standard.set(on, forKey: "lhfinder.snapAreas")
        on ? start() : stop()
    }

    private func start() {
        guard monitors.isEmpty else { return }
        let drag = NSEvent.addGlobalMonitorForEvents(matching: .leftMouseDragged) { [weak self] _ in
            Task { @MainActor in self?.dragged() }
        }
        let up = NSEvent.addGlobalMonitorForEvents(matching: .leftMouseUp) { [weak self] _ in
            Task { @MainActor in self?.released() }
        }
        monitors = [drag, up].compactMap { $0 }
    }

    private func stop() {
        monitors.forEach(NSEvent.removeMonitor)
        monitors = []
        hideOverlay()
        pending = nil
    }

    private var primaryHeight: CGFloat { NSScreen.screens.first?.frame.height ?? 0 }

    private func dragged() {
        let mouse = NSEvent.mouseLocation
        guard let screen = NSScreen.screens.first(where: { $0.frame.contains(mouse) }) else { return hideOverlay() }
        let point = CGPoint(x: mouse.x, y: primaryHeight - mouse.y)
        let frame = CGRect(x: screen.frame.minX, y: primaryHeight - screen.frame.maxY, width: screen.frame.width, height: screen.frame.height)
        let layout = SnapZone.layout(at: point, in: frame)
        pending = layout
        guard let layout else { return hideOverlay() }
        let visible = CGRect(x: screen.visibleFrame.minX, y: primaryHeight - screen.visibleFrame.maxY,
                             width: screen.visibleFrame.width, height: screen.visibleFrame.height)
        let target = layout.frame(in: visible)
        show(CGRect(x: target.minX, y: primaryHeight - target.maxY, width: target.width, height: target.height))
    }

    private func released() {
        let layout = pending
        pending = nil
        hideOverlay()
        guard let layout else { return }
        do { try WindowMover.place(layout) } catch { onError?(error.localizedDescription) }
    }

    private func show(_ frame: CGRect) {
        if overlay == nil {
            let window = NSWindow(contentRect: frame, styleMask: .borderless, backing: .buffered, defer: false)
            window.isOpaque = false
            window.backgroundColor = NSColor.controlAccentColor.withAlphaComponent(0.25)
            window.level = .floating
            window.ignoresMouseEvents = true
            window.hasShadow = false
            window.collectionBehavior = [.canJoinAllSpaces, .transient]
            overlay = window
        }
        overlay?.setFrame(frame, display: true)
        overlay?.orderFrontRegardless()
    }

    private func hideOverlay() { overlay?.orderOut(nil) }
}
