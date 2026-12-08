import Foundation
import AVFoundation

public enum CompanionError: Error, Equatable, LocalizedError {
    case outputExists, permissionDenied(Permission), noDevice, failed(String)

    public var errorDescription: String? {
        switch self {
        case .outputExists: return "File đích đã tồn tại; chọn tên khác."
        case .permissionDenied(let p): return p == .camera ? "Chưa có quyền Camera. Vào mục Quyền truy cập để cấp." : "Chưa có quyền Micro. Vào mục Quyền truy cập để cấp."
        case .noDevice: return "Không tìm thấy micro hoặc camera."
        case .failed(let reason): return "Không ghi được: \(reason)"
        }
    }
}

/// Records the microphone (.m4a) and/or the webcam (.mov) into separate files next to the screen video,
/// so the user can mix them later. Asks for camera/microphone access only when started, because the user pressed record.
public final class CompanionRecorder: NSObject, AVCaptureFileOutputRecordingDelegate, @unchecked Sendable {
    private var audioRecorder: AVAudioRecorder?
    private var session: AVCaptureSession?
    private var movieOutput: AVCaptureMovieFileOutput?
    private var finished: CheckedContinuation<Void, Never>?

    public override init() { super.init() }

    public var isRecording: Bool { audioRecorder != nil || session != nil }

    /// Starts whichever of `microphone` and `webcam` is non-nil. Existing files are never overwritten;
    /// if anything fails nothing is left running.
    public func start(microphone: URL?, webcam: URL?) async throws {
        for url in [microphone, webcam].compactMap({ $0 }) where FileManager.default.fileExists(atPath: url.path) { throw CompanionError.outputExists }
        if microphone != nil, !(await Self.access(.audio)) { throw CompanionError.permissionDenied(.microphone) }
        if webcam != nil, !(await Self.access(.video)) { throw CompanionError.permissionDenied(.camera) }
        do {
            if let microphone { try startMicrophone(microphone) }
            if let webcam { try startWebcam(webcam) }
        } catch {
            _ = await stop()
            throw error
        }
    }

    /// Stops everything and waits until the files are finished.
    @discardableResult
    public func stop() async -> [URL] {
        var files: [URL] = []
        if let recorder = audioRecorder { recorder.stop(); files.append(recorder.url); audioRecorder = nil }
        if let output = movieOutput, let session {
            if output.isRecording {
                await withCheckedContinuation { (done: CheckedContinuation<Void, Never>) in
                    finished = done
                    output.stopRecording()
                }
            }
            session.stopRunning()
            if let url = output.outputFileURL { files.append(url) }
        }
        session = nil; movieOutput = nil
        return files
    }

    private func startMicrophone(_ url: URL) throws {
        let recorder = try AVAudioRecorder(url: url, settings: [
            AVFormatIDKey: kAudioFormatMPEG4AAC, AVSampleRateKey: 44100, AVNumberOfChannelsKey: 1, AVEncoderBitRateKey: 96_000])
        guard recorder.record() else { throw CompanionError.failed("micro không bắt đầu") }
        audioRecorder = recorder
    }

    private func startWebcam(_ url: URL) throws {
        guard let camera = AVCaptureDevice.default(for: .video) else { throw CompanionError.noDevice }
        let session = AVCaptureSession()
        let input = try AVCaptureDeviceInput(device: camera)
        let output = AVCaptureMovieFileOutput()
        guard session.canAddInput(input), session.canAddOutput(output) else { throw CompanionError.failed("không thêm được camera") }
        session.addInput(input)
        session.addOutput(output)
        session.startRunning()
        output.startRecording(to: url, recordingDelegate: self)
        self.session = session; self.movieOutput = output
    }

    public func fileOutput(_ output: AVCaptureFileOutput, didFinishRecordingTo outputFileURL: URL, from connections: [AVCaptureConnection], error: Error?) {
        finished?.resume()
        finished = nil
    }

    private static func access(_ type: AVMediaType) async -> Bool {
        switch AVCaptureDevice.authorizationStatus(for: type) {
        case .authorized: return true
        case .notDetermined: return await AVCaptureDevice.requestAccess(for: type)
        default: return false
        }
    }
}
