import XCTest
import AppKit
@testable import PDFTools

final class BlankPageDetectorTests: XCTestCase {
    private var dir: URL!
    private let fm = FileManager.default

    override func setUpWithError() throws {
        dir = fm.temporaryDirectory.appendingPathComponent("lh-blank-\(UUID().uuidString)")
        try fm.createDirectory(at: dir, withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws { try? fm.removeItem(at: dir) }

    func testEmptyPagesAreFoundAndPagesWithTextAreNot() throws {
        let url = dir.appendingPathComponent("a.pdf")
        try PDFTestSupport.makeTextPDF(["Hello", "", "More text", ""], at: url)
        XCTAssertEqual(try BlankPageDetector.blankPages(in: url), [2, 4])
    }

    func testAPageWithOnlyAPictureIsNotBlank() throws {
        let url = dir.appendingPathComponent("p.pdf")
        var box = CGRect(x: 0, y: 0, width: 300, height: 300)
        let context = try XCTUnwrap(CGContext(url as CFURL, mediaBox: &box, nil))
        context.beginPDFPage(nil)
        context.setFillColor(CGColor(gray: 0, alpha: 1))
        context.fill(CGRect(x: 50, y: 50, width: 200, height: 200))
        context.endPDFPage()
        context.beginPDFPage(nil)
        context.endPDFPage()
        context.closePDF()
        XCTAssertEqual(try BlankPageDetector.blankPages(in: url), [2])
    }

    func testNoBlankPagesGivesAnEmptyList() throws {
        let url = dir.appendingPathComponent("a.pdf")
        try PDFTestSupport.makeTextPDF(["One", "Two"], at: url)
        XCTAssertEqual(try BlankPageDetector.blankPages(in: url), [])
    }

    func testUnreadableFileThrows() throws {
        let bad = dir.appendingPathComponent("bad.pdf")
        try "no".write(to: bad, atomically: true, encoding: .utf8)
        XCTAssertThrowsError(try BlankPageDetector.blankPages(in: bad)) {
            XCTAssertEqual($0 as? PDFToolsError, .cannotOpen(bad))
        }
    }
}
