import SwiftUI
import SearchKit

struct IndexSearchView: View {
    @EnvironmentObject private var state: AppState
    @State private var query = ""

    private var model: IndexSearchModel { state.indexSearch }

    private func takePrefill() {
        guard let text = model.prefill else { return }
        query = text
        model.prefill = nil
    }

    var body: some View {
        Page(title: "Tìm nhanh", subtitle: "Tìm theo tên và nội dung (file text nhỏ, PDF) trong các thư mục đã lập chỉ mục. Chỉ mục nằm trên máy. Phím tắt toàn cục: Option+Space.") {
            IndexSearchContent(model: model, query: $query)
                .onAppear { takePrefill() }
                .onChange(of: model.prefill) { _, _ in takePrefill() }
        }
    }
}

private struct IndexSearchContent: View {
    @EnvironmentObject private var state: AppState
    @ObservedObject var model: IndexSearchModel
    @Binding var query: String

    var body: some View {
        content.onChange(of: model.message) { _, new in if let new { state.status = new } }
    }

    @ViewBuilder
    private var content: some View {
        GroupBox("Thư mục được lập chỉ mục") {
            VStack(alignment: .leading, spacing: 6) {
                ForEach(model.folders, id: \.self) { folder in
                    HStack {
                        Text(folder.path).lineLimit(1).truncationMode(.middle)
                        Spacer()
                        Button { model.removeFolder(folder) } label: { Image(systemName: "minus.circle") }.buttonStyle(.plain)
                    }
                }
                HStack {
                    Button("Thêm thư mục…", systemImage: "plus") { model.addFolder() }
                    Button("Cập nhật chỉ mục", systemImage: "arrow.clockwise") { model.reindex() }.disabled(model.busy || model.folders.isEmpty)
                    if model.busy { ProgressView().controlSize(.small) }
                }
            }.padding(6).frame(maxWidth: .infinity, alignment: .leading)
        }
        TextField("Từ khóa (có dấu hay không đều được)", text: $query)
            .textFieldStyle(.roundedBorder)
            .onChange(of: query) { _, new in model.search(new) }
        if let results = model.results {
            if let top = results.topHit { resultRow("Kết quả hàng đầu", top, snippet: nil) }
            if !results.nameMatches.isEmpty {
                Text("Trùng tên").font(.headline)
                ForEach(results.nameMatches, id: \.self) { resultRow(nil, $0, snippet: nil) }
            }
            if !results.foundInside.isEmpty {
                Text("Tìm thấy bên trong").font(.headline)
                ForEach(results.foundInside, id: \.url) { resultRow(nil, $0.url, snippet: $0.snippet) }
            }
        }
    }

    private func resultRow(_ badge: String?, _ url: URL, snippet: String?) -> some View {
        HStack {
            Image(nsImage: NSWorkspace.shared.icon(forFile: url.path)).resizable().frame(width: 24, height: 24)
            VStack(alignment: .leading) {
                Text(url.lastPathComponent).lineLimit(1)
                Text(snippet ?? url.deletingLastPathComponent().path).font(.caption).foregroundStyle(.secondary).lineLimit(1)
            }
            Spacer()
            if let badge { Text(LocalizedStringKey(badge)).font(.caption).foregroundStyle(.secondary) }
            Button("Mở") { NSWorkspace.shared.open(url) }
            Button("Hiện") { Tools.reveal(url) }
        }
    }
}
