import AppKit
import Foundation
import ImageIO
import UniformTypeIdentifiers

public enum ImageConvertError: Error, Equatable, LocalizedError {
    case helperMissing, helperFailed

    public var errorDescription: String? {
        switch self {
        case .helperMissing: return "Không tìm thấy công cụ WebP đi kèm app."
        case .helperFailed: return "Công cụ WebP báo lỗi khi mã hóa ảnh."
        }
    }
}

/// Batch image export. Originals are never modified; outputs are new files.
/// Moved unchanged from the MVP's `Tools.convertImages` (behavior fixes come in later commits).
public enum ImageConverter {
    /// - Parameters:
    ///   - format: "jpeg", "heic" or anything else for PNG. HEIC needs an encoder on this Mac; images are skipped if there is none.
    ///   - maxDimension: longest side in points; larger images are scaled down, smaller ones are kept.
    ///   - quality: 0...1 compression factor.
    /// - Returns: how many images were written. Unreadable files are skipped.
    ///   - webpTool: path of the bundled `cwebp`; required when `format` is "webp".
    public static func convert(_ urls: [URL], to folder: URL, format: String,
                               maxDimension: Int, quality: Double, webpTool: URL? = nil) throws -> Int {
        if format == "webp", webpTool == nil { throw ImageConvertError.helperMissing }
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
            let isWebP = format == "webp"
            let data = format == "heic"
                ? heicData(bitmap, quality: quality)
                : bitmap.representation(using: isJPEG ? .jpeg : .png, properties: [.compressionFactor: NSNumber(value: quality)])
            guard let data else { continue }
            let ext = format == "heic" ? "heic" : (isJPEG ? "jpg" : (isWebP ? "webp" : "png"))
            var output = folder.appendingPathComponent(
                url.deletingPathExtension().lastPathComponent + "-lhfinder.\(ext)")
            var suffix = 2
            while FileManager.default.fileExists(atPath: output.path) {
                output = folder.appendingPathComponent(
                    url.deletingPathExtension().lastPathComponent + "-lhfinder-\(suffix).\(ext)")
                suffix += 1
            }
            if isWebP, let webpTool {
                guard (try? encodeWebP(pngData: data, to: output, quality: quality, tool: webpTool)) != nil else { continue }
            } else {
                try data.write(to: output)
            }
            count += 1
        }
        return count
    }

    /// PNG data to a WebP file through `cwebp`. The input goes through a temporary file that is always removed.
    static func encodeWebP(pngData: Data, to output: URL, quality: Double, tool: URL) throws {
        let temp = FileManager.default.temporaryDirectory.appendingPathComponent("lh-webp-\(UUID().uuidString).png")
        try pngData.write(to: temp)
        defer { try? FileManager.default.removeItem(at: temp) }
        let process = Process()
        process.executableURL = tool
        process.arguments = ["-quiet", "-q", String(Int((min(1, max(0, quality)) * 100).rounded())), temp.path, "-o", output.path]
        process.standardOutput = FileHandle.nullDevice
        process.standardError = FileHandle.nullDevice
        try process.run()
        process.waitUntilExit()
        guard process.terminationStatus == 0 else {
            try? FileManager.default.removeItem(at: output)
            throw ImageConvertError.helperFailed
        }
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
