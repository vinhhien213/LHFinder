import SwiftUI
import AppKit
import CaptureKit
import ProductivityKit

/// A floating panel listing open windows with thumbnails. Opened by a shortcut (Window Preview) or by
/// hovering a Dock icon (Dock Preview). Thumbnails need Screen Recording; without it the cards show titles only.
@MainActor
final class WindowSwitcher: ObservableObject {
    struct Card: Identifiable {
        let entry: WindowEntry
        var image: CGImage?
        var id: UInt32 { entry.id }
    }

    @Published private(set) var cards: [Card] = []
    @Published private(set) var heading = ""
    private var panel: NSPanel?
    private var loading: Task<Void, Never>?

    var isShown: Bool { panel?.isVisible == true }

    /// All windows of all apps (shortcut) or only one app's (Dock hover).
    func show(entries: [WindowEntry], heading: String, near point: CGPoint? = nil) {
        guard !entries.isEmpty else { hide(); return }
        self.heading = heading
        cards = entries.map { Card(entry: $0, image: nil) }
        present(near: point)
        loading?.cancel()
        loading = Task { [weak self] in
            for entry in entries {
                if Task.isCancelled { return }
                guard let image = try? await ScreenCapture.window(id: entry.id) else { continue }
                self?.setImage(image, for: entry.id)
            }
        }
    }

    func hide() {
        loading?.cancel()
        panel?.orderOut(nil)
    }

    func toggleAll() {
        if isShown { return hide() }
        let groups = WindowCatalog.current(excludingPID: ProcessInfo.processInfo.processIdentifier)
        show(entries: groups.flatMap(\.windows), heading: "Cửa sổ đang mở")
    }

    private func setImage(_ image: CGImage, for id: UInt32) {
        if let index = cards.firstIndex(where: { $0.id == id }) { cards[index].image = image }
    }

    func choose(_ card: Card) {
        hide()
        WindowFocus.focus(card.entry)
    }

    private func present(near point: CGPoint?) {
        if panel == nil {
            let panel = SwitcherPanel(contentRect: NSRect(x: 0, y: 0, width: 640, height: 220), styleMask: [.nonactivatingPanel, .borderless],
                                      backing: .buffered, defer: false)
            panel.isFloatingPanel = true
            panel.level = .statusBar
            panel.backgroundColor = .clear
            panel.hasShadow = true
            panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
            panel.onEscape = { [weak self] in self?.hide() }
            panel.contentView = NSHostingView(rootView: SwitcherView(switcher: self))
            self.panel = panel
        }
        guard let panel else { return }
        let width = min(CGFloat(cards.count) * 170 + 40, (NSScreen.main?.frame.width ?? 1200) - 80)
        let size = NSSize(width: max(260, width), height: 200)
        let screen = NSScreen.main?.frame ?? .zero
        var origin = NSPoint(x: screen.midX - size.width / 2, y: screen.midY - size.height / 2)
        if let point {   // near the Dock icon: just above the bottom edge, centered on the pointer
            origin = NSPoint(x: min(max(screen.minX + 10, point.x - size.width / 2), screen.maxX - size.width - 10), y: screen.minY + 90)
        }
        panel.setFrame(NSRect(origin: origin, size: size), display: true)
        panel.orderFrontRegardless()
        if point == nil { panel.makeKey() }
    }
}

private final class SwitcherPanel: NSPanel {
    var onEscape: (() -> Void)?
    override var canBecomeKey: Bool { true }
    override func cancelOperation(_ sender: Any?) { onEscape?() }
}

struct SwitcherView: View {
    @ObservedObject var switcher: WindowSwitcher

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(LocalizedStringKey(switcher.heading)).font(.headline)
            ScrollView(.horizontal) {
                HStack(spacing: 12) {
                    ForEach(switcher.cards) { card in
                        Button { switcher.choose(card) } label: {
                            VStack(spacing: 4) {
                                ZStack {
                                    RoundedRectangle(cornerRadius: 6).fill(Color.secondary.opacity(0.2))
                                    if let image = card.image {
                                        Image(decorative: image, scale: 1).resizable().aspectRatio(contentMode: .fit)
                                    } else {
                                        Image(systemName: "macwindow").font(.largeTitle).foregroundStyle(.secondary)
                                    }
                                }
                                .frame(width: 150, height: 100)
                                Text(card.entry.title.isEmpty ? card.entry.app : "\(card.entry.app): \(card.entry.title)")
                                    .font(.caption).lineLimit(1).frame(width: 150)
                            }
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
        .padding(14)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 14))
    }
}
