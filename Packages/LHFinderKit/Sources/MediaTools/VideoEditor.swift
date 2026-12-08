import Foundation
import AVFoundation
import ImageIO
import UniformTypeIdentifiers

public enum VideoCodec: Sendable { case h264, hevc }

/// Trim, change speed, and export a video as MP4 (H.264 or HEVC) or as an animated GIF. Writes a new file only.
public enum VideoEditor {
    public static let speedRange: ClosedRange<Double> = 0.25...8

    /// - Parameters:
    ///   - start, end: seconds; `end` nil means the end of the video.
    ///   - speed: 1 is normal, 2 is twice as fast.
    public static func export(_ input: URL, to output: URL, start: Double = 0, end: Double? = nil,
                              speed: Double = 1, codec: VideoCodec = .h264) async throws {
        let asset = AVURLAsset(url: input)
        guard let total = try? await asset.load(.duration).seconds, total.isFinite, total > 0 else { throw MediaError.cannotOpen }
        let range = try resolve(start: start, end: end, total: total)
        guard speedRange.contains(speed) else { throw MediaError.invalidRange }

        let composition = AVMutableComposition()
        let timeRange = CMTimeRange(start: CMTime(seconds: range.lowerBound, preferredTimescale: 600),
                                    end: CMTime(seconds: range.upperBound, preferredTimescale: 600))
        try await composition.insertTimeRange(timeRange, of: asset, at: .zero)
        if speed != 1 {
            let length = CMTimeRange(start: .zero, duration: timeRange.duration)
            composition.scaleTimeRange(length, toDuration: CMTime(seconds: timeRange.duration.seconds / speed, preferredTimescale: 600))
        }
        let preset = codec == .hevc ? AVAssetExportPresetHEVCHighestQuality : AVAssetExportPresetHighestQuality
        try await MediaConverter.export(composition, preset: preset, type: .mp4, to: output)
    }

    /// Animated GIF of the range. At most `maxFrames` frames; wide videos are scaled down to `maxWidth`.
    public static func exportGIF(_ input: URL, to output: URL, start: Double = 0, end: Double? = nil,
                                 framesPerSecond: Double = 10, maxWidth: CGFloat = 480, maxFrames: Int = 300) async throws {
        guard !FileManager.default.fileExists(atPath: output.path) else { throw MediaError.outputExists }
        let asset = AVURLAsset(url: input)
        guard let total = try? await asset.load(.duration).seconds, total.isFinite, total > 0 else { throw MediaError.cannotOpen }
        let range = try resolve(start: start, end: end, total: total)
        guard framesPerSecond >= 1, framesPerSecond <= 30 else { throw MediaError.invalidRange }

        let count = min(maxFrames, max(1, Int(((range.upperBound - range.lowerBound) * framesPerSecond).rounded())))
        let step = (range.upperBound - range.lowerBound) / Double(count)
        let generator = AVAssetImageGenerator(asset: asset)
        generator.appliesPreferredTrackTransform = true
        generator.maximumSize = CGSize(width: maxWidth, height: maxWidth * 4)   // width-bounded; height follows the aspect ratio
        generator.requestedTimeToleranceBefore = .zero
        generator.requestedTimeToleranceAfter = .zero

        guard let destination = CGImageDestinationCreateWithURL(output as CFURL, UTType.gif.identifier as CFString, count, nil) else { throw MediaError.unsupported }
        CGImageDestinationSetProperties(destination, [kCGImagePropertyGIFDictionary: [kCGImagePropertyGIFLoopCount: 0]] as CFDictionary)
        let frameProperties = [kCGImagePropertyGIFDictionary: [kCGImagePropertyGIFDelayTime: step]] as CFDictionary
        do {
            for index in 0..<count {
                let time = CMTime(seconds: min(range.lowerBound + step * Double(index), total - 0.001), preferredTimescale: 600)
                let image = try await generator.image(at: time).image
                CGImageDestinationAddImage(destination, image, frameProperties)
            }
        } catch {
            throw MediaError.exportFailed(error.localizedDescription)
        }
        guard CGImageDestinationFinalize(destination) else {
            try? FileManager.default.removeItem(at: output)
            throw MediaError.exportFailed("không ghi được GIF")
        }
    }

    private static func resolve(start: Double, end: Double?, total: Double) throws -> ClosedRange<Double> {
        let finish = min(end ?? total, total)
        guard start >= 0, start.isFinite, finish.isFinite, finish - start >= 0.1 else { throw MediaError.invalidRange }
        return start...finish
    }
}
