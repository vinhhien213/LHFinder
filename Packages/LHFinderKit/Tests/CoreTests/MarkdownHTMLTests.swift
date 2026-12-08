import XCTest
@testable import Core

final class MarkdownHTMLTests: XCTestCase {
    func testHeadingsParagraphsAndInlineStyles() {
        let html = MarkdownHTML.render("# Title\n\nSome **bold** and *italic* and `code`.\nSecond line.")
        XCTAssertTrue(html.contains("<h1>Title</h1>"))
        XCTAssertTrue(html.contains("<p>Some <strong>bold</strong> and <em>italic</em> and <code>code</code>. Second line.</p>"))
    }

    func testListsAndQuotesAndRules() {
        let html = MarkdownHTML.render("- one\n- two\n\n1. first\n2. second\n\n> quoted\n\n---")
        XCTAssertTrue(html.contains("<ul>\n<li>one</li>\n<li>two</li>\n</ul>"))
        XCTAssertTrue(html.contains("<ol>\n<li>first</li>\n<li>second</li>\n</ol>"))
        XCTAssertTrue(html.contains("<blockquote>quoted</blockquote>"))
        XCTAssertTrue(html.contains("<hr>"))
    }

    func testFencedCodeIsEscapedAndNotInterpreted() {
        let html = MarkdownHTML.render("```\n<b>**x**</b> & y\n```")
        XCTAssertEqual(html, "<pre><code>&lt;b&gt;**x**&lt;/b&gt; &amp; y</code></pre>")
    }

    func testRawHTMLAndScriptsAreEscaped() {
        let html = MarkdownHTML.render("<script>alert(1)</script> <img src=x onerror=alert(1)>")
        XCTAssertFalse(html.contains("<script"))
        XCTAssertFalse(html.contains("<img"))
        XCTAssertTrue(html.contains("&lt;script&gt;"))
    }

    func testOnlySafeLinkSchemesBecomeLinks() {
        XCTAssertTrue(MarkdownHTML.render("[a](https://example.com/x)").contains("<a href=\"https://example.com/x\">a</a>"))
        let bad = MarkdownHTML.render("[click](javascript:alert(1))")
        XCTAssertFalse(bad.contains("<a "))
        XCTAssertTrue(bad.contains("click"))
    }

    func testVietnameseTextSurvivesAndEmptyInputIsEmpty() {
        XCTAssertTrue(MarkdownHTML.render("## Hợp đồng thuê nhà").contains("<h2>Hợp đồng thuê nhà</h2>"))
        XCTAssertEqual(MarkdownHTML.render(""), "")
    }

    func testUnclosedFenceStillClosesTheBlock() {
        XCTAssertEqual(MarkdownHTML.render("```\ncode"), "<pre><code>code</code></pre>")
    }
}
