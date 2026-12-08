import SwiftUI
import FileOps

struct CleanupView: View {
    private enum Tab: String, CaseIterable, Identifiable {
        case duplicates = "File trùng", junk = "File rác", storage = "Dung lượng"
        var id: String { rawValue }
    }

    @EnvironmentObject private var state: AppState
    @StateObject private var model = CleanupModel()
    @State private var tab: Tab = .duplicates
    @State private var folder: URL?

    var body: some View {
        Page(title: "Dọn dẹp & dung lượng",
             subtitle: "Quét chỉ để xem. Chỉ những mục anh chọn mới được đưa vào Thùng rác, và hoàn tác được trong mục Lịch sử.") {
            Picker("", selection: $tab) { ForEach(Tab.allCases) { Text($0.rawValue).tag($0) } }
                .pickerStyle(.segmented).labelsHidden()
            HStack {
                Button("Chọn thư mục…", systemImage: "folder") { folder = FilePicker.folder(message: "Chọn thư mục cần quét") }
                Text(folder?.path ?? "Chưa chọn thư mục").foregroundStyle(.secondary).lineLimit(1).truncationMode(.middle)
                Spacer()
                if model.busy { ProgressView().controlSize(.small) }
                Button("Quét", systemImage: "magnifyingglass") { scan() }
                    .buttonStyle(.borderedProminent)
                    .disabled(model.busy || (folder == nil && tab != .junk))
            }
            if let message = model.message { Text(message).foregroundStyle(.secondary) }
            switch tab {
            case .duplicates: duplicates
            case .junk: junk
            case .storage: storage
            }
        }
        .onAppear { model.attach(state.history) }
        .onChange(of: model.message) { _, new in if let new { state.status = new } }
    }

    private func scan() {
        Task {
            switch tab {
            case .duplicates: if let folder { await model.scanDuplicates(in: folder) }
            case .junk: await model.scanJunk(in: folder)
            case .storage: if let folder { await model.scanStorage(folder) }
            }
        }
    }

    private var duplicates: some View {
        ForEach(Array(model.duplicateGroups.enumerated()), id: \.offset) { index, group in
            GroupBox("\(group.files.count) file giống nhau · \(ByteCountFormatter.string(fromByteCount: group.size, countStyle: .file)) mỗi file") {
                VStack(alignment: .leading, spacing: 6) {
                    ForEach(group.files, id: \.self) { url in
                        HStack {
                            Image(systemName: model.keepers[index] == url ? "checkmark.circle.fill" : "circle")
                            Text(url.path).lineLimit(1).truncationMode(.middle)
                            Spacer()
                            Button("Giữ file này") { model.keepers[index] = url }
                            Button("Hiện") { Tools.reveal(url) }
                        }
                    }
                    Button("Đưa các file còn lại vào Thùng rác", systemImage: "trash") { model.trashDuplicates(groupIndex: index) }
                }
                .padding(6)
            }
        }
    }

    private var junk: some View {
        VStack(alignment: .leading, spacing: 6) {
            ForEach(model.junk, id: \.url) { item in
                Toggle(isOn: Binding(get: { model.selectedJunk.contains(item.url) },
                                     set: { isOn in
                                         if isOn { model.selectedJunk.insert(item.url) } else { model.selectedJunk.remove(item.url) }
                                     })) {
                    HStack {
                        Text(item.url.path).lineLimit(1).truncationMode(.middle)
                        Spacer()
                        Text(ByteCountFormatter.string(fromByteCount: item.size, countStyle: .file)).foregroundStyle(.secondary)
                    }
                }
            }
            if !model.junk.isEmpty {
                Button("Đưa mục đã chọn vào Thùng rác", systemImage: "trash") { model.trashSelectedJunk() }
                    .disabled(model.selectedJunk.isEmpty)
            }
        }
    }

    @ViewBuilder
    private var storage: some View {
        if let tree = model.storage {
            Text("\(tree.name): \(ByteCountFormatter.string(fromByteCount: tree.size, countStyle: .file))").font(.headline)
            TreemapView(nodes: Array(tree.children.prefix(60)))
            ForEach(tree.children.prefix(30), id: \.url) { node in
                VStack(alignment: .leading, spacing: 2) {
                    HStack {
                        Image(systemName: node.isDirectory ? "folder" : "doc")
                        Text(node.name).lineLimit(1)
                        Spacer()
                        Text(ByteCountFormatter.string(fromByteCount: node.size, countStyle: .file)).foregroundStyle(.secondary)
                        Button("Hiện") { Tools.reveal(node.url) }
                    }
                    GeometryReader { geometry in
                        RoundedRectangle(cornerRadius: 3).fill(Color.accentColor.opacity(0.6))
                            .frame(width: geometry.size.width * CGFloat(Double(node.size) / Double(max(tree.size, 1))), height: 6)
                    }.frame(height: 6)
                }
            }
        }
    }
}
