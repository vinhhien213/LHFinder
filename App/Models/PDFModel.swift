import AppKit
import PDFKit
import PDFTools
import UniformTypeIdentifiers

/// State and actions of the PDF screen. Every action writes a new file and opens it in Finder.
@MainActor
final class PDFModel: ObservableObject {
    @Published var file: URL?
    @Published private(set) var pageCount = 0
    @Published var pageSpec = ""
    @Published var busy = false
    @Published var message: String?
    @Published var highlightText = ""
    @Published var cropMargin = 20.0

    func choose() {
        guard let url = FilePicker.files(types: [.pdf], message: "Chọn một file PDF").first else { return }
        guard let document = PDFDocument(url: url) else { message = PDFToolsError.cannotOpen(url).localizedDescription; return }
        file = url
        pageCount = document.pageCount
        pageSpec = pageCount > 0 ? "1-\(pageCount)" : ""
        message = "\(url.lastPathComponent): \(pageCount) trang."
    }

    func keepPages() { runSave("trang-da-chon.pdf") { input, output, count in
        try PDFPageEditor.write(pages: try PageRanges.parse(self.pageSpec, pageCount: count), from: input, to: output)
        return "Đã tạo \(output.lastPathComponent) từ các trang đã chọn."
    } }

    func crop() {
        let margin = CGFloat(cropMargin)
        runSave("cat-le.pdf") { input, output, _ in
            try PDFMarkup.crop(input, to: output, left: margin, right: margin, top: margin, bottom: margin)
            return "Đã cắt \(Int(margin)) điểm mỗi cạnh, lưu \(output.lastPathComponent)."
        }
    }

    func highlight() {
        let text = highlightText
        runSave("danh-dau.pdf") { input, output, _ in
            let count = try PDFMarkup.highlight(text, in: input, to: output)
            return count == 0 ? "Không thấy \"\(text)\" trong PDF; không tạo file." : "Đã đánh dấu \(count) chỗ, lưu \(output.lastPathComponent)."
        }
    }

    func split() {
        guard let input = file, let folder = FilePicker.folder(message: "Chọn thư mục lưu các file tách") else { return }
        let spec = pageSpec, count = pageCount
        run { [weak self] in
            let ranges = try PageRanges.parseRanges(spec, pageCount: count)
            let created = try PDFSplitter.split(input, ranges: ranges, into: folder)
            self?.reveal(created)
            return "Đã tách thành \(created.count) file."
        }
    }

    func splitEveryPage() {
        guard let input = file, let folder = FilePicker.folder(message: "Chọn thư mục lưu từng trang") else { return }
        run { [weak self] in
            let created = try PDFSplitter.splitEveryPage(input, into: folder)
            self?.reveal(created)
            return "Đã tách \(created.count) trang."
        }
    }

    func dropBlankPages() {
        guard let input = file else { return }
        run { [weak self] in
            let blank = try BlankPageDetector.blankPages(in: input)
            guard let self else { return "" }
            if blank.isEmpty { return "Không thấy trang trắng." }
            let keep = (1...max(1, await self.pageCount)).filter { !blank.contains($0) }
            await MainActor.run { self.pageSpec = keep.map(String.init).joined(separator: ",") }
            return "Thấy \(blank.count) trang trắng (\(blank.map(String.init).joined(separator: ", "))). Ô trang đã bỏ các trang này; bấm \"Giữ các trang đã chọn\" để lưu."
        }
    }

    func reduce() { runSave("nen-nho.pdf") { input, output, _ in
        let result = try PDFReducer.reduce(input, to: output)
        let fmt = { (n: Int64) in ByteCountFormatter.string(fromByteCount: n, countStyle: .file) }
        return "Đã nén từ \(fmt(result.before)) xuống \(fmt(result.after))."
    } }

    func ocr() { runSave("co-the-tim-kiem.pdf") { input, output, _ in
        let characters = try PDFOCR.makeSearchable(input, to: output)
        return "Đã nhận dạng \(characters) ký tự và tạo PDF tìm kiếm được."
    } }

    func imagesToPDF() {
        let images = FilePicker.files(types: [.image], message: "Chọn ảnh theo thứ tự các trang")
        guard !images.isEmpty, let output = savePanel("anh.pdf") else { return }
        run { [weak self] in
            let pages = try PDFImageBuilder.make(from: images, to: output)
            self?.reveal([output])
            return "Đã tạo PDF \(pages) trang."
        }
    }

    // MARK: helpers

    private func runSave(_ name: String, _ work: @escaping (URL, URL, Int) throws -> String) {
        guard let input = file, let output = savePanel(name) else { return }
        let count = pageCount
        run { [weak self] in
            let text = try work(input, output, count)
            self?.reveal([output])
            return text
        }
    }

    private func run(_ work: @escaping () async throws -> String) {
        guard !busy else { return }
        busy = true
        Task {
            do { message = try await Task.detached(priority: .userInitiated) { try await work() }.value }
            catch { message = error.localizedDescription }
            busy = false
        }
    }

    private func savePanel(_ name: String) -> URL? {
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.pdf]
        panel.nameFieldStringValue = name
        return panel.runModal() == .OK ? panel.url : nil
    }

    nonisolated private func reveal(_ urls: [URL]) {
        Task { @MainActor in NSWorkspace.shared.activateFileViewerSelecting(urls) }
    }
}
