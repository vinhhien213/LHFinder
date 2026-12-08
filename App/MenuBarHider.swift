import AppKit

/// Hides menu bar icons that sit to the left of LHFinder's divider. Two status items: a small arrow the user clicks,
/// and a divider that grows very wide to push everything left of it off screen. Off until the user turns it on.
@MainActor
final class MenuBarHider: ObservableObject {
    @Published private(set) var isOn = UserDefaults.standard.bool(forKey: "lhfinder.menuBarHider")
    @Published private(set) var isHiding = false
    private var arrow: NSStatusItem?
    private var divider: NSStatusItem?
    private var timer: Timer?

    init() { if isOn { install() } }

    func setOn(_ on: Bool) {
        isOn = on
        UserDefaults.standard.set(on, forKey: "lhfinder.menuBarHider")
        on ? install() : remove()
    }

    private func install() {
        guard arrow == nil else { return }
        // Created in this order: the arrow ends up on the right, the divider left of it.
        let arrow = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        let divider = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        arrow.autosaveName = "lhfinder.hider.arrow"
        divider.autosaveName = "lhfinder.hider.divider"
        arrow.button?.target = self
        arrow.button?.action = #selector(toggle)
        divider.button?.image = NSImage(systemSymbolName: "line.diagonal", accessibilityDescription: nil)
        self.arrow = arrow
        self.divider = divider
        apply(hiding: false)
    }

    private func remove() {
        timer?.invalidate()
        for item in [arrow, divider].compactMap({ $0 }) { NSStatusBar.system.removeStatusItem(item) }
        arrow = nil
        divider = nil
        isHiding = false
    }

    @objc private func toggle() { apply(hiding: !isHiding) }

    private func apply(hiding: Bool) {
        isHiding = hiding
        timer?.invalidate()
        divider?.length = hiding ? 10_000 : NSStatusItem.variableLength
        arrow?.button?.image = NSImage(systemSymbolName: hiding ? "chevron.left" : "chevron.right", accessibilityDescription: "Ẩn/hiện icon")
        if hiding { return }
        // Re-hide by itself after 20 seconds, so icons do not stay open by accident.
        timer = Timer.scheduledTimer(withTimeInterval: 20, repeats: false) { [weak self] _ in
            Task { @MainActor in self?.apply(hiding: true) }
        }
    }
}
