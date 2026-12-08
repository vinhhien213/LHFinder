import XCTest
@testable import PDFTools

final class PDFSplitterTests: XCTestCase {
    private var dir: URL!, folder: URL!, input: URL!
    private let fm = FileManager.default

    override func setUpWithError() throws {
        dir = fm.temporaryDirectory.appendingPathComponent("lh-split-\(UUID().uuidString)")
        folder = dir.appendingPathComponent("out")
        try fm.createDirectory(at: folder, withIntermediateDirectories: true)
        input = dir.appendingPathComponent("book.pdf")
        try PDFTestSupport.makeTextPDF(["A", "B", "C", "D"], at: input)
    }

    override func tearDownWithError() throws { try? fm.removeItem(at: dir) }

    func testRangesBecomeSeparateFilesWithReadableNames() throws {
        let files = try PDFSplitter.split(input, ranges: [1...2, 4...4], into: folder)
        XCTAssertEqual(files.map(\.lastPathComponent), ["book pages 1-2.pdf", "book page 4.pdf"])
        XCTAssertEqual(PDFTestSupport.pageTexts(files[0]), ["A", "B"])
        XCTAssertEqual(PDFTestSupport.pageTexts(files[1]), ["D"])
    }

    func testEveryPageGivesOneFile() throws {
        let files = try PDFSplitter.splitEveryPage(input, into: folder)
        XCTAssertEqual(files.count, 4)
        XCTAssertEqual(files.map { PDFTestSupport.pageTexts($0) }, [["A"], ["B"], ["C"], ["D"]])
    }

    func testExistingFilesAreNeverOverwritten() throws {
        let first = try PDFSplitter.split(input, ranges: [1...1], into: folder)
        let second = try PDFSplitter.split(input, ranges: [1...1], into: folder)
        XCTAssertEqual(first.first?.lastPathComponent, "book page 1.pdf")
        XCTAssertEqual(second.first?.lastPathComponent, "book page 1 2.pdf")
    }

    func testABadRangeFailsBeforeAnyFileIsWritten() {
        XCTAssertThrowsError(try PDFSplitter.split(input, ranges: [1...2, 3...9], into: folder)) {
            XCTAssertEqual($0 as? PDFToolsError, .pageOutOfRange(9))
        }
        XCTAssertEqual((try? fm.contentsOfDirectory(atPath: folder.path))?.count, 0)
    }

    func testEmptyRangeListAndMissingFolderAreRejected() {
        XCTAssertThrowsError(try PDFSplitter.split(input, ranges: [], into: folder)) {
            XCTAssertEqual($0 as? PDFToolsError, .noPages)
        }
        let missing = dir.appendingPathComponent("nope")
        XCTAssertThrowsError(try PDFSplitter.split(input, ranges: [1...1], into: missing)) {
            XCTAssertEqual($0 as? PDFToolsError, .cannotWrite(missing))
        }
    }
}
