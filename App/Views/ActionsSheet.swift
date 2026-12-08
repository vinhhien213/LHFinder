import SwiftUI

/// Opened by the Services entry "LHFinder Actions…": pick what to do with the files selected in Finder.
/// Choosing only opens the matching screen or sheet; nothing runs until the user presses Apply there.
struct ActionsSheet: View {
    @EnvironmentObject private var state: AppState
    @Environment(\.dismiss) private var dismiss
    let files: [URL]

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("LHFinder Actions").font(.title2.bold())
            Text("\(files.count) mục đã chọn. Chọn thao tác; chưa có gì chạy cho đến khi anh bấm Áp dụng.").foregroundStyle(.secondary)
            action("Đổi tên hàng loạt…", "textformat.abc") { state.openRename(with: files) }
            action("Copy To…", "doc.on.doc") { state.openTransfer(kind: .copy, sources: files, destination: nil, fromFinder: true) }
            action("Move To…", "folder") { state.openTransfer(kind: .move, sources: files, destination: nil, fromFinder: true) }
            action("Xem trước", "eye") { state.openPreview(files) }
            action("Thêm vào Khay tạm", "tray.full") {
                state.tray.append(contentsOf: files.filter { !state.tray.contains($0) })
                state.section = .tray
            }
            HStack { Spacer(); Button("Đóng") { dismiss() } }
        }
        .padding(20)
        .frame(width: 380)
    }

    private func action(_ title: LocalizedStringKey, _ icon: String, _ run: @escaping () -> Void) -> some View {
        Button { dismiss(); run() } label: { Label(title, systemImage: icon).frame(maxWidth: .infinity, alignment: .leading) }
            .controlSize(.large)
    }
}
