import XCTest
import PDFKit
@testable import PDFTools

final class PDFPageEditorTests: XCTestCase {
    private var dir: URL!
    private var input: URL!

    override func setUpWithError() throws {
        dir = FileManager.default.temporaryDirectory.appendingPathComponent("lh-pages-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        input = dir.appendingPathComponent("in.pdf")
        try PDFTestSupport.makeTextPDF(["One", "Two", "Three"], at: input)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: dir)
    }

    private func out(_ name: String = "out.pdf") -> URL { dir.appendingPathComponent(name) }

    func testReorderFollowsTheGivenOrder() throws {
        try PDFPageEditor.write(pages: [3, 1, 2], from: input, to: out())
        XCTAssertEqual(PDFTestSupport.pageTexts(out()), ["Three", "One", "Two"])
    }

    func testOmittingPagesDeletesThem() throws {
        try PDFPageEditor.write(pages: [1, 3], from: input, to: out())
        XCTAssertEqual(PDFTestSupport.pageTexts(out()), ["One", "Three"])
    }

    func testDuplicatesAreAllowed() throws {
        try PDFPageEditor.write(pages: [2, 2], from: input, to: out())
        XCTAssertEqual(PDFTestSupport.pageTexts(out()), ["Two", "Two"])
    }

    func testEmptyListIsRejectedBeforeWriting() {
        XCTAssertThrowsError(try PDFPageEditor.write(pages: [], from: input, to: out())) {
            XCTAssertEqual($0 as? PDFToolsError, .noPages)
        }
        XCTAssertFalse(FileManager.default.fileExists(atPath: out().path))
    }

    func testOutOfRangePagesAreRejectedBeforeWriting() {
        for bad in [0, 4, -1] {
            XCTAssertThrowsError(try PDFPageEditor.write(pages: [1, bad], from: input, to: out())) {
                XCTAssertEqual($0 as? PDFToolsError, .pageOutOfRange(bad))
            }
        }
        XCTAssertFalse(FileManager.default.fileExists(atPath: out().path))
    }

    func testAnExistingOutputIsNeverOverwritten() throws {
        try "keep".write(to: out(), atomically: true, encoding: .utf8)
        XCTAssertThrowsError(try PDFPageEditor.write(pages: [1], from: input, to: out())) {
            XCTAssertEqual($0 as? PDFToolsError, .outputExists(out()))
        }
        XCTAssertEqual(try String(contentsOf: out(), encoding: .utf8), "keep")
    }

    func testUnreadableInputThrows() throws {
        let bad = dir.appendingPathComponent("bad.pdf")
        try "no".write(to: bad, atomically: true, encoding: .utf8)
        XCTAssertThrowsError(try PDFPageEditor.write(pages: [1], from: bad, to: out())) {
            XCTAssertEqual($0 as? PDFToolsError, .cannotOpen(bad))
        }
    }

    func testTheInputIsNeverModified() throws {
        let before = try Data(contentsOf: input)
        try PDFPageEditor.write(pages: [2], from: input, to: out())
        XCTAssertEqual(try Data(contentsOf: input), before)
    }
}
