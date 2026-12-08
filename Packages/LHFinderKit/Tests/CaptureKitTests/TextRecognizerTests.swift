import XCTest
import AppKit
@testable import CaptureKit

final class TextRecognizerTests: XCTestCase {
    private var dir: URL!

    override func setUpWithError() throws {
        dir = FileManager.default.temporaryDirectory.appendingPathComponent("lh-ocr-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: dir)
    }

    private func pngWithText(_ text: String) throws -> URL {
        let size = NSSize(width: 600, height: 160)
        let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: 600, pixelsHigh: 160,
                                   bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                                   colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
        NSColor.white.setFill()
        NSRect(origin: .zero, size: size).fill()
        (text as NSString).draw(at: NSPoint(x: 20, y: 50), withAttributes: [
            .font: NSFont.systemFont(ofSize: 64), .foregroundColor: NSColor.black])
        NSGraphicsContext.restoreGraphicsState()
        let url = dir.appendingPathComponent("text.png")
        try rep.representation(using: .png, properties: [:])!.write(to: url)
        return url
    }

    func testMissingFileThrowsTypedError() {
        let url = dir.appendingPathComponent("nope.png")
        XCTAssertThrowsError(try TextRecognizer.recognize(url)) {
            XCTAssertEqual($0 as? CaptureKitError, .cannotOpenImage)
        }
    }

    func testNonImageFileThrowsTypedError() throws {
        let url = dir.appendingPathComponent("a.png")
        try "not an image".write(to: url, atomically: true, encoding: .utf8)
        XCTAssertThrowsError(try TextRecognizer.recognize(url)) {
            XCTAssertEqual($0 as? CaptureKitError, .cannotOpenImage)
        }
    }

    func testReadsPlainEnglishText() throws {
        let text = try TextRecognizer.recognize(try pngWithText("HELLO WORLD"))
        XCTAssertTrue(text.uppercased().contains("HELLO"), "got: \(text)")
    }
}
