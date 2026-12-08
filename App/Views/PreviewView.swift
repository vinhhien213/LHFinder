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
                Button(model.slideshow ? "Dừng trình chiếu" : "Trình chiếu", systemImage: model.slideshow ? "stop.fill" : "play.fill") { model.toggleSlideshow() }
                    .disabled(model.files.count < 2)
                if model.selected != nil {
                    Button("Bỏ file này", systemImage: "minus") { if let url = model.selected { model.remove(url) } }
                    Button("Xóa danh sách") { model.clear() }
                }
            }
            if model.canEdit {
                HStack {
                    Button("Xoay trái", systemImage: "rotate.left") { model.queue(.rotateLeft) }
                    Button("Xoay phải", systemImage: "rotate.right") { model.queue(.rotateRight) }
                    Button("Lật ngang", systemImage: "arrow.left.and.right.righttriangle.left.righttriangle.right") { model.queue(.flipHorizontal) }
                    Button("Lật dọc", systemImage: "arrow.up.and.down.righttriangle.up.righttriangle.down") { model.queue(.flipVertical) }
                    if !model.pendingEdits.isEmpty {
                        Text("\(model.pendingEdits.count) thao tác chờ").foregroundStyle(.secondary)
                        Button("Lưu bản sao…", systemImage: "square.and.arrow.down") { model.saveCopy() }
                        Button("Ghi đè gốc (bản cũ vào Thùng rác)") { model.overwriteOriginal() }
                        Button("Bỏ") { model.discardEdits() }
                    }
                }
            }
            if let message = model.message { Text(message).foregroundStyle(.secondary) }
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
