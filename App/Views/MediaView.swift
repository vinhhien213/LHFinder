import SwiftUI
import Core

struct MediaView: View {
    @EnvironmentObject private var state: AppState

    var body: some View {
        Page(title: "Ảnh & PDF",
             subtitle: "Mọi thao tác đều tạo file mới. File gốc luôn được giữ nguyên.") {
            GroupBox("Ảnh: nén, đổi kích thước, đổi định dạng") {
                VStack(alignment: .leading, spacing: 12) {
                    HStack {
                        Button("Chọn ảnh…", systemImage: "photo") { state.chooseImages() }
                        Text(state.imageFiles.isEmpty ? "Chưa chọn ảnh" : "\(state.imageFiles.count) ảnh đã chọn")
                            .foregroundStyle(.secondary)
                        Spacer()
                        Picker("Định dạng", selection: $state.imageFormat) {
                            Text("JPEG").tag("jpeg")
                            Text("PNG").tag("png")
                            Text("HEIC").tag("heic")
                            Text("WebP").tag("webp")
                        }
                        .frame(width: 180)
                    }
                    HStack {
                        Text("Cạnh dài tối đa: \(Int(state.imageMaxDimension)) px")
                            .frame(width: 190, alignment: .leading)
                        Slider(value: $state.imageMaxDimension, in: 320...6000, step: 40)
                    }
                    HStack {
                        Text("Chất lượng JPEG: \(Int(state.imageQuality * 100))%")
                            .frame(width: 190, alignment: .leading)
                        Slider(value: $state.imageQuality, in: 0.3...1.0, step: 0.01)
                    }
                    Button("Xuất ảnh sang thư mục…", systemImage: "square.and.arrow.up") {
                        state.convertImages()
                    }
                    .buttonStyle(.borderedProminent)
                    .disabled(state.imageFiles.isEmpty)
                }
                .padding(8)
            }

            AudioVideoBox()

            VideoEditBox()

            ZipBox()

            GroupBox("PDF: gộp nhiều file thành một") {
                VStack(alignment: .leading, spacing: 12) {
                    HStack {
                        Button("Chọn PDF…", systemImage: "doc.on.doc") { state.choosePDFs() }
                        Text(state.pdfFiles.isEmpty ? "Chưa chọn PDF" : "\(state.pdfFiles.count) PDF đã chọn")
                            .foregroundStyle(.secondary)
                    }
                    if !state.pdfFiles.isEmpty {
                        ForEach(Array(state.pdfFiles.enumerated()), id: \.offset) { index, url in
                            HStack {
                                Text("\(index + 1). \(url.lastPathComponent)").lineLimit(1)
                                Spacer()
                                Button("Lên", systemImage: "arrow.up") { state.pdfFiles = state.pdfFiles.moved(at: index, by: -1) }
                                    .disabled(index == 0)
                                Button("Xuống", systemImage: "arrow.down") { state.pdfFiles = state.pdfFiles.moved(at: index, by: 1) }
                                    .disabled(index == state.pdfFiles.count - 1)
                                Button("Bỏ", systemImage: "minus.circle") { state.pdfFiles = state.pdfFiles.removing(at: index) }
                            }
                            .labelStyle(.iconOnly)
                        }
                    }
                    Button("Gộp và lưu PDF…", systemImage: "arrow.triangle.merge") {
                        state.mergePDFs()
                    }
                    .buttonStyle(.borderedProminent)
                    .disabled(state.pdfFiles.count < 2)
                }
                .padding(8)
            }
        }
    }
}
