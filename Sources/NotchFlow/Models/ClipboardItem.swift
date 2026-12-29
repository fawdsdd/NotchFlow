import AppKit
import Foundation

enum ClipboardItemKind: String, Codable, Equatable {
    case text
    case url
    case image
    case file
}

struct ClipboardItem: Identifiable, Equatable {
    let id: UUID
    let kind: ClipboardItemKind
    let textContent: String?
    let fileURL: URL?
    let imageData: Data?
    let createdAt: Date
    var isPinned: Bool

    var previewTitle: String {
        switch kind {
        case .text:
            return (textContent ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        case .url:
            return textContent ?? "Link"
        case .image:
            if let data = imageData, let img = NSImage(data: data) {
                return "Image (\(Int(img.size.width))×\(Int(img.size.height)))"
            }
            return "Copied Image"
        case .file:
            return fileURL?.lastPathComponent ?? textContent ?? "File"
        }
    }

    var relativeTime: String {
        let formatter = RelativeDateTimeFormatter()
        formatter.unitsStyle = .abbreviated
        return formatter.localizedString(for: createdAt, relativeTo: Date())
    }

    static func == (lhs: ClipboardItem, rhs: ClipboardItem) -> Bool {
        lhs.id == rhs.id && lhs.isPinned == rhs.isPinned && lhs.createdAt == rhs.createdAt
    }
}

struct StoredClipboardItem: Codable {
    let id: UUID
    let kind: ClipboardItemKind
    let textContent: String?
    let filePath: String?
    let imageFileName: String?
    let createdAt: Date
    let isPinned: Bool
}
