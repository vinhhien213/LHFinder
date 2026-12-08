import SwiftUI
import AppKit
import UniformTypeIdentifiers

struct ContentView: View {
    @EnvironmentObject private var state: AppState

    var body: some View {
        NavigationSplitView {
            List(AppSection.allCases, selection: Binding<AppSection?>(get: { state.section }, set: { if let value = $0 { state.section = value } })) { section in
                Label(section.rawValue, systemImage: section.icon)
                    .tag(section)
            }
            .navigationTitle("LHFinder")
            .frame(minWidth: 210)
        } detail: {
            VStack(spacing: 0) {
                detail
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                Divider()
                HStack(alignment: .top, spacing: 8) {
                    Image(systemName: "info.circle")
                    Text(state.status)
                        .font(.callout)
                        .textSelection(.enabled)
                    Spacer()
                }
                .padding(10)
                .background(Color.secondary.opacity(0.12))
            }
        }
    }

    @ViewBuilder
    private var detail: some View {
        switch state.section {
        case .dashboard: DashboardView()
        case .tray: TrayView()
        case .rename: RenameView()
        case .media: MediaView()
        case .search: SearchView()
        case .system: SystemView()
        }
    }
}

private struct Page<Content: View>: View {
    let title: String
    let subtitle: String
    @ViewBuilder var content: Content

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(title).font(.largeTitle.bold())
                    Text(subtitle).foregroundStyle(.secondary)
                }
                content
            }
            .padding(24)
            .frame(maxWidth: 860, alignment: .leading)
        }
    }
}

private struct DashboardView: View {
    @EnvironmentObject private var state: AppState

    private struct Feature: Identifiable {
        let title: String
        let detail: String
        let section: AppSection
        var id: String { title }
    }

    private let features: [Feature] = [
        Feature(title: "Khay tạm", detail: "Kéo file vào giữ tạm, kéo ra nơi khác, chép đường dẫn.", section: .tray),
        Feature(title: "Đổi tên hàng loạt", detail: "Xem trước tên mới, chống ghi đè, hoàn tác được.", section: .rename),
        Feature(title: "Ảnh & PDF", detail: "Nén, đổi kích thước, đổi định dạng ảnh; gộp PDF.", section: .media),
        Feature(title: "Tìm file & OCR", detail: "Tìm theo tên và nội dung text; đọc chữ trong ảnh trên máy.", section: .search),
        Feature(title: "Hệ thống", detail: "Dung lượng đĩa, RAM và thời gian máy đã chạy.", section: .system)
    ]

    var body: some View {
        Page(title: "LHFinder",
             subtitle: "Bản học lại theo ý tưởng công cụ bổ trợ Finder, với tên và code riêng. Chạy trên macOS 14 trở lên.") {
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 240), spacing: 14)], spacing: 14) {
                ForEach(features) { feature in
                    Button {
                        state.section = feature.section
                    } label: {
                        VStack(alignment: .leading, spacing: 8) {
                            Image(systemName: feature.section.icon).font(.title2)
                            Text(feature.title).font(.headline)
                            Text(feature.detail)
                                .font(.callout)
                                .foregroundStyle(.secondary)
                                .multilineTextAlignment(.leading)
                        }
                        .frame(maxWidth: .infinity, minHeight: 110, alignment: .topLeading)
                        .padding()
                    }
                    .buttonStyle(.plain)
                    .background(Color.secondary.opacity(0.12), in: RoundedRectangle(cornerRadius: 14))
                }
            }

            HStack(spacing: 12) {
                Button("Chụp vùng màn hình vào clipboard", systemImage: "camera.viewfinder") {
                    Tools.screenshotToClipboard()
                    state.status = "Kéo chọn vùng cần chụp. Ảnh sẽ nằm trong clipboard, dán bằng ⌘V."
                }
                Button("Tạo file ghi chú mới…", systemImage: "doc.badge.plus") {
                    state.createNote()
                }
            }

            GroupBox("Nguyên tắc an toàn của bản MVP") {
                VStack(alignment: .leading, spacing: 6) {
                    Text("• Ảnh và PDF luôn xuất ra file mới, không sửa file gốc.")
                    Text("• Đổi tên có xem trước, từ chối ghi đè và có hoàn tác.")
                    Text("• Không tự xóa file, không cần quyền Accessibility. Riêng chụp màn hình có thể khiến macOS hỏi quyền Screen Recording lần đầu.")
                    Text("• Tìm kiếm và OCR chạy trên máy, không tải dữ liệu lên mạng.")
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(6)
            }
        }
    }
}

