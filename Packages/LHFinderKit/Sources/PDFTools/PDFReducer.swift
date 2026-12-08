import Foundation
import PDFKit

public struct ReduceResult: Equatable {
    public let before: Int64
    public let after: Int64
}

/// Shrinks a PDF by recompressing its images, and verifies the result before keeping it.
public enum PDFReducer {
    /// Writes to a temporary file first. The output is kept only if it opens, has the same number
    /// of pages and is smaller; otherwise nothing is left behind and `.notSmaller` or `.cannotOpen` is thrown.
    public static func reduce(_ input: URL, to output: URL) throws -> ReduceResult {
        guard !FileManager.default.fileExists(atPath: output.path) else { throw PDFToolsError.outputExists(output) }
        guard let source = PDFDocument(url: input) else { throw PDFToolsError.cannotOpen(input) }
        let temporary = output.deletingLastPathComponent().appendingPathComponent(".lhfinder-\(UUID().uuidString).pdf")
        defer { try? FileManager.default.removeItem(at: temporary) } // our own scratch file, never user data
        let options: [PDFDocumentWriteOption: Any] = [
            .saveImagesAsJPEGOption: true,
            .optimizeImagesForScreenOption: true
        ]
        guard source.write(to: temporary, withOptions: options) else { throw PDFToolsError.cannotWrite(output) }
        let before = try size(of: input), after = try size(of: temporary)
        guard let check = PDFDocument(url: temporary), check.pageCount == source.pageCount else {
            throw PDFToolsError.cannotOpen(temporary)
        }
        guard after < before else { throw PDFToolsError.notSmaller(before: before, after: after) }
        do { try FileManager.default.moveItem(at: temporary, to: output) } catch { throw PDFToolsError.cannotWrite(output) }
        return ReduceResult(before: before, after: after)
    }

    private static func size(of url: URL) throws -> Int64 {
        let attributes = try FileManager.default.attributesOfItem(atPath: url.path)
        return (attributes[.size] as? NSNumber)?.int64Value ?? 0
    }
}
