import Foundation

/// Settings shared with the extensions through the App Group's UserDefaults.
public struct SharedSettings {
    public enum Language: String, CaseIterable {
        case system, vi, en
    }

    private let defaults: UserDefaults

    public init(defaults: UserDefaults) {
        self.defaults = defaults
    }

    /// Uses the App Group suite. Returns nil when the group id is missing.
    public init?() {
        guard let id = AppGroup.identifier, let suite = UserDefaults(suiteName: id) else { return nil }
        self.defaults = suite
    }

    public var language: Language {
        get { Language(rawValue: defaults.string(forKey: "interfaceLanguage") ?? "") ?? .system }
        nonmutating set { defaults.set(newValue.rawValue, forKey: "interfaceLanguage") }
    }
}
