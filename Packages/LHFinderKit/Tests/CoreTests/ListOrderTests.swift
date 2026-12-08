import XCTest
@testable import Core

final class ListOrderTests: XCTestCase {
    func testMoveUpAndDown() {
        XCTAssertEqual(["a", "b", "c"].moved(at: 2, by: -1), ["a", "c", "b"])
        XCTAssertEqual(["a", "b", "c"].moved(at: 0, by: 1), ["b", "a", "c"])
    }

    func testMovingPastAnEndClampsAndKeepsEveryElement() {
        XCTAssertEqual(["a", "b", "c"].moved(at: 0, by: -1), ["a", "b", "c"])
        XCTAssertEqual(["a", "b", "c"].moved(at: 0, by: 10), ["b", "c", "a"])
    }

    func testBadIndexChangesNothing() {
        XCTAssertEqual(["a", "b"].moved(at: 5, by: 1), ["a", "b"])
        XCTAssertEqual(["a", "b"].removing(at: -1), ["a", "b"])
        XCTAssertEqual([Int]().moved(at: 0, by: 1), [])
    }

    func testRemoveKeepsTheOrderOfTheRest() {
        XCTAssertEqual(["a", "b", "c"].removing(at: 1), ["a", "c"])
    }
}
