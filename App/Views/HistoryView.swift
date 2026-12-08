import SwiftUI
import Core

struct HistoryView: View {
    @EnvironmentObject private var state: AppState
    @StateObject private var model = HistoryModel()

    var body: some View {
        Page(title: "Lịch sử", subtitle: "Các lần đổi tên, chép và chuyển file. Hoàn tác đưa mọi thứ về như trước, không ghi đè file nào.") {
            if let message = model.message { Text(message).foregroundStyle(.secondary) }
            if model.batches.isEmpty && model.message == nil {
                ContentUnavailableView("Chưa có thao tác nào", systemImage: "clock.arrow.circlepath")
                    .frame(minHeight: 240)
            }
            ForEach(model.batches) { batch in
                HStack(alignment: .top) {
                    Image(systemName: icon(batch.kind)).frame(width: 24)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("\(title(batch.kind)): \(batch.records.filter { $0.kind != .deleteToTrash }.count) mục")
                        Text(batch.createdAt.formatted(date: .abbreviated, time: .shortened) + (batch.status == .undone ? " · đã hoàn tác" : ""))
                            .font(.caption).foregroundStyle(.secondary)
                        Text(batch.records.first.map { URL(fileURLWithPath: $0.srcPath).lastPathComponent } ?? "")
                            .font(.caption).foregroundStyle(.secondary).lineLimit(1)
                    }
                    Spacer()
                    Button("Hoàn tác", systemImage: "arrow.uturn.backward") {
                        Task { state.status = await model.undo(batch) }
                    }
                    .disabled(!batch.canUndo)
                }
                Divider()
            }
            Button("Làm mới", systemImage: "arrow.clockwise") { model.reload() }
        }
        .onAppear { model.attach(state.history) }
    }

    private func title(_ kind: OperationHistory.Kind) -> String {
        switch kind {
        case .rename: return "Đổi tên"
        case .move: return "Chuyển"
        case .copy: return "Chép"
        case .overwrite: return "Ghi đè"
        case .deleteToTrash: return "Đưa vào Thùng rác"
        case .sync: return "Đồng bộ"
        }
    }

    private func icon(_ kind: OperationHistory.Kind) -> String {
        switch kind {
        case .rename: return "textformat.abc"
        case .move: return "arrow.right.doc.on.clipboard"
        case .copy: return "doc.on.doc"
        case .overwrite, .sync: return "arrow.triangle.2.circlepath"
        case .deleteToTrash: return "trash"
        }
    }
}
