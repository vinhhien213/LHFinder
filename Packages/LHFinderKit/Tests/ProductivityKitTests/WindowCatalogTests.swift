import XCTest
@testable import ProductivityKit

final class WindowCatalogTests: XCTestCase {
    private func entry(_ id: UInt32, _ pid: Int32, _ app: String, size: CGFloat = 400) -> WindowEntry {
        WindowEntry(id: id, pid: pid, app: app, title: "w\(id)", frame: CGRect(x: 0, y: 0, width: size, height: size))
    }

    func testGroupsByAppKeepingFrontToBackOrder() {
        let groups = WindowCatalog.group([entry(1, 10, "Safari"), entry(2, 20, "Notes"), entry(3, 10, "Safari")])
        XCTAssertEqual(groups.map(\.app), ["Safari", "Notes"])
        XCTAssertEqual(groups[0].windows.map(\.id), [1, 3])
    }

    func testDropsTinyWindowsAndTheExcludedApp() {
        let groups = WindowCatalog.group([entry(1, 10, "Safari", size: 20), entry(2, 99, "LHFinder"), entry(3, 20, "Notes")], excludingPID: 99)
        XCTAssertEqual(groups.map(\.app), ["Notes"])
    }

    func testDockTitleLookupIgnoresCase() {
        let groups = WindowCatalog.group([entry(1, 10, "Safari"), entry(2, 20, "Notes")])
        XCTAssertEqual(WindowCatalog.windows(forDockTitle: "notes", in: groups).map(\.id), [2])
        XCTAssertTrue(WindowCatalog.windows(forDockTitle: "Mail", in: groups).isEmpty)
    }

    func testTheLiveListDoesNotCrash() {
        _ = WindowCatalog.current()
    }
}
