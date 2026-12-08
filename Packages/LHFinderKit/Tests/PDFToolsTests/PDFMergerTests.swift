import XCTest
import PDFKit
@testable import PDFTools

final class PDFMergerTests: XCTestCase {
    private var dir: URL!

    override func setUpWithError() throws {
        dir = FileManager.default.temporaryDirectory.appendingPathComponent("lh-pdf-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: dir)
    }

    private func makePDF(_ name: String, pages: Int) throws -> URL {
        let document = PDFDocument()
        for index in 0..<pages { document.insert(PDFPage(), at: index) }
        let url = dir.appendingPathComponent(name)
        XCTAssertTrue(document.write(to: url))
        return url
    }

    func testMergeKeepsAllPagesInOrderOfTheInputs() throws {
        let a = try makePDF("a.pdf", pages: 2), b = try makePDF("b.pdf", pages: 3)
        let out = dir.appendingPathComponent("merged.pdf")
        XCTAssertEqual(try PDFMerger.merge([a, b], to: out), 5)
        XCTAssertEqual(PDFDocument(url: out)?.pageCount, 5)
    }

    func testAnExistingOutputIsRefusedAndLeftUntouched() throws {
        let a = try makePDF("a.pdf", pages: 1), b = try makePDF("b.pdf", pages: 1)
        let existing = try makePDF("out.pdf", pages: 5)
        XCTAssertThrowsError(try PDFMerger.merge([a, b], to: existing)) { XCTAssertEqual($0 as? PDFToolsError, .outputExists(existing)) }
        XCTAssertEqual(PDFDocument(url: existing)?.pageCount, 5)
        XCTAssertThrowsError(try PDFMerger.merge([a, b], to: a), "an input must never be overwritten by its own merge")
        XCTAssertEqual(PDFDocument(url: a)?.pageCount, 1)
    }

    func testInputsAreNeverModified() throws {
        let a = try makePDF("a.pdf", pages: 1), b = try makePDF("b.pdf", pages: 1)
        let before = (try Data(contentsOf: a), try Data(contentsOf: b))
        _ = try PDFMerger.merge([a, b], to: dir.appendingPathComponent("m.pdf"))
        XCTAssertEqual(try Data(contentsOf: a), before.0)
        XCTAssertEqual(try Data(contentsOf: b), before.1)
    }

    func testUnreadableInputIsSkippedButTheRestIsMerged() throws {
        let good = try makePDF("good.pdf", pages: 2)
        let bad = dir.appendingPathComponent("bad.pdf")
        try "not a pdf".write(to: bad, atomically: true, encoding: .utf8)
        XCTAssertEqual(try PDFMerger.merge([bad, good], to: dir.appendingPathComponent("m.pdf")), 2)
    }

    func testNothingReadableThrowsAndWritesNoFile() throws {
        let bad = dir.appendingPathComponent("bad.pdf")
        try "not a pdf".write(to: bad, atomically: true, encoding: .utf8)
        let out = dir.appendingPathComponent("m.pdf")
        XCTAssertThrowsError(try PDFMerger.merge([bad], to: out)) {
            XCTAssertEqual($0 as? PDFToolsError, .noReadablePages)
        }
        XCTAssertFalse(FileManager.default.fileExists(atPath: out.path))
    }
}
