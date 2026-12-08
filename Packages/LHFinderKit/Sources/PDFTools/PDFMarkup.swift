import Foundation
import PDFKit

/// Crop and highlight. Both write a new file; the input is never touched.
public enum PDFMarkup {
    /// Crops every selected page by the given margins (in points) from each edge.
    /// - Parameter pages: 1-based page numbers; nil means all pages.
    /// - Throws: `.pageOutOfRange` for a bad page or when the margins leave less than 10 points, `.cannotOpen`, `.outputExists`, `.cannotWrite`.
    public static func crop(_ input: URL, to output: URL, pages: [Int]? = nil,
                            left: CGFloat = 0, right: CGFloat = 0, top: CGFloat = 0, bottom: CGFloat = 0) throws {
        let document = try open(input, output)
        for number in try resolve(pages, document) {
            let page = document.page(at: number - 1)!
            let box = page.bounds(for: .mediaBox)
            // Raw numbers: CGRect.width is always positive, so it would hide margins that overlap.
            let width = box.width - left - right, height = box.height - top - bottom
            guard left >= 0, right >= 0, top >= 0, bottom >= 0, width >= 10, height >= 10 else {
                throw PDFToolsError.pageOutOfRange(number)
            }
            let cropped = CGRect(x: box.minX + left, y: box.minY + bottom, width: width, height: height)
            page.setBounds(cropped, for: .cropBox)
        }
        guard document.write(to: output) else { throw PDFToolsError.cannotWrite(output) }
    }

    /// Highlights every occurrence of `text` (case and diacritic insensitive).
    /// - Returns: how many occurrences were highlighted (0 writes nothing and returns 0).
    @discardableResult
    public static func highlight(_ text: String, in input: URL, to output: URL) throws -> Int {
        let document = try open(input, output)
        guard !text.trimmingCharacters(in: .whitespaces).isEmpty else { return 0 }
        let matches = document.findString(text, withOptions: [.caseInsensitive, .diacriticInsensitive])
        var count = 0
        for selection in matches {
            for page in selection.pages {
                let annotation = PDFAnnotation(bounds: selection.bounds(for: page), forType: .highlight, withProperties: nil)
                annotation.color = NSColor.yellow.withAlphaComponent(0.5)
                page.addAnnotation(annotation)
                count += 1
            }
        }
        guard count > 0 else { return 0 }
        guard document.write(to: output) else { throw PDFToolsError.cannotWrite(output) }
        return count
    }

    private static func open(_ input: URL, _ output: URL) throws -> PDFDocument {
        guard let document = PDFDocument(url: input) else { throw PDFToolsError.cannotOpen(input) }
        guard !FileManager.default.fileExists(atPath: output.path) else { throw PDFToolsError.outputExists(output) }
        return document
    }

    private static func resolve(_ pages: [Int]?, _ document: PDFDocument) throws -> [Int] {
        let numbers = pages ?? Array(1...max(1, document.pageCount))
        guard document.pageCount > 0 else { throw PDFToolsError.noPages }
        if let bad = numbers.first(where: { $0 < 1 || $0 > document.pageCount }) { throw PDFToolsError.pageOutOfRange(bad) }
        return numbers
    }
}
