import Foundation

/// A `lhfinder://` link. Links come from other apps and web pages, so they are untrusted:
/// a link can only open a screen or pre-fill a search box. It never runs an operation.
public enum DeepLink: Equatable, Sendable {
    case open(screen: String)
    case search(query: String)

    public static let scheme = "lhfinder"
    public static let maxQueryLength = 200
    /// Screens a link may open. Anything else is ignored.
    public static let screens: Set<String> = [
        "dashboard", "tray", "rename", "transfer", "history", "cleanup", "pdf",
        "productivity", "cull", "quickfind", "media", "search", "system", "permissions", "preview", "capture", "connections"
    ]

    /// `lhfinder://open/<screen>` or `lhfinder://search?q=<text>`; nil for anything else.
    public static func parse(_ url: URL) -> DeepLink? {
        guard url.scheme?.lowercased() == scheme,
              let components = URLComponents(url: url, resolvingAgainstBaseURL: false),
              let host = components.host?.lowercased() else { return nil }
        switch host {
        case "open":
            let screen = components.path.split(separator: "/").map(String.init).first?.lowercased() ?? ""
            return screens.contains(screen) ? .open(screen: screen) : nil
        case "search":
            let raw = components.queryItems?.first { $0.name == "q" }?.value ?? ""
            let query = String(raw.unicodeScalars.filter { !CharacterSet.controlCharacters.contains($0) }.map(Character.init))
                .trimmingCharacters(in: .whitespaces)
            guard !query.isEmpty else { return nil }
            return .search(query: String(query.prefix(maxQueryLength)))
        default:
            return nil
        }
    }
}
