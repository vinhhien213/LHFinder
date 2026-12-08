import XCTest
@testable import ProductivityKit

final class SnapZoneTests: XCTestCase {
    private let area = CGRect(x: 0, y: 25, width: 1400, height: 800)

    func testEdgesMapToHalvesAndTopMaximizes() {
        XCTAssertEqual(SnapZone.layout(at: CGPoint(x: 2, y: 400), in: area), .leftHalf)
        XCTAssertEqual(SnapZone.layout(at: CGPoint(x: 1398, y: 400), in: area), .rightHalf)
        XCTAssertEqual(SnapZone.layout(at: CGPoint(x: 700, y: 26), in: area), .maximize)
        XCTAssertEqual(SnapZone.layout(at: CGPoint(x: 700, y: 824), in: area), .bottomHalf)
    }

    func testCornersWinOverEdges() {
        XCTAssertEqual(SnapZone.layout(at: CGPoint(x: 2, y: 30), in: area), .topLeft)
        XCTAssertEqual(SnapZone.layout(at: CGPoint(x: 1398, y: 30), in: area), .topRight)
        XCTAssertEqual(SnapZone.layout(at: CGPoint(x: 2, y: 820), in: area), .bottomLeft)
        XCTAssertEqual(SnapZone.layout(at: CGPoint(x: 1398, y: 820), in: area), .bottomRight)
    }

    func testTheMiddleAndOutsidePointsDoNotSnap() {
        XCTAssertNil(SnapZone.layout(at: CGPoint(x: 700, y: 400), in: area))
        XCTAssertNil(SnapZone.layout(at: CGPoint(x: 100, y: 100), in: area))
        XCTAssertNil(SnapZone.layout(at: CGPoint(x: -50, y: 400), in: area))
    }
}
