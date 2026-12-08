import XCTest
import CoreGraphics
@testable import CaptureKit

final class ScrollStitcherTests: XCTestCase {
    /// A tall "page" 40 px wide where each row has a unique colour, so overlaps are unambiguous.
    private func page(rows: Int) -> CGImage {
        let context = CGContext(data: nil, width: 40, height: rows, bitsPerComponent: 8, bytesPerRow: 0,
                                space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        for y in 0..<rows {   // y counted from the top
            context.setFillColor(CGColor(red: CGFloat(y % 251) / 255, green: CGFloat((y * 7) % 251) / 255, blue: CGFloat((y * 13) % 251) / 255, alpha: 1))
            context.fill(CGRect(x: 0, y: rows - 1 - y, width: 40, height: 1))
        }
        return context.makeImage()!
    }

    private func frame(of image: CGImage, from top: Int, height: Int) -> CGImage { image.cropping(to: CGRect(x: 0, y: top, width: 40, height: height))! }

    func testScrolledFramesStitchBackIntoTheOriginalPage() throws {
        let full = page(rows: 300)
        let frames = [frame(of: full, from: 0, height: 120), frame(of: full, from: 80, height: 120), frame(of: full, from: 160, height: 120), frame(of: full, from: 180, height: 120)]
        let stitched = try XCTUnwrap(ScrollStitcher.stitch(frames))
        XCTAssertEqual(stitched.height, 300)
        let expected = try XCTUnwrap(full.dataProvider?.data as Data?)
        let actual = try XCTUnwrap(stitched.dataProvider?.data as Data?)
        XCTAssertEqual(actual.count, expected.count)
        XCTAssertEqual(actual, expected, "every row matches the original page")
    }

    func testFramesWithoutOverlapAreSimplyAppended() throws {
        let stitched = try XCTUnwrap(ScrollStitcher.stitch([page(rows: 50), page(rows: 50).cropping(to: CGRect(x: 0, y: 0, width: 40, height: 50))!.flipped()]))
        XCTAssertEqual(stitched.height, 100)
    }

    func testEmptyInputAndMismatchedWidthsReturnNil() {
        XCTAssertNil(ScrollStitcher.stitch([]))
        let wide = CGContext(data: nil, width: 60, height: 50, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!.makeImage()!
        XCTAssertNil(ScrollStitcher.stitch([page(rows: 50), wide]))
    }

    func testASingleFrameIsReturnedUnchanged() throws {
        XCTAssertEqual(try XCTUnwrap(ScrollStitcher.stitch([page(rows: 60)])).height, 60)
    }
}

private extension CGImage {
    /// Vertically mirrored copy, so its first rows differ from the original's last rows.
    func flipped() -> CGImage {
        let context = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
                                space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        context.translateBy(x: 0, y: CGFloat(height)); context.scaleBy(x: 1, y: -1)
        context.draw(self, in: CGRect(x: 0, y: 0, width: width, height: height))
        return context.makeImage()!
    }
}
