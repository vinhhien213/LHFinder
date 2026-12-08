import XCTest
import ImageIO
import UniformTypeIdentifiers
@testable import ImageTools

final class ImageConverterTests: XCTestCase {
    private var dir: URL!
    private var out: URL!

    override func setUpWithError() throws {
        dir = FileManager.default.temporaryDirectory.appendingPathComponent("lh-img-\(UUID().uuidString)")
        out = dir.appendingPathComponent("out")
        try FileManager.default.createDirectory(at: out, withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: dir)
    }

    /// Writes a solid-colour PNG of exactly width x height pixels at 72 dpi.
    private func makePNG(_ name: String, width: Int, height: Int) throws -> URL {
        let space = CGColorSpaceCreateDeviceRGB()
        let ctx = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
                            space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        ctx.setFillColor(CGColor(red: 0.2, green: 0.5, blue: 0.8, alpha: 1))
        ctx.fill(CGRect(x: 0, y: 0, width: width, height: height))
        let url = dir.appendingPathComponent(name)
        let dest = CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1, nil)!
        CGImageDestinationAddImage(dest, ctx.makeImage()!, nil)
        XCTAssertTrue(CGImageDestinationFinalize(dest))
        return url
    }

    private func pixelSize(_ url: URL) throws -> (Int, Int) {
        let source = try XCTUnwrap(CGImageSourceCreateWithURL(url as CFURL, nil))
        let props = try XCTUnwrap(CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any])
        return (props[kCGImagePropertyPixelWidth] as? Int ?? 0, props[kCGImagePropertyPixelHeight] as? Int ?? 0)
    }

    private var cwebp: URL? {
        var root = URL(fileURLWithPath: #filePath)
        for _ in 0..<5 { root.deleteLastPathComponent() }
        let url = root.appendingPathComponent("Helpers/cwebp")
        return FileManager.default.isExecutableFile(atPath: url.path) ? url : nil
    }

    func testWebPOutputIsARealWebPFileScaledAndTheOriginalIsKept() throws {
        let tool = try XCTUnwrap(cwebp, "Helpers/cwebp is missing")
        let source = try makePNG("big.png", width: 400, height: 200)
        let before = try Data(contentsOf: source)
        XCTAssertEqual(try ImageConverter.convert([source], to: out, format: "webp", maxDimension: 100, quality: 0.8, webpTool: tool), 1)
        let file = try XCTUnwrap(try FileManager.default.contentsOfDirectory(at: out, includingPropertiesForKeys: nil).first)
        XCTAssertEqual(file.pathExtension, "webp")
        let head = try Data(contentsOf: file).prefix(12)
        XCTAssertEqual(String(decoding: head.prefix(4), as: UTF8.self), "RIFF")
        XCTAssertEqual(String(decoding: head.suffix(4), as: UTF8.self), "WEBP")
        XCTAssertEqual(try Data(contentsOf: source), before)
    }

    func testWebPWithoutTheHelperThrowsAndWritesNothing() throws {
        let source = try makePNG("a.png", width: 10, height: 10)
        XCTAssertThrowsError(try ImageConverter.convert([source], to: out, format: "webp", maxDimension: 100, quality: 0.8)) {
            XCTAssertEqual($0 as? ImageConvertError, .helperMissing)
        }
        XCTAssertTrue(try FileManager.default.contentsOfDirectory(at: out, includingPropertiesForKeys: nil).isEmpty)
    }

    func testLargeImageIsScaledDownToTheLimitInRealPixels() throws {
        let src = try makePNG("big.png", width: 400, height: 200)
        XCTAssertEqual(try ImageConverter.convert([src], to: out, format: "png", maxDimension: 100, quality: 0.8), 1)
        let result = try FileManager.default.contentsOfDirectory(at: out, includingPropertiesForKeys: nil)
        let size = try pixelSize(try XCTUnwrap(result.first))
        XCTAssertEqual(size.0, 100, "longest side must be the requested 100 pixels, not a display-scaled multiple")
        XCTAssertEqual(size.1, 50)
    }

    func testSmallImageIsNotEnlarged() throws {
        let src = try makePNG("small.png", width: 40, height: 20)
        _ = try ImageConverter.convert([src], to: out, format: "png", maxDimension: 1920, quality: 0.8)
        let size = try pixelSize(try XCTUnwrap(FileManager.default.contentsOfDirectory(at: out, includingPropertiesForKeys: nil).first))
        XCTAssertEqual(size.0, 40)
        XCTAssertEqual(size.1, 20)
    }

    func testOriginalIsNeverModified() throws {
        let src = try makePNG("orig.png", width: 64, height: 64)
        let before = try Data(contentsOf: src)
        _ = try ImageConverter.convert([src], to: out, format: "jpeg", maxDimension: 32, quality: 0.5)
        XCTAssertEqual(try Data(contentsOf: src), before)
    }

    func testJPEGAndPNGExtensions() throws {
        let src = try makePNG("pic.png", width: 20, height: 20)
        _ = try ImageConverter.convert([src], to: out, format: "jpeg", maxDimension: 100, quality: 0.8)
        _ = try ImageConverter.convert([src], to: out, format: "png", maxDimension: 100, quality: 0.8)
        let names = try FileManager.default.contentsOfDirectory(atPath: out.path).map { ($0 as NSString).pathExtension }.sorted()
        XCTAssertEqual(names, ["jpg", "png"])
    }

    func testExistingOutputIsNeverOverwritten() throws {
        let src = try makePNG("same.png", width: 20, height: 20)
        for _ in 0..<3 { _ = try ImageConverter.convert([src], to: out, format: "png", maxDimension: 100, quality: 0.8) }
        XCTAssertEqual(try FileManager.default.contentsOfDirectory(atPath: out.path).count, 3)
    }

    func testOutputNamesUseTheLHFinderSuffixAndANumberWhenTaken() throws {
        let src = try makePNG("photo.png", width: 20, height: 20)
        for _ in 0..<2 { _ = try ImageConverter.convert([src], to: out, format: "png", maxDimension: 100, quality: 0.8) }
        XCTAssertEqual(try FileManager.default.contentsOfDirectory(atPath: out.path).sorted(),
                       ["photo-lhfinder-2.png", "photo-lhfinder.png"])
    }

    func testHEICOutputIsReadableAsHEIC() throws {
        try XCTSkipUnless(ImageConverter.canWriteHEIC, "this Mac has no HEIC encoder")
        let src = try makePNG("photo.png", width: 64, height: 32)
        XCTAssertEqual(try ImageConverter.convert([src], to: out, format: "heic", maxDimension: 100, quality: 0.8), 1)
        let result = out.appendingPathComponent("photo-lhfinder.heic")
        let source = try XCTUnwrap(CGImageSourceCreateWithURL(result as CFURL, nil))
        XCTAssertEqual(CGImageSourceGetType(source) as String?, UTType.heic.identifier)
        XCTAssertEqual(try pixelSize(result).0, 64)
    }

    func testUnreadableFilesAreSkippedAndNotCounted() throws {
        let bad = dir.appendingPathComponent("not-an-image.png")
        try "hello".write(to: bad, atomically: true, encoding: .utf8)
        let good = try makePNG("ok.png", width: 20, height: 20)
        XCTAssertEqual(try ImageConverter.convert([bad, good], to: out, format: "png", maxDimension: 100, quality: 0.8), 1)
    }
}
