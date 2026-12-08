import Foundation
import CoreGraphics

/// Joins screenshots taken while scrolling into one tall image. It finds how many rows the
/// bottom of one frame shares with the top of the next and drops the duplicate rows.
public enum ScrollStitcher {
    /// - Returns: the stitched image, or nil if there are no frames or the widths differ.
    /// Frames with no detectable overlap are simply appended below the previous one.
    public static func stitch(_ frames: [CGImage]) -> CGImage? {
        guard var result = frames.first else { return nil }
        for next in frames.dropFirst() {
            guard next.width == result.width,
                  let a = rows(result), let b = rows(next) else { return nil }
            let overlap = overlapRows(a, b)
            guard let joined = join(top: result, bottom: next, overlap: overlap) else { return nil }
            result = joined
        }
        return result
    }

    /// Number of rows at the end of `a` equal to the same number of rows at the start of `b` (0 if none).
    /// Requires at least 8 rows so a blank band is not mistaken for overlap.
    static func overlapRows(_ a: [[UInt8]], _ b: [[UInt8]]) -> Int {
        let minimum = 8
        let limit = min(a.count, b.count)
        guard limit >= minimum else { return 0 }
        for count in stride(from: limit, through: minimum, by: -1) where a[(a.count - count)...].elementsEqual(b[..<count]) {
            return count
        }
        return 0
    }

    private static func rows(_ image: CGImage) -> [[UInt8]]? {
        let width = image.width, height = image.height
        var data = [UInt8](repeating: 0, count: width * height * 4)
        guard let context = CGContext(data: &data, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width * 4,
                                      space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
        else { return nil }
        context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
        // Bitmap context memory starts at the top row of the picture.
        return (0..<height).map { Array(data[($0 * width * 4)..<(($0 + 1) * width * 4)]) }
    }

    private static func join(top: CGImage, bottom: CGImage, overlap: Int) -> CGImage? {
        let width = top.width, height = top.height + bottom.height - overlap
        guard let context = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
                                      space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
        else { return nil }
        // Bottom-up coordinates: the top frame sits at the top of the canvas.
        context.draw(top, in: CGRect(x: 0, y: height - top.height, width: width, height: top.height))
        context.draw(bottom, in: CGRect(x: 0, y: 0, width: width, height: bottom.height))
        return context.makeImage()
    }
}
