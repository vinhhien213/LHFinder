import XCTest
import AVFoundation
@testable import MediaTools

final class MediaConverterTests: XCTestCase {
    private var dir: URL!
    private let fm = FileManager.default

    override func setUpWithError() throws {
        dir = fm.temporaryDirectory.appendingPathComponent("lh-media-\(UUID().uuidString)")
        try fm.createDirectory(at: dir, withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws { try? fm.removeItem(at: dir) }

    private func makeWav(_ name: String) throws -> URL {
        let url = dir.appendingPathComponent(name)
        let format = AVAudioFormat(standardFormatWithSampleRate: 44100, channels: 1)!
        let file = try AVAudioFile(forWriting: url, settings: format.settings)
        let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: 44100)!
        buffer.frameLength = 44100
        for i in 0..<Int(buffer.frameLength) { buffer.floatChannelData![0][i] = sin(Float(i) * 0.05) * 0.3 }
        try file.write(from: buffer)
        return url
    }

    private func makeVideo(_ name: String) async throws -> URL {
        let url = dir.appendingPathComponent(name)
        let writer = try AVAssetWriter(outputURL: url, fileType: .mp4)
        let input = AVAssetWriterInput(mediaType: .video, outputSettings: [
            AVVideoCodecKey: AVVideoCodecType.h264, AVVideoWidthKey: 320, AVVideoHeightKey: 240])
        let adaptor = AVAssetWriterInputPixelBufferAdaptor(assetWriterInput: input, sourcePixelBufferAttributes: [
            kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32ARGB,
            kCVPixelBufferWidthKey as String: 320, kCVPixelBufferHeightKey as String: 240])
        writer.add(input)
        writer.startWriting()
        writer.startSession(atSourceTime: .zero)
        for frame in 0..<20 {
            while !input.isReadyForMoreMediaData { try await Task.sleep(nanoseconds: 5_000_000) }
            var buffer: CVPixelBuffer?
            CVPixelBufferCreate(nil, 320, 240, kCVPixelFormatType_32ARGB, nil, &buffer)
            adaptor.append(buffer!, withPresentationTime: CMTime(value: CMTimeValue(frame), timescale: 10))
        }
        input.markAsFinished()
        await writer.finishWriting()
        XCTAssertEqual(writer.status, .completed, "\(String(describing: writer.error))")
        return url
    }

    func testExtractAudioWritesAPlayableM4A() async throws {
        let out = dir.appendingPathComponent("out.m4a")
        try await MediaConverter.extractAudio(from: try makeWav("in.wav"), to: out)
        let duration = try await AVURLAsset(url: out).load(.duration).seconds
        XCTAssertEqual(duration, 1.0, accuracy: 0.2)
    }

    func testExistingOutputIsNeverOverwritten() async throws {
        let out = dir.appendingPathComponent("out.m4a")
        try "keep".write(to: out, atomically: true, encoding: .utf8)
        do { try await MediaConverter.extractAudio(from: try makeWav("in.wav"), to: out); XCTFail("expected outputExists") }
        catch { XCTAssertEqual(error as? MediaError, .outputExists) }
        XCTAssertEqual(try String(contentsOf: out, encoding: .utf8), "keep")
    }

    func testVideoWithoutAudioIsRefusedForExtraction() async throws {
        let video = try await makeVideo("v.mp4")
        do { try await MediaConverter.extractAudio(from: video, to: dir.appendingPathComponent("a.m4a")); XCTFail("expected noAudioTrack") }
        catch { XCTAssertEqual(error as? MediaError, .noAudioTrack) }
    }

    func testCompressVideoWritesAnMP4WithAVideoTrack() async throws {
        let video = try await makeVideo("v.mp4")
        let out = dir.appendingPathComponent("small.mp4")
        try await MediaConverter.compressVideo(video, to: out, quality: .low)
        let tracks = try await AVURLAsset(url: out).loadTracks(withMediaType: .video)
        XCTAssertEqual(tracks.count, 1)
    }

    func testNonMediaFilesAreRefused() async throws {
        let text = dir.appendingPathComponent("a.txt")
        try "x".write(to: text, atomically: true, encoding: .utf8)
        do { try await MediaConverter.compressVideo(text, to: dir.appendingPathComponent("o.mp4")); XCTFail("expected cannotOpen") }
        catch { XCTAssertEqual(error as? MediaError, .cannotOpen) }
        XCTAssertFalse(fm.fileExists(atPath: dir.appendingPathComponent("o.mp4").path))
    }
}
