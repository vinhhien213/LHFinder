import SwiftUI

struct RenameView: View {
    @EnvironmentObject private var state: AppState

    var body: some View {
        Page(title: "Đổi tên hàng loạt",
             subtitle: "Mẫu tên dùng {n} cho số thứ tự và {name} cho tên cũ. Phần mở rộng file được giữ nguyên.") {
            HStack {
                Button("Chọn file…", systemImage: "folder") { state.chooseRenameFiles() }
                TextField("Mẫu tên, ví dụ: Anh-DaLat-{n}", text: $state.renamePattern)
                    .textFieldStyle(.roundedBorder)
                Stepper("Bắt đầu từ \(state.renameStart)", value: $state.renameStart, in: 1...9999)
            }

            if state.renameFiles.isEmpty {
                ContentUnavailableView("Chưa chọn file",
                                       systemImage: "textformat.abc",
                                       description: Text("Chọn một nhóm file để xem trước tên mới."))
                    .frame(minHeight: 260)
            } else {
                List(state.renamePreview()) { pair in
                    HStack {
                        Text(pair.from.lastPathComponent).lineLimit(1)
                        Image(systemName: "arrow.right").foregroundStyle(.secondary)
                        Text(pair.to.lastPathComponent)
                            .lineLimit(1)
                            .foregroundStyle(pair.from == pair.to ? .secondary : .primary)
                    }
                }
                .frame(minHeight: 280)
            }

            HStack {
                Button("Áp dụng đổi tên", systemImage: "checkmark.circle") {
                    state.applyRename()
                }
                .buttonStyle(.borderedProminent)
                .disabled(state.renameFiles.isEmpty)
                Button("Hoàn tác lần đổi tên trước", systemImage: "arrow.uturn.backward") {
                    state.undoRename()
                }
                .disabled(state.lastRename.isEmpty)
            }
        }
    }
}
