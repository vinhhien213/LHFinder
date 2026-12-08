import Foundation

/// Actions an extension may ask the app to perform. Anything else is rejected.
public enum MailboxAction: String, CaseIterable {
    case spikePing = "spike-ping"
    case rename
}

public enum MailboxValidationError: Error, Equatable, LocalizedError {
    case unknownAction
    case noPaths
    case tooManyPaths(Int)
    case invalidPath(index: Int)
    case missingItem(index: Int)
    case stale

    // Messages never include the raw action or path text from the request.
    public var errorDescription: String? {
        switch self {
        case .unknownAction: return "Hành động không được hỗ trợ."
        case .noPaths: return "Yêu cầu không có mục nào."
        case .tooManyPaths(let max): return "Quá nhiều mục (tối đa \(max))."
        case .invalidPath(let index): return "Đường dẫn thứ \(index + 1) không hợp lệ."
        case .missingItem(let index): return "Mục thứ \(index + 1) không còn tồn tại."
        case .stale: return "Yêu cầu có thời gian không hợp lệ hoặc đã quá cũ."
        }
    }
}

public struct ValidatedRequest: Equatable {
    public let action: MailboxAction
    public let urls: [URL]
}

/// Mailbox requests come from another process and are untrusted input.
/// The app validates every request here before acting on it.
public enum MailboxValidator {
    public static let maxPaths = 1000
    public static let maxPathBytes = 1024          // macOS PATH_MAX, counted in UTF-8 bytes
    public static let maxAge: TimeInterval = 600
    public static let maxClockSkew: TimeInterval = 60

    public static func validate(_ request: MailboxRequest,
                                now: Date = Date(),
                                fileManager: FileManager = .default) throws -> ValidatedRequest {
        guard let action = MailboxAction(rawValue: request.action) else {
            throw MailboxValidationError.unknownAction
        }
        let age = now.timeIntervalSince1970 - request.createdAt
        guard age <= maxAge, age >= -maxClockSkew else {      // too old, or dated in the future
            throw MailboxValidationError.stale
        }
        guard request.paths.count <= maxPaths else {
            throw MailboxValidationError.tooManyPaths(maxPaths)
        }
        if action == .rename && request.paths.isEmpty {
            throw MailboxValidationError.noPaths
        }

        var seen = Set<String>()
        var urls: [URL] = []
        for (index, path) in request.paths.enumerated() {
            guard !path.isEmpty, path.utf8.count <= maxPathBytes,
                  path.hasPrefix("/"), !path.contains("\0") else {
                throw MailboxValidationError.invalidPath(index: index)
            }
            let url = URL(fileURLWithPath: path).standardizedFileURL
            guard fileManager.fileExists(atPath: url.path) else {
                throw MailboxValidationError.missingItem(index: index)
            }
            if seen.insert(url.path).inserted { urls.append(url) }
        }
        return ValidatedRequest(action: action, urls: urls)
    }
}
