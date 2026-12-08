import Foundation
import AppKit
import CoreText
import PDFKit
import Vision

/// Makes a scanned PDF searchable: each page keeps its picture and gets an invisible text layer.
/// Recognition runs on this Mac (Vision); nothing is uploaded.
public enum PDFOCR {
    /// Pages are re-rendered at 2x as pictures, so vector content in the input becomes raster in the output.
    /// Page rotation is not handled.
    /// - Returns: the number of characters recognized over all pages.
    public static func makeSearchable(_ input: URL, to output: URL) throws -> Int {
        guard !FileManager.default.fileExists(atPath: output.path) else { throw PDFToolsError.outputExists(output) }
        guard let source = PDFDocument(url: input) else { throw PDFToolsError.cannotOpen(input) }
        guard source.pageCount > 0 else { throw PDFToolsError.noPages }
        var firstBox = source.page(at: 0)?.bounds(for: .mediaBox) ?? .zero
        guard let context = CGContext(output as CFURL, mediaBox: &firstBox, nil) else { throw PDFToolsError.cannotWrite(output) }
        var characters = 0
        for index in 0..<source.pageCount {
            guard let page = source.page(at: index) else { continue }
            var box = page.bounds(for: .mediaBox)
            let boxData = Data(bytes: &box, count: MemoryLayout<CGRect>.size)
            context.beginPDFPage([kCGPDFContextMediaBox as String: boxData] as CFDictionary)
            if let image = render(page, box: box) {
                context.draw(image, in: box)
                characters += try drawInvisibleText(for: image, in: box, context: context)
            }
            context.endPDFPage()
        }
        context.closePDF()
        return characters
    }

    private static func render(_ page: PDFPage, box: CGRect) -> CGImage? {
        let scale: CGFloat = 2
        guard let bitmap = CGContext(data: nil, width: Int(box.width * scale), height: Int(box.height * scale),
                                     bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpaceCreateDeviceRGB(),
                                     bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
        bitmap.setFillColor(CGColor(gray: 1, alpha: 1))
        bitmap.fill(CGRect(x: 0, y: 0, width: CGFloat(bitmap.width), height: CGFloat(bitmap.height)))
        bitmap.scaleBy(x: scale, y: scale)
        bitmap.translateBy(x: -box.minX, y: -box.minY)
        page.draw(with: .mediaBox, to: bitmap)
        return bitmap.makeImage()
    }

    private static func drawInvisibleText(for image: CGImage, in box: CGRect, context: CGContext) throws -> Int {
        let request = VNRecognizeTextRequest()
        request.recognitionLevel = .accurate
        request.usesLanguageCorrection = true
        // Same language choice as CaptureKit.TextRecognizer; modules may not import each other.
        let supported = (try? request.supportedRecognitionLanguages()) ?? []
        let preferred = ["vi-VT", "vi-VN", "en-US"].filter { supported.contains($0) }
        request.recognitionLanguages = preferred.isEmpty ? ["en-US"] : preferred
        try VNImageRequestHandler(cgImage: image, options: [:]).perform([request])
        var count = 0
        context.saveGState()
        context.setTextDrawingMode(.invisible)
        for observation in request.results ?? [] {
            guard let text = observation.topCandidates(1).first?.string, !text.isEmpty else { continue }
            let target = CGRect(x: box.minX + observation.boundingBox.minX * box.width,
                                y: box.minY + observation.boundingBox.minY * box.height,
                                width: observation.boundingBox.width * box.width,
                                height: observation.boundingBox.height * box.height)
            let font = CTFontCreateWithName("Helvetica" as CFString, max(target.height, 1), nil)
            let line = CTLineCreateWithAttributedString(NSAttributedString(string: text, attributes: [.font: font]))
            let width = CTLineGetTypographicBounds(line, nil, nil, nil)
            context.textMatrix = CGAffineTransform(scaleX: width > 0 ? target.width / CGFloat(width) : 1, y: 1)
            context.textPosition = CGPoint(x: target.minX, y: target.minY)
            CTLineDraw(line, context)
            count += text.count
        }
        context.restoreGState()
        return count
    }
}
