import Foundation
import AppKit
import ScreenCaptureKit
import ImageIO
import UniformTypeIdentifiers

public enum ScreenCaptureError: Error, Equatable, LocalizedError {
    case permissionDenied, noDisplay, cannotWrite

    public var errorDescription: String? {
        switch self {
        case .permissionDenied: return "Chưa có quyền Ghi màn hình. Vào mục Quyền truy cập để cấp."
        case .noDisplay: return "Không tìm thấy màn hình để chụp."
        case .cannotWrite: return "Không lưu được ảnh chụp."
        }
    }
}

public struct WindowInfo: Equatable, Sendable {
    public let id: UInt32
    public let title: String
    public let app: String
}

public enum ScreenshotFile {
    /// "Screenshot 2026-12-08 at 14.03.22.png": sorts by time and has no characters Finder dislikes.
    public static func name(for date: Date, calendar: Calendar = .current) -> String {
        let c = calendar.dateComponents([.year, .month, .day, .hour, .minute, .second], from: date)
        return String(format: "Screenshot %04d-%02d-%02d at %02d.%02d.%02d.png",
                      c.year ?? 0, c.month ?? 0, c.day ?? 0, c.hour ?? 0, c.minute ?? 0, c.second ?? 0)
    }

    /// Writes a PNG and refuses to replace an existing file.
    public static func writePNG(_ image: CGImage, to url: URL) throws {
        guard !FileManager.default.fileExists(atPath: url.path),
              let destination = CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1, nil)
        else { throw ScreenCaptureError.cannotWrite }
        CGImageDestinationAddImage(destination, image, nil)
        guard CGImageDestinationFinalize(destination) else {
            try? FileManager.default.removeItem(at: url)
            throw ScreenCaptureError.cannotWrite
        }
    }
}

/// Screen capture through ScreenCaptureKit. Needs the Screen Recording permission, which
/// is checked first without showing a prompt; nothing is captured and nothing leaves the machine.
public enum ScreenCapture {
    public static func mainDisplay() async throws -> CGImage {
        guard CGPreflightScreenCaptureAccess() else { throw ScreenCaptureError.permissionDenied }
        let content = try await SCShareableContent.excludingDesktopWindows(false, onScreenWindowsOnly: true)
        guard let display = content.displays.first else { throw ScreenCaptureError.noDisplay }
        let config = SCStreamConfiguration()
        config.width = display.width * 2
        config.height = display.height * 2
        config.showsCursor = false
        return try await SCScreenshotManager.captureImage(contentFilter: SCContentFilter(display: display, excludingWindows: []), configuration: config)
    }

    public static func windows() async throws -> [WindowInfo] {
        guard CGPreflightScreenCaptureAccess() else { throw ScreenCaptureError.permissionDenied }
        let content = try await SCShareableContent.excludingDesktopWindows(true, onScreenWindowsOnly: true)
        return content.windows
            .filter { $0.windowLayer == 0 && ($0.title?.isEmpty == false) }
            .map { WindowInfo(id: $0.windowID, title: $0.title ?? "", app: $0.owningApplication?.applicationName ?? "") }
    }

    public static func window(id: UInt32) async throws -> CGImage {
        guard CGPreflightScreenCaptureAccess() else { throw ScreenCaptureError.permissionDenied }
        let content = try await SCShareableContent.excludingDesktopWindows(true, onScreenWindowsOnly: true)
        guard let window = content.windows.first(where: { $0.windowID == id }) else { throw ScreenCaptureError.noDisplay }
        let config = SCStreamConfiguration()
        config.width = Int(window.frame.width * 2)
        config.height = Int(window.frame.height * 2)
        return try await SCScreenshotManager.captureImage(contentFilter: SCContentFilter(desktopIndependentWindow: window), configuration: config)
    }
}
