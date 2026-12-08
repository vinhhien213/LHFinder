import XCTest
@testable import FileOps

final class TreemapTests: XCTestCase {
    private let bounds = CGRect(x: 10, y: 20, width: 400, height: 300)

    func testAreasAreProportionalToSizes() {
        let sizes: [Int64] = [600, 300, 100, 50, 50]
        let cells = Treemap.layout(sizes: sizes, in: bounds)
        let total = Double(sizes.reduce(0, +))
        XCTAssertEqual(cells.count, sizes.count)
        for cell in cells {
            let expected = Double(sizes[cell.index]) / total * Double(bounds.width * bounds.height)
            XCTAssertEqual(Double(cell.rect.width * cell.rect.height), expected, accuracy: 0.5)
        }
    }

    func testCellsFillTheBoundsWithoutOverlapOrLeavingThem() {
        let cells = Treemap.layout(sizes: [500, 400, 300, 200, 100, 90, 10], in: bounds)
        XCTAssertEqual(cells.reduce(CGRect.null) { $0.union($1.rect) }.standardized.width, bounds.width, accuracy: 0.01)
        for (i, a) in cells.enumerated() {
            XCTAssertTrue(bounds.insetBy(dx: -0.01, dy: -0.01).contains(a.rect))
            for b in cells[(i + 1)...] { XCTAssertLessThan(a.rect.insetBy(dx: 0.01, dy: 0.01).intersection(b.rect).area, 0.01) }
        }
    }

    func testZeroAndNegativeSizesGetNoCellAndEmptyInputIsEmpty() {
        XCTAssertEqual(Treemap.layout(sizes: [0, 5, -3], in: bounds).map(\.index), [1])
        XCTAssertTrue(Treemap.layout(sizes: [], in: bounds).isEmpty)
        XCTAssertTrue(Treemap.layout(sizes: [1], in: .zero).isEmpty)
    }

    func testCellsStayReasonablySquare() {
        let cells = Treemap.layout(sizes: Array(repeating: 100, count: 12), in: bounds)
        for cell in cells { XCTAssertLessThan(max(cell.rect.width / cell.rect.height, cell.rect.height / cell.rect.width), 3) }
    }
}

private extension CGRect { var area: CGFloat { isNull ? 0 : width * height } }
