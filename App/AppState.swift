import Foundation
import Combine
import AppKit
import UniformTypeIdentifiers
import Core
import FileOps
import ImageTools
import PDFTools
import SearchKit
import CaptureKit

enum AppSection: String, CaseIterable, Identifiable {
    case dashboard = "Tổng quan"
    case tray = "Khay tạm"
    case rename = "Đổi tên hàng loạt"
    case transfer = "Copy / Move To"
    case history = "Lịch sử"
    case cleanup = "Dọn dẹp & dung lượng"
    case pdf = "PDF"
    case productivity = "Tiện ích"
    case cull = "Lọc ảnh"
    case quickFind = "Tìm nhanh"
    case media = "Ảnh & PDF"
    case search = "Tìm file & OCR"
    case system = "Hệ thống"
    case permissions = "Quyền truy cập"
    case preview = "Xem trước"
    case capture = "Chụp màn hình"
    case connections = "Kết nối"

    var id: String { rawValue }

    /// Stable lowercase name used by lhfinder:// links (see Core.DeepLink.screens).
    var slug: String {
        switch self {
        case .dashboard: return "dashboard"
        case .tray: return "tray"
        case .rename: return "rename"
        case .transfer: return "transfer"
        case .history: return "history"
        case .cleanup: return "cleanup"
        case .pdf: return "pdf"
        case .productivity: return "productivity"
        case .cull: return "cull"
        case .quickFind: return "quickfind"
        case .media: return "media"
        case .search: return "search"
        case .system: return "system"
        case .permissions: return "permissions"
        case .preview: return "preview"
        case .capture: return "capture"
        case .connections: return "connections"
        }
    }

    var icon: String {
        switch self {
        case .dashboard: return "square.grid.2x2"
        case .tray: return "tray.full"
        case .rename: return "textformat.abc"
        case .transfer: return "square.and.arrow.down.on.square"
        case .history: return "clock.arrow.circlepath"
        case .cleanup: return "externaldrive.badge.checkmark"
        case .pdf: return "doc.richtext"
        case .productivity: return "wand.and.stars"
        case .cull: return "photo.stack"
        case .quickFind: return "magnifyingglass.circle"
        case .media: return "photo.on.rectangle.angled"
        case .search: return "magnifyingglass"
        case .system: return "gauge.with.dots.needle.33percent"
        case .permissions: return "lock.shield"
        case .preview: return "eye"
        case .capture: return "camera.viewfinder"
        case .connections: return "externaldrive.connected.to.line.below"
        }
    }
}

@MainActor
final class AppState: ObservableObject {
    @Published var section: AppSection = .dashboard
    @Published var status: String = "Sẵn sàng. File gốc chỉ thay đổi khi anh bấm Áp dụng đổi tên."

    @Published var tray: [URL] = [] { didSet { TrayStore().save(tray) } }
    @Published var renameFiles: [URL] = []
    @Published var renamePattern: String = "File-{n}"
    @Published var renameStart: Int = 1
    @Published var lastRename: [RenamePair] = []
    private var lastBatchID = ""

    @Published var imageFiles: [URL] = []
    @Published var imageFormat: String = "jpeg"
    @Published var imageMaxDimension: Double = 1920
    @Published var imageQuality: Double = 0.82
    @Published var pdfFiles: [URL] = []

    @Published var searchFolder: URL?
    @Published var searchQuery: String = ""
    @Published var searchResults: [URL] = []
    @Published var ocrText: String = ""

    let productivity = ProductivityModel()
    let indexSearch = IndexSearchModel()
    let preview = PreviewModel()
    let capture = CaptureModel()
    let snapAreas = SnapAreas()
    let menuBarHider = MenuBarHider()
    let switcher = WindowSwitcher()
    @Published var cutBuffer = CutBuffer()
    @Published var cutPasteEnabled = UserDefaults.standard.bool(forKey: "lhfinder.cutPaste")
    let cutPasteMonitor = CutPasteMonitor()
    lazy var dockPreview = DockPreview(switcher: switcher)
    private var previewService: PreviewService?
    @Published var transferDraft: TransferDraft?
    @Published var actionsFiles: [URL]?
    @Published var isTransferring = false
    @Published var lastTransfer: FinishedTransfer?
    @Published var favoriteFolders: [FolderEntry] = []
    @Published var recentFolders: [FolderEntry] = []

