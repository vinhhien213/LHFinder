import SwiftUI
import AppKit
import Connections

/// Bring-your-own-account servers (SFTP, FTP, FTPS, SMB). The user types their own server and login; the password goes
/// to the Keychain. Nothing is sent anywhere except to the server the user entered.
@MainActor
final class ConnectionsModel: ObservableObject {
    @Published var connections: [Connection] = []
    @Published var message = "Nhập máy chủ và tài khoản của anh. Mật khẩu được lưu trong Keychain của máy này."
    @Published var busy = false
    private var store: ConnectionStore?

    init() {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0].appendingPathComponent("LHFinder")
        store = try? ConnectionStore(fileURL: base.appendingPathComponent("connections.json"), secrets: KeychainSecretStore())
        connections = store?.connections ?? []
    }

    func save(_ connection: Connection, password: String) {
        do {
            try store?.save(connection, password: password.isEmpty ? nil : password)
            connections = store?.connections ?? []
            message = "Đã lưu “\(connection.name)”."
        } catch { message = error.localizedDescription }
    }

    func remove(_ connection: Connection) {
        do { try store?.remove(connection.id); connections = store?.connections ?? []; message = "Đã xóa “\(connection.name)” và mật khẩu của nó." }
        catch { message = error.localizedDescription }
    }

    func open(_ connection: Connection) {
        guard let url = connection.smbURL else { return }
        NSWorkspace.shared.open(url)   // macOS mounts it and asks for the password itself
        message = "Đang mở \(connection.host)… Khi đã gắn, nó là một thư mục bình thường nên dùng được Copy To."
    }

    func upload(_ files: [URL], to connection: Connection) {
        guard !files.isEmpty, let password = try? store?.password(for: connection.id) else {
            message = "Chưa có mật khẩu cho “\(connection.name)”. Sửa kết nối và nhập mật khẩu."
            return
        }
        busy = true
        message = "Đang tải \(files.count) file lên “\(connection.name)”…"
        Task {
            let result = await Task.detached(priority: .userInitiated) { () -> Result<[String], Error> in
                Result { try files.map { try CurlUploader.upload($0, to: connection, password: password) } }
            }.value
            busy = false
            switch result {
            case .success(let names): message = "Đã tải lên \(names.count) file. File trùng tên được đặt tên mới, không ghi đè."
            case .failure(let error): message = error.localizedDescription
            }
        }
    }
}

struct ConnectionsView: View {
    @StateObject private var model = ConnectionsModel()
    @State private var name = ""
    @State private var host = ""
    @State private var user = ""
    @State private var path = ""
    @State private var password = ""
    @State private var port = ""
    @State private var kind: ConnectionKind = .sftp

    var body: some View {
        Page(title: "Kết nối", subtitle: "Tự đăng nhập bằng tài khoản của anh vào máy chủ SFTP, FTP, FTPS hoặc SMB. Ứng dụng chỉ cung cấp kết nối.") {
            GroupBox("Thêm kết nối") {
                VStack(alignment: .leading, spacing: 8) {
                    Picker("Loại", selection: $kind) { ForEach(ConnectionKind.allCases, id: \.self) { Text($0.rawValue.uppercased()).tag($0) } }.frame(maxWidth: 220)
                    TextField("Tên gọi", text: $name)
                    HStack { TextField("Máy chủ", text: $host); TextField("Cổng (tùy chọn)", text: $port).frame(width: 130) }
                    HStack { TextField("Tài khoản", text: $user); SecureField(kind == .smb ? "Mật khẩu (macOS sẽ hỏi)" : "Mật khẩu", text: $password) }
                    TextField(kind == .smb ? "Thư mục chia sẻ (ví dụ share/docs)" : "Thư mục trên máy chủ (tùy chọn)", text: $path)
                    Button("Lưu kết nối", systemImage: "plus.circle") {
                        model.save(Connection(name: name, kind: kind, host: host, port: Int(port), username: user, remotePath: path), password: password)
                        password = ""
                    }
                }.textFieldStyle(.roundedBorder).padding(8)
            }
            GroupBox("Kết nối đã lưu") {
                VStack(alignment: .leading, spacing: 8) {
                    if model.connections.isEmpty { Text("Chưa có kết nối nào.").foregroundStyle(.secondary) }
                    ForEach(model.connections) { connection in
                        HStack {
                            Text("\(connection.name) · \(connection.kind.rawValue.uppercased()) · \(connection.host)")
                            Spacer()
                            if connection.kind == .smb {
                                Button("Mở", systemImage: "externaldrive.connected.to.line.below") { model.open(connection) }
                            } else {
                                Button("Tải file lên…", systemImage: "arrow.up.doc") { model.upload(FilePicker.files(message: "Chọn file cần tải lên"), to: connection) }
                                    .disabled(model.busy)
                            }
                            Button("Xóa", systemImage: "trash", role: .destructive) { model.remove(connection) }
                        }
                    }
                    if model.busy { ProgressView().controlSize(.small) }
                    Text(model.message).foregroundStyle(.secondary)
                }.padding(8)
            }
        }
    }
}
