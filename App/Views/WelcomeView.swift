import SwiftUI

/// First-launch tour: what LHFinder does and where to find it. Shown once; reopened from the sidebar header or the menu bar.
struct WelcomeView: View {
    @EnvironmentObject private var state: AppState
    @Environment(\.dismiss) private var dismiss

    private static let cards: [(AppSection, String)] = [
        (.rename, "Đổi tên hàng loạt có xem trước và hoàn tác."),
        (.transfer, "Copy / Move đến thư mục hay dùng, tự giữ cả hai khi trùng tên."),
        (.tray, "Khay tạm gom file từ nhiều nơi, nhớ lại sau khi mở app."),
        (.quickFind, "Tìm theo tên và nội dung, gọi nhanh bằng Option+Space."),
        (.cleanup, "Tìm file trùng, dọn rác, xem thư mục nào chiếm dung lượng."),
        (.pdf, "Gộp, tách, xóa trang trắng, nén và OCR PDF."),
        (.cull, "Lọc ảnh nhanh: P giữ, X loại, gắn sao."),
        (.media, "Nén ảnh, đổi HEIC/JPEG/PNG, tách audio, nén video."),
        (.preview, "Xem trước nhiều loại file mà không mở app khác."),
        (.capture, "Chụp màn hình, chụp cửa sổ, chép chữ trên màn hình."),
        (.productivity, "Snippets, Giữ máy thức, điều khiển nhanh hệ thống."),
        (.history, "Lịch sử các thao tác và hoàn tác."),
        (.permissions, "Xem quyền nào đã cấp và cấp ở đâu.")
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Chào mừng đến LHFinder").font(.largeTitle.bold())
            Text("Mọi thứ chạy trên máy anh. Không thao tác nào chạy khi chưa bấm Áp dụng.").foregroundStyle(.secondary)
            ScrollView {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 260), spacing: 12)], spacing: 12) {
                    ForEach(Self.cards, id: \.0) { section, text in
                        Button { state.section = section; dismiss() } label: {
                            VStack(alignment: .leading, spacing: 6) {
                                Label(LocalizedStringKey(section.rawValue), systemImage: section.icon).font(.headline)
                                Text(LocalizedStringKey(text)).font(.callout).foregroundStyle(.secondary).multilineTextAlignment(.leading)
                            }
                            .frame(maxWidth: .infinity, minHeight: 80, alignment: .topLeading)
                            .padding(12)
                            .background(Color.secondary.opacity(0.12), in: RoundedRectangle(cornerRadius: 12))
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            HStack { Spacer(); Button("Bắt đầu") { dismiss() }.buttonStyle(.borderedProminent) }
        }
        .padding(24)
        .frame(minWidth: 640, minHeight: 520)
    }
}
