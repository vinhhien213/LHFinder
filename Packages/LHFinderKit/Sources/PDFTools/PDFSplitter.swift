import Foundation
import PDFKit

/// Splits a PDF into several new files. Existing files in the folder are never overwritten.
public enum PDFSplitter {
    /// One output per range, named `<name> pages 1-3.pdf` (`<name> page 2.pdf` for a single page).
    /// All ranges are checked before anything is written.
    /// - Returns: the files created, in range order.
    public static func split(_ input: URL, ranges: [ClosedRange<Int>], into folder: URL) throws -> [URL] {
        guard !ranges.isEmpty else { throw PDFToolsError.noPages }
        guard let source = PDFDocument(url: input) else { throw PDFToolsError.cannotOpen(input) }
        for range in ranges {
            if range.lowerBound < 1 { throw PDFToolsError.pageOutOfRange(range.lowerBound) }
            if range.upperBound > source.pageCount { throw PDFToolsError.pageOutOfRange(range.upperBound) }
        }
        var isDirectory: ObjCBool = false
        guard FileManager.default.fileExists(atPath: folder.path, isDirectory: &isDirectory), isDirectory.boolValue else {
            throw PDFToolsError.cannotWrite(folder)
        }
        let base = input.deletingPathExtension().lastPathComponent
        var created: [URL] = []
        for range in ranges {
            let label = range.count == 1 ? "page \(range.lowerBound)" : "pages \(range.lowerBound)-\(range.upperBound)"
            let output = freeURL(folder.appendingPathComponent("\(base) \(label).pdf"))
            try PDFPageEditor.write(pages: Array(range), from: input, to: output)
            created.append(output)
        }
        return created
    }

    /// One file per page.
    public static func splitEveryPage(_ input: URL, into folder: URL) throws -> [URL] {
        guard let source = PDFDocument(url: input) else { throw PDFToolsError.cannotOpen(input) }
        return try split(input, ranges: (1...max(1, source.pageCount)).map { $0...$0 }, into: folder)
    }

    /// `name.pdf` -> `name 2.pdf`, `name 3.pdf`, ... until the name is free.
    static func freeURL(_ url: URL) -> URL {
        var candidate = url
        var number = 2
        while FileManager.default.fileExists(atPath: candidate.path) {
            let base = url.deletingPathExtension().lastPathComponent
            candidate = url.deletingLastPathComponent().appendingPathComponent("\(base) \(number).\(url.pathExtension)")
            number += 1
        }
        return candidate
    }
}
