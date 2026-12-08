import Foundation
import CoreGraphics
import AppKit
import ApplicationServices

public struct WindowEntry: Equatable, Hashable, Sendable {
    public let id: UInt32
    public let pid: Int32
    public let app: String
    public let title: String
    public let frame: CGRect
    public init(id: UInt32, pid: Int32, app: String, title: String, frame: CGRect) {
        self.id = id; self.pid = pid; self.app = app; self.title = title; self.frame = frame
    }
}

public struct AppWindows: Equatable, Sendable {
    public let pid: Int32
    public let app: String
    public let windows: [WindowEntry]
}

/// Lists normal on-screen windows (front to back) and groups them by app. Listing needs no permission;
/// window titles are only filled in when Screen Recording is granted.
public enum WindowCatalog {
    /// Pure: drops tiny windows and the excluded pid, then groups by app keeping front-to-back order of first appearance.
    public static func group(_ entries: [WindowEntry], excludingPID: Int32? = nil, minimumSize: CGFloat = 80) -> [AppWindows] {
        var order: [Int32] = []
        var byPID: [Int32: [WindowEntry]] = [:]
        for entry in entries where entry.pid != excludingPID && entry.frame.width >= minimumSize && entry.frame.height >= minimumSize {
            if byPID[entry.pid] == nil { order.append(entry.pid) }
            byPID[entry.pid, default: []].append(entry)
        }
        return order.map { AppWindows(pid: $0, app: byPID[$0]![0].app, windows: byPID[$0]!) }
    }

    /// Pure: the windows for the Dock icon whose title is `dockTitle` (case-insensitive).
    public static func windows(forDockTitle dockTitle: String, in groups: [AppWindows]) -> [WindowEntry] {
        groups.first { $0.app.caseInsensitiveCompare(dockTitle) == .orderedSame }?.windows ?? []
    }

    public static func current(excludingPID: Int32? = nil) -> [AppWindows] {
        let options: CGWindowListOption = [.optionOnScreenOnly, .excludeDesktopElements]
        guard let list = CGWindowListCopyWindowInfo(options, kCGNullWindowID) as? [[String: Any]] else { return [] }
        let entries: [WindowEntry] = list.compactMap { info in
            guard (info[kCGWindowLayer as String] as? Int) == 0,
                  let id = info[kCGWindowNumber as String] as? UInt32,
                  let pid = info[kCGWindowOwnerPID as String] as? Int32,
                  let bounds = info[kCGWindowBounds as String] as? [String: CGFloat],
                  let app = info[kCGWindowOwnerName as String] as? String else { return nil }
            let frame = CGRect(x: bounds["X"] ?? 0, y: bounds["Y"] ?? 0, width: bounds["Width"] ?? 0, height: bounds["Height"] ?? 0)
            return WindowEntry(id: id, pid: pid, app: app, title: info[kCGWindowName as String] as? String ?? "", frame: frame)
        }
        return group(entries, excludingPID: excludingPID)
    }
}

public enum WindowFocus {
    /// Brings the window to the front. Raising a specific window needs Accessibility; without it only the app is activated.
    @MainActor
    public static func focus(_ entry: WindowEntry) {
        NSRunningApplication(processIdentifier: entry.pid)?.activate()
        guard AXIsProcessTrusted() else { return }
        let app = AXUIElementCreateApplication(entry.pid)
        var value: CFTypeRef?
        guard AXUIElementCopyAttributeValue(app, kAXWindowsAttribute as CFString, &value) == .success,
              let windows = value as? [AXUIElement] else { return }
        let match = windows.first { window in
            var position: CFTypeRef?, title: CFTypeRef?
            var origin = CGPoint.zero
            if AXUIElementCopyAttributeValue(window, kAXPositionAttribute as CFString, &position) == .success, let position {
                AXValueGetValue(position as! AXValue, .cgPoint, &origin)
            }
            _ = AXUIElementCopyAttributeValue(window, kAXTitleAttribute as CFString, &title)
            let sameTitle = !entry.title.isEmpty && (title as? String) == entry.title
            return sameTitle || (abs(origin.x - entry.frame.minX) < 2 && abs(origin.y - entry.frame.minY) < 2)
        } ?? windows.first
        if let match {
            AXUIElementPerformAction(match, kAXRaiseAction as CFString)
        }
    }
}
