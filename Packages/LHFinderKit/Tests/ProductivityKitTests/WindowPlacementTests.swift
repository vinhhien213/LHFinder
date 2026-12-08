import XCTest
@testable import ProductivityKit

final class WindowPlacementTests: XCTestCase {
    private let area = CGRect(x: 100, y: 25, width: 1200, height: 800)

    func testHalvesTileTheAreaWithoutGapOrOverlap() {
        let left = WindowLayout.leftHalf.frame(in: area), right = WindowLayout.rightHalf.frame(in: area)
        XCTAssertEqual(left.maxX, right.minX)
        XCTAssertEqual(left.union(right), area)
        let top = WindowLayout.topHalf.frame(in: area), bottom = WindowLayout.bottomHalf.frame(in: area)
        XCTAssertEqual(top.maxY, bottom.minY)
        XCTAssertEqual(top.union(bottom), area)
    }

    func testQuartersAndThirdsCoverTheArea() {
        let quarters = [WindowLayout.topLeft, .topRight, .bottomLeft, .bottomRight].map { $0.frame(in: area) }
        XCTAssertEqual(quarters.reduce(CGRect.null) { $0.union($1) }, area)
        XCTAssertEqual(quarters.reduce(0) { $0 + $1.width * $1.height }, area.width * area.height, accuracy: 0.001)
        let thirds = [WindowLayout.leftThird, .centerThird, .rightThird].map { $0.frame(in: area) }
        XCTAssertEqual(thirds[0].maxX, thirds[1].minX, accuracy: 0.001)
        XCTAssertEqual(thirds[1].maxX, thirds[2].minX, accuracy: 0.001)
        XCTAssertEqual(thirds[2].maxX, area.maxX, accuracy: 0.001)
    }

    func testMaximizeIsTheWholeArea() {
        XCTAssertEqual(WindowLayout.maximize.frame(in: area), area)
    }

    func testCenterKeepsTheSizeAndNeverExceedsTheArea() {
        let centered = WindowLayout.center.frame(in: area, current: CGSize(width: 400, height: 300))
        XCTAssertEqual(centered, CGRect(x: 500, y: 275, width: 400, height: 300))
        let big = WindowLayout.center.frame(in: area, current: CGSize(width: 5000, height: 5000))
        XCTAssertEqual(big, area)
    }

    func testEveryLayoutStaysInsideTheArea() {
        for layout in WindowLayout.allCases {
            let frame = layout.frame(in: area, current: CGSize(width: 300, height: 200))
            XCTAssertTrue(area.insetBy(dx: -0.001, dy: -0.001).contains(frame), "\(layout)")
        }
    }
}
