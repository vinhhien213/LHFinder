import SwiftUI
import SearchKit

struct QuickFindView: View {
    @ObservedObject var model: IndexSearchModel
    let close: () -> Void
    @State private var query = ""
    @FocusState private var focused: Bool

    private var rows: [URL] {
        guard let results = model.results else { return [] }
        var seen = Set<URL>(), ordered: [URL] = []
        for url in ([results.topHit].compactMap { $0 } + results.nameMatches + results.foundInside.map(\.url)) where seen.insert(url).inserted {
            ordered.append(url)
        }
        return Array(ordered.prefix(12))
    }

    var body: some View {
        VStack(spacing: 8) {
            TextField("Tìm file theo tên hoặc nội dung…", text: $query)
                .textFieldStyle(.plain).font(.title2).focused($focused)
                .onChange(of: query) { _, new in model.search(new) }
                .onSubmit { if let first = rows.first { NSWorkspace.shared.open(first); close() } }
            Divider()
            ForEach(rows, id: \.self) { url in
                HStack {
                    Image(nsImage: NSWorkspace.shared.icon(forFile: url.path)).resizable().frame(width: 24, height: 24)
                    VStack(alignment: .leading) {
                        Text(url.lastPathComponent).lineLimit(1)
                        Text(url.deletingLastPathComponent().path).font(.caption).foregroundStyle(.secondary).lineLimit(1)
                    }
                    Spacer()
                }
                .contentShape(Rectangle())
                .onTapGesture { NSWorkspace.shared.open(url); close() }
            }
            if rows.isEmpty && !query.isEmpty { Text("Không có kết quả. Đã thêm thư mục vào chỉ mục chưa?").foregroundStyle(.secondary) }
            Spacer()
        }
        .padding(16)
        .frame(width: 640, height: 420)
        .onAppear { focused = true }
        .onExitCommand { close() }
    }
}
