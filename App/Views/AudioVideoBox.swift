import SwiftUI
import AppKit
import UniformTypeIdentifiers
import MediaTools

/// Audio extraction and video compression. Each run writes a new file; the source is never touched.
struct AudioVideoBox: View {
    @EnvironmentObject private var state: AppState
    @State private var quality: VideoQuality = .medium
    @State private var busy = false

    var body: some View {
        GroupBox("Âm thanh & video: tách audio, nén video") {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Button("Tách audio (.m4a)…", systemImage: "waveform") { run(extract: true) }
                    Picker("Chất lượng nén", selection: $quality) {
                        Text("Cao (1080p)").tag(VideoQuality.high)
                        Text("Vừa (720p)").tag(VideoQuality.medium)
                        Text("Thấp (480p)").tag(VideoQuality.low)
                    }.frame(maxWidth: 240)
                    Button("Nén video (.mp4)…", systemImage: "film") { run(extract: false) }
                }
                .disabled(busy)
                if busy { ProgressView("Đang xử lý…") }
            }
            .padding(8)
        }
    }

    private func run(extract: Bool) {
        guard let input = FilePicker.files(types: [extract ? .audiovisualContent : .movie], message: "Chọn file nguồn").first else { return }
        let panel = NSSavePanel()
        panel.allowedContentTypes = [extract ? .mpeg4Audio : .mpeg4Movie]
        panel.nameFieldStringValue = input.deletingPathExtension().lastPathComponent + "-lhfinder." + (extract ? "m4a" : "mp4")
        guard panel.runModal() == .OK, let output = panel.url else { return }
        // The save panel already asked about replacing; move the old file to the Trash (recoverable) because the converter refuses to overwrite.
        if FileManager.default.fileExists(atPath: output.path) {
            do { try FileManager.default.trashItem(at: output, resultingItemURL: nil) }
            catch { state.status = "Không thể thay file cũ: \(error.localizedDescription)"; return }
        }
        busy = true
        Task {
            defer { busy = false }
            do {
                if extract { try await MediaConverter.extractAudio(from: input, to: output) }
                else { try await MediaConverter.compressVideo(input, to: output, quality: quality) }
                state.status = "Đã lưu \(output.lastPathComponent). File gốc giữ nguyên."
            } catch {
                state.status = error.localizedDescription
            }
        }
    }
}
