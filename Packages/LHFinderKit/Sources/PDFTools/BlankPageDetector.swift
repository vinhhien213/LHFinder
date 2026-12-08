import Foundation
import AppKit
import PDFKit

/// Finds pages that carry no text and almost no ink. It only detects; removing goes through `PDFPageEditor`.
public enum BlankPageDetector {
    /// Share of dark pixels (of a 100x140 render) above which a page counts as having content.
    static let inkThreshold = 0.002

    /// - Returns: 1-based page numbers that look blank.
    public static func blankPages(in input: URL) throws -> [Int] {
        guard let document = PDFDocument(url: input) else { throw PDFToolsError.cannotOpen(input) }
        return (0..<document.pageCount).compactMap { index in
            guard let page = document.page(at: index) else { return nil }
            let hasText = !(page.string ?? "").trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            return !hasText && inkShare(of: page) < inkThreshold ? index + 1 : nil
        }
    }

    private static func inkShare(of page: PDFPage) -> Double {
        let size = NSSize(width: 100, height: 140)
        guard let tiff = page.thumbnail(of: size, for: .mediaBox).tiffRepresentation,
              let bitmap = NSBitmapImageRep(data: tiff) else { return 1 }   // cannot judge: treat as content
        var dark = 0
        let total = bitmap.pixelsWide * bitmap.pixelsHigh
        for y in 0..<bitmap.pixelsHigh {
            for x in 0..<bitmap.pixelsWide {
                guard let color = bitmap.colorAt(x: x, y: y)?.usingColorSpace(.deviceRGB) else { continue }
                if color.redComponent + color.greenComponent + color.blueComponent < 2.4 { dark += 1 }   // darker than ~80% grey
            }
        }
        return total == 0 ? 1 : Double(dark) / Double(total)
    }
}
