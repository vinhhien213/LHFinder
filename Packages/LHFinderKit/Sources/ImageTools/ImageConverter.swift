import AppKit
import Foundation
import ImageIO
import UniformTypeIdentifiers

/// Batch image export. Originals are never modified; outputs are new files.
/// Moved unchanged from the MVP's `Tools.convertImages` (behavior fixes come in later commits).
public enum ImageConverter {
    /// - Parameters:
    ///   - format: "jpeg", "heic" or anything else for PNG. HEIC needs an encoder on this Mac; images are skipped if there is none.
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
            let data = format == "heic"
                ? heicData(bitmap, quality: quality)
                : bitmap.representation(using: isJPEG ? .jpeg : .png, properties: [.compressionFactor: NSNumber(value: quality)])
            guard let data else { continue }
            let ext = format == "heic" ? "heic" : (isJPEG ? "jpg" : "png")
            var output = folder.appendingPathComponent(
                url.deletingPathExtension().lastPathComponent + "-lhfinder.\(ext)")
            var suffix = 2
            while FileManager.default.fileExists(atPath: output.path) {
                output = folder.appendingPathComponent(
                    url.deletingPathExtension().lastPathComponent + "-lhfinder-\(suffix).\(ext)")
                suffix += 1
            }
            try data.write(to: output)
            count += 1
        }
        return count
    }

    /// Whether this Mac can write HEIC files.
    public static var canWriteHEIC: Bool {
        (CGImageDestinationCopyTypeIdentifiers() as? [String] ?? []).contains(UTType.heic.identifier)
    }

    private static func heicData(_ bitmap: NSBitmapImageRep, quality: Double) -> Data? {
        guard let image = bitmap.cgImage else { return nil }
        let data = NSMutableData()
        guard let destination = CGImageDestinationCreateWithData(data, UTType.heic.identifier as CFString, 1, nil) else { return nil }
        CGImageDestinationAddImage(destination, image, [kCGImageDestinationLossyCompressionQuality: quality] as CFDictionary)
        return CGImageDestinationFinalize(destination) ? data as Data : nil
    }
}
