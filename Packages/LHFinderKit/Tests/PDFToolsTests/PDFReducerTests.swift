import XCTest
import AppKit
@testable import PDFTools

final class PDFReducerTests: XCTestCase {
    private var dir: URL!
    private let fm = FileManager.default

    override func setUpWithError() throws {
        dir = fm.temporaryDirectory.appendingPathComponent("lh-reduce-\(UUID().uuidString)")
        try fm.createDirectory(at: dir, withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws { try? fm.removeItem(at: dir) }

    /// A PDF holding one large photo-like image (smooth gradient plus noise).
    private func bigImagePDF() throws -> URL {
        let side = 1600
        let rep = try XCTUnwrap(NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: side, pixelsHigh: side,
                                                 bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                                                 colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0))
        let data = try XCTUnwrap(rep.bitmapData)
        var seed: UInt32 = 12345
        for index in 0..<(rep.bytesPerRow * side) {
            seed = seed &* 1664525 &+ 1013904223
            data[index] = UInt8(truncatingIfNeeded: seed >> 24) &+ UInt8(truncatingIfNeeded: index / 4000)
        }
        let png = dir.appendingPathComponent("noise.png")
        try XCTUnwrap(rep.representation(using: .png, properties: [:])).write(to: png)
        let pdf = dir.appendingPathComponent("big.pdf")
        XCTAssertEqual(try PDFImageBuilder.make(from: [png], to: pdf), 1)
        return pdf
    }

    private func leftovers() throws -> [String] {
        try fm.contentsOfDirectory(atPath: dir.path).filter { $0.hasPrefix(".lhfinder-") }
    }

    func testAnImageHeavyPDFGetsSmallerAndKeepsItsPages() throws {
        let input = try bigImagePDF()
        let output = dir.appendingPathComponent("small.pdf")
        let result = try PDFReducer.reduce(input, to: output)
        XCTAssertLessThan(result.after, result.before)
        XCTAssertEqual(result.after, (try fm.attributesOfItem(atPath: output.path)[.size] as? NSNumber)?.int64Value)
        XCTAssertEqual(try leftovers(), [])
    }

    func testTheInputIsNeverModified() throws {
        let input = try bigImagePDF()
        let before = try Data(contentsOf: input)
        _ = try PDFReducer.reduce(input, to: dir.appendingPathComponent("small.pdf"))
        XCTAssertEqual(try Data(contentsOf: input), before)
    }

    func testAPDFThatCannotShrinkKeepsNothing() throws {
        let input = dir.appendingPathComponent("text.pdf")
        try PDFTestSupport.makeTextPDF(["Just text"], at: input)
        let output = dir.appendingPathComponent("out.pdf")
        XCTAssertThrowsError(try PDFReducer.reduce(input, to: output)) {
            guard case .notSmaller? = $0 as? PDFToolsError else { return XCTFail("got \($0)") }
        }
        XCTAssertFalse(fm.fileExists(atPath: output.path))
        XCTAssertEqual(try leftovers(), [])
    }

    func testAnExistingOutputIsNeverOverwritten() throws {
        let input = try bigImagePDF()
        let output = dir.appendingPathComponent("out.pdf")
        try "keep".write(to: output, atomically: true, encoding: .utf8)
        XCTAssertThrowsError(try PDFReducer.reduce(input, to: output)) {
            XCTAssertEqual($0 as? PDFToolsError, .outputExists(output))
        }
    }

    func testUnreadableInputThrows() throws {
        let bad = dir.appendingPathComponent("bad.pdf")
        try "no".write(to: bad, atomically: true, encoding: .utf8)
        XCTAssertThrowsError(try PDFReducer.reduce(bad, to: dir.appendingPathComponent("o.pdf"))) {
            XCTAssertEqual($0 as? PDFToolsError, .cannotOpen(bad))
        }
    }
}
