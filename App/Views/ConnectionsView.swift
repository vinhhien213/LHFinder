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

    // Quick Share: the user's own Worker. URL in preferences, secret in the Keychain.
    private static let shareSecretID = UUID(uuidString: "5E1F0A52-6C3B-4D3E-9A41-0C5A7F2B9D10")!
    private let secrets = KeychainSecretStore()
    @Published var shareURL = UserDefaults.standard.string(forKey: "lhfinder.quickShareURL") ?? ""
    @Published var lastLink: URL?

    var hasShareSecret: Bool { ((try? secrets.password(for: Self.shareSecretID)) ?? nil) != nil }

    func saveQuickShare(url: String, secret: String) {
        do {
            let stored = try secrets.password(for: Self.shareSecretID) ?? ""
            _ = try QuickShareClient(baseURL: URL(string: url) ?? URL(fileURLWithPath: "/"), secret: secret.isEmpty ? stored : secret)
            UserDefaults.standard.set(url, forKey: "lhfinder.quickShareURL")
            if !secret.isEmpty { try secrets.setPassword(secret, for: Self.shareSecretID) }
            shareURL = url
            message = "Đã lưu cấu hình Quick Share."
        } catch { message = error.localizedDescription }
    }

    func quickShare(_ files: [URL]) {
        guard !files.isEmpty else { return }
        guard let url = URL(string: shareURL), let secret = (try? secrets.password(for: Self.shareSecretID)) ?? nil,
              let client = try? QuickShareClient(baseURL: url, secret: secret) else {
            message = "Chưa cấu hình Quick Share. Nhập địa chỉ Worker và mã bí mật của anh ở trên."
            return
        }
        busy = true
        message = "Đang tải \(files.count) file lên Worker của anh…"
        Task {
            do {
                let result = try await client.share(files)
                lastLink = result.url
                NSPasteboard.general.clearContents()
                NSPasteboard.general.setString(result.url.absoluteString, forType: .string)
                message = "Đã chép liên kết vào clipboard (hết hạn sau 7 ngày): \(result.url.absoluteString)"
            } catch { message = error.localizedDescription }
            busy = false
        }
    }

    // Google Drive: the customer signs in with their own Google account in the browser.
    private static let googleTokenID = UUID(uuidString: "7B2C9E41-1D5A-4F7B-8C3E-2A6D0B9F4E55")!
    private var googleClientID: String { Bundle.main.object(forInfoDictionaryKey: "LHGoogleClientID") as? String ?? "" }
    var googleAvailable: Bool { googleClientID.hasSuffix(".apps.googleusercontent.com") }
    @Published var googleSignedIn = ((try? KeychainSecretStore().password(for: ConnectionsModel.googleTokenID)) ?? nil) != nil

    private func googleClient() throws -> GoogleDriveClient {
        try GoogleDriveClient(clientID: googleClientID, clientSecret: Bundle.main.object(forInfoDictionaryKey: "LHGoogleClientSecret") as? String, refreshToken: (try secrets.password(for: Self.googleTokenID)))
    }

    func googleSignIn() {
        busy = true
        message = "Đã mở trình duyệt. Anh đăng nhập Google và cho phép LHFinder, rồi quay lại đây."
        Task {
            do {
                var client = try googleClient()
                try await client.signIn { NSWorkspace.shared.open($0) }
                if let token = client.refreshToken { try secrets.setPassword(token, for: Self.googleTokenID) }
                googleSignedIn = true
                message = "Đã đăng nhập Google Drive."
            } catch { message = error.localizedDescription }
            busy = false
            NSApp.activate(ignoringOtherApps: true)
        }
    }

    func googleSignOut() {
        try? secrets.removePassword(for: Self.googleTokenID)
        googleSignedIn = false
        message = "Đã xóa quyền đăng nhập Google khỏi máy này. Anh cũng có thể thu hồi ở myaccount.google.com/permissions."
    }

    func googleUpload(_ files: [URL]) {
        guard !files.isEmpty else { return }
        busy = true
        message = "Đang tải \(files.count) file lên Google Drive…"
        Task {
            do {
                var client = try googleClient()
                let names = try await client.upload(files)
                message = "Đã tải \(names.count) file vào thư mục LHFinder trên Drive. File trùng tên không bị ghi đè."
            } catch { message = error.localizedDescription }
            busy = false
        }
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
    @State private var shareURL = ""
    @State private var shareSecret = ""
    @State private var kind: ConnectionKind = .sftp

    var body: some View {
        Page(title: "Kết nối", subtitle: "Tự đăng nhập bằng tài khoản của anh vào máy chủ SFTP, FTP, FTPS hoặc SMB. Ứng dụng chỉ cung cấp kết nối.") {
            GroupBox("Thêm kết nối") {
                VStack(alignment: .leading, spacing: 8) {
                    Picker("Loại kết nối", selection: $kind) { ForEach(ConnectionKind.allCases, id: \.self) { Text($0.rawValue.uppercased()).tag($0) } }.frame(maxWidth: 220)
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
            GroupBox("Quick Share (Worker Cloudflare của anh)") {
                VStack(alignment: .leading, spacing: 8) {
                    TextField("Địa chỉ Worker (https://…)", text: $shareURL)
                    SecureField(model.hasShareSecret ? "Mã bí mật (đã lưu; để trống để giữ)" : "Mã bí mật (tối thiểu 16 ký tự)", text: $shareSecret)
                    HStack {
                        Button("Lưu cấu hình", systemImage: "key") { model.saveQuickShare(url: shareURL, secret: shareSecret); shareSecret = "" }
                        Button("Chia sẻ file…", systemImage: "link.badge.plus") { model.quickShare(FilePicker.files(message: "Chọn file cần chia sẻ")) }
                            .disabled(model.busy)
                    }
                    Text("Mỗi người tự triển khai Worker của mình (thư mục worker/ trong repo). File chỉ đi tới Worker đó.").font(.caption).foregroundStyle(.secondary)
                }.textFieldStyle(.roundedBorder).padding(8)
                .onAppear { shareURL = model.shareURL }
            }
            GroupBox("Google Drive (tài khoản Google của anh)") {
                HStack {
                    if model.googleSignedIn {
                        Button("Tải file lên Drive…", systemImage: "icloud.and.arrow.up") { model.googleUpload(FilePicker.files(message: "Chọn file cần tải lên Drive")) }.disabled(model.busy)
                        Button("Đăng xuất", systemImage: "rectangle.portrait.and.arrow.right") { model.googleSignOut() }
                    } else {
                        Button("Đăng nhập Google…", systemImage: "person.crop.circle.badge.checkmark") { model.googleSignIn() }.disabled(model.busy || !model.googleAvailable)
                    }
                    Text("Chỉ thấy các file LHFinder tự tải lên, không đọc phần còn lại của Drive.").font(.caption).foregroundStyle(.secondary)
                }.padding(8)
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
