import Foundation
import AVFoundation

public enum MediaError: Error, Equatable, LocalizedError {
    case cannotOpen
    case noAudioTrack
    case outputExists
    case unsupported
    case exportFailed(String)
    case invalidRange

    public var errorDescription: String? {
        switch self {
        case .cannotOpen: return "Không mở được file nguồn."
        case .noAudioTrack: return "File không có âm thanh."
        case .outputExists: return "File đích đã tồn tại; chọn tên khác."
        case .unsupported: return "Máy này không hỗ trợ kiểu chuyển đổi này."
        case .invalidRange: return "Đoạn cắt hoặc tốc độ không hợp lệ."
        case .exportFailed(let reason): return "Xuất file thất bại: \(reason)"
        }
    }
}

public enum VideoQuality: String, CaseIterable, Sendable {
    case high, medium, low

    var preset: String {
        switch self {
        case .high: return AVAssetExportPreset1920x1080
        case .medium: return AVAssetExportPreset1280x720
        case .low: return AVAssetExportPreset640x480
        }
    }
}

/// Audio and video conversion with the system encoders. Never overwrites: an existing
/// output is an error, and a failed export leaves no partial file behind.
public enum MediaConverter {
    /// Any audio or video file to AAC in an .m4a file.
    public static func extractAudio(from input: URL, to output: URL) async throws {
        let asset = AVURLAsset(url: input)
        guard let tracks = try? await asset.loadTracks(withMediaType: .audio) else { throw MediaError.cannotOpen }
        guard !tracks.isEmpty else { throw MediaError.noAudioTrack }
        try await export(asset, preset: AVAssetExportPresetAppleM4A, type: .m4a, to: output)
    }

    /// Re-encodes a video as MP4 (H.264/AAC) at a lower resolution.
    public static func compressVideo(_ input: URL, to output: URL, quality: VideoQuality = .medium) async throws {
        let asset = AVURLAsset(url: input)
        guard let tracks = try? await asset.loadTracks(withMediaType: .video), !tracks.isEmpty else { throw MediaError.cannotOpen }
        try await export(asset, preset: quality.preset, type: .mp4, to: output)
    }

    static func export(_ asset: AVAsset, preset: String, type: AVFileType, to output: URL) async throws {
        guard !FileManager.default.fileExists(atPath: output.path) else { throw MediaError.outputExists }
        guard let session = AVAssetExportSession(asset: asset, presetName: preset),
              session.supportedFileTypes.contains(type) else { throw MediaError.unsupported }
        session.outputURL = output
        session.outputFileType = type
        await withCheckedContinuation { (done: CheckedContinuation<Void, Never>) in
            session.exportAsynchronously { done.resume() }
        }
        guard session.status == .completed else {
            try? FileManager.default.removeItem(at: output)
            throw MediaError.exportFailed(session.error?.localizedDescription ?? "không rõ lý do")
        }
    }
}
