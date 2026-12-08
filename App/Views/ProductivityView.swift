import SwiftUI
import ProductivityKit

struct ProductivityView: View {
    @EnvironmentObject private var state: AppState
    @State private var newTitle = ""
    @State private var newText = ""
    @State private var newFolder = ""

    private var model: ProductivityModel { state.productivity }

    var body: some View {
        Page(title: "Tiện ích", subtitle: "Giữ máy thức, các công tắc nhanh của hệ thống và đoạn văn bản lưu sẵn.") {
            ProductivityContent(model: model, newTitle: $newTitle, newText: $newText, newFolder: $newFolder)
            ShortcutsBox()
        }
        .onAppear { model.refreshControls() }
    }
}

private struct ProductivityContent: View {
    @EnvironmentObject private var state: AppState
    @ObservedObject var model: ProductivityModel
    @Binding var newTitle: String
    @Binding var newText: String
    @Binding var newFolder: String

    var body: some View {
        content.onChange(of: model.message) { _, new in if let new { state.status = new } }
    }

    @ViewBuilder
    private var content: some View {
        GroupBox("Giữ máy thức") {
            HStack {
                ForEach([30, 60, 120], id: \.self) { minutes in
                    Button("\(minutes) phút") { model.keepAwake(minutes: minutes) }
                }
                Button("Mãi mãi") { model.keepAwake(minutes: nil) }
                Button("Tắt", systemImage: "moon.zzz") { model.stopKeepAwake() }.disabled(!model.isAwake)
                Spacer()
                if let until = model.awakeUntil { Text("Đến \(until.formatted(date: .omitted, time: .shortened))").foregroundStyle(.secondary) }
                else if model.awakeForever { Text("Đang bật").foregroundStyle(.secondary) }
            }.padding(6)
        }
        GroupBox("Công tắc nhanh") {
            VStack(alignment: .leading, spacing: 8) {
                Toggle("Dark Mode", isOn: Binding(get: { model.darkMode }, set: { model.setDarkMode($0) }))
                Toggle("Tự ẩn Dock", isOn: Binding(get: { model.dockAutoHide }, set: { model.setDockAutoHide($0) }))
                Toggle("Ẩn icon trên desktop (Finder sẽ khởi động lại)", isOn: Binding(get: { model.desktopIconsHidden }, set: { model.setDesktopIconsHidden($0) }))
                Button("Bật/tắt tiếng", systemImage: "speaker.slash") { model.toggleMute() }
            }.padding(6).frame(maxWidth: .infinity, alignment: .leading)
        }
        GroupBox("Snippets") {
            VStack(alignment: .leading, spacing: 10) {
                TextField("Tìm snippet", text: $model.snippetQuery).textFieldStyle(.roundedBorder)
                ForEach(model.snippets) { snippet in
                    HStack {
                        VStack(alignment: .leading) {
                            Text(snippet.title).lineLimit(1)
                            Text(snippet.folder.isEmpty ? snippet.text : "\(snippet.folder) · \(snippet.text)")
                                .font(.caption).foregroundStyle(.secondary).lineLimit(1)
                        }
                        Spacer()
                        Button("Chép") { model.copy(snippet) }
                        Button { model.deleteSnippet(snippet) } label: { Image(systemName: "trash") }
                    }
                }
                Divider()
                HStack {
                    TextField("Tiêu đề", text: $newTitle).textFieldStyle(.roundedBorder)
                    TextField("Thư mục", text: $newFolder).textFieldStyle(.roundedBorder).frame(width: 140)
                }
                TextEditor(text: $newText).frame(height: 70).overlay(RoundedRectangle(cornerRadius: 6).stroke(Color.secondary.opacity(0.3)))
                HStack {
                    Button("Thêm snippet", systemImage: "plus") {
                        model.addSnippet(title: newTitle, text: newText, folder: newFolder)
                        if model.message == nil { newTitle = ""; newText = "" }
                    }
                    Button("Nhập từ file…", systemImage: "square.and.arrow.down") { model.importSnippets() }
                }
            }.padding(6)
        }
    }
}
