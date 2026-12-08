import Foundation
import AVFoundation
import ScreenCaptureKit
import CoreMedia

public enum RecordingError: Error, Equatable, LocalizedError {
    case permissionDenied, noDisplay, alreadyRecording, notRecording, outputExists, writeFailed(String)

    public var errorDescription: String? {
        switch self {
        case .permissionDenied: return "Chưa có quyền Ghi màn hình. Vào mục Quyền truy cập để cấp."
        case .noDisplay: return "Không tìm thấy màn hình để quay."
        case .alreadyRecording: return "Đang quay rồi."
        case .notRecording: return "Chưa bắt đầu quay."
        case .outputExists: return "File đích đã tồn tại; chọn tên khác."
        case .writeFailed(let reason): return "Ghi video thất bại: \(reason)"
        }
    }
}

/// Records the main display to an MP4 (H.264, optional system audio) with ScreenCaptureKit and AVAssetWriter.
/// Needs the Screen Recording permission; not exercised by tests because it cannot run without it.
public final class ScreenRecorder: NSObject, SCStreamOutput, @unchecked Sendable {
    private var stream: SCStream?
    private var writer: AVAssetWriter?
    private var input: AVAssetWriterInput?
    private var audioInput: AVAssetWriterInput?
    private var started = false
    private let queue = DispatchQueue(label: "lhfinder.recorder")
    private var output: URL?

    public override init() { super.init() }

    public var isRecording: Bool { stream != nil }

    public func start(to url: URL, framesPerSecond: Int = 30, systemAudio: Bool = false) async throws {
        guard stream == nil else { throw RecordingError.alreadyRecording }
        guard CGPreflightScreenCaptureAccess() else { throw RecordingError.permissionDenied }
        guard !FileManager.default.fileExists(atPath: url.path) else { throw RecordingError.outputExists }
        let content = try await SCShareableContent.excludingDesktopWindows(false, onScreenWindowsOnly: true)
        guard let display = content.displays.first else { throw RecordingError.noDisplay }

        let config = SCStreamConfiguration()
        config.width = display.width * 2
        config.height = display.height * 2
        config.minimumFrameInterval = CMTime(value: 1, timescale: CMTimeScale(framesPerSecond))
        config.showsCursor = true
        config.capturesAudio = systemAudio
        config.excludesCurrentProcessAudio = true

        let writer = try AVAssetWriter(outputURL: url, fileType: .mp4)
        let input = AVAssetWriterInput(mediaType: .video, outputSettings: [
            AVVideoCodecKey: AVVideoCodecType.h264, AVVideoWidthKey: config.width, AVVideoHeightKey: config.height])
        input.expectsMediaDataInRealTime = true
        writer.add(input)
        var audio: AVAssetWriterInput?
        if systemAudio {
            let a = AVAssetWriterInput(mediaType: .audio, outputSettings: [
                AVFormatIDKey: kAudioFormatMPEG4AAC, AVSampleRateKey: 48000, AVNumberOfChannelsKey: 2, AVEncoderBitRateKey: 128_000])
            a.expectsMediaDataInRealTime = true
            writer.add(a)
            audio = a
        }
        guard writer.startWriting() else { throw RecordingError.writeFailed(writer.error?.localizedDescription ?? "không rõ") }

        let stream = SCStream(filter: SCContentFilter(display: display, excludingWindows: []), configuration: config, delegate: nil)
        try stream.addStreamOutput(self, type: .screen, sampleHandlerQueue: queue)
        if systemAudio { try stream.addStreamOutput(self, type: .audio, sampleHandlerQueue: queue) }
        self.audioInput = audio
        self.writer = writer; self.input = input; self.output = url; started = false
        try await stream.startCapture()
        self.stream = stream
    }

    /// Stops and finishes the file. Returns the file; a recording that captured no frame is removed.
    public func stop() async throws -> URL {
        guard let stream, let writer, let input, let output else { throw RecordingError.notRecording }
        try await stream.stopCapture()
        self.stream = nil
        let hadFrames: Bool = queue.sync { started }
        guard hadFrames else {
            writer.cancelWriting()
            try? FileManager.default.removeItem(at: output)
            throw RecordingError.writeFailed("không có khung hình nào")
        }
        input.markAsFinished()
        audioInput?.markAsFinished()
        await writer.finishWriting()
        self.writer = nil; self.input = nil; self.audioInput = nil
        guard writer.status == .completed else {
            try? FileManager.default.removeItem(at: output)
            throw RecordingError.writeFailed(writer.error?.localizedDescription ?? "không rõ")
        }
        return output
    }

    public func stream(_ stream: SCStream, didOutputSampleBuffer buffer: CMSampleBuffer, of type: SCStreamOutputType) {
        if type == .audio {
            // System audio only after the first video frame has started the session.
            if started, buffer.isValid, let audioInput, audioInput.isReadyForMoreMediaData { audioInput.append(buffer) }
            return
        }
        guard type == .screen, buffer.isValid, let writer, let input,
              // Only frames that carry a finished image (not idle/status ones).
              let attachments = CMSampleBufferGetSampleAttachmentsArray(buffer, createIfNecessary: false) as? [[SCStreamFrameInfo: Any]],
              let raw = attachments.first?[.status] as? Int, SCFrameStatus(rawValue: raw) == .complete else { return }
        if !started {
            writer.startSession(atSourceTime: buffer.presentationTimeStamp)
            started = true
        }
        if input.isReadyForMoreMediaData { input.append(buffer) }
    }
}
