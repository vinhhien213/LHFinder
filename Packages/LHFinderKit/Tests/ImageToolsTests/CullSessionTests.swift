import XCTest
@testable import ImageTools

final class CullSessionTests: XCTestCase {
    private func urls(_ names: String...) -> [URL] { names.map { URL(fileURLWithPath: "/photos/\($0).jpg") } }

    func testMarkingAdvancesAndRecordsTheDecision() {
        var session = CullSession(photos: urls("a", "b", "c"))
        session.mark(.keep)
        session.mark(.reject)
        XCTAssertEqual(session.index, 2)
        XCTAssertEqual(session.decision(session.photos[0]), .keep)
        XCTAssertEqual(session.decision(session.photos[1]), .reject)
        XCTAssertEqual(session.decision(session.photos[2]), .undecided)
    }

    func testNavigationStaysInsideTheList() {
        var session = CullSession(photos: urls("a", "b"))
        session.previous(); XCTAssertEqual(session.index, 0)
        session.next(); session.next(); session.next(); XCTAssertEqual(session.index, 1)
        session.jump(to: 0); XCTAssertEqual(session.index, 0)
        session.jump(to: 9); XCTAssertEqual(session.index, 0)
    }

    func testMarkingTheLastPhotoStaysOnIt() {
        var session = CullSession(photos: urls("a"))
        session.mark(.keep)
        XCTAssertEqual(session.index, 0)
        XCTAssertEqual(session.decision(session.photos[0]), .keep)
    }

    func testStarsAreClampedToZeroThroughFive() {
        var session = CullSession(photos: urls("a"))
        session.setStars(9); XCTAssertEqual(session.rating(session.photos[0]), 5)
        session.setStars(-3); XCTAssertEqual(session.rating(session.photos[0]), 0)
        session.setStars(3); XCTAssertEqual(session.rating(session.photos[0]), 3)
    }

    func testSummaryCountsEachState() {
        var session = CullSession(photos: urls("a", "b", "c", "d"))
        session.mark(.keep); session.mark(.reject); session.mark(.reject)
        let summary = session.summary
        XCTAssertEqual([summary.kept, summary.rejected, summary.undecided], [1, 2, 1])
    }

    func testComparisonPartnerIsTheNextPhotoAndMissingOnTheLast() {
        var session = CullSession(photos: urls("a", "b"))
        XCTAssertEqual(session.comparisonPartner, session.photos[1])
        session.next()
        XCTAssertNil(session.comparisonPartner)
    }

    func testDuplicatePhotosAreListedOnce() {
        XCTAssertEqual(CullSession(photos: urls("a", "a", "b")).photos.count, 2)
    }

    func testApplyRejectsTrashesOnlyRejectedAndDropsThemFromTheSession() throws {
        var session = CullSession(photos: urls("a", "b", "c"))
        session.mark(.keep); session.mark(.reject); session.mark(.reject)
        var trashed: [URL] = []
        let moved = try session.applyRejects { trashed.append($0); return URL(fileURLWithPath: "/trash/\($0.lastPathComponent)") }
        XCTAssertEqual(trashed.map(\.lastPathComponent), ["b.jpg", "c.jpg"])
        XCTAssertEqual(moved.map { $0.1.lastPathComponent }, ["b.jpg", "c.jpg"])
        XCTAssertEqual(session.photos.map(\.lastPathComponent), ["a.jpg"])
        XCTAssertEqual(session.index, 0)
    }

    func testAFailureKeepsThePhotosThatWereNotTrashed() {
        var session = CullSession(photos: urls("a", "b", "c"))
        session.mark(.reject); session.mark(.reject); session.mark(.reject)
        var calls = 0
        XCTAssertThrowsError(try session.applyRejects { url in
            calls += 1
            if calls == 2 { throw CocoaError(.fileWriteNoPermission) }
            return url
        })
        XCTAssertEqual(session.photos.map(\.lastPathComponent), ["b.jpg", "c.jpg"], "a.jpg was trashed, the rest remain")
    }

    func testTheSessionSurvivesEncodingAndDecoding() throws {
        var session = CullSession(photos: urls("a", "b"))
        session.mark(.keep); session.setStars(4)
        let copy = try JSONDecoder().decode(CullSession.self, from: JSONEncoder().encode(session))
        XCTAssertEqual(copy, session)
    }
}
