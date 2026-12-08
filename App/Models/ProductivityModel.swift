import AppKit
import Core
import ProductivityKit

/// Keep Awake, Quick Controls and Snippets. Owned by AppState so the window and the menu bar share it.
@MainActor
final class ProductivityModel: ObservableObject {
    @Published private(set) var awakeUntil: Date?
    @Published private(set) var awakeForever = false
    @Published private(set) var darkMode = false
    @Published private(set) var dockAutoHide = false
    @Published private(set) var desktopIconsHidden = false
    @Published private(set) var snippets: [Snippet] = []
    @Published var snippetQuery = "" { didSet { reloadSnippets() } }
    @Published var message: String?

    private let awake = KeepAwake()
    private let controls = QuickControls()
    private var store: SnippetStore?

    var isAwake: Bool { awakeForever || awakeUntil != nil }

    init() {
        if let dir = try? AppGroup.directory("data") {
            do { store = try SnippetStore(fileURL: dir.appendingPathComponent("snippets.json")) }
            catch { message = error.localizedDescription }
        }
        reloadSnippets()
        refreshControls()
    }

    // MARK: Keep Awake

    func keepAwake(minutes: Int?) {
        do {
            try awake.start(duration: minutes.map { TimeInterval($0 * 60) }) { [weak self] in
                Task { @MainActor in self?.awakeUntil = nil; self?.message = "Hết giờ giữ máy thức." }
            }
            awakeForever = minutes == nil
            awakeUntil = awake.endsAt
            message = minutes.map { "Giữ máy thức trong \($0) phút." } ?? "Giữ máy thức cho đến khi anh tắt."
        } catch { message = error.localizedDescription }
    }

    func stopKeepAwake() {
        awake.stop()
        awakeForever = false
        awakeUntil = nil
        message = "Đã tắt chế độ giữ máy thức."
    }

    // MARK: Quick Controls

    func refreshControls() {
        darkMode = controls.isDarkMode()
        dockAutoHide = controls.isDockAutoHide()
        desktopIconsHidden = controls.areDesktopIconsHidden()
    }

    func setDarkMode(_ on: Bool) { apply("Dark Mode") { try controls.setDarkMode(on) } }
    func setDockAutoHide(_ on: Bool) { apply("tự ẩn Dock") { try controls.setDockAutoHide(on) } }
    func setDesktopIconsHidden(_ on: Bool) { apply("ẩn icon desktop") { try controls.setDesktopIconsHidden(on) } }

    func toggleMute() {
        apply("tắt tiếng") { try controls.setMuted(!(try controls.isMuted())) }
    }

    private func apply(_ what: String, _ change: () throws -> Void) {
        do { try change() } catch { message = "Không đổi được \(what): \(error.localizedDescription)" }
        refreshControls()
    }

    // MARK: Snippets

    func reloadSnippets() { snippets = store?.matching(snippetQuery) ?? [] }

    func addSnippet(title: String, text: String, folder: String) {
        perform { try store?.add(title: title, text: text, folder: folder) }
    }

    func deleteSnippet(_ snippet: Snippet) { perform { try store?.delete(snippet.id) } }

    func importSnippets() {
        guard let url = FilePicker.files(message: "Chọn file .json hoặc .txt/.md để nhập snippet").first else { return }
        perform {
            let count = try store?.importFile(url) ?? 0
            message = "Đã nhập \(count) snippet."
        }
    }

    /// Puts the snippet on the clipboard; pasting is left to the user (⌘V).
    func copy(_ snippet: Snippet) {
        Tools.copy(snippet.text)
        message = "Đã chép \"\(snippet.title)\". Dán bằng ⌘V."
    }

    private func perform(_ change: () throws -> Void) {
        do { try change() } catch { message = error.localizedDescription }
        reloadSnippets()
    }
}
