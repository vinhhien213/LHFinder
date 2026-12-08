import Foundation
import AppKit
import CaptureKit

/// Screenshot and screen-text flow. Files are written to a folder the user picked; nothing is uploaded.
@MainActor
final class CaptureModel: ObservableObject {
    @Published var windows: [WindowInfo] = []
    @Published var selectedWindow: UInt32?
    @Published var busy = false
    @Published var message = "Chụp xong ảnh sẽ lưu vào thư mục Ảnh (Pictures) và hiện ở đây."
    @Published var lastShot: URL?
    @Published var recognizedText = ""

    private static var folder: URL {
        FileManager.default.urls(for: .picturesDirectory, in: .userDomainMask).first ?? FileManager.default.temporaryDirectory
    }

    func refreshWindows() {
        run { self.windows = try await ScreenCapture.windows() }
    }

    func captureScreen() { capture { try await ScreenCapture.mainDisplay() } }

    func captureSelectedWindow() {
        guard let id = selectedWindow else { return }
        capture { try await ScreenCapture.window(id: id) }
    }

    /// Captures the screen, reads its text on device, and puts the text on the clipboard.
    func copyTextFromScreen() {
        run {
            let image = try await ScreenCapture.mainDisplay()
            let temp = FileManager.default.temporaryDirectory.appendingPathComponent("lh-ocr-\(UUID().uuidString).png")
            defer { try? FileManager.default.removeItem(at: temp) }
            try ScreenshotFile.writePNG(image, to: temp)
            self.recognizedText = try TextRecognizer.recognize(temp)
            if self.recognizedText.isEmpty {
                self.message = "Không thấy chữ nào trên màn hình."
            } else {
                NSPasteboard.general.clearContents()
                NSPasteboard.general.setString(self.recognizedText, forType: .string)
                self.message = "Đã chép \(self.recognizedText.count) ký tự vào clipboard."
            }
        }
    }

    private func capture(_ take: @escaping () async throws -> CGImage) {
        run {
            let image = try await take()
            let url = Self.folder.appendingPathComponent(ScreenshotFile.name(for: Date()))
            try ScreenshotFile.writePNG(image, to: url)
            self.lastShot = url
            self.message = "Đã lưu \(url.lastPathComponent) trong thư mục Ảnh."
        }
    }

    private func run(_ work: @escaping () async throws -> Void) {
        guard !busy else { return }
        busy = true
        Task {
            defer { busy = false }
            do { try await work() } catch { message = error.localizedDescription }
        }
    }
}
