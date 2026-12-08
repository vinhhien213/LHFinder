import SwiftUI

struct PDFToolsView: View {
    @EnvironmentObject private var state: AppState
    @StateObject private var model = PDFModel()

    var body: some View {
        Page(title: "PDF", subtitle: "Mọi thao tác tạo file mới, file gốc không bị sửa. OCR chạy trên máy.") {
            HStack {
                Button("Chọn PDF…", systemImage: "doc") { model.choose() }
                Text(model.file?.lastPathComponent ?? "Chưa chọn file").foregroundStyle(.secondary)
                Spacer()
                if model.busy { ProgressView().controlSize(.small) }
            }
            GroupBox("Trang") {
                VStack(alignment: .leading, spacing: 10) {
                    TextField("Ví dụ: 1-3, 5, 8-10 (thứ tự gõ là thứ tự trang mới)", text: $model.pageSpec)
                        .textFieldStyle(.roundedBorder)
                    HStack {
                        Button("Giữ các trang đã chọn…", systemImage: "doc.on.doc") { model.keepPages() }
                        Button("Tách theo khoảng…", systemImage: "scissors") { model.split() }
                        Button("Tách từng trang…", systemImage: "rectangle.split.3x1") { model.splitEveryPage() }
                        Button("Tìm trang trắng", systemImage: "doc.badge.ellipsis") { model.dropBlankPages() }
                    }
                }.padding(6)
            }.disabled(model.file == nil || model.busy)
            GroupBox("Kích thước và chữ") {
                HStack {
                    Button("Nén nhỏ hơn…", systemImage: "arrow.down.right.and.arrow.up.left") { model.reduce() }
                    Button("OCR thành PDF tìm kiếm được…", systemImage: "text.viewfinder") { model.ocr() }
                }.padding(6)
            }.disabled(model.file == nil || model.busy)
            GroupBox("Cắt lề và đánh dấu") {
                VStack(alignment: .leading, spacing: 10) {
                    HStack {
                        Stepper("Cắt mỗi cạnh: \(Int(model.cropMargin)) điểm", value: $model.cropMargin, in: 0...200, step: 5)
                        Button("Cắt lề…", systemImage: "crop") { model.crop() }
                    }
                    HStack {
                        TextField("Từ cần đánh dấu", text: $model.highlightText).textFieldStyle(.roundedBorder)
                        Button("Đánh dấu…", systemImage: "highlighter") { model.highlight() }
                            .disabled(model.highlightText.trimmingCharacters(in: .whitespaces).isEmpty)
                    }
                }.padding(6)
            }.disabled(model.file == nil || model.busy)
            GroupBox("Tạo PDF từ ảnh") {
                Button("Chọn ảnh và tạo PDF…", systemImage: "photo.on.rectangle") { model.imagesToPDF() }.padding(6)
                    .disabled(model.busy)
            }
            if let message = model.message { Text(message).textSelection(.enabled) }
        }
        .onChange(of: model.message) { _, new in if let new { state.status = new } }
    }
}
