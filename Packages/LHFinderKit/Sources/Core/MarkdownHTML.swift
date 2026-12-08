import Foundation

/// Small Markdown to HTML converter for Quick Look: headings, paragraphs, bullet and numbered lists,
/// fenced code, block quotes, rules, and inline code, bold, italic, links. Everything is HTML-escaped
/// first, and only http, https and mailto links are kept, so a hostile file cannot inject markup.
public enum MarkdownHTML {
    public static func render(_ markdown: String) -> String {
        var html: [String] = []
        var paragraph: [String] = []
        var listTag: String?
        var inCode = false
        var code: [String] = []

        func flushParagraph() {
            if !paragraph.isEmpty { html.append("<p>\(inline(paragraph.joined(separator: " ")))</p>"); paragraph = [] }
        }
        func closeList() {
            if let tag = listTag { html.append("</\(tag)>"); listTag = nil }
        }

        for rawLine in markdown.replacingOccurrences(of: "\r\n", with: "\n").components(separatedBy: "\n") {
            let line = rawLine.trimmingCharacters(in: .whitespaces)
            if line.hasPrefix("```") {
                if inCode { html.append("<pre><code>\(code.joined(separator: "\n"))</code></pre>"); code = []; inCode = false }
                else { flushParagraph(); closeList(); inCode = true }
                continue
            }
            if inCode { code.append(escape(rawLine)); continue }
            if line.isEmpty { flushParagraph(); closeList(); continue }
            if let (level, text) = heading(line) {
                flushParagraph(); closeList(); html.append("<h\(level)>\(inline(text))</h\(level)>"); continue
            }
            if line.count >= 3, Set(line).count == 1, "-*_".contains(line.first!) {
                flushParagraph(); closeList(); html.append("<hr>"); continue
            }
            if line.hasPrefix(">") {
                flushParagraph(); closeList()
                html.append("<blockquote>\(inline(String(line.dropFirst()).trimmingCharacters(in: .whitespaces)))</blockquote>"); continue
            }
            if let (tag, text) = listItem(line) {
                flushParagraph()
                if listTag != tag { closeList(); html.append("<\(tag)>"); listTag = tag }
                html.append("<li>\(inline(text))</li>"); continue
            }
            closeList()
            paragraph.append(line)
        }
        if inCode { html.append("<pre><code>\(code.joined(separator: "\n"))</code></pre>") }
        flushParagraph(); closeList()
        return html.joined(separator: "\n")
    }

    /// A full page with light and dark styling, for a Quick Look reply.
    public static func page(_ markdown: String) -> String {
        """
        <!doctype html><html><head><meta charset="utf-8"><meta name="color-scheme" content="light dark">
        <style>body{font:15px -apple-system,sans-serif;line-height:1.55;max-width:760px;margin:24px auto;padding:0 16px}
        pre{background:rgba(127,127,127,.15);padding:12px;border-radius:6px;overflow:auto}
        code{font-family:ui-monospace,Menlo,monospace;background:rgba(127,127,127,.15);padding:1px 4px;border-radius:4px}
        pre code{background:none;padding:0}blockquote{margin:0;padding-left:12px;border-left:3px solid rgba(127,127,127,.5);opacity:.85}</style>
        </head><body>\(render(markdown))</body></html>
        """
    }

    public static func escape(_ text: String) -> String {
        text.replacingOccurrences(of: "&", with: "&amp;").replacingOccurrences(of: "<", with: "&lt;")
            .replacingOccurrences(of: ">", with: "&gt;").replacingOccurrences(of: "\"", with: "&quot;")
    }

    private static func heading(_ line: String) -> (Int, String)? {
        let hashes = line.prefix { $0 == "#" }.count
        guard (1...6).contains(hashes), line.dropFirst(hashes).first == " " else { return nil }
        return (hashes, String(line.dropFirst(hashes + 1)))
    }

    private static func listItem(_ line: String) -> (String, String)? {
        if let first = line.first, "-*+".contains(first), line.dropFirst().first == " " { return ("ul", String(line.dropFirst(2))) }
        let digits = line.prefix { $0.isNumber }
        if !digits.isEmpty, line.dropFirst(digits.count).hasPrefix(". ") { return ("ol", String(line.dropFirst(digits.count + 2))) }
        return nil
    }

    private static func inline(_ text: String) -> String {
        var out = escape(text)
        var spans: [String] = []
        out = replace(#"`([^`]+)`"#, in: out) { spans.append("<code>\($0[1])</code>"); return "\u{1}\(spans.count - 1)\u{1}" }
        out = replace(#"\*\*([^*]+)\*\*"#, in: out) { "<strong>\($0[1])</strong>" }
        out = replace(#"(?<![*\w])\*([^*\s][^*]*)\*(?!\*)"#, in: out) { "<em>\($0[1])</em>" }
        out = replace(#"\[([^\]]+)\]\(([^)\s]+)\)"#, in: out) { match in
            let url = match[2]
            let lower = url.lowercased()
            return ["http://", "https://", "mailto:"].contains { lower.hasPrefix($0) } ? "<a href=\"\(url)\">\(match[1])</a>" : match[1]
        }
        for (i, span) in spans.enumerated() { out = out.replacingOccurrences(of: "\u{1}\(i)\u{1}", with: span) }
        return out
    }

    private static func replace(_ pattern: String, in text: String, _ make: ([String]) -> String) -> String {
        guard let regex = try? NSRegularExpression(pattern: pattern) else { return text }
        let ns = text as NSString
        var result = "", last = 0
        for match in regex.matches(in: text, range: NSRange(location: 0, length: ns.length)) {
            result += ns.substring(with: NSRange(location: last, length: match.range.location - last))
            result += make((0..<match.numberOfRanges).map { ns.substring(with: match.range(at: $0)) })
            last = match.range.location + match.range.length
        }
        return result + ns.substring(from: last)
    }
}
