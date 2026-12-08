import Foundation
import AppKit
import UniformTypeIdentifiers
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
    @Published private(set) var isRecording = false
    @Published var recordSystemAudio = false
    @Published var recordMicrophone = false
    @Published var recordWebcam = false
    private let companion = CompanionRecorder()
    private let recorder = ScreenRecorder()
    @Published private(set) var scrollFrames: [CGImage] = []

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

    func startRecording() {
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.mpeg4Movie]
        panel.nameFieldStringValue = "Recording " + ScreenshotFile.name(for: Date()).dropFirst("Screenshot ".count).replacingOccurrences(of: ".png", with: ".mp4")
        guard panel.runModal() == .OK, let url = panel.url else { return }
        run {
            if FileManager.default.fileExists(atPath: url.path) { try FileManager.default.trashItem(at: url, resultingItemURL: nil) }
            let base = url.deletingPathExtension()
            let mic = self.recordMicrophone ? base.appendingPathExtension("mic.m4a") : nil
            let cam = self.recordWebcam ? base.appendingPathExtension("webcam.mov") : nil
            try await self.companion.start(microphone: mic, webcam: cam)
            do { try await self.recorder.start(to: url, systemAudio: self.recordSystemAudio) }
            catch { await self.companion.stop(); throw error }
            self.isRecording = true
            self.message = "Đang quay màn hình. Bấm Dừng quay để lưu \(url.lastPathComponent)."
        }
    }

    func stopRecording() {
        run {
            let companionFiles = await self.companion.stop()
            let url = try await self.recorder.stop()
            self.isRecording = false
            self.lastShot = url
            self.message = "Đã lưu video \(url.lastPathComponent)" + (companionFiles.isEmpty ? "." : " cùng \(companionFiles.count) file micro/webcam riêng.")
        }
    }

    /// Manual scrolling capture: take a frame, scroll the page a little (keep an overlap), take the next.
    func addScrollFrame() {
        run {
            self.scrollFrames.append(try await ScreenCapture.mainDisplay())
            self.message = "Đã có \(self.scrollFrames.count) khung. Cuộn trang xuống một chút (giữ phần chồng) rồi thêm khung tiếp, hoặc ghép."
        }
    }

    func resetScroll() { scrollFrames = [] }

    func stitchScroll() {
        let frames = scrollFrames
        run {
            guard let image = await Task.detached(priority: .userInitiated, operation: { ScrollStitcher.stitch(frames) }).value else {
                self.message = "Không ghép được các khung (kích thước khác nhau hoặc chưa có khung)."
                return
            }
            let url = Self.folder.appendingPathComponent(ScreenshotFile.name(for: Date()))
            try ScreenshotFile.writePNG(image, to: url)
            self.lastShot = url
            self.scrollFrames = []
            self.message = "Đã ghép \(frames.count) khung thành \(url.lastPathComponent) (\(image.width)×\(image.height))."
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
