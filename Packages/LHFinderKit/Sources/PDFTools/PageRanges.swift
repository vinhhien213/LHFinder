import Foundation

/// Reads page lists typed by a person, such as `1-3, 5, 8-10`.
public enum PageRanges {
    /// Pages in the order typed (duplicates allowed; `5-3` means 5, 4, 3).
    /// - Throws: `.invalidPageSpec` for text it cannot read, `.pageOutOfRange` for a page outside 1...pageCount.
    public static func parse(_ text: String, pageCount: Int) throws -> [Int] {
        try tokens(text).flatMap { range -> [Int] in
            try check(range, pageCount: pageCount)
            return range.reversedOrder ? Array((range.low...range.high).reversed()) : Array(range.low...range.high)
        }
    }

    /// The same text as ascending ranges, for splitting. A descending range is read as its ascending form.
    public static func parseRanges(_ text: String, pageCount: Int) throws -> [ClosedRange<Int>] {
        try tokens(text).map { range in
            try check(range, pageCount: pageCount)
            return range.low...range.high
        }
    }

    private struct Token { let low: Int; let high: Int; let reversedOrder: Bool }

    private static func tokens(_ text: String) throws -> [Token] {
        let parts = text.split(whereSeparator: { ",; \t\n".contains($0) }).map(String.init)
        guard !parts.isEmpty else { throw PDFToolsError.invalidPageSpec(text) }
        return try parts.map { part in
            let bounds = part.split(separator: "-", omittingEmptySubsequences: false).map(String.init)
            guard bounds.count <= 2, let first = number(bounds[0]), let second = bounds.count == 2 ? number(bounds[1]) : first else {
                throw PDFToolsError.invalidPageSpec(text)
            }
            return Token(low: min(first, second), high: max(first, second), reversedOrder: first > second)
        }
    }

    private static func number(_ text: String) -> Int? {
        text.isEmpty || !text.allSatisfy(\.isNumber) ? nil : Int(text)
    }

    private static func check(_ token: Token, pageCount: Int) throws {
        if token.low < 1 { throw PDFToolsError.pageOutOfRange(token.low) }
        if token.high > pageCount { throw PDFToolsError.pageOutOfRange(token.high) }
    }
}
