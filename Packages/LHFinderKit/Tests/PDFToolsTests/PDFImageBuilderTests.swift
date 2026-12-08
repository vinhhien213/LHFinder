import XCTest
import AppKit
import PDFKit
@testable import PDFTools

final class PDFImageBuilderTests: XCTestCase {
    private var dir: URL!
    private let fm = FileManager.default

    override func setUpWithError() throws {
        dir = fm.temporaryDirectory.appendingPathComponent("lh-img2pdf-\(UUID().uuidString)")
        try fm.createDirectory(at: dir, withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws { try? fm.removeItem(at: dir) }

    private func png(_ name: String, width: Int, height: Int) throws -> URL {
        let rep = try XCTUnwrap(NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: width, pixelsHigh: height,
                                                 bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                                                 colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0))
        let url = dir.appendingPathComponent(name)
        try XCTUnwrap(rep.representation(using: .png, properties: [:])).write(to: url)
        return url
    }

    func testEachImageBecomesOnePageInOrder() throws {
        let a = try png("a.png", width: 100, height: 50), b = try png("b.png", width: 40, height: 80)
        let out = dir.appendingPathComponent("out.pdf")
        XCTAssertEqual(try PDFImageBuilder.make(from: [a, b], to: out), 2)
        let document = try XCTUnwrap(PDFDocument(url: out))
        XCTAssertEqual(document.pageCount, 2)
        let first = try XCTUnwrap(document.page(at: 0)?.bounds(for: .mediaBox))
        XCTAssertGreaterThan(first.width, first.height, "landscape image gives a landscape page")
    }

    func testUnreadableImagesAreSkipped() throws {
        let good = try png("a.png", width: 10, height: 10)
        let bad = dir.appendingPathComponent("bad.png")
        try "nope".write(to: bad, atomically: true, encoding: .utf8)
        XCTAssertEqual(try PDFImageBuilder.make(from: [bad, good], to: dir.appendingPathComponent("o.pdf")), 1)
    }

    func testNothingReadableThrowsAndWritesNoFile() throws {
        let bad = dir.appendingPathComponent("bad.png")
        try "nope".write(to: bad, atomically: true, encoding: .utf8)
        let out = dir.appendingPathComponent("o.pdf")
        XCTAssertThrowsError(try PDFImageBuilder.make(from: [bad], to: out)) {
            XCTAssertEqual($0 as? PDFToolsError, .noReadablePages)
        }
        XCTAssertFalse(fm.fileExists(atPath: out.path))
    }

    func testAnExistingOutputIsNeverOverwritten() throws {
        let a = try png("a.png", width: 10, height: 10)
        let out = dir.appendingPathComponent("o.pdf")
        try "keep".write(to: out, atomically: true, encoding: .utf8)
        XCTAssertThrowsError(try PDFImageBuilder.make(from: [a], to: out)) {
            XCTAssertEqual($0 as? PDFToolsError, .outputExists(out))
        }
        XCTAssertEqual(try String(contentsOf: out, encoding: .utf8), "keep")
    }
}
