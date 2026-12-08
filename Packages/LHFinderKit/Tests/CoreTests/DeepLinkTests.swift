import XCTest
@testable import Core

final class DeepLinkTests: XCTestCase {
    private func parse(_ text: String) -> DeepLink? { URL(string: text).flatMap(DeepLink.parse) }

    func testOpenKnownScreens() {
        XCTAssertEqual(parse("lhfinder://open/rename"), .open(screen: "rename"))
        XCTAssertEqual(parse("LHFinder://OPEN/Cleanup"), .open(screen: "cleanup"))
    }

    func testUnknownScreenAndUnknownHostAreIgnored() {
        XCTAssertNil(parse("lhfinder://open/../../etc"))
        XCTAssertNil(parse("lhfinder://open"))
        XCTAssertNil(parse("lhfinder://delete/everything"))
        XCTAssertNil(parse("lhfinder://move?from=/a&to=/b"))
    }

    func testWrongSchemeIsIgnored() {
        XCTAssertNil(parse("https://open/rename"))
        XCTAssertNil(parse("mfinder://open/rename"))
    }

    func testSearchDecodesAndTrims() {
        XCTAssertEqual(parse("lhfinder://search?q=h%E1%BB%A3p%20%C4%91%E1%BB%93ng%20"), .search(query: "hợp đồng"))
    }

    func testSearchNeedsAQueryAndStripsControlCharacters() {
        XCTAssertNil(parse("lhfinder://search"))
        XCTAssertNil(parse("lhfinder://search?q=%20%20"))
        XCTAssertEqual(parse("lhfinder://search?q=a%0Ab%00c"), .search(query: "abc"))
    }

    func testSearchQueryIsCapped() {
        let long = String(repeating: "a", count: 1000)
        guard case .search(let query)? = parse("lhfinder://search?q=\(long)") else { return XCTFail("expected a search") }
        XCTAssertEqual(query.count, DeepLink.maxQueryLength)
    }
}
