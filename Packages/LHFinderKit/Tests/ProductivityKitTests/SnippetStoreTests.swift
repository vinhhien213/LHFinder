import XCTest
@testable import ProductivityKit

final class SnippetStoreTests: XCTestCase {
    private let fm = FileManager.default
    private var dir: URL!
    private var storeURL: URL { dir.appendingPathComponent("snippets.json") }

    override func setUpWithError() throws {
        dir = fm.temporaryDirectory.appendingPathComponent("lh-snip-\(UUID().uuidString)")
        try fm.createDirectory(at: dir, withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws { try? fm.removeItem(at: dir) }

    func testSnippetsPersistAcrossStores() throws {
        let store = try SnippetStore(fileURL: storeURL)
        try store.add(title: "Chào", text: "Xin chào anh", folder: "Email")
        let reopened = try SnippetStore(fileURL: storeURL)
        XCTAssertEqual(reopened.snippets.map(\.title), ["Chào"])
        XCTAssertEqual(reopened.folders, ["Email"])
    }

    func testEmptyTextIsRejectedAndATitleIsDerivedWhenMissing() throws {
        let store = try SnippetStore(fileURL: storeURL)
        XCTAssertThrowsError(try store.add(title: "x", text: "  \n ")) { XCTAssertEqual($0 as? SnippetError, .emptyText) }
        XCTAssertEqual(try store.add(title: "", text: "Địa chỉ: 12 Hùng Vương").title, "Địa chỉ: 12 Hùng Vương")
    }

    func testUpdateAndDelete() throws {
        let store = try SnippetStore(fileURL: storeURL)
        var snippet = try store.add(title: "a", text: "one")
        snippet.text = "two"
        try store.update(snippet)
        XCTAssertEqual(try SnippetStore(fileURL: storeURL).snippets.first?.text, "two")
        try store.delete(snippet.id)
        XCTAssertTrue(try SnippetStore(fileURL: storeURL).snippets.isEmpty)
        XCTAssertThrowsError(try store.delete(snippet.id)) { XCTAssertEqual($0 as? SnippetError, .notFound) }
    }

    func testSearchIgnoresCaseAndDiacritics() throws {
        let store = try SnippetStore(fileURL: storeURL)
        try store.add(title: "Địa chỉ", text: "12 Hùng Vương, Đà Nẵng")
        try store.add(title: "Cảm ơn", text: "Cảm ơn anh nhiều")
        XCTAssertEqual(store.matching("da nang").map(\.title), ["Địa chỉ"])
        XCTAssertEqual(store.matching("CAM ON").map(\.title), ["Cảm ơn"])
        XCTAssertEqual(store.matching("").count, 2)
    }

    func testACorruptFileIsNeverOverwritten() throws {
        try "{ not json".write(to: storeURL, atomically: true, encoding: .utf8)
        XCTAssertThrowsError(try SnippetStore(fileURL: storeURL)) { XCTAssertEqual($0 as? SnippetError, .unreadableStore) }
        XCTAssertEqual(try String(contentsOf: storeURL, encoding: .utf8), "{ not json")
    }

    func testImportFromTextBlocksSeparatedByDashes() throws {
        let file = dir.appendingPathComponent("in.md")
        try "Chào\nXin chào anh\n---\nCảm ơn\nCảm ơn anh nhiều\ndòng hai\n---\nChỉ tiêu đề\n".write(to: file, atomically: true, encoding: .utf8)
        let store = try SnippetStore(fileURL: storeURL)
        XCTAssertEqual(try store.importFile(file, into: "Email"), 2)
        XCTAssertEqual(store.snippets.map(\.title), ["Chào", "Cảm ơn"])
        XCTAssertEqual(store.snippets[1].text, "Cảm ơn anh nhiều\ndòng hai")
        XCTAssertEqual(Set(store.snippets.map(\.folder)), ["Email"])
    }

    func testImportFromJSON() throws {
        let file = dir.appendingPathComponent("in.json")
        try #"[{"title":"A","text":"one","folder":"X"},{"text":"two"}]"#.write(to: file, atomically: true, encoding: .utf8)
        let store = try SnippetStore(fileURL: storeURL)
        XCTAssertEqual(try store.importFile(file, into: "Default"), 2)
        XCTAssertEqual(store.snippets.map(\.folder), ["X", "Default"])
    }

    func testImportingNothingUsableThrowsAndChangesNothing() throws {
        let file = dir.appendingPathComponent("empty.txt")
        try "just one line without a body".write(to: file, atomically: true, encoding: .utf8)
        let store = try SnippetStore(fileURL: storeURL)
        XCTAssertThrowsError(try store.importFile(file)) { XCTAssertEqual($0 as? SnippetError, .nothingToImport) }
        XCTAssertTrue(store.snippets.isEmpty)
    }
}
