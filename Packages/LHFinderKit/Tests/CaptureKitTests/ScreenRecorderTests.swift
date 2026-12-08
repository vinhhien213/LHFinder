import XCTest
@testable import CaptureKit

final class ScreenRecorderTests: XCTestCase {
    func testStoppingWithoutStartingIsAnError() async {
        let recorder = ScreenRecorder()
        XCTAssertFalse(recorder.isRecording)
        do { _ = try await recorder.stop(); XCTFail("expected notRecording") }
        catch { XCTAssertEqual(error as? RecordingError, .notRecording) }
    }

    func testStartNeverTouchesAnExistingFile() async throws {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("lh-rec-\(UUID().uuidString).mp4")
        try "keep".write(to: url, atomically: true, encoding: .utf8)
        defer { try? FileManager.default.removeItem(at: url) }
        do { try await ScreenRecorder().start(to: url); XCTFail("expected an error") }
        catch { XCTAssertTrue([.outputExists, .permissionDenied].contains(error as? RecordingError), "\(error)") }
        XCTAssertEqual(try String(contentsOf: url, encoding: .utf8), "keep")
    }
}
