import XCTest
import AVFoundation
import ImageIO
@testable import MediaTools

final class VideoEditorTests: XCTestCase {
    private var dir: URL!
    private let fm = FileManager.default

    override func setUpWithError() throws {
        dir = fm.temporaryDirectory.appendingPathComponent("lh-vedit-\(UUID().uuidString)")
        try fm.createDirectory(at: dir, withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws { try? fm.removeItem(at: dir) }

    /// A 4 second, 160x120 video at 10 fps whose colour changes every frame.
    private func makeVideo() async throws -> URL {
        let url = dir.appendingPathComponent("in.mp4")
        let writer = try AVAssetWriter(outputURL: url, fileType: .mp4)
        let input = AVAssetWriterInput(mediaType: .video, outputSettings: [AVVideoCodecKey: AVVideoCodecType.h264, AVVideoWidthKey: 160, AVVideoHeightKey: 120])
        let adaptor = AVAssetWriterInputPixelBufferAdaptor(assetWriterInput: input, sourcePixelBufferAttributes: [
            kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA, kCVPixelBufferWidthKey as String: 160, kCVPixelBufferHeightKey as String: 120])
        writer.add(input)
        writer.startWriting()
        writer.startSession(atSourceTime: .zero)
        for frame in 0..<40 {
            while !input.isReadyForMoreMediaData { try await Task.sleep(nanoseconds: 5_000_000) }
            var buffer: CVPixelBuffer?
            CVPixelBufferCreate(nil, 160, 120, kCVPixelFormatType_32BGRA, nil, &buffer)
            CVPixelBufferLockBaseAddress(buffer!, [])
            memset(CVPixelBufferGetBaseAddress(buffer!), Int32(frame * 6), CVPixelBufferGetDataSize(buffer!))
            CVPixelBufferUnlockBaseAddress(buffer!, [])
            adaptor.append(buffer!, withPresentationTime: CMTime(value: CMTimeValue(frame), timescale: 10))
        }
        input.markAsFinished()
        await writer.finishWriting()
        XCTAssertEqual(writer.status, .completed)
        return url
    }

    private func duration(_ url: URL) async throws -> Double { try await AVURLAsset(url: url).load(.duration).seconds }

    func testTrimKeepsOnlyTheChosenRange() async throws {
        let out = dir.appendingPathComponent("trim.mp4")
        try await VideoEditor.export(try await makeVideo(), to: out, start: 1, end: 3)
        let d = try await duration(out)
        XCTAssertEqual(d, 2.0, accuracy: 0.3)
    }

    func testDoubleSpeedHalvesTheDuration() async throws {
        let out = dir.appendingPathComponent("fast.mp4")
        try await VideoEditor.export(try await makeVideo(), to: out, speed: 2)
        let d = try await duration(out)
        XCTAssertEqual(d, 2.0, accuracy: 0.3)
    }

    func testHEVCExportProducesAVideoTrack() async throws {
        let out = dir.appendingPathComponent("hevc.mp4")
        try await VideoEditor.export(try await makeVideo(), to: out, end: 1, codec: .hevc)
        let tracks = try await AVURLAsset(url: out).loadTracks(withMediaType: .video)
        XCTAssertEqual(tracks.count, 1)
    }

    func testGIFHasTheExpectedFramesAndSize() async throws {
        let out = dir.appendingPathComponent("a.gif")
        try await VideoEditor.exportGIF(try await makeVideo(), to: out, start: 0, end: 2, framesPerSecond: 5, maxWidth: 80)
        let source = try XCTUnwrap(CGImageSourceCreateWithURL(out as CFURL, nil))
        XCTAssertEqual(CGImageSourceGetCount(source), 10)
        let first = try XCTUnwrap(CGImageSourceCreateImageAtIndex(source, 0, nil))
        XCTAssertLessThanOrEqual(first.width, 80)
        XCTAssertTrue(String(decoding: try Data(contentsOf: out).prefix(3), as: UTF8.self) == "GIF")
        let gif = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any]
        let delay = (gif?[kCGImagePropertyGIFDictionary] as? [CFString: Any])?[kCGImagePropertyGIFDelayTime] as? Double
        XCTAssertEqual(delay ?? 0, 0.2, accuracy: 0.02, "5 frames per second means 0.2 s per frame")
    }

    func testBadRangesSpeedsAndExistingOutputsAreRefused() async throws {
        let video = try await makeVideo()
        let out = dir.appendingPathComponent("o.mp4")
        for (start, end, speed) in [(-1.0, nil, 1.0), (3.0, 2.0, 1.0), (0.0, nil, 0.0), (0.0, nil, 20.0), (3.95, nil, 1.0)] as [(Double, Double?, Double)] {
            do { try await VideoEditor.export(video, to: out, start: start, end: end, speed: speed); XCTFail("expected invalidRange for \(start) \(String(describing: end)) \(speed)") }
            catch { XCTAssertEqual(error as? MediaError, .invalidRange) }
        }
        try "keep".write(to: out, atomically: true, encoding: .utf8)
        do { try await VideoEditor.export(video, to: out); XCTFail("expected outputExists") }
        catch { XCTAssertEqual(error as? MediaError, .outputExists) }
        do { try await VideoEditor.exportGIF(video, to: out); XCTFail("expected outputExists") }
        catch { XCTAssertEqual(error as? MediaError, .outputExists) }
        XCTAssertFalse(fm.fileExists(atPath: dir.appendingPathComponent("never.gif").path))
    }
}
