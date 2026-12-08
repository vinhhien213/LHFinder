import XCTest
import ImageIO
import CoreGraphics
import UniformTypeIdentifiers
@testable import ImageTools

final class ImageEditorTests: XCTestCase {
    private var dir: URL!
    private var input: URL!

    /// 4x2 image: top-left red, top-right green, bottom-left blue, bottom-right white.
    override func setUpWithError() throws {
        dir = FileManager.default.temporaryDirectory.appendingPathComponent("lh-edit-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        input = dir.appendingPathComponent("in.png")
        let context = CGContext(data: nil, width: 4, height: 2, bitsPerComponent: 8, bytesPerRow: 0,
                                space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        func fill(_ r: CGFloat, _ g: CGFloat, _ b: CGFloat, _ x: Int, _ yTop: Int, _ w: Int) {
            context.setFillColor(CGColor(red: r, green: g, blue: b, alpha: 1))
            context.fill(CGRect(x: x, y: 1 - yTop, width: w, height: 1))
        }
        fill(1, 0, 0, 0, 0, 2); fill(0, 1, 0, 2, 0, 2); fill(0, 0, 1, 0, 1, 2); fill(1, 1, 1, 2, 1, 2)
        try write(context.makeImage()!, to: input)
    }

    override func tearDownWithError() throws { try? FileManager.default.removeItem(at: dir) }

    private func write(_ image: CGImage, to url: URL) throws {
        let d = CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1, nil)!
        CGImageDestinationAddImage(d, image, nil)
        XCTAssertTrue(CGImageDestinationFinalize(d))
    }

    private func run(_ edits: [ImageEdit]) throws -> CGImage {
        let out = dir.appendingPathComponent(UUID().uuidString + ".png")
        try ImageEditor.apply(edits, to: input, output: out)
        return CGImageSourceCreateImageAtIndex(CGImageSourceCreateWithURL(out as CFURL, nil)!, 0, nil)!
    }

    /// RGB of a pixel, top-left coordinates, as "r,g,b" with 0/1 values.
    private func color(_ image: CGImage, _ x: Int, _ y: Int) -> String {
        var data = [UInt8](repeating: 0, count: 4)
        let c = CGContext(data: &data, width: 1, height: 1, bitsPerComponent: 8, bytesPerRow: 4,
                          space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        c.draw(image, in: CGRect(x: -x, y: -(image.height - 1 - y), width: image.width, height: image.height))
        return data[0..<3].map { $0 > 127 ? "1" : "0" }.joined(separator: ",")
    }

    func testRotateRightMovesTopLeftToTopRight() throws {
        let r = try run([.rotateRight])
        XCTAssertEqual([r.width, r.height], [2, 4])
        XCTAssertEqual(color(r, 1, 0), "1,0,0", "red moves from top-left to top-right")
        XCTAssertEqual(color(r, 0, 3), "1,1,1", "white (bottom-right) moves to bottom-left")
    }

    func testRotateLeftMovesTopLeftToBottomLeft() throws {
        let r = try run([.rotateLeft])
        XCTAssertEqual(color(r, 0, 3), "1,0,0")
        XCTAssertEqual(color(r, 0, 0), "0,1,0", "green (top-right) moves to top-left")
        XCTAssertEqual(color(r, 1, 0), "1,1,1", "white (bottom-right) moves to top-right")
    }

    func testFlips() throws {
        XCTAssertEqual(color(try run([.flipHorizontal]), 3, 0), "1,0,0")
        XCTAssertEqual(color(try run([.flipVertical]), 0, 1), "1,0,0")
    }

    func testCropKeepsOnlyTheRectangleAndClampsToTheImage() throws {
        let r = try run([.crop(CGRect(x: 2, y: 0, width: 10, height: 1))])
        XCTAssertEqual([r.width, r.height], [2, 1])
        XCTAssertEqual(color(r, 0, 0), "0,1,0")
    }

    func testRotatingFourTimesRestoresTheImage() throws {
        let r = try run(Array(repeating: .rotateRight, count: 4))
        XCTAssertEqual(color(r, 0, 0), "1,0,0"); XCTAssertEqual(color(r, 3, 1), "1,1,1")
    }

    func testBadInputsAreRefusedAndNothingIsOverwritten() throws {
        XCTAssertThrowsError(try ImageEditor.apply([.crop(CGRect(x: 50, y: 50, width: 5, height: 5))], to: input, output: dir.appendingPathComponent("o.png"))) { XCTAssertEqual($0 as? ImageEditError, .emptyCrop) }
        XCTAssertFalse(FileManager.default.fileExists(atPath: dir.appendingPathComponent("o.png").path))
        XCTAssertThrowsError(try ImageEditor.apply([], to: input, output: input)) { XCTAssertEqual($0 as? ImageEditError, .outputExists) }
        let text = dir.appendingPathComponent("a.txt"); try "x".write(to: text, atomically: true, encoding: .utf8)
        XCTAssertThrowsError(try ImageEditor.apply([], to: text, output: dir.appendingPathComponent("p.png"))) { XCTAssertEqual($0 as? ImageEditError, .cannotOpen) }
    }
}
