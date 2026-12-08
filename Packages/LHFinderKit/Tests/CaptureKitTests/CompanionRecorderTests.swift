import XCTest
@testable import CaptureKit

final class CompanionRecorderTests: XCTestCase {
    func testExistingFilesAreRefusedBeforeAnythingStarts() async throws {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("lh-comp-\(UUID().uuidString).m4a")
        try "keep".write(to: url, atomically: true, encoding: .utf8)
        defer { try? FileManager.default.removeItem(at: url) }
        let recorder = CompanionRecorder()
        do { try await recorder.start(microphone: url, webcam: nil); XCTFail("expected outputExists") }
        catch { XCTAssertEqual(error as? CompanionError, .outputExists) }
        XCTAssertFalse(recorder.isRecording)
        XCTAssertEqual(try String(contentsOf: url, encoding: .utf8), "keep")
    }

    func testStartingNothingAndStoppingAreHarmless() async throws {
        let recorder = CompanionRecorder()
        try await recorder.start(microphone: nil, webcam: nil)
        XCTAssertFalse(recorder.isRecording)
        let files = await recorder.stop()
        XCTAssertTrue(files.isEmpty)
    }
}
