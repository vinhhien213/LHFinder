import SwiftUI

struct SearchView: View {
    @EnvironmentObject private var state: AppState

    var body: some View {
        Page(title: "Tìm file & OCR",
             subtitle: "Tìm theo tên file và nội dung các file text nhỏ. OCR dùng Vision của macOS, xử lý trên máy.") {
            HStack {
                Button("Chọn thư mục…", systemImage: "folder") { state.chooseSearchFolder() }
                Text(state.searchFolder?.path ?? "Chưa chọn thư mục")
                    .foregroundStyle(.secondary).lineLimit(1)
            }
            HStack {
                TextField("Từ khóa cần tìm", text: $state.searchQuery)
                    .textFieldStyle(.roundedBorder)
                    .onSubmit { state.runSearch() }
                Button("Tìm", systemImage: "magnifyingglass") { state.runSearch() }
                    .buttonStyle(.borderedProminent)
            }

            if !state.searchResults.isEmpty {
                List(state.searchResults, id: \.self) { url in
                    HStack {
                        VStack(alignment: .leading) {
                            Text(url.lastPathComponent).lineLimit(1)
                            Text(url.deletingLastPathComponent().path)
                                .font(.caption).foregroundStyle(.secondary).lineLimit(1)
                        }
                        Spacer()
                        Button("Chép path") { Tools.copy(url.path) }
                        Button("Hiện trong Finder") { Tools.reveal(url) }
                    }
                }
                .frame(minHeight: 240)
            }

            GroupBox("Đọc chữ trong ảnh (OCR tiếng Việt + tiếng Anh)") {
                VStack(alignment: .leading, spacing: 10) {
                    HStack {
                        Button("Chọn ảnh và đọc chữ…", systemImage: "text.viewfinder") {
                            state.runOCR()
                        }
                        Button("Chép kết quả") {
                            Tools.copy(state.ocrText)
                            state.status = "Đã chép văn bản OCR vào clipboard."
                        }
                        .disabled(state.ocrText.isEmpty)
                    }
                    TextEditor(text: $state.ocrText)
                        .font(.body)
                        .frame(minHeight: 150)
                        .overlay(RoundedRectangle(cornerRadius: 8)
                            .stroke(Color.secondary.opacity(0.3)))
                }
                .padding(8)
            }
        }
    }
}
