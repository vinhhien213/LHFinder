import SwiftUI
import AppKit
import UniformTypeIdentifiers

struct TrayView: View {
    @EnvironmentObject private var state: AppState
    @State private var isTargeted = false

    var body: some View {
        Page(title: "Khay tạm",
             subtitle: "Kéo file từ Finder vào đây để giữ tạm khi chuyển qua lại giữa các thư mục và ứng dụng. Kéo một mục ra ngoài để thả vào nơi cần.") {
            HStack {
                Button("Thêm file…", systemImage: "plus") { state.chooseTrayFiles() }
                Button("Xóa khỏi khay", systemImage: "trash") {
                    state.tray = []
                    state.status = "Đã làm trống khay tạm. File thật không bị xóa."
                }
                .disabled(state.tray.isEmpty)
                Spacer()
                Text("\(state.tray.count) mục").foregroundStyle(.secondary)
            }

            ZStack {
                RoundedRectangle(cornerRadius: 16)
                    .strokeBorder(style: StrokeStyle(lineWidth: 2, dash: [7, 5]))
                    .foregroundStyle(isTargeted ? Color.accentColor : Color.secondary.opacity(0.5))
                if state.tray.isEmpty {
                    VStack(spacing: 8) {
                        Image(systemName: "tray.and.arrow.down").font(.largeTitle)
                        Text("Thả file vào đây").font(.headline)
                    }
                    .foregroundStyle(.secondary)
                } else {
                    List(state.tray, id: \.self) { url in
                        HStack(spacing: 10) {
                            Image(nsImage: NSWorkspace.shared.icon(forFile: url.path))
                                .resizable().frame(width: 28, height: 28)
                            VStack(alignment: .leading) {
                                Text(url.lastPathComponent).lineLimit(1)
                                Text(url.deletingLastPathComponent().path)
                                    .font(.caption).foregroundStyle(.secondary).lineLimit(1)
                            }
                            Spacer()
                            Button("Chép path") {
                                Tools.copy(url.path)
                                state.status = "Đã chép đường dẫn của \(url.lastPathComponent)."
                            }
                            Button("Chép lệnh cd") {
                                let escaped = url.deletingLastPathComponent().path
                                    .replacingOccurrences(of: "'", with: "'\\''")
                                Tools.copy("cd '\(escaped)'")
                                state.status = "Đã chép lệnh cd tới thư mục chứa file."
                            }
                            Button("Hiện trong Finder") { Tools.reveal(url) }
                            Button {
                                state.tray.removeAll { $0 == url }
                            } label: {
                                Image(systemName: "xmark.circle")
                            }
                            .buttonStyle(.plain)
                        }
                        .onDrag { NSItemProvider(object: url as NSURL) }
                    }
                }
            }
            .frame(minHeight: 360)
            .onDrop(of: [UTType.fileURL], isTargeted: $isTargeted) { providers in
                for provider in providers {
                    provider.loadItem(forTypeIdentifier: UTType.fileURL.identifier, options: nil) { item, _ in
                        if let data = item as? Data,
                           let url = URL(dataRepresentation: data, relativeTo: nil) {
                            Task { @MainActor in state.addToTray([url]) }
                        }
                    }
                }
                return true
            }
        }
    }
}
