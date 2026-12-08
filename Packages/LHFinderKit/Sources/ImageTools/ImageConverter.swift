import AppKit
import Foundation

/// Batch image export. Originals are never modified; outputs are new files.
/// Moved unchanged from the MVP's `Tools.convertImages` (behavior fixes come in later commits).
public enum ImageConverter {
    /// - Parameters:
    ///   - format: "jpeg" or anything else for PNG.
    ///   - maxDimension: longest side in points; larger images are scaled down, smaller ones are kept.
    ///   - quality: 0...1 compression factor.
    /// - Returns: how many images were written. Unreadable files are skipped.
    public static func convert(_ urls: [URL], to folder: URL, format: String,
                               maxDimension: Int, quality: Double) throws -> Int {
        var count = 0
        for url in urls {
            guard let image = NSImage(contentsOf: url) else { continue }
            let original = image.size
            let longest = max(original.width, original.height)
            let scale = longest > CGFloat(maxDimension) ? CGFloat(maxDimension) / longest : 1
            let size = NSSize(width: max(1, original.width * scale),
                              height: max(1, original.height * scale))
            let resized = NSImage(size: size, flipped: false) { rect in
                image.draw(in: rect)
                return true
            }
            guard let tiff = resized.tiffRepresentation,
                  let bitmap = NSBitmapImageRep(data: tiff) else { continue }
            let isJPEG = format == "jpeg"
            let data = bitmap.representation(
                using: isJPEG ? .jpeg : .png,
                properties: [.compressionFactor: NSNumber(value: quality)]
            )
            guard let data else { continue }
            let ext = isJPEG ? "jpg" : "png"
            var output = folder.appendingPathComponent(
                url.deletingPathExtension().lastPathComponent + "-finderlab.\(ext)")
            var suffix = 2
            while FileManager.default.fileExists(atPath: output.path) {
                output = folder.appendingPathComponent(
                    url.deletingPathExtension().lastPathComponent + "-finderlab-\(suffix).\(ext)")
                suffix += 1
            }
            try data.write(to: output)
            count += 1
        }
        return count
    }
}
