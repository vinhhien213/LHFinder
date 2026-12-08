import Foundation
import AppKit
import PDFKit

/// Creates a PDF with one page per image.
public enum PDFImageBuilder {
    /// Page size is the image's size in points. Unreadable images are skipped.
    /// - Returns: the number of pages written.
    /// - Throws: `.noReadablePages` when no image could be read, `.outputExists`, `.cannotWrite`.
    public static func make(from images: [URL], to output: URL) throws -> Int {
        guard !FileManager.default.fileExists(atPath: output.path) else { throw PDFToolsError.outputExists(output) }
        let document = PDFDocument()
        for url in images {
            guard let image = NSImage(contentsOf: url), let page = PDFPage(image: image) else { continue }
            document.insert(page, at: document.pageCount)
        }
        guard document.pageCount > 0 else { throw PDFToolsError.noReadablePages }
        guard document.write(to: output) else { throw PDFToolsError.cannotWrite(output) }
        return document.pageCount
    }
}
