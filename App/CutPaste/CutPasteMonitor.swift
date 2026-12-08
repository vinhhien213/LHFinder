import AppKit
import ApplicationServices
import Carbon.HIToolbox

/// Listens for Cmd+X and Cmd+V while Finder is frontmost (Accessibility permission). Everything else passes through unchanged.
/// - Cmd+X is consumed only when focus is not in a text field; Finder does nothing with Cmd+X on files.
/// - Cmd+V is consumed only while something is cut; otherwise Finder's own paste runs.
/// - Cmd+C clears what was cut and passes through.
@MainActor
final class CutPasteMonitor {
    var onCut: (() -> Void)?
    var onPaste: (() -> Void)?
    var onCopy: (() -> Void)?
    var hasCut: () -> Bool = { false }

    private var tap: CFMachPort?
    private var source: CFRunLoopSource?

    var isRunning: Bool { tap != nil }

    func start() -> Bool {
        guard tap == nil, AXIsProcessTrusted() else { return false }
        let mask = CGEventMask(1 << CGEventType.keyDown.rawValue)
        let callback: CGEventTapCallBack = { _, type, event, refcon in
            guard let refcon else { return Unmanaged.passUnretained(event) }
            let monitor = Unmanaged<CutPasteMonitor>.fromOpaque(refcon).takeUnretainedValue()
            if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
                MainActor.assumeIsolated { monitor.reenable() }   // macOS switches slow taps off; turn it back on
                return Unmanaged.passUnretained(event)
            }
            return MainActor.assumeIsolated { monitor.handle(event) ? nil : Unmanaged.passUnretained(event) }
        }
        guard let tap = CGEvent.tapCreate(tap: .cgSessionEventTap, place: .headInsertEventTap, options: .defaultTap,
                                          eventsOfInterest: mask, callback: callback,
                                          userInfo: Unmanaged.passUnretained(self).toOpaque()) else { return false }
        let source = CFMachPortCreateRunLoopSource(nil, tap, 0)
        CFRunLoopAddSource(CFRunLoopGetMain(), source, .commonModes)
        CGEvent.tapEnable(tap: tap, enable: true)
        self.tap = tap
        self.source = source
        return true
    }

    func stop() {
        if let tap { CGEvent.tapEnable(tap: tap, enable: false) }
        if let source { CFRunLoopRemoveSource(CFRunLoopGetMain(), source, .commonModes) }
        tap = nil
        source = nil
    }

    private func reenable() { if let tap { CGEvent.tapEnable(tap: tap, enable: true) } }

    /// True when the key press was handled here and must not reach Finder.
    private func handle(_ event: CGEvent) -> Bool {
        let flags = event.flags.intersection([.maskCommand, .maskShift, .maskAlternate, .maskControl])
        guard flags == .maskCommand, NSWorkspace.shared.frontmostApplication?.bundleIdentifier == "com.apple.finder" else { return false }
        switch Int(event.getIntegerValueField(.keyboardEventKeycode)) {
        case kVK_ANSI_X:
            guard !focusIsTextInput() else { return false }
            // Return at once: Apple Events block, and a slow tap callback makes macOS disable the tap.
            Task { @MainActor [weak self] in self?.onCut?() }
            return true
        case kVK_ANSI_V:
            guard hasCut(), !focusIsTextInput() else { return false }
            Task { @MainActor [weak self] in self?.onPaste?() }
            return true
        case kVK_ANSI_C:
            Task { @MainActor [weak self] in self?.onCopy?() }
            return false
        default:
            return false
        }
    }

    /// Rename, search and other text fields keep their own Cmd+X and Cmd+V.
    private func focusIsTextInput() -> Bool {
        var focused: CFTypeRef?
        guard AXUIElementCopyAttributeValue(AXUIElementCreateSystemWide(), kAXFocusedUIElementAttribute as CFString, &focused) == .success,
              let element = focused else { return true }   // unknown focus: leave the key to Finder rather than swallow it
        var role: CFTypeRef?
        AXUIElementCopyAttributeValue(element as! AXUIElement, kAXRoleAttribute as CFString, &role)
        return ["AXTextField", "AXTextArea", "AXComboBox", "AXSearchField", "AXSecureTextField"].contains(role as? String ?? "")
    }
}
