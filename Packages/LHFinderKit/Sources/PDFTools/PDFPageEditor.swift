import Foundation
import PDFKit

/// Builds a new PDF from chosen pages of another one: reorder, delete and extract are all this.
public enum PDFPageEditor {
    /// - Parameter pages: 1-based page numbers in output order; duplicates are allowed.
    /// - Throws: `.noPages`, `.pageOutOfRange`, `.cannotOpen`, `.outputExists` (before any write), `.cannotWrite`.
    public static func write(pages: [Int], from input: URL, to output: URL) throws {
        guard !pages.isEmpty else { throw PDFToolsError.noPages }
        guard let source = PDFDocument(url: input) else { throw PDFToolsError.cannotOpen(input) }
        if let bad = pages.first(where: { $0 < 1 || $0 > source.pageCount }) { throw PDFToolsError.pageOutOfRange(bad) }
        guard !FileManager.default.fileExists(atPath: output.path) else { throw PDFToolsError.outputExists(output) }
        let result = PDFDocument()
        for (index, number) in pages.enumerated() {
            guard let page = source.page(at: number - 1)?.copy() as? PDFPage else { throw PDFToolsError.pageOutOfRange(number) }
            result.insert(page, at: index)
        }
        guard result.write(to: output) else { throw PDFToolsError.cannotWrite(output) }
    }
}
