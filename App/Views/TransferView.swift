import SwiftUI
import Core

struct TransferView: View {
    @EnvironmentObject private var state: AppState

    var body: some View {
        Page(title: "Copy / Move To",
             subtitle: "Chép hoặc chuyển file tới thư mục yêu thích hay thư mục vừa dùng. Có xem trước, không ghi đè, hoàn tác được. Cũng dùng được từ menu chuột phải trong Finder.") {
            HStack {
                Button("Chọn file để chép…", systemImage: "doc.on.doc") { state.chooseTransferFiles(kind: .copy) }
                Button("Chọn file để chuyển…", systemImage: "arrow.right.doc.on.clipboard") { state.chooseTransferFiles(kind: .move) }
                Spacer()
                Button("Hoàn tác lần vừa rồi", systemImage: "arrow.uturn.backward") { state.undoTransfer() }
                    .disabled(state.lastTransfer == nil || state.isTransferring)
            }

            GroupBox("Thư mục yêu thích") {
                VStack(alignment: .leading, spacing: 8) {
                    if state.favoriteFolders.isEmpty {
                        Text("Chưa có thư mục yêu thích.").foregroundStyle(.secondary)
                    }
                    ForEach(Array(state.favoriteFolders.enumerated()), id: \.element.path) { index, entry in
                        HStack {
                            folderLabel(entry)
                            Spacer()
                            Button { state.moveFavoriteFolder(from: index, to: index - 1) } label: { Image(systemName: "arrow.up") }
                                .disabled(index == 0)
                            Button { state.moveFavoriteFolder(from: index, to: index + 1) } label: { Image(systemName: "arrow.down") }
                                .disabled(index == state.favoriteFolders.count - 1)
                            Button { state.removeFavoriteFolder(entry) } label: { Image(systemName: "trash") }
                        }
                    }
                    Button("Thêm thư mục yêu thích…", systemImage: "plus") { state.addFavoriteFolder() }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(8)
            }

            GroupBox("Vừa dùng gần đây") {
                VStack(alignment: .leading, spacing: 6) {
                    if state.recentFolders.isEmpty {
                        Text("Chưa có thư mục nào.").foregroundStyle(.secondary)
                    }
                    ForEach(state.recentFolders, id: \.path) { folderLabel($0) }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(8)
            }
        }
    }

    private func folderLabel(_ entry: FolderEntry) -> some View {
        VStack(alignment: .leading) {
            Text(URL(fileURLWithPath: entry.path).lastPathComponent).lineLimit(1)
            Text(entry.exists ? entry.path : "\(entry.path) (không còn tồn tại)")
                .font(.caption).foregroundStyle(entry.exists ? Color.secondary : Color.orange).lineLimit(1)
        }
    }
}
