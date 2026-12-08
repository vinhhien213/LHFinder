import XCTest

/// Guards App/Localizable.xcstrings: valid JSON, Vietnamese source language, and every entry has a real English value.
final class LocalizationCatalogTests: XCTestCase {
    private func catalog() throws -> [String: Any] {
        // Tests/CoreTests/<this file> -> repo root is four levels up from the file's folder.
        var url = URL(fileURLWithPath: #filePath)
        for _ in 0..<5 { url.deleteLastPathComponent() }
        let data = try Data(contentsOf: url.appendingPathComponent("App/Localizable.xcstrings"))
        return try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
    }

    func testSourceLanguageIsVietnameseAndEveryKeyHasEnglish() throws {
        let catalog = try catalog()
        XCTAssertEqual(catalog["sourceLanguage"] as? String, "vi")
        let strings = try XCTUnwrap(catalog["strings"] as? [String: [String: Any]])
        XCTAssertGreaterThan(strings.count, 200)
        for (key, entry) in strings {
            let en = ((entry["localizations"] as? [String: Any])?["en"] as? [String: Any])?["stringUnit"] as? [String: Any]
            let value = en?["value"] as? String ?? ""
            XCTAssertFalse(value.trimmingCharacters(in: .whitespaces).isEmpty, "missing English for \(key)")
            XCTAssertEqual(key.filter { $0 == "%" }.count, value.filter { $0 == "%" }.count, "placeholder mismatch for \(key)")
        }
    }
}
