import XCTest
import PDFKit
@testable import PDFTools

final class PDFMarkupTests: XCTestCase {
    private var dir: URL!
    private var input: URL!

    override func setUpWithError() throws {
        dir = FileManager.default.temporaryDirectory.appendingPathComponent("lh-markup-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        input = dir.appendingPathComponent("in.pdf")
        try PDFTestSupport.makeTextPDF(["Alpha budget", "Beta", "Budget again"], at: input)
    }

    override func tearDownWithError() throws { try? FileManager.default.removeItem(at: dir) }

    private func out() -> URL { dir.appendingPathComponent("out.pdf") }

    func testCropShrinksOnlyTheChosenPages() throws {
        try PDFMarkup.crop(input, to: out(), pages: [2], left: 20, right: 30, top: 10, bottom: 40)
        let result = try XCTUnwrap(PDFDocument(url: out()))
        let first = result.page(at: 0)!.bounds(for: .cropBox), second = result.page(at: 1)!.bounds(for: .cropBox)
        XCTAssertEqual([first.width, first.height], [300, 300])
        XCTAssertEqual([second.width, second.height], [250, 250])
        XCTAssertEqual(second.minX, 20)
        XCTAssertEqual(second.minY, 40)
    }

    func testCropRefusesMarginsThatEraseThePageAndBadPages() {
        XCTAssertThrowsError(try PDFMarkup.crop(input, to: out(), left: 200, right: 200))
        XCTAssertThrowsError(try PDFMarkup.crop(input, to: out(), left: -5))
        XCTAssertThrowsError(try PDFMarkup.crop(input, to: out(), pages: [9], left: 1)) { XCTAssertEqual($0 as? PDFToolsError, .pageOutOfRange(9)) }
        XCTAssertFalse(FileManager.default.fileExists(atPath: out().path))
    }

    func testHighlightMarksEveryMatchIgnoringCase() throws {
        let count = try PDFMarkup.highlight("budget", in: input, to: out())
        XCTAssertEqual(count, 2)
        let result = try XCTUnwrap(PDFDocument(url: out()))
        let highlights = (0..<result.pageCount).flatMap { result.page(at: $0)!.annotations }.filter { $0.type == "Highlight" }
        XCTAssertEqual(highlights.count, 2)
    }

    func testNoMatchWritesNothingAndExistingOutputIsRefused() throws {
        XCTAssertEqual(try PDFMarkup.highlight("zzz", in: input, to: out()), 0)
        XCTAssertFalse(FileManager.default.fileExists(atPath: out().path))
        try "keep".write(to: out(), atomically: true, encoding: .utf8)
        XCTAssertThrowsError(try PDFMarkup.highlight("budget", in: input, to: out())) { XCTAssertEqual($0 as? PDFToolsError, .outputExists(out())) }
    }
}
