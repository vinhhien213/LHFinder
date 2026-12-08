import Foundation
import QuickLookUI
import UniformTypeIdentifiers

/// Milestone 0 spike: proves a Quick Look extension signs and loads. It shows
/// the Markdown source as plain text; real rendering comes in milestone 2.
final class PreviewProvider: QLPreviewProvider, QLPreviewingController {
    func providePreview(for request: QLFilePreviewRequest) async throws -> QLPreviewReply {
        let data = try Data(contentsOf: request.fileURL)
        let reply = QLPreviewReply(dataOfContentType: .plainText, contentSize: CGSize(width: 800, height: 600)) { _ in
            data
        }
        reply.title = request.fileURL.lastPathComponent
        return reply
    }
}