    /// Operation history and folder lists live in the App Group; nil if the group is unavailable (e.g. unsigned run).
    private(set) var history: OperationHistory?
    private(set) var folders: FolderList?
    private var mailboxObservation: Mailbox.Observation?

    init() {
        if let dir = try? AppGroup.directory("data") {
            let database = dir.appendingPathComponent("lhfinder.sqlite").path
            history = try? OperationHistory(path: database)
            folders = try? FolderList(path: database)
        }
        tray = TrayStore().load()
        refreshFolders()
        QuickFind.shared.install(model: indexSearch)
        previewService = PreviewService(state: self)
        snapAreas.onError = { [weak self] in self?.status = $0 }
        installShortcuts()
        if cutPasteEnabled { setCutPasteEnabled(true) }
        NSApp.servicesProvider = previewService
        mailboxObservation = Mailbox.observe { [weak self] in
            Task { @MainActor in self?.handleMailbox() }
        }
        handleMailbox()
    }

    func addToTray(_ urls: [URL]) {
        for url in urls where !tray.contains(url) {
            tray.append(url)
        }
        status = "Khay tạm đang giữ \(tray.count) mục."
    }

    func chooseTrayFiles() {
        addToTray(FilePicker.files(message: "Chọn file hoặc thư mục để đưa vào khay tạm"))
    }

    func chooseRenameFiles() {
        renameFiles = FilePicker.files(message: "Chọn các file cần đổi tên")
        status = renameFiles.isEmpty ? "Chưa chọn file." : "Đã chọn \(renameFiles.count) file. Xem trước tên mới trước khi áp dụng."
    }

    func renamePreview() -> [RenamePair] {
        BatchRename.preview(files: renameFiles, pattern: renamePattern, start: renameStart)
    }

    func applyRename() {
        do {
            lastRename = try BatchRename.rename(renamePreview())
            lastBatchID = UUID().uuidString
            for pair in lastRename {
                try? history?.record(kind: .rename, batchID: lastBatchID, src: pair.from.path, dst: pair.to.path) // best effort: rename already done
            }
            renameFiles = lastRename.map { $0.to }
            status = "Đã đổi tên \(lastRename.count) file. Có thể hoàn tác ngay bên dưới."
        } catch {
            status = "Không đổi tên được: \(error.localizedDescription)"
        }
    }

    func undoRename() {
        do {
            let reversed = lastRename.map { RenamePair(from: $0.to, to: $0.from) }
            _ = try BatchRename.rename(reversed)
            try? history?.markBatch(lastBatchID, as: .undone) // best effort: undo already done
            renameFiles = lastRename.map { $0.from }
            status = "Đã hoàn tác \(lastRename.count) file về tên cũ."
            lastRename = []
        } catch {
            status = "Không hoàn tác được: \(error.localizedDescription)"
        }
    }

    func chooseImages() {
        imageFiles = FilePicker.files(types: [.image], message: "Chọn ảnh cần xử lý")
        status = imageFiles.isEmpty ? "Chưa chọn ảnh." : "Đã chọn \(imageFiles.count) ảnh. File gốc sẽ được giữ nguyên."
    }

    func convertImages() {
        guard !imageFiles.isEmpty else { return }
        guard let folder = FilePicker.folder(message: "Chọn thư mục xuất ảnh") else { return }
        do {
            let count = try ImageConverter.convert(
                imageFiles,
                to: folder,
                format: imageFormat,
                maxDimension: Int(imageMaxDimension),
                quality: imageQuality,
                webpTool: HelperLocator.url(for: "cwebp")
            )
            status = "Đã xuất \(count) ảnh vào \(folder.path). File gốc không bị sửa."
            NSWorkspace.shared.open(folder)
        } catch {
            status = "Không xuất được ảnh: \(error.localizedDescription)"
        }
    }

