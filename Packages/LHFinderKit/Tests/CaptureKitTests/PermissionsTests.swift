import XCTest
@testable import CaptureKit

final class PermissionsTests: XCTestCase {
    private struct Fake: PermissionProbing {
        var states: [Permission: PermissionStatus]
        func status(of permission: Permission) -> PermissionStatus { states[permission] ?? .denied }
    }

    func testMissingListsOnlyWhatIsNotGrantedInTheGivenOrder() {
        let checker = PermissionChecker(probe: Fake(states: [.accessibility: .granted, .camera: .notDetermined]))
        XCTAssertEqual(checker.missing(for: [.screenRecording, .accessibility, .camera]), [.screenRecording, .camera])
    }

    func testNothingMissingWhenEverythingIsGranted() {
        let all = Dictionary(uniqueKeysWithValues: Permission.allCases.map { ($0, PermissionStatus.granted) })
        XCTAssertTrue(PermissionChecker(probe: Fake(states: all)).missing(for: Permission.allCases).isEmpty)
    }

    func testSnapshotCoversEveryPermission() {
        let snapshot = PermissionChecker(probe: Fake(states: [.microphone: .granted])).snapshot()
        XCTAssertEqual(Set(snapshot.keys), Set(Permission.allCases))
        XCTAssertEqual(snapshot[.microphone], .granted)
        XCTAssertEqual(snapshot[.camera], .denied)
    }

    func testEverySettingsLinkIsAPrivacyPane() {
        for permission in Permission.allCases {
            XCTAssertTrue(permission.settingsURL.absoluteString.hasPrefix("x-apple.systempreferences:com.apple.preference.security?Privacy_"))
        }
    }

    func testTheSystemProbeAnswersWithoutPrompting() {
        // Real system state is machine-specific; this only proves every case is readable and does not crash.
        for permission in Permission.allCases { _ = SystemPermissionProbe().status(of: permission) }
    }
}
