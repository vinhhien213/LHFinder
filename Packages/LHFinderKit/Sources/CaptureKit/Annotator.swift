import Foundation
import CoreGraphics
import CoreImage
import AppKit

/// One mark drawn on a screenshot. Coordinates are in image pixels with the origin at the top-left.
public enum Annotation: Equatable, Sendable {
    case rectangle(CGRect)
    case highlight(CGRect)
    case blur(CGRect)
    case arrow(from: CGPoint, to: CGPoint)
    case text(String, at: CGPoint)
}

/// Draws annotations onto a copy of the image; the source is never changed.
public enum Annotator {
    public static func render(_ image: CGImage, _ annotations: [Annotation], color: CGColor = CGColor(red: 1, green: 0.2, blue: 0.2, alpha: 1)) -> CGImage? {
        let width = image.width, height = image.height
        guard let context = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
                                      space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
        else { return nil }
        let full = CGRect(x: 0, y: 0, width: width, height: height)
        context.draw(image, in: full)
        // Flip so annotations use top-left coordinates.
        context.translateBy(x: 0, y: CGFloat(height))
        context.scaleBy(x: 1, y: -1)
        let line = max(3, CGFloat(min(width, height)) / 300)
        context.setStrokeColor(color)
        context.setLineWidth(line)
        context.setLineCap(.round)

        for annotation in annotations {
            switch annotation {
            case .rectangle(let rect):
                context.stroke(rect.standardized)
            case .highlight(let rect):
                context.setFillColor(CGColor(red: 1, green: 0.9, blue: 0, alpha: 0.4))
                context.fill(rect.standardized)
            case .blur(let rect):
                pixelate(image, rect: rect.standardized, in: context, height: height)
            case .arrow(let from, let to):
                drawArrow(context, from: from, to: to, line: line)
            case .text(let string, let point):
                drawText(context, string, at: point, size: max(18, CGFloat(min(width, height)) / 28), color: color)
            }
        }
        return context.makeImage()
    }

    private static func drawArrow(_ context: CGContext, from: CGPoint, to: CGPoint, line: CGFloat) {
        let angle = atan2(to.y - from.y, to.x - from.x), head = line * 5
        context.move(to: from)
        context.addLine(to: to)
        for side in [CGFloat.pi * 5 / 6, -CGFloat.pi * 5 / 6] {
            context.move(to: to)
            context.addLine(to: CGPoint(x: to.x + head * cos(angle + side), y: to.y + head * sin(angle + side)))
        }
        context.strokePath()
    }

    private static func drawText(_ context: CGContext, _ string: String, at point: CGPoint, size: CGFloat, color: CGColor) {
        context.saveGState()
        // Text draws upright in the flipped space.
        context.translateBy(x: point.x, y: point.y)
        context.scaleBy(x: 1, y: -1)
        let attributed = NSAttributedString(string: string, attributes: [
            .font: NSFont.boldSystemFont(ofSize: size), .foregroundColor: NSColor(cgColor: color) ?? .red])
        let ctLine = CTLineCreateWithAttributedString(attributed)
        context.textPosition = .zero
        CTLineDraw(ctLine, context)
        context.restoreGState()
    }

    /// Replaces the area with large blocks so the content cannot be read back.
    private static func pixelate(_ image: CGImage, rect: CGRect, in context: CGContext, height: Int) {
        let bounds = rect.intersection(CGRect(x: 0, y: 0, width: image.width, height: image.height)).integral
        guard bounds.width >= 1, bounds.height >= 1,
              let crop = image.cropping(to: bounds) else { return }   // cropping uses top-left coordinates
        let block = max(8, Int(max(bounds.width, bounds.height) / 12))
        let smallSize = (width: max(1, Int(bounds.width) / block), height: max(1, Int(bounds.height) / block))
        guard let small = CGContext(data: nil, width: smallSize.width, height: smallSize.height, bitsPerComponent: 8, bytesPerRow: 0,
                                    space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
        else { return }
        small.interpolationQuality = .medium
        small.draw(crop, in: CGRect(x: 0, y: 0, width: smallSize.width, height: smallSize.height))
        guard let reduced = small.makeImage() else { return }
        context.saveGState()
        context.interpolationQuality = .none
        context.translateBy(x: bounds.minX, y: bounds.maxY)
        context.scaleBy(x: 1, y: -1)
        context.draw(reduced, in: CGRect(x: 0, y: 0, width: bounds.width, height: bounds.height))
        context.restoreGState()
    }
}