    func choosePDFs() {
        pdfFiles = FilePicker.files(types: [.pdf], message: "Chọn các PDF theo thứ tự cần gộp")
        status = pdfFiles.isEmpty ? "Chưa chọn PDF." : "Đã chọn \(pdfFiles.count) PDF."
    }

    func mergePDFs() {
        guard pdfFiles.count > 1 else {
            status = "Cần chọn ít nhất 2 file PDF để gộp."
            return
        }
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.pdf]
        panel.nameFieldStringValue = "LHFinder-merged.pdf"
        panel.message = "Chọn nơi lưu PDF đã gộp"
        guard panel.runModal() == .OK, let output = panel.url else { return }
        guard !pdfFiles.contains(where: { $0.resolvingSymlinksInPath() == output.resolvingSymlinksInPath() }) else {
            status = "Không thể lưu đè lên một file đang được gộp. Chọn tên khác."
            return
        }
        do {
            // The save panel already asked about replacing; the old file goes to the Trash (recoverable) because the merger never overwrites.
            if FileManager.default.fileExists(atPath: output.path) { try FileManager.default.trashItem(at: output, resultingItemURL: nil) }
            let pages = try PDFMerger.merge(pdfFiles, to: output)
            status = "Đã gộp \(pages) trang thành \(output.lastPathComponent)."
            NSWorkspace.shared.activateFileViewerSelecting([output])
        } catch {
            status = "Không gộp được PDF: \(error.localizedDescription)"
        }
    }

    func chooseSearchFolder() {
        searchFolder = FilePicker.folder(message: "Chọn thư mục cần tìm")
        if let searchFolder {
            status = "Sẽ tìm trong \(searchFolder.path)."
        }
    }

    func runSearch() {
        guard let searchFolder else {
            status = "Anh chọn thư mục cần tìm trước nhé."
            return
        }
        let query = searchQuery.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else {
            status = "Anh nhập từ khóa cần tìm nhé."
            return
        }
        searchResults = FileSearch.search(folder: searchFolder, query: query)
        status = "Tìm thấy \(searchResults.count) kết quả (tối đa quét 5.000 mục, tìm cả nội dung file text nhỏ)."
    }

    func runOCR() {
        guard let url = FilePicker.files(types: [.image], message: "Chọn ảnh cần đọc chữ").first else { return }
        do {
            ocrText = try TextRecognizer.recognize(url)
            status = ocrText.isEmpty ? "Không đọc được chữ trong ảnh này." : "Đã đọc chữ xong, xử lý hoàn toàn trên máy."
        } catch {
            status = "OCR lỗi: \(error.localizedDescription)"
        }
    }

    func createNote() {
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.plainText]
        panel.nameFieldStringValue = "ghi-chu.md"
        panel.message = "Tạo file ghi chú mới"
        guard panel.runModal() == .OK, let url = panel.url else { return }
        do {
            try "# Ghi chú\n\n".write(to: url, atomically: true, encoding: .utf8)
            status = "Đã tạo \(url.lastPathComponent)."
            NSWorkspace.shared.open(url)
        } catch {
            status = "Không tạo được file: \(error.localizedDescription)"
        }
    }
}

enum FilePicker {
    static func files(types: [UTType] = [], message: String) -> [URL] {
        let panel = NSOpenPanel()
        panel.message = message
        panel.canChooseFiles = true
        panel.canChooseDirectories = types.isEmpty
        panel.allowsMultipleSelection = true
        if !types.isEmpty {
            panel.allowedContentTypes = types
        }
        return panel.runModal() == .OK ? panel.urls : []
    }

    static func folder(message: String) -> URL? {
        let panel = NSOpenPanel()
        panel.message = message
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.allowsMultipleSelection = false
        return panel.runModal() == .OK ? panel.url : nil
    }
}

enum Tools {
    static func copy(_ text: String) {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(text, forType: .string)
    }

    static func reveal(_ url: URL) {
        NSWorkspace.shared.activateFileViewerSelecting([url])
    }

    static func screenshotToClipboard() {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/sbin/screencapture")
        process.arguments = ["-i", "-c"]
        try? process.run()
    }
}
