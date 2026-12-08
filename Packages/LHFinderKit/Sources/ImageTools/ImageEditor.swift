import Foundation
import CoreGraphics
import ImageIO
import UniformTypeIdentifiers

public enum ImageEditError: Error, Equatable, LocalizedError {
    case cannotOpen, cannotWrite, outputExists, emptyCrop

    public var errorDescription: String? {
        switch self {
        case .cannotOpen: return "Không mở được ảnh."
        case .cannotWrite: return "Không lưu được ảnh."
        case .outputExists: return "File đích đã tồn tại; chọn tên khác."
        case .emptyCrop: return "Vùng cắt nằm ngoài ảnh hoặc quá nhỏ."
        }
    }
}

public enum ImageEdit: Equatable, Sendable {
    case rotateLeft, rotateRight, flipHorizontal, flipVertical
    /// Rectangle in pixels, origin at the top-left.
    case crop(CGRect)
}

/// Rotate, flip and crop. Always writes a new file (PNG or JPEG by the output extension); the input is never touched.
public enum ImageEditor {
    public static func apply(_ edits: [ImageEdit], to input: URL, output: URL) throws {
        guard !FileManager.default.fileExists(atPath: output.path) else { throw ImageEditError.outputExists }
        guard let source = CGImageSourceCreateWithURL(input as CFURL, nil),
              var image = CGImageSourceCreateImageAtIndex(source, 0, [kCGImageSourceShouldCacheImmediately: true] as CFDictionary)
        else { throw ImageEditError.cannotOpen }
        for edit in edits { image = try apply(edit, to: image) }
        let type = ["jpg", "jpeg"].contains(output.pathExtension.lowercased()) ? UTType.jpeg : UTType.png
        guard let destination = CGImageDestinationCreateWithURL(output as CFURL, type.identifier as CFString, 1, nil) else { throw ImageEditError.cannotWrite }
        CGImageDestinationAddImage(destination, image, [kCGImageDestinationLossyCompressionQuality: 0.92] as CFDictionary)
        guard CGImageDestinationFinalize(destination) else {
            try? FileManager.default.removeItem(at: output)
            throw ImageEditError.cannotWrite
        }
    }

    static func apply(_ edit: ImageEdit, to image: CGImage) throws -> CGImage {
        let w = image.width, h = image.height
        switch edit {
        case .crop(let rect):
            let bounds = rect.intersection(CGRect(x: 0, y: 0, width: w, height: h)).integral
            guard bounds.width >= 1, bounds.height >= 1, let cropped = image.cropping(to: bounds) else { throw ImageEditError.emptyCrop }
            return cropped
        case .rotateLeft, .rotateRight:
            return try draw(image, width: h, height: w) { context in
                if edit == .rotateLeft { context.translateBy(x: CGFloat(h), y: 0); context.rotate(by: .pi / 2) }
                else { context.translateBy(x: 0, y: CGFloat(w)); context.rotate(by: -.pi / 2) }
                // The context is bottom-up, so +90 degrees here is counter-clockwise on screen (rotate left).
            }
        case .flipHorizontal:
            return try draw(image, width: w, height: h) { $0.translateBy(x: CGFloat(w), y: 0); $0.scaleBy(x: -1, y: 1) }
        case .flipVertical:
            return try draw(image, width: w, height: h) { $0.translateBy(x: 0, y: CGFloat(h)); $0.scaleBy(x: 1, y: -1) }
        }
    }

    private static func draw(_ image: CGImage, width: Int, height: Int, transform: (CGContext) -> Void) throws -> CGImage {
        guard let context = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
                                      space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
        else { throw ImageEditError.cannotWrite }
        transform(context)
        context.draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height))
        guard let result = context.makeImage() else { throw ImageEditError.cannotWrite }
        return result
    }
}
