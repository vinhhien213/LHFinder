import Foundation
import AppKit
import Vision

public enum CaptureKitError: Error, LocalizedError, Equatable {
    case cannotOpenImage

    public var errorDescription: String? {
        switch self {
        case .cannotOpenImage: return "Không mở được ảnh."
        }
    }
}

/// On-device text recognition (Vision). Nothing leaves the machine.
/// Moved from the MVP's `Tools.ocr`; the open failure is now a typed error.
public enum TextRecognizer {
    /// - Returns: recognized lines joined by newlines; empty if no text was found.
    /// - Throws: `CaptureKitError.cannotOpenImage`, or the Vision error.
    public static func recognize(_ url: URL) throws -> String {
        guard let image = NSImage(contentsOf: url),
              let cgImage = image.cgImage(forProposedRect: nil, context: nil, hints: nil)
        else { throw CaptureKitError.cannotOpenImage }
        let request = VNRecognizeTextRequest()
        request.recognitionLevel = .accurate
        // Vision's Vietnamese identifier differs across macOS versions
        // (vi-VT vs vi-VN); keep only identifiers this machine supports,
        // so an unsupported code cannot fail the whole OCR request.
        let supported = (try? request.supportedRecognitionLanguages()) ?? []
        let preferred = ["vi-VT", "vi-VN", "en-US"].filter { supported.contains($0) }
        request.recognitionLanguages = preferred.isEmpty ? ["en-US"] : preferred
        request.usesLanguageCorrection = true
        try VNImageRequestHandler(cgImage: cgImage, options: [:]).perform([request])
        let lines = (request.results ?? []).compactMap { $0.topCandidates(1).first?.string }
        return lines.joined(separator: "\n")
    }
}
