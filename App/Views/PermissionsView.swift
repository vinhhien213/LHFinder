import SwiftUI
import AppKit
import CaptureKit

struct PermissionsView: View {
    @State private var snapshot = PermissionChecker().snapshot()

    private static let info: [(Permission, String, String, String)] = [
        (.accessibility, "Trợ năng", "hand.point.up.left", "Cần cho phím tắt toàn hệ thống, Cut/Paste và sắp xếp cửa sổ."),
        (.screenRecording, "Ghi màn hình", "record.circle", "Cần cho chụp màn hình, OCR màn hình và quay màn hình."),
        (.camera, "Camera", "camera", "Chỉ cần khi quay màn hình kèm webcam."),
        (.microphone, "Micro", "mic", "Chỉ cần khi quay màn hình kèm tiếng nói.")
    ]

    var body: some View {
        Page(title: "Quyền truy cập",
             subtitle: "LHFinder không tự xin quyền. Mỗi quyền chỉ cần khi bạn dùng chức năng tương ứng; bấm Mở cài đặt để cấp.") {
            ForEach(Self.info, id: \.0) { permission, title, icon, purpose in
                HStack(alignment: .top, spacing: 12) {
                    Image(systemName: icon).font(.title2).frame(width: 30)
                    VStack(alignment: .leading, spacing: 4) {
                        Text(LocalizedStringKey(title)).font(.headline)
                        Text(LocalizedStringKey(purpose)).foregroundStyle(.secondary)
                    }
                    Spacer()
                    Text(LocalizedStringKey(label(snapshot[permission] ?? .denied)))
                        .foregroundStyle(snapshot[permission] == .granted ? Color.green : Color.orange)
                    Button("Mở cài đặt") { NSWorkspace.shared.open(permission.settingsURL) }
                }
                .padding()
                .background(Color.secondary.opacity(0.12), in: RoundedRectangle(cornerRadius: 12))
            }
            Button("Kiểm tra lại", systemImage: "arrow.clockwise") { snapshot = PermissionChecker().snapshot() }
        }
    }

    private func label(_ status: PermissionStatus) -> String {
        switch status {
        case .granted: return "Đã cấp"
        case .denied: return "Chưa cấp"
        case .notDetermined: return "Chưa hỏi"
        }
    }
}