private struct TrayView: View {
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

private struct RenameView: View {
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

private struct MediaView: View {
    @EnvironmentObject private var state: AppState

    var body: some View {
        Page(title: "Ảnh & PDF",
             subtitle: "Mọi thao tác đều tạo file mới. File gốc luôn được giữ nguyên.") {
            GroupBox("Ảnh: nén, đổi kích thước, đổi định dạng") {
                VStack(alignment: .leading, spacing: 12) {
                    HStack {
                        Button("Chọn ảnh…", systemImage: "photo") { state.chooseImages() }
                        Text(state.imageFiles.isEmpty ? "Chưa chọn ảnh" : "\(state.imageFiles.count) ảnh đã chọn")
                            .foregroundStyle(.secondary)
                        Spacer()
                        Picker("Định dạng", selection: $state.imageFormat) {
                            Text("JPEG").tag("jpeg")
                            Text("PNG").tag("png")
                        }
                        .frame(width: 180)
                    }
                    HStack {
                        Text("Cạnh dài tối đa: \(Int(state.imageMaxDimension)) px")
                            .frame(width: 190, alignment: .leading)
                        Slider(value: $state.imageMaxDimension, in: 320...6000, step: 40)
                    }
                    HStack {
                        Text("Chất lượng JPEG: \(Int(state.imageQuality * 100))%")
                            .frame(width: 190, alignment: .leading)
                        Slider(value: $state.imageQuality, in: 0.3...1.0, step: 0.01)
                    }
                    Button("Xuất ảnh sang thư mục…", systemImage: "square.and.arrow.up") {
                        state.convertImages()
                    }
                    .buttonStyle(.borderedProminent)
                    .disabled(state.imageFiles.isEmpty)
                }
                .padding(8)
            }

            GroupBox("PDF: gộp nhiều file thành một") {
                VStack(alignment: .leading, spacing: 12) {
                    HStack {
                        Button("Chọn PDF…", systemImage: "doc.on.doc") { state.choosePDFs() }
                        Text(state.pdfFiles.isEmpty ? "Chưa chọn PDF" : "\(state.pdfFiles.count) PDF đã chọn")
                            .foregroundStyle(.secondary)
                    }
                    if !state.pdfFiles.isEmpty {
                        ForEach(Array(state.pdfFiles.enumerated()), id: \.offset) { index, url in
                            Text("\(index + 1). \(url.lastPathComponent)")
                                .lineLimit(1)
                        }
                    }
                    Button("Gộp và lưu PDF…", systemImage: "arrow.triangle.merge") {
                        state.mergePDFs()
                    }
                    .buttonStyle(.borderedProminent)
                    .disabled(state.pdfFiles.count < 2)
                }
                .padding(8)
            }
        }
    }
}

private struct SearchView: View {
    @EnvironmentObject private var state: AppState

