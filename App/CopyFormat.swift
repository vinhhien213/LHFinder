import Foundation
import Core

/// The text forms offered when copying one or more items (Tray menu). The Finder menu offers the same set.
enum CopyFormat: CaseIterable {
    case path, name, escaped, cd

    var title: String {
        switch self {
        case .path: return "Đường dẫn"
        case .name: return "Tên file"
        case .escaped: return "Đường dẫn (thoát ký tự cho shell)"
        case .cd: return "Lệnh cd"
        }
    }

    func text(_ urls: [URL]) -> String {
        switch self {
        case .path: return PathFormats.lines(urls, PathFormats.path)
        case .name: return PathFormats.lines(urls, PathFormats.name)
        case .escaped: return PathFormats.lines(urls, PathFormats.escapedPath)
        case .cd: return PathFormats.lines(urls, PathFormats.cdCommand)
        }
    }
}
