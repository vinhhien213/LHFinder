import SwiftUI
import KeyboardShortcuts
import ProductivityKit

/// Global shortcuts. Defaults avoid the macOS screenshot keys (Cmd+Shift+3/4/5) and can be changed in the Utilities screen.
extension KeyboardShortcuts.Name {
    static let screenshot = Self("screenshot", default: .init(.one, modifiers: [.command, .shift]))
    static let screenOCR = Self("screenOCR", default: .init(.two, modifiers: [.command, .shift]))
    static let windowPreview = Self("windowPreview", default: .init(.tab, modifiers: [.option]))
    static let placeLeft = Self("placeLeft", default: .init(.leftArrow, modifiers: [.control, .option]))
    static let placeRight = Self("placeRight", default: .init(.rightArrow, modifiers: [.control, .option]))
    static let placeTop = Self("placeTop", default: .init(.upArrow, modifiers: [.control, .option]))
    static let placeBottom = Self("placeBottom", default: .init(.downArrow, modifiers: [.control, .option]))
    static let placeMaximize = Self("placeMaximize", default: .init(.return, modifiers: [.control, .option]))
    static let placeCenter = Self("placeCenter", default: .init(.c, modifiers: [.control, .option]))
}

extension AppState {
    /// Registers the handlers once. Window placement shortcuts need the Accessibility permission; the capture ones need Screen Recording.
    func installShortcuts() {
        KeyboardShortcuts.onKeyUp(for: .screenshot) { [weak self] in Task { @MainActor in self?.capture.captureScreen() } }
        KeyboardShortcuts.onKeyUp(for: .screenOCR) { [weak self] in Task { @MainActor in self?.capture.copyTextFromScreen() } }
        KeyboardShortcuts.onKeyUp(for: .windowPreview) { [weak self] in Task { @MainActor in self?.switcher.toggleAll() } }
        _ = dockPreview   // starts its monitor when it was left on
        let placements: [(KeyboardShortcuts.Name, WindowLayout)] = [
            (.placeLeft, .leftHalf), (.placeRight, .rightHalf), (.placeTop, .topHalf),
            (.placeBottom, .bottomHalf), (.placeMaximize, .maximize), (.placeCenter, .center)
        ]
        for (name, layout) in placements {
            KeyboardShortcuts.onKeyUp(for: name) { [weak self] in
                Task { @MainActor in
                    do { try WindowMover.place(layout) } catch { self?.status = error.localizedDescription }
                }
            }
        }
    }
}

struct ShortcutsBox: View {
    private static let rows: [(LocalizedStringKey, KeyboardShortcuts.Name)] = [
        ("Xem trước cửa sổ đang mở", .windowPreview), ("Chụp toàn màn hình", .screenshot), ("Chép chữ trên màn hình (OCR)", .screenOCR),
        ("Cửa sổ: nửa trái", .placeLeft), ("Cửa sổ: nửa phải", .placeRight),
        ("Cửa sổ: nửa trên", .placeTop), ("Cửa sổ: nửa dưới", .placeBottom),
        ("Cửa sổ: phóng to", .placeMaximize), ("Cửa sổ: căn giữa", .placeCenter)
    ]

    var body: some View {
        GroupBox("Phím tắt toàn cục") {
            VStack(alignment: .leading, spacing: 8) {
                ForEach(Array(Self.rows.enumerated()), id: \.offset) { _, row in
                    KeyboardShortcuts.Recorder(row.0, name: row.1)
                }
            }.padding(8)
        }
    }
}
