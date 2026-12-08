import XCTest
@testable import ProductivityKit

private final class RunnerFake: CommandRunning {
    var calls: [String] = []
    var replies: [String: String] = [:]
    var failing: Set<String> = []

    func run(_ executable: String, _ arguments: [String]) throws -> String {
        let line = ([URL(fileURLWithPath: executable).lastPathComponent] + arguments).joined(separator: " ")
        calls.append(line)
        if failing.contains(where: { line.contains($0) }) { throw QuickControlsError.commandFailed(line) }
        return replies.first { line.contains($0.key) }?.value ?? ""
    }
}

final class QuickControlsTests: XCTestCase {
    func testDarkModeIsReadFromTheSystemStyleAndLightMeansNoValue() {
        let runner = RunnerFake()
        runner.replies["AppleInterfaceStyle"] = "Dark"
        XCTAssertTrue(QuickControls(runner: runner).isDarkMode())
        runner.replies = [:]; runner.failing = ["AppleInterfaceStyle"]
        XCTAssertFalse(QuickControls(runner: runner).isDarkMode(), "light mode makes the key missing, which `defaults` reports as an error")
    }

    func testSettingDarkModeAndMuteSendTheExactScripts() throws {
        let runner = RunnerFake()
        let controls = QuickControls(runner: runner)
        try controls.setDarkMode(true)
        try controls.setMuted(false)
        XCTAssertEqual(runner.calls, [
            "osascript -e tell application \"System Events\" to tell appearance preferences to set dark mode to true",
            "osascript -e set volume output muted false"])
    }

    func testMuteStateIsReadAsABool() throws {
        let runner = RunnerFake()
        runner.replies["output muted"] = "true"
        XCTAssertTrue(try QuickControls(runner: runner).isMuted())
    }

    func testDockAutoHideWritesTheDefaultAndRestartsTheDock() throws {
        let runner = RunnerFake()
        try QuickControls(runner: runner).setDockAutoHide(true)
        XCTAssertEqual(runner.calls, ["defaults write com.apple.dock autohide -bool true", "killall Dock"])
    }

    func testHidingDesktopIconsWritesCreateDesktopFalseAndRestartsFinder() throws {
        let runner = RunnerFake()
        let controls = QuickControls(runner: runner)
        try controls.setDesktopIconsHidden(true)
        try controls.setDesktopIconsHidden(false)
        XCTAssertEqual(runner.calls, [
            "defaults write com.apple.finder CreateDesktop -bool false", "killall Finder",
            "defaults write com.apple.finder CreateDesktop -bool true", "killall Finder"])
    }

    func testStatesAreReadFromDefaults() {
        let runner = RunnerFake()
        runner.replies["com.apple.dock autohide"] = "1"
        runner.replies["CreateDesktop"] = "0"
        let controls = QuickControls(runner: runner)
        XCTAssertTrue(controls.isDockAutoHide())
        XCTAssertTrue(controls.areDesktopIconsHidden())
    }

    func testAFailingCommandSurfacesAndTheFollowUpIsNotRun() {
        let runner = RunnerFake()
        runner.failing = ["write com.apple.dock"]
        XCTAssertThrowsError(try QuickControls(runner: runner).setDockAutoHide(true))
        XCTAssertFalse(runner.calls.contains("killall Dock"))
    }

    func testTheRealRunnerReturnsOutputAndReportsFailure() throws {
        XCTAssertEqual(try ProcessRunner().run("/bin/echo", ["hi"]), "hi")
        XCTAssertThrowsError(try ProcessRunner().run("/usr/bin/false", []))
    }
}
