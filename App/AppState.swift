import Foundation
import Combine
import AppKit
import UniformTypeIdentifiers
import PDFKit
import Vision
import Core
import FileOps

enum AppSection: String, CaseIterable, Identifiable {
    case dashboard = "Tổng quan"
    case tray = "Khay tạm"
    case rename = "Đổi tên hàng loạt"
    case media = "Ảnh & PDF"
    case search = "Tìm file & OCR"
    case system = "Hệ thống"

    var id: String { rawValue }

    var icon: String {
        switch self {
        case .dashboard: return "square.grid.2x2"
        case .tray: return "tray.full"
        case .rename: return "textformat.abc"
        case .media: return "photo.on.rectangle.angled"
        case .search: return "magnifyingglass"
        case .system: return "gauge.with.dots.needle.33percent"
        }
    }
}

@MainActor
final class AppState: ObservableObject {
    @Published var section: AppSection = .dashboard
    @Published var status: String = "Sẵn sàng. File gốc chỉ thay đổi khi anh bấm Áp dụng đổi tên."

    @Published var tray: [URL] = []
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

    /// Operation history lives in the App Group; nil if the group is unavailable (e.g. unsigned run).
    private(set) var history: OperationHistory?
    private var mailboxObservation: Mailbox.Observation?

    init() {
        if let dir = try? AppGroup.directory("data") {
            history = try? OperationHistory(path: dir.appendingPathComponent("lhfinder.sqlite").path)
        }
        mailboxObservation = Mailbox.observe { [weak self] in
            Task { @MainActor in self?.handleMailbox() }
        }
        handleMailbox()
    }

    /// Requests left by the Finder extension. Milestone 0: only reports them.
    func handleMailbox() {
        guard let requests = try? Mailbox.drain(), !requests.isEmpty else { return }
        for request in requests {
            status = "Nhận từ Finder: \(request.action), \(request.paths.count) mục."
        }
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
                try? history?.record(kind: .rename, batchID: lastBatchID, src: pair.from.path, dst: pair.to.path)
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
            try? history?.markBatch(lastBatchID, as: .undone)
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
            let count = try Tools.convertImages(
                imageFiles,
                to: folder,
                format: imageFormat,
                maxDimension: Int(imageMaxDimension),
                quality: imageQuality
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
        do {
            let pages = try Tools.mergePDFs(pdfFiles, to: output)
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
        searchResults = Tools.search(folder: searchFolder, query: query)
        status = "Tìm thấy \(searchResults.count) kết quả (tối đa quét 5.000 mục, tìm cả nội dung file text nhỏ)."
    }

    func runOCR() {
        guard let url = FilePicker.files(types: [.image], message: "Chọn ảnh cần đọc chữ").first else { return }
        do {
            ocrText = try Tools.ocr(url)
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

    static func convertImages(_ urls: [URL], to folder: URL, format: String,
                              maxDimension: Int, quality: Double) throws -> Int {
        var count = 0
        for url in urls {
            guard let image = NSImage(contentsOf: url) else { continue }
            let original = image.size
            let longest = max(original.width, original.height)
            let scale = longest > CGFloat(maxDimension) ? CGFloat(maxDimension) / longest : 1
            let size = NSSize(width: max(1, original.width * scale),
                              height: max(1, original.height * scale))
            let resized = NSImage(size: size, flipped: false) { rect in
                image.draw(in: rect)
                return true
            }
            guard let tiff = resized.tiffRepresentation,
                  let bitmap = NSBitmapImageRep(data: tiff) else { continue }
            let isJPEG = format == "jpeg"
            let data = bitmap.representation(
                using: isJPEG ? .jpeg : .png,
                properties: [.compressionFactor: NSNumber(value: quality)]
            )
            guard let data else { continue }
            let ext = isJPEG ? "jpg" : "png"
            var output = folder.appendingPathComponent(
                url.deletingPathExtension().lastPathComponent + "-finderlab.\(ext)")
            var suffix = 2
            while FileManager.default.fileExists(atPath: output.path) {
                output = folder.appendingPathComponent(
                    url.deletingPathExtension().lastPathComponent + "-finderlab-\(suffix).\(ext)")
                suffix += 1
            }
            try data.write(to: output)
            count += 1
        }
        return count
    }

    static func mergePDFs(_ urls: [URL], to output: URL) throws -> Int {
        let merged = PDFDocument()
        var pageCount = 0
        for url in urls {
            guard let document = PDFDocument(url: url) else { continue }
            for index in 0..<document.pageCount {
                if let page = document.page(at: index)?.copy() as? PDFPage {
                    merged.insert(page, at: pageCount)
                    pageCount += 1
                }
            }
        }
        guard pageCount > 0, merged.write(to: output) else {
            throw NSError(domain: "LHFinder", code: 3,
                          userInfo: [NSLocalizedDescriptionKey: "Không đọc được trang PDF nào."])
        }
        return pageCount
    }

    static func search(folder: URL, query: String) -> [URL] {
        let textExtensions: Set<String> = ["txt", "md", "swift", "json", "csv", "log", "html", "css", "js", "php"]
        var results: [URL] = []
        var scanned = 0
        let enumerator = FileManager.default.enumerator(
            at: folder,
            includingPropertiesForKeys: [.isRegularFileKey, .fileSizeKey],
            options: [.skipsHiddenFiles, .skipsPackageDescendants]
        )
        while let item = enumerator?.nextObject() as? URL {
            scanned += 1
            if scanned > 5000 || results.count >= 200 { break }
            if item.lastPathComponent.localizedCaseInsensitiveContains(query) {
                results.append(item)
                continue
            }
            let ext = item.pathExtension.lowercased()
            guard textExtensions.contains(ext),
                  let values = try? item.resourceValues(forKeys: [.fileSizeKey]),
                  (values.fileSize ?? 0) < 1_000_000,
                  let text = try? String(contentsOf: item, encoding: .utf8),
                  text.localizedCaseInsensitiveContains(query)
            else { continue }
            results.append(item)
        }
        return results
    }

    static func ocr(_ url: URL) throws -> String {
        guard let image = NSImage(contentsOf: url),
              let cgImage = image.cgImage(forProposedRect: nil, context: nil, hints: nil)
        else {
            throw NSError(domain: "LHFinder", code: 4,
                          userInfo: [NSLocalizedDescriptionKey: "Không mở được ảnh."])
        }
        let request = VNRecognizeTextRequest()
        request.recognitionLevel = .accurate
        // Vision's Vietnamese identifier differs across macOS versions
        // (vi-VT vs vi-VN); keep only identifiers this machine supports,
        // so an unsupported code cannot fail the whole OCR request.
        let supported = (try? request.supportedRecognitionLanguages()) ?? []
        let preferred = ["vi-VT", "vi-VN", "en-US"].filter { supported.contains($0) }
        request.recognitionLanguages = preferred.isEmpty ? ["en-US"] : preferred
        request.usesLanguageCorrection = true
        try VNImageRequestHandler(cgImage: cgImage, options: [:]).perform([request])
        let lines = (request.results ?? []).compactMap { $0.topCandidates(1).first?.string }
        return lines.joined(separator: "\n")
    }
}
