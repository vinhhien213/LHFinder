import XCTest
import CoreGraphics
@testable import CaptureKit

final class AnnotatorTests: XCTestCase {
    /// A 200x100 image: left half white, right half black stripes every 2 px (so a blur must change it).
    private func source() -> CGImage {
        let context = CGContext(data: nil, width: 200, height: 100, bitsPerComponent: 8, bytesPerRow: 0,
                                space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        context.setFillColor(CGColor(red: 1, green: 1, blue: 1, alpha: 1))
        context.fill(CGRect(x: 0, y: 0, width: 200, height: 100))
        context.setFillColor(CGColor(red: 0, green: 0, blue: 0, alpha: 1))
        for x in stride(from: 100, to: 200, by: 4) { context.fill(CGRect(x: x, y: 0, width: 2, height: 100)) }
        return context.makeImage()!
    }

    /// RGBA of a pixel using top-left coordinates.
    private func pixel(_ image: CGImage, _ x: Int, _ y: Int) -> [UInt8] {
        var data = [UInt8](repeating: 0, count: 4)
        let context = CGContext(data: &data, width: 1, height: 1, bitsPerComponent: 8, bytesPerRow: 4,
                                space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        context.draw(image, in: CGRect(x: -x, y: -(image.height - 1 - y), width: image.width, height: image.height))
        return data
    }

    func testNoAnnotationsKeepsTheSameSizeAndPixels() throws {
        let result = try XCTUnwrap(Annotator.render(source(), []))
        XCTAssertEqual([result.width, result.height], [200, 100])
        XCTAssertEqual(pixel(result, 10, 10), [255, 255, 255, 255])
    }

    func testRectangleDrawsRedOnItsEdgeAndLeavesTheInsideAlone() throws {
        let result = try XCTUnwrap(Annotator.render(source(), [.rectangle(CGRect(x: 20, y: 20, width: 60, height: 40))]))
        let edge = pixel(result, 20, 40)
        XCTAssertGreaterThan(edge[0], 200); XCTAssertLessThan(edge[1], 120)
        XCTAssertEqual(pixel(result, 50, 40), [255, 255, 255, 255])
    }

    func testHighlightTintsTheAreaWithoutHidingIt() throws {
        let result = try XCTUnwrap(Annotator.render(source(), [.highlight(CGRect(x: 10, y: 10, width: 40, height: 20))]))
        let p = pixel(result, 20, 20)
        XCTAssertLessThan(p[2], 200, "yellow lowers blue on a white background")
        XCTAssertGreaterThan(p[0], 200)
    }

    func testBlurDestroysFineDetailInsideOnly() throws {
        let original = source()
        let result = try XCTUnwrap(Annotator.render(original, [.blur(CGRect(x: 100, y: 0, width: 100, height: 100))]))
        let before = (100..<110).map { pixel(original, $0, 50)[0] }
        let after = (100..<110).map { pixel(result, $0, 50)[0] }
        XCTAssertNotEqual(before, after)
        XCTAssertEqual(Set(after).count, 1, "stripes are averaged into one block colour")
        XCTAssertEqual(pixel(result, 10, 50), [255, 255, 255, 255], "outside the rectangle is untouched")
    }

    func testArrowAndTextChangeThePicture() throws {
        let original = source()
        let arrow = try XCTUnwrap(Annotator.render(original, [.arrow(from: CGPoint(x: 10, y: 80), to: CGPoint(x: 90, y: 80))]))
        XCTAssertNotEqual(pixel(arrow, 50, 80), pixel(original, 50, 80))
        let text = try XCTUnwrap(Annotator.render(original, [.text("Hello", at: CGPoint(x: 10, y: 40))]))
        let changed = (10..<60).contains { x in (20..<45).contains { y in pixel(text, x, y) != [255, 255, 255, 255] } }
        XCTAssertTrue(changed)
    }

    func testAnnotationsOutsideTheImageDoNotCrash() {
        XCTAssertNotNil(Annotator.render(source(), [.blur(CGRect(x: 500, y: 500, width: 10, height: 10)), .rectangle(CGRect(x: -50, y: -50, width: 10, height: 10))]))
    }
}
