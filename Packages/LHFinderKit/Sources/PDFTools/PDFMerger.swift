import Foundation
import PDFKit

public enum PDFToolsError: Error, LocalizedError, Equatable {
    case noReadablePages
    case noPages
    case cannotOpen(URL)
    case cannotWrite(URL)
    case pageOutOfRange(Int)
    case outputExists(URL)
    case notSmaller(before: Int64, after: Int64)
    case invalidPageSpec(String)

    public var errorDescription: String? {
        switch self {
        case .noReadablePages: return "Không đọc được trang PDF nào."
        case .noPages: return "Chưa chọn trang nào."
        case .cannotOpen(let url): return "Không mở được \(url.lastPathComponent). File có thể bị hỏng hoặc có mật khẩu."
        case .cannotWrite(let url): return "Không ghi được \(url.lastPathComponent). Kiểm tra quyền ghi của thư mục."
        case .pageOutOfRange(let page): return "Trang \(page) không tồn tại trong file này."
        case .notSmaller: return "File này không nén thêm được, nên em giữ nguyên bản gốc và không tạo file mới."
        case .invalidPageSpec(let text): return "Không hiểu cách ghi trang \"\(text)\". Ví dụ đúng: 1-3, 5, 8-10."
        case .outputExists(let url): return "\(url.lastPathComponent) đã có sẵn. Hãy chọn tên khác, file cũ không bị ghi đè."
        }
    }
}

/// Merges PDFs in the given order into a new file. Inputs are never modified.
/// Moved from the MVP's `Tools.mergePDFs`; the failure is now a typed error.
public enum PDFMerger {
    /// - Returns: the number of pages written. Unreadable inputs are skipped.
    /// - Throws: `PDFToolsError.outputExists` when the output is already there (this also protects an input), or `PDFToolsError.noReadablePages` when nothing could be read or written.
    public static func merge(_ urls: [URL], to output: URL) throws -> Int {
        guard !FileManager.default.fileExists(atPath: output.path) else { throw PDFToolsError.outputExists(output) }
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
            throw PDFToolsError.noReadablePages
        }
        return pageCount
    }
}
