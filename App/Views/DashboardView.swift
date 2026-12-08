import SwiftUI

struct DashboardView: View {
    @EnvironmentObject private var state: AppState

    struct Feature: Identifiable {
        let title: String
        let detail: String
        let section: AppSection
        var id: String { title }
    }

    private let features: [Feature] = [
        Feature(title: "Khay tạm", detail: "Kéo file vào giữ tạm, kéo ra nơi khác, chép đường dẫn.", section: .tray),
        Feature(title: "Đổi tên hàng loạt", detail: "Xem trước tên mới, chống ghi đè, hoàn tác được.", section: .rename),
        Feature(title: "Ảnh & PDF", detail: "Nén, đổi kích thước, đổi định dạng ảnh; gộp PDF.", section: .media),
        Feature(title: "Tìm file & OCR", detail: "Tìm theo tên và nội dung text; đọc chữ trong ảnh trên máy.", section: .search),
        Feature(title: "Hệ thống", detail: "Dung lượng đĩa, RAM và thời gian máy đã chạy.", section: .system)
    ]

    var body: some View {
        Page(title: "LHFinder",
             subtitle: "Bản học lại theo ý tưởng công cụ bổ trợ Finder, với tên và code riêng. Chạy trên macOS 14 trở lên.") {
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 240), spacing: 14)], spacing: 14) {
                ForEach(features) { feature in
                    Button {
                        state.section = feature.section
                    } label: {
                        VStack(alignment: .leading, spacing: 8) {
                            Image(systemName: feature.section.icon).font(.title2)
                            Text(LocalizedStringKey(feature.title)).font(.headline)
                            Text(LocalizedStringKey(feature.detail))
                                .font(.callout)
                                .foregroundStyle(.secondary)
                                .multilineTextAlignment(.leading)
                        }
                        .frame(maxWidth: .infinity, minHeight: 110, alignment: .topLeading)
                        .padding()
                    }
                    .buttonStyle(.plain)
                    .background(Color.secondary.opacity(0.12), in: RoundedRectangle(cornerRadius: 14))
                }
            }

            HStack(spacing: 12) {
                Button("Chụp vùng màn hình vào clipboard", systemImage: "camera.viewfinder") {
                    Tools.screenshotToClipboard()
                    state.status = "Kéo chọn vùng cần chụp. Ảnh sẽ nằm trong clipboard, dán bằng ⌘V."
                }
                Button("Tạo file ghi chú mới…", systemImage: "doc.badge.plus") {
                    state.createNote()
                }
            }

            GroupBox("Nguyên tắc an toàn của bản MVP") {
                VStack(alignment: .leading, spacing: 6) {
                    Text("• Ảnh và PDF luôn xuất ra file mới, không sửa file gốc.")
                    Text("• Đổi tên có xem trước, từ chối ghi đè và có hoàn tác.")
                    Text("• Không tự xóa file, không cần quyền Accessibility. Riêng chụp màn hình có thể khiến macOS hỏi quyền Screen Recording lần đầu.")
                    Text("• Tìm kiếm và OCR chạy trên máy, không tải dữ liệu lên mạng.")
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(6)
            }
        }
    }
}
