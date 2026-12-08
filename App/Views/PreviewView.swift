import SwiftUI
import QuickLookUI

struct PreviewView: View {
    @EnvironmentObject private var state: AppState

    var body: some View { PreviewContent(model: state.preview) }
}

private struct PreviewContent: View {
    @ObservedObject var model: PreviewModel

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                Text("Xem trước").font(.largeTitle.bold())
                Text("Xem nhanh ảnh, PDF, văn bản, Markdown và mã nguồn mà không mở app khác. Chọn file trong Finder, chuột phải > Dịch vụ > Mở bằng LHFinder Preview, hoặc kéo thả vào đây.")
                    .foregroundStyle(.secondary)
            }
            HStack {
                Button("Chọn file…", systemImage: "plus") { model.choose() }
                if model.selected != nil {
                    Button("Bỏ file này", systemImage: "minus") { if let url = model.selected { model.remove(url) } }
                    Button("Xóa danh sách") { model.clear() }
                }
            }
            if model.files.isEmpty {
                ContentUnavailableView("Chưa có file nào", systemImage: "eye", description: Text("Kéo file vào đây hoặc bấm Chọn file."))
            } else {
                HSplitView {
                    List(model.files, id: \.self, selection: $model.selected) { url in
                        Text(url.lastPathComponent).lineLimit(1).tag(url)
                    }
                    .frame(minWidth: 180, maxWidth: 260)
                    QuickLookRepresentable(url: model.selected)
                }
            }
        }
        .padding(24)
        .dropDestination(for: URL.self) { urls, _ in
            model.add(urls)
            return !urls.isEmpty
        }
    }
}

private struct QuickLookRepresentable: NSViewRepresentable {
    let url: URL?

    func makeNSView(context: Context) -> QLPreviewView {
        let view = QLPreviewView(frame: .zero, style: .normal) ?? QLPreviewView()
        view.autostarts = true
        return view
    }

    func updateNSView(_ view: QLPreviewView, context: Context) {
        let item = url as NSURL?
        if (view.previewItem as? NSURL) != item { view.previewItem = item }
    }

    static func dismantleNSView(_ view: QLPreviewView, coordinator: ()) { view.close() }
}
