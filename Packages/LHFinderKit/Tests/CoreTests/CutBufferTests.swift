import XCTest
@testable import Core

final class CutBufferTests: XCTestCase {
    private let t0 = Date(timeIntervalSince1970: 1_000_000)

    func testCutThenTakeReturnsThePathsOnceInOrder() {
        var buffer = CutBuffer()
        XCTAssertTrue(buffer.cut(["/a/one", "/b/two"], now: t0))
        XCTAssertEqual(buffer.count, 2)
        XCTAssertEqual(buffer.take(now: t0.addingTimeInterval(5)), ["/a/one", "/b/two"])
        XCTAssertNil(buffer.take(now: t0.addingTimeInterval(6)), "one cut pastes once")
        XCTAssertEqual(buffer.count, 0)
    }

    func testExpiryUsesTheLifetime() {
        var buffer = CutBuffer(lifetime: 600)
        buffer.cut(["/a"], now: t0)
        XCTAssertEqual(buffer.peek(now: t0.addingTimeInterval(600)), ["/a"], "the boundary still counts")
        XCTAssertNil(buffer.peek(now: t0.addingTimeInterval(601)))
        XCTAssertEqual(buffer.count, 0, "an expired buffer is cleared")
    }

    func testANewCutReplacesTheOldOne() {
        var buffer = CutBuffer()
        buffer.cut(["/a"], now: t0)
        buffer.cut(["/b"], now: t0.addingTimeInterval(1))
        XCTAssertEqual(buffer.peek(now: t0.addingTimeInterval(2)), ["/b"])
    }

    func testBadInputClearsTheBuffer() {
        var buffer = CutBuffer()
        buffer.cut(["/a"], now: t0)
        XCTAssertFalse(buffer.cut(["relative/path"], now: t0))
        XCTAssertNil(buffer.peek(now: t0))
        buffer.cut(["/a"], now: t0)
        XCTAssertFalse(buffer.cut(["/a", "/a"], now: t0), "duplicates are refused")
        XCTAssertFalse(buffer.cut([], now: t0))
        XCTAssertFalse(buffer.cut((0...CutBuffer.maxItems).map { "/f/\($0)" }, now: t0), "more than the limit is refused")
        XCTAssertTrue(buffer.cut((1...CutBuffer.maxItems).map { "/f/\($0)" }, now: t0), "exactly the limit is fine")
    }

    func testClearEmptiesTheBuffer() {
        var buffer = CutBuffer()
        buffer.cut(["/a"], now: t0)
        buffer.clear()
        XCTAssertNil(buffer.peek(now: t0))
    }
}