    var body: some View {
        Page(title: "Tìm file & OCR",
             subtitle: "Tìm theo tên file và nội dung các file text nhỏ. OCR dùng Vision của macOS, xử lý trên máy.") {
            HStack {
                Button("Chọn thư mục…", systemImage: "folder") { state.chooseSearchFolder() }
                Text(state.searchFolder?.path ?? "Chưa chọn thư mục")
                    .foregroundStyle(.secondary).lineLimit(1)
            }
            HStack {
                TextField("Từ khóa cần tìm", text: $state.searchQuery)
                    .textFieldStyle(.roundedBorder)
                    .onSubmit { state.runSearch() }
                Button("Tìm", systemImage: "magnifyingglass") { state.runSearch() }
                    .buttonStyle(.borderedProminent)
            }

            if !state.searchResults.isEmpty {
                List(state.searchResults, id: \.self) { url in
                    HStack {
                        VStack(alignment: .leading) {
                            Text(url.lastPathComponent).lineLimit(1)
                            Text(url.deletingLastPathComponent().path)
                                .font(.caption).foregroundStyle(.secondary).lineLimit(1)
                        }
                        Spacer()
                        Button("Chép path") { Tools.copy(url.path) }
                        Button("Hiện trong Finder") { Tools.reveal(url) }
                    }
                }
                .frame(minHeight: 240)
            }

            GroupBox("Đọc chữ trong ảnh (OCR tiếng Việt + tiếng Anh)") {
                VStack(alignment: .leading, spacing: 10) {
                    HStack {
                        Button("Chọn ảnh và đọc chữ…", systemImage: "text.viewfinder") {
                            state.runOCR()
                        }
                        Button("Chép kết quả") {
                            Tools.copy(state.ocrText)
                            state.status = "Đã chép văn bản OCR vào clipboard."
                        }
                        .disabled(state.ocrText.isEmpty)
                    }
                    TextEditor(text: $state.ocrText)
                        .font(.body)
                        .frame(minHeight: 150)
                        .overlay(RoundedRectangle(cornerRadius: 8)
                            .stroke(Color.secondary.opacity(0.3)))
                }
                .padding(8)
            }
        }
    }
}

private struct SystemView: View {
    @State private var refreshID = UUID()

    var body: some View {
        Page(title: "Hệ thống",
             subtitle: "Thông tin đọc trực tiếp từ máy, không gửi đi đâu.") {
            let info = SystemInfo.current()
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 220), spacing: 14)], spacing: 14) {
                card("Ổ đĩa còn trống", info.freeDisk, "internaldrive")
                card("Tổng dung lượng ổ", info.totalDisk, "externaldrive")
                card("RAM vật lý", info.memory, "memorychip")
                card("Máy đã chạy", info.uptime, "clock")
                card("macOS", info.osVersion, "apple.logo")
                card("Kiến trúc", info.architecture, "cpu")
            }
            .id(refreshID)
            Button("Làm mới", systemImage: "arrow.clockwise") {
                refreshID = UUID()
            }
        }
    }

    private func card(_ title: String, _ value: String, _ icon: String) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Image(systemName: icon).font(.title2)
            Text(title).foregroundStyle(.secondary)
            Text(value).font(.title3.bold()).lineLimit(2)
        }
        .frame(maxWidth: .infinity, minHeight: 110, alignment: .topLeading)
        .padding()
        .background(Color.secondary.opacity(0.12), in: RoundedRectangle(cornerRadius: 14))
    }
}

private struct SystemInfo {
    let freeDisk: String
    let totalDisk: String
    let memory: String
    let uptime: String
    let osVersion: String
    let architecture: String

    static func current() -> SystemInfo {
        let home = FileManager.default.homeDirectoryForCurrentUser
        let values = try? home.resourceValues(forKeys: [
            .volumeAvailableCapacityForImportantUsageKey,
            .volumeTotalCapacityKey
        ])
        let formatter = ByteCountFormatter()
        formatter.countStyle = .file
        let free = values?.volumeAvailableCapacityForImportantUsage ?? 0
        let total = Int64(values?.volumeTotalCapacity ?? 0)
        let seconds = Int(ProcessInfo.processInfo.systemUptime)
        let uptime = "\(seconds / 86400) ngày \((seconds % 86400) / 3600) giờ \((seconds % 3600) / 60) phút"
        #if arch(arm64)
        let arch = "Apple Silicon (arm64)"
        #else
        let arch = "Intel (x86_64)"
        #endif
        return SystemInfo(
            freeDisk: formatter.string(fromByteCount: free),
            totalDisk: formatter.string(fromByteCount: total),
            memory: formatter.string(fromByteCount: Int64(ProcessInfo.processInfo.physicalMemory)),
            uptime: uptime,
            osVersion: ProcessInfo.processInfo.operatingSystemVersionString,
            architecture: arch
        )
    }
}
