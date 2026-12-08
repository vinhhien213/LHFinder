import SwiftUI
import FileOps

/// Confirmation for a Copy To / Move To. Nothing runs until the user presses Apply.
struct TransferSheet: View {
    @EnvironmentObject private var state: AppState

    private var kind: TransferKind { state.transferDraft?.kind ?? .copy }
    private var title: String { kind == .copy ? "Copy To" : "Move To" }

    private var policy: Binding<ConflictPolicy> {
        Binding(get: { state.transferDraft?.policy ?? .keepBoth }, set: { state.transferDraft?.policy = $0 })
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(title).font(.title2.bold())
            if let draft = state.transferDraft {
                Text(sourceSummary(draft)).font(.callout).foregroundStyle(.secondary)
                if draft.fromFinder {
                    Label("Yêu cầu đến từ Finder. Kiểm tra nguồn và đích rồi bấm Áp dụng bằng chuột.", systemImage: "exclamationmark.shield")
                        .font(.callout).foregroundStyle(.orange)
                }
            }
            HStack {
                Text(state.transferDraft?.destination?.path ?? "Chưa chọn thư mục đích")
                    .foregroundStyle(.secondary).lineLimit(1).truncationMode(.middle)
                Spacer()
                Button("Chọn thư mục…", systemImage: "folder") { state.chooseTransferDestination() }
            }
            Picker("Khi trùng tên", selection: policy) {
                Text("Giữ cả hai (thêm số vào tên)").tag(ConflictPolicy.keepBoth)
                Text("Bỏ qua mục trùng").tag(ConflictPolicy.skip)
                Text("Thay thế (file cũ vào Thùng rác)").tag(ConflictPolicy.replace)
            }
            preview
            HStack {
                Spacer()
                Button("Hủy") { state.transferDraft = nil }
                    .keyboardShortcut(.cancelAction)
                Button("Áp dụng", systemImage: "checkmark.circle") { state.runTransfer() }
                    .buttonStyle(.borderedProminent)
                    // A request written by another process must never be applied by a stray Return key.
                    .keyboardShortcut(state.transferDraft?.fromFinder == true ? nil : .defaultAction)
                    .disabled(!canApply)
            }
        }
        .padding(20)
        .frame(width: 560, height: 460)
    }

    private func sourceSummary(_ draft: TransferDraft) -> String {
        let folders = Set(draft.sources.map { $0.deletingLastPathComponent().path }).sorted()
        let from = folders.count == 1 ? folders[0] : "\(folders.count) thư mục khác nhau"
        return "\(draft.sources.count) mục từ \(from)"
    }

    private var canApply: Bool {
        guard !state.isTransferring, case .success(let plan)? = state.transferPlan() else { return false }
        return !plan.items.isEmpty
    }

    @ViewBuilder
    private var preview: some View {
        switch state.transferPlan() {
        case nil:
            ContentUnavailableView("Chọn thư mục đích", systemImage: "folder",
                                   description: Text("Xem trước sẽ hiện ở đây."))
        case .failure(let error):
            Label(error.localizedDescription, systemImage: "exclamationmark.triangle")
                .foregroundStyle(.orange)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        case .success(let plan):
            List {
                ForEach(plan.items, id: \.source) { item in
                    HStack {
                        Text(item.source.lastPathComponent).lineLimit(1)
                        Image(systemName: "arrow.right").foregroundStyle(.secondary)
                        Text(item.destination.lastPathComponent).lineLimit(1)
                    }
                }
                if !plan.skipped.isEmpty {
                    Text("Bỏ qua \(plan.skipped.count) mục trùng tên.").foregroundStyle(.secondary)
                }
            }
        }
    }
}
