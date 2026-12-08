import Foundation
import QuickLookUI
import UniformTypeIdentifiers
import Core

/// Quick Look for Markdown (rendered) and ZIP (list of entries). Both are read-only: the file is
/// parsed in this extension, nothing is extracted or executed, and all text is HTML-escaped.
final class PreviewProvider: QLPreviewProvider, QLPreviewingController {
    private static let maxMarkdownBytes = 2 * 1024 * 1024

    func providePreview(for request: QLFilePreviewRequest) async throws -> QLPreviewReply {
        let url = request.fileURL
        let html: String
        if url.pathExtension.lowercased() == "zip" {
            html = ZipListing.page(for: url)
        } else {
            let handle = try FileHandle(forReadingFrom: url)
            defer { try? handle.close() }
            let data = try handle.read(upToCount: Self.maxMarkdownBytes) ?? Data()
            html = MarkdownHTML.page(String(decoding: data, as: UTF8.self))
        }
        let reply = QLPreviewReply(dataOfContentType: .html, contentSize: CGSize(width: 800, height: 600)) { _ in
            Data(html.utf8)
        }
        reply.title = url.lastPathComponent
        return reply
    }
}
