import XCTest
@testable import ProductivityKit

final class KeepAwakeTests: XCTestCase {
    /// What `pmset -g assertions` lists right now.
    private func systemAssertions() throws -> String {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/pmset")
        process.arguments = ["-g", "assertions"]
        let pipe = Pipe()
        process.standardOutput = pipe
        try process.run()
        let data = pipe.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()
        return String(decoding: data, as: UTF8.self)
    }

    func testStartCreatesSystemAssertionsAndStopReleasesThem() throws {
        let awake = KeepAwake()
        XCTAssertFalse(awake.isActive)
        try awake.start()
        XCTAssertTrue(awake.isActive)
        XCTAssertTrue(try systemAssertions().contains(KeepAwake.reason), "the system must list our assertion")
        awake.stop()
        XCTAssertFalse(awake.isActive)
        XCTAssertFalse(try systemAssertions().contains(KeepAwake.reason), "stop must release it")
    }

    func testADurationEndsByItselfAndCallsBack() throws {
        let awake = KeepAwake()
        let finished = expectation(description: "finished")
        try awake.start(duration: 0.2) { finished.fulfill() }
        XCTAssertNotNil(awake.endsAt)
        wait(for: [finished], timeout: 3)
        XCTAssertFalse(awake.isActive)
        XCTAssertNil(awake.endsAt)
    }

    func testRestartingDoesNotLeakAssertions() throws {
        let awake = KeepAwake()
        try awake.start(); try awake.start()
        awake.stop()
        XCTAssertFalse(try systemAssertions().contains(KeepAwake.reason))
    }
}
