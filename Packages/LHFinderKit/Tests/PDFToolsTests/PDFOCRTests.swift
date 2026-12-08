import XCTest
import AppKit
import PDFKit
@testable import PDFTools

final class PDFOCRTests: XCTestCase {
    private var dir: URL!
    private let fm = FileManager.default

    override func setUpWithError() throws {
        dir = fm.temporaryDirectory.appendingPathComponent("lh-pdfocr-\(UUID().uuidString)")
        try fm.createDirectory(at: dir, withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws { try? fm.removeItem(at: dir) }

    /// A "scan": a PDF whose only content is a picture of text, so it has no text layer.
    private func scannedPDF(_ text: String) throws -> URL {
        let rep = try XCTUnwrap(NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: 900, pixelsHigh: 300,
                                                 bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                                                 colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0))
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
        NSColor.white.setFill()
        NSRect(x: 0, y: 0, width: 900, height: 300).fill()
        (text as NSString).draw(at: NSPoint(x: 30, y: 100), withAttributes: [.font: NSFont.systemFont(ofSize: 90), .foregroundColor: NSColor.black])
        NSGraphicsContext.restoreGraphicsState()
        let png = dir.appendingPathComponent("scan.png")
        try XCTUnwrap(rep.representation(using: .png, properties: [:])).write(to: png)
        let pdf = dir.appendingPathComponent("scan.pdf")
        _ = try PDFImageBuilder.make(from: [png], to: pdf)
        return pdf
    }

    func testAScannedPageBecomesSearchable() throws {
        let input = try scannedPDF("HELLO WORLD")
        XCTAssertTrue(PDFTestSupport.pageTexts(input).allSatisfy { $0.isEmpty }, "the scan starts without a text layer")
        let output = dir.appendingPathComponent("searchable.pdf")
        let count = try PDFOCR.makeSearchable(input, to: output)
        XCTAssertGreaterThan(count, 5)
        XCTAssertTrue(PDFTestSupport.pageTexts(output).joined().uppercased().contains("HELLO"))
        XCTAssertEqual(PDFDocument(url: output)?.pageCount, 1)
    }

    func testTheInputIsNeverModified() throws {
        let input = try scannedPDF("HELLO")
        let before = try Data(contentsOf: input)
        _ = try PDFOCR.makeSearchable(input, to: dir.appendingPathComponent("o.pdf"))
        XCTAssertEqual(try Data(contentsOf: input), before)
    }

    func testAnExistingOutputIsNeverOverwritten() throws {
        let input = try scannedPDF("HELLO")
        let output = dir.appendingPathComponent("o.pdf")
        try "keep".write(to: output, atomically: true, encoding: .utf8)
        XCTAssertThrowsError(try PDFOCR.makeSearchable(input, to: output)) {
            XCTAssertEqual($0 as? PDFToolsError, .outputExists(output))
        }
        XCTAssertEqual(try String(contentsOf: output, encoding: .utf8), "keep")
    }

    func testUnreadableInputThrows() throws {
        let bad = dir.appendingPathComponent("bad.pdf")
        try "no".write(to: bad, atomically: true, encoding: .utf8)
        XCTAssertThrowsError(try PDFOCR.makeSearchable(bad, to: dir.appendingPathComponent("o.pdf"))) {
            XCTAssertEqual($0 as? PDFToolsError, .cannotOpen(bad))
        }
    }
}
