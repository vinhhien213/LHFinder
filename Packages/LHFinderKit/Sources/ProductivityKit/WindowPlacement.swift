import Foundation
import CoreGraphics
import ApplicationServices
import AppKit

/// Where a window goes on the screen it is on. Pure geometry: `frame(in:)` has no side effects.
public enum WindowLayout: String, CaseIterable, Sendable {
    case leftHalf, rightHalf, topHalf, bottomHalf
    case topLeft, topRight, bottomLeft, bottomRight
    case leftThird, centerThird, rightThird
    case maximize, center

    /// `area` is the usable screen area with the origin at the top-left (the Accessibility coordinate system).
    /// `current` is only used by `center`, which keeps the window size.
    public func frame(in area: CGRect, current: CGSize = .zero) -> CGRect {
        let w = area.width, h = area.height, x = area.minX, y = area.minY
        switch self {
        case .leftHalf: return CGRect(x: x, y: y, width: w / 2, height: h)
        case .rightHalf: return CGRect(x: x + w / 2, y: y, width: w / 2, height: h)
        case .topHalf: return CGRect(x: x, y: y, width: w, height: h / 2)
        case .bottomHalf: return CGRect(x: x, y: y + h / 2, width: w, height: h / 2)
        case .topLeft: return CGRect(x: x, y: y, width: w / 2, height: h / 2)
        case .topRight: return CGRect(x: x + w / 2, y: y, width: w / 2, height: h / 2)
        case .bottomLeft: return CGRect(x: x, y: y + h / 2, width: w / 2, height: h / 2)
        case .bottomRight: return CGRect(x: x + w / 2, y: y + h / 2, width: w / 2, height: h / 2)
        case .leftThird: return CGRect(x: x, y: y, width: w / 3, height: h)
        case .centerThird: return CGRect(x: x + w / 3, y: y, width: w / 3, height: h)
        case .rightThird: return CGRect(x: x + 2 * w / 3, y: y, width: w / 3, height: h)
        case .maximize: return area
        case .center:
            let size = CGSize(width: min(current.width, w), height: min(current.height, h))
            return CGRect(x: x + (w - size.width) / 2, y: y + (h - size.height) / 2, width: size.width, height: size.height)
        }
    }
}

public enum WindowPlacementError: Error, Equatable, LocalizedError {
    case notTrusted, noWindow, failed

    public var errorDescription: String? {
        switch self {
        case .notTrusted: return "Chưa có quyền Trợ năng. Vào mục Quyền truy cập để cấp."
        case .noWindow: return "Không có cửa sổ nào đang ở phía trước."
        case .failed: return "Không di chuyển được cửa sổ này."
        }
    }
}

/// Moves the frontmost window of another app through the Accessibility API.
public enum WindowMover {
    @MainActor
    public static func place(_ layout: WindowLayout) throws {
        guard AXIsProcessTrusted() else { throw WindowPlacementError.notTrusted }
        guard let app = NSWorkspace.shared.frontmostApplication,
              app.processIdentifier != ProcessInfo.processInfo.processIdentifier else { throw WindowPlacementError.noWindow }
        let element = AXUIElementCreateApplication(app.processIdentifier)
        var value: CFTypeRef?
        guard AXUIElementCopyAttributeValue(element, kAXFocusedWindowAttribute as CFString, &value) == .success,
              let window = value else { throw WindowPlacementError.noWindow }
        let windowElement = window as! AXUIElement

        var origin = CGPoint.zero, size = CGSize.zero
        var posRef: CFTypeRef?, sizeRef: CFTypeRef?
        if AXUIElementCopyAttributeValue(windowElement, kAXPositionAttribute as CFString, &posRef) == .success, let posRef {
            AXValueGetValue(posRef as! AXValue, .cgPoint, &origin)
        }
        if AXUIElementCopyAttributeValue(windowElement, kAXSizeAttribute as CFString, &sizeRef) == .success, let sizeRef {
            AXValueGetValue(sizeRef as! AXValue, .cgSize, &size)
        }
        let area = visibleArea(containing: CGRect(origin: origin, size: size))
        let target = layout.frame(in: area, current: size)
        var newSize = target.size, newOrigin = target.origin
        guard let sizeValue = AXValueCreate(.cgSize, &newSize), let posValue = AXValueCreate(.cgPoint, &newOrigin),
              AXUIElementSetAttributeValue(windowElement, kAXSizeAttribute as CFString, sizeValue) == .success,
              AXUIElementSetAttributeValue(windowElement, kAXPositionAttribute as CFString, posValue) == .success
        else { throw WindowPlacementError.failed }
    }

    /// Usable area (no menu bar or Dock) of the screen holding most of `windowFrame`, converted to
    /// top-left coordinates relative to the primary screen.
    @MainActor
    public static func visibleArea(containing windowFrame: CGRect) -> CGRect {
        let primaryHeight = NSScreen.screens.first?.frame.height ?? 0
        func topLeft(_ rect: CGRect) -> CGRect {
            CGRect(x: rect.minX, y: primaryHeight - rect.maxY, width: rect.width, height: rect.height)
        }
        let best = NSScreen.screens.max { a, b in
            topLeft(a.frame).intersection(windowFrame).area < topLeft(b.frame).intersection(windowFrame).area
        } ?? NSScreen.main
        return topLeft(best?.visibleFrame ?? CGRect(x: 0, y: 0, width: 1440, height: 900))
    }
}

private extension CGRect {
    var area: CGFloat { isNull ? 0 : width * height }
}
