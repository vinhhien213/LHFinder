import SwiftUI
import AppKit
import CaptureKit

/// Draw arrows, boxes, highlights, blur and text on a picture, then save a copy. The original is kept.
struct AnnotateView: View {
    let source: URL
    @EnvironmentObject private var state: AppState
    @Environment(\.dismiss) private var dismiss

    private enum Tool: String, CaseIterable, Identifiable {
        case rectangle = "Khung", arrow = "Mũi tên", highlight = "Tô sáng", blur = "Làm mờ", text = "Chữ"
        var id: String { rawValue }
    }

    @State private var image: CGImage?
    @State private var marks: [Annotation] = []
    @State private var tool: Tool = .rectangle
    @State private var drag: (CGPoint, CGPoint)?
    @State private var label = "Ghi chú"

    var body: some View {
        VStack(spacing: 10) {
            HStack {
                Picker("Công cụ", selection: $tool) { ForEach(Tool.allCases) { Text($0.rawValue).tag($0) } }.pickerStyle(.segmented)
                if tool == .text { TextField("Nội dung chữ (bấm vào ảnh để đặt)", text: $label).frame(maxWidth: 220) }
                Button("Hoàn tác nét cuối", systemImage: "arrow.uturn.backward") { _ = marks.popLast() }.disabled(marks.isEmpty)
            }
            if let image {
                GeometryReader { geometry in
                    let scale = min(geometry.size.width / CGFloat(image.width), geometry.size.height / CGFloat(image.height))
                    let preview = Annotator.render(image, marks + current()) ?? image
                    Image(decorative: preview, scale: 1)
                        .resizable().aspectRatio(contentMode: .fit)
                        .frame(width: CGFloat(image.width) * scale, height: CGFloat(image.height) * scale)
                        .gesture(DragGesture(minimumDistance: 0)
                            .onChanged { drag = (pixel($0.startLocation, scale), pixel($0.location, scale)) }
                            .onEnded { value in
                                let end = (pixel(value.startLocation, scale), pixel(value.location, scale))
                                drag = nil
                                if let mark = mark(end.0, end.1) { marks.append(mark) }
                            })
                }
            } else {
                Text("Không mở được ảnh.").foregroundStyle(.secondary)
            }
            HStack {
                Button("Đóng") { dismiss() }
                Spacer()
                Button("Lưu bản sao…", systemImage: "square.and.arrow.down") { save() }
                    .buttonStyle(.borderedProminent).disabled(image == nil || marks.isEmpty)
            }
        }
        .padding(16)
        .frame(minWidth: 760, minHeight: 560)
        .onAppear {
            if let nsImage = NSImage(contentsOf: source) { image = nsImage.cgImage(forProposedRect: nil, context: nil, hints: nil) }
        }
    }

    private func pixel(_ point: CGPoint, _ scale: CGFloat) -> CGPoint { CGPoint(x: point.x / scale, y: point.y / scale) }

    private func current() -> [Annotation] { drag.flatMap { mark($0.0, $0.1) }.map { [$0] } ?? [] }

    private func mark(_ a: CGPoint, _ b: CGPoint) -> Annotation? {
        let rect = CGRect(x: min(a.x, b.x), y: min(a.y, b.y), width: abs(a.x - b.x), height: abs(a.y - b.y))
        switch tool {
        case .text: return label.isEmpty ? nil : .text(label, at: b)
        case .arrow: return hypot(a.x - b.x, a.y - b.y) > 5 ? .arrow(from: a, to: b) : nil
        case .rectangle: return rect.width > 3 && rect.height > 3 ? .rectangle(rect) : nil
        case .highlight: return rect.width > 3 && rect.height > 3 ? .highlight(rect) : nil
        case .blur: return rect.width > 3 && rect.height > 3 ? .blur(rect) : nil
        }
    }

    private func save() {
        guard let image, let result = Annotator.render(image, marks) else { return }
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.png]
        panel.nameFieldStringValue = source.deletingPathExtension().lastPathComponent + "-annotated.png"
        guard panel.runModal() == .OK, let url = panel.url else { return }
        do {
            if FileManager.default.fileExists(atPath: url.path) { try FileManager.default.trashItem(at: url, resultingItemURL: nil) }
            try ScreenshotFile.writePNG(result, to: url)
            state.status = "Đã lưu \(url.lastPathComponent). Ảnh gốc giữ nguyên."
            dismiss()
        } catch {
            state.status = error.localizedDescription
        }
    }
}
