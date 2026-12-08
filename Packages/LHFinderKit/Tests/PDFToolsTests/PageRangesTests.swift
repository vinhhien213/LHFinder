import XCTest
@testable import PDFTools

final class PageRangesTests: XCTestCase {
    func testSinglePagesAndRanges() throws {
        XCTAssertEqual(try PageRanges.parse("1-3, 5, 8-9", pageCount: 10), [1, 2, 3, 5, 8, 9])
    }

    func testSeparatorsAndSpacesAreForgiving() throws {
        XCTAssertEqual(try PageRanges.parse(" 2 ; 4-5 7 ", pageCount: 10), [2, 4, 5, 7])
    }

    func testTheGivenOrderIsKeptAndDuplicatesAreAllowed() throws {
        XCTAssertEqual(try PageRanges.parse("3,1,3", pageCount: 5), [3, 1, 3])
    }

    func testADescendingRangeReversesThePages() throws {
        XCTAssertEqual(try PageRanges.parse("4-2", pageCount: 5), [4, 3, 2])
    }

    func testRangesAsClosedRangesForSplitting() throws {
        XCTAssertEqual(try PageRanges.parseRanges("1-3, 5", pageCount: 6), [1...3, 5...5])
    }

    func testBadTextIsRejected() {
        for bad in ["", "   ", "a", "1-", "-3", "1--3", "1.5", "1-b"] {
            XCTAssertThrowsError(try PageRanges.parse(bad, pageCount: 10), "text: \(bad)") {
                XCTAssertEqual($0 as? PDFToolsError, .invalidPageSpec(bad))
            }
        }
    }

    func testPagesOutsideTheDocumentAreRejected() {
        XCTAssertThrowsError(try PageRanges.parse("0", pageCount: 5)) { XCTAssertEqual($0 as? PDFToolsError, .pageOutOfRange(0)) }
        XCTAssertThrowsError(try PageRanges.parse("2-9", pageCount: 5)) { XCTAssertEqual($0 as? PDFToolsError, .pageOutOfRange(9)) }
    }
}
