import Foundation

/// Runs a system command. A protocol so tests can check the exact command lines without changing the system.
public protocol CommandRunning {
    /// - Returns: standard output; throws `QuickControlsError.commandFailed` on a non-zero exit.
    func run(_ executable: String, _ arguments: [String]) throws -> String
}

public enum QuickControlsError: Error, LocalizedError, Equatable {
    case commandFailed(String)

    public var errorDescription: String? {
        switch self {
        case .commandFailed(let command): return "Lệnh hệ thống không chạy được (\(command)). macOS có thể đang chờ anh cho phép điều khiển ở Cài đặt Hệ thống > Quyền riêng tư."
        }
    }
}

public struct ProcessRunner: CommandRunning {
    public init() {}

    public func run(_ executable: String, _ arguments: [String]) throws -> String {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: executable)
        process.arguments = arguments
        let output = Pipe()
        process.standardOutput = output
        process.standardError = Pipe()
        try process.run()
        let data = output.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()
        guard process.terminationStatus == 0 else { throw QuickControlsError.commandFailed(URL(fileURLWithPath: executable).lastPathComponent) }
        return String(decoding: data, as: UTF8.self).trimmingCharacters(in: .whitespacesAndNewlines)
    }
}

/// One-tap system switches: Dark Mode, mute, Dock auto-hide, desktop icons.
/// Each uses a documented system command; changing one may make macOS ask for permission.
public struct QuickControls {
    private let runner: CommandRunning

    public init(runner: CommandRunning = ProcessRunner()) { self.runner = runner }

    public func isDarkMode() -> Bool {
        (try? runner.run("/usr/bin/defaults", ["read", "-g", "AppleInterfaceStyle"]))?.lowercased() == "dark"
    }

    public func setDarkMode(_ on: Bool) throws {
        _ = try runner.run("/usr/bin/osascript", ["-e", "tell application \"System Events\" to tell appearance preferences to set dark mode to \(on)"])
    }

    public func isMuted() throws -> Bool {
        try runner.run("/usr/bin/osascript", ["-e", "output muted of (get volume settings)"]) == "true"
    }

    public func setMuted(_ muted: Bool) throws {
        _ = try runner.run("/usr/bin/osascript", ["-e", "set volume output muted \(muted)"])
    }

    public func isDockAutoHide() -> Bool {
        (try? runner.run("/usr/bin/defaults", ["read", "com.apple.dock", "autohide"])) == "1"
    }

    /// Restarts the Dock to apply the change.
    public func setDockAutoHide(_ on: Bool) throws {
        _ = try runner.run("/usr/bin/defaults", ["write", "com.apple.dock", "autohide", "-bool", on ? "true" : "false"])
        _ = try runner.run("/usr/bin/killall", ["Dock"])
    }

    public func areDesktopIconsHidden() -> Bool {
        (try? runner.run("/usr/bin/defaults", ["read", "com.apple.finder", "CreateDesktop"])) == "0"
    }

    /// Restarts Finder to apply the change (open Finder windows reopen).
    public func setDesktopIconsHidden(_ hidden: Bool) throws {
        _ = try runner.run("/usr/bin/defaults", ["write", "com.apple.finder", "CreateDesktop", "-bool", hidden ? "false" : "true"])
        _ = try runner.run("/usr/bin/killall", ["Finder"])
    }
}
