import SwiftUI
import AppKit
import AVFoundation
import MediaTools
import UniformTypeIdentifiers

/// Trim, speed up or slow down, and export a video (for example a screen recording) as MP4, HEVC or GIF.
struct VideoEditBox: View {
    @EnvironmentObject private var state: AppState
    @State private var source: URL?
    @State private var length = 0.0
    @State private var start = 0.0
    @State private var end = 0.0
    @State private var speed = 1.0
    @State private var busy = false

    var body: some View {
        GroupBox("Chỉnh video: cắt đoạn, đổi tốc độ, xuất MP4/HEVC/GIF") {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Button("Chọn video…", systemImage: "film") { choose() }
                    Text(source?.lastPathComponent ?? "Chưa chọn video").foregroundStyle(.secondary)
                }
                if source != nil {
                    HStack {
                        Stepper("Từ: \(String(format: "%.1f", start)) giây", value: $start, in: 0...max(0, end - 0.1), step: 0.5)
                        Stepper("Đến: \(String(format: "%.1f", end)) giây", value: $end, in: min(length, start + 0.1)...max(length, 0.2), step: 0.5)
                    }
                    Picker("Tốc độ", selection: $speed) {
                        ForEach([0.5, 1.0, 1.5, 2.0, 4.0], id: \.self) { Text("\($0, specifier: "%g")×").tag($0) }
                    }.pickerStyle(.segmented).frame(maxWidth: 320)
                    HStack {
                        Button("Xuất MP4 (H.264)…") { exportVideo(.h264) }
                        Button("Xuất MP4 (HEVC)…") { exportVideo(.hevc) }
                        Button("Xuất GIF…") { exportGIF() }
                        if busy { ProgressView().controlSize(.small) }
                    }.disabled(busy)
                }
            }
            .padding(8)
        }
    }

    private func choose() {
        guard let url = FilePicker.files(types: [.movie], message: "Chọn video cần chỉnh").first else { return }
        Task {
            guard let seconds = try? await AVURLAsset(url: url).load(.duration).seconds, seconds.isFinite, seconds > 0 else {
                state.status = MediaError.cannotOpen.localizedDescription
                return
            }
            source = url; length = seconds; start = 0; end = seconds; speed = 1
        }
    }

    private func save(_ type: UTType, _ ext: String) -> URL? {
        guard let source else { return nil }
        let panel = NSSavePanel()
        panel.allowedContentTypes = [type]
        panel.nameFieldStringValue = source.deletingPathExtension().lastPathComponent + "-edited." + ext
        guard panel.runModal() == .OK, let url = panel.url else { return nil }
        if FileManager.default.fileExists(atPath: url.path) {
            do { try FileManager.default.trashItem(at: url, resultingItemURL: nil) }
            catch { state.status = "Không thể thay file cũ: \(error.localizedDescription)"; return nil }
        }
        return url
    }

    private func exportVideo(_ codec: VideoCodec) {
        guard let source, let output = save(.mpeg4Movie, "mp4") else { return }
        run(output) { try await VideoEditor.export(source, to: output, start: start, end: end, speed: speed, codec: codec) }
    }

    private func exportGIF() {
        guard let source, let output = save(.gif, "gif") else { return }
        run(output) { try await VideoEditor.exportGIF(source, to: output, start: start, end: end) }
    }

    private func run(_ output: URL, _ work: @escaping () async throws -> Void) {
        busy = true
        Task {
            defer { busy = false }
            do { try await work(); state.status = "Đã lưu \(output.lastPathComponent). Video gốc giữ nguyên." }
            catch { state.status = error.localizedDescription }
        }
    }
}
