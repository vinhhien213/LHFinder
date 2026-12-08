import SwiftUI

struct SystemView: View {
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
            Text(LocalizedStringKey(title)).foregroundStyle(.secondary)
            Text(value).font(.title3.bold()).lineLimit(2)
        }
        .frame(maxWidth: .infinity, minHeight: 110, alignment: .topLeading)
        .padding()
        .background(Color.secondary.opacity(0.12), in: RoundedRectangle(cornerRadius: 14))
    }
}

struct SystemInfo {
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
