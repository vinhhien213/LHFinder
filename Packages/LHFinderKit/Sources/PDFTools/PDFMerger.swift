import Foundation
import PDFKit

public enum PDFToolsError: Error, LocalizedError, Equatable {
    case noReadablePages

    public var errorDescription: String? {
        switch self {
        case .noReadablePages: return "Không đọc được trang PDF nào."
        }
    }
}

/// Merges PDFs in the given order into a new file. Inputs are never modified.
/// Moved from the MVP's `Tools.mergePDFs`; the failure is now a typed error.
public enum PDFMerger {
    /// - Returns: the number of pages written. Unreadable inputs are skipped.
    /// - Throws: `PDFToolsError.noReadablePages` when nothing could be read or written.
    public static func merge(_ urls: [URL], to output: URL) throws -> Int {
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
