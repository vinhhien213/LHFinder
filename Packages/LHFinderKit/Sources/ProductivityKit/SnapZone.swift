import Foundation
import CoreGraphics

/// Which layout a window should snap to when the pointer is released near a screen edge.
public enum SnapZone {
    /// `point` and `area` use the same coordinates (top-left origin). `margin` is the edge band width
    /// and `corner` the length of a corner zone. Returns nil in the middle of the screen.
    public static func layout(at point: CGPoint, in area: CGRect, margin: CGFloat = 8, corner: CGFloat = 80) -> WindowLayout? {
        guard area.insetBy(dx: -1, dy: -1).contains(point) else { return nil }
        let left = point.x - area.minX <= margin, right = area.maxX - point.x <= margin
        let top = point.y - area.minY <= margin, bottom = area.maxY - point.y <= margin
        let nearTopEnd = point.y - area.minY <= corner, nearBottomEnd = area.maxY - point.y <= corner
        let nearLeftEnd = point.x - area.minX <= corner, nearRightEnd = area.maxX - point.x <= corner
        if left && nearTopEnd { return .topLeft }
        if left && nearBottomEnd { return .bottomLeft }
        if right && nearTopEnd { return .topRight }
        if right && nearBottomEnd { return .bottomRight }
        if top && nearLeftEnd { return .topLeft }
        if top && nearRightEnd { return .topRight }
        if bottom && nearLeftEnd { return .bottomLeft }
        if bottom && nearRightEnd { return .bottomRight }
        if left { return .leftHalf }
        if right { return .rightHalf }
        if top { return .maximize }
        if bottom { return .bottomHalf }
        return nil
    }
}
