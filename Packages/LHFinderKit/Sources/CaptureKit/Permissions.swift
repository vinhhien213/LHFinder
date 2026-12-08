import Foundation
import ApplicationServices
import CoreGraphics
import AVFoundation

/// A macOS privacy permission some LHFinder features need. The app never asks silently:
/// it shows what each one is for and opens the matching System Settings pane.
public enum Permission: String, CaseIterable, Sendable {
    case accessibility, screenRecording, camera, microphone

    /// Deep link into System Settings > Privacy & Security.
    public var settingsURL: URL {
        let pane: String
        switch self {
        case .accessibility: pane = "Privacy_Accessibility"
        case .screenRecording: pane = "Privacy_ScreenCapture"
        case .camera: pane = "Privacy_Camera"
        case .microphone: pane = "Privacy_Microphone"
        }
        return URL(string: "x-apple.systempreferences:com.apple.preference.security?\(pane)")!
    }
}

public enum PermissionStatus: Equatable, Sendable {
    case granted, denied, notDetermined
}

/// Reads the current state. Injected so tests never touch the real system settings.
public protocol PermissionProbing {
    func status(of permission: Permission) -> PermissionStatus
}

/// Read-only: none of these calls shows a system prompt.
public struct SystemPermissionProbe: PermissionProbing {
    public init() {}

    public func status(of permission: Permission) -> PermissionStatus {
        switch permission {
        case .accessibility:
            return AXIsProcessTrusted() ? .granted : .denied
        case .screenRecording:
            return CGPreflightScreenCaptureAccess() ? .granted : .denied
        case .camera:
            return Self.map(AVCaptureDevice.authorizationStatus(for: .video))
        case .microphone:
            return Self.map(AVCaptureDevice.authorizationStatus(for: .audio))
        }
    }

    private static func map(_ status: AVAuthorizationStatus) -> PermissionStatus {
        switch status {
        case .authorized: return .granted
        case .notDetermined: return .notDetermined
        default: return .denied
        }
    }
}

public struct PermissionChecker {
    private let probe: PermissionProbing

    public init(probe: PermissionProbing = SystemPermissionProbe()) {
        self.probe = probe
    }

    public func status(_ permission: Permission) -> PermissionStatus {
        probe.status(of: permission)
    }

    public func snapshot() -> [Permission: PermissionStatus] {
        Dictionary(uniqueKeysWithValues: Permission.allCases.map { ($0, probe.status(of: $0)) })
    }

    /// The permissions a feature still lacks, in a stable order; empty means it can run.
    public func missing(for required: [Permission]) -> [Permission] {
        required.filter { probe.status(of: $0) != .granted }
    }
}
