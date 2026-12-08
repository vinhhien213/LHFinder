import XCTest
import ImageIO
import CoreGraphics
@testable import CaptureKit

final class ScreenCaptureTests: XCTestCase {
    private var dir: URL!

    override func setUpWithError() throws {
        dir = FileManager.default.temporaryDirectory.appendingPathComponent("lh-shot-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws { try? FileManager.default.removeItem(at: dir) }

    private func image() -> CGImage {
        let context = CGContext(data: nil, width: 8, height: 6, bitsPerComponent: 8, bytesPerRow: 0,
                                space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        context.setFillColor(CGColor(red: 1, green: 0, blue: 0, alpha: 1))
        context.fill(CGRect(x: 0, y: 0, width: 8, height: 6))
        return context.makeImage()!
    }

    func testFileNameIsSortableAndFinderSafe() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        let date = calendar.date(from: DateComponents(year: 2026, month: 12, day: 8, hour: 14, minute: 3, second: 22))!
        XCTAssertEqual(ScreenshotFile.name(for: date, calendar: calendar), "Screenshot 2026-12-08 at 14.03.22.png")
    }

    func testWritePNGProducesAReadableImageOfTheSameSize() throws {
        let url = dir.appendingPathComponent("a.png")
        try ScreenshotFile.writePNG(image(), to: url)
        let source = CGImageSourceCreateWithURL(url as CFURL, nil)!
        let back = CGImageSourceCreateImageAtIndex(source, 0, nil)!
        XCTAssertEqual([back.width, back.height], [8, 6])
    }

    func testWritePNGNeverOverwrites() throws {
        let url = dir.appendingPathComponent("a.png")
        try "keep".write(to: url, atomically: true, encoding: .utf8)
        XCTAssertThrowsError(try ScreenshotFile.writePNG(image(), to: url)) { XCTAssertEqual($0 as? ScreenCaptureError, .cannotWrite) }
        XCTAssertEqual(try String(contentsOf: url, encoding: .utf8), "keep")
    }
}
