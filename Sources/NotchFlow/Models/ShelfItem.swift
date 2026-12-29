import AppKit
import Foundation

struct ShelfItem: Identifiable, Equatable {
    let id: UUID
    let url: URL
    let displayName: String
    let fileSize: Int64
    let addedAt: Date
    let isManagedCopy: Bool
    var thumbnail: NSImage?

    var formattedSize: String {
        ByteCountFormatter.string(fromByteCount: fileSize, countStyle: .file)
    }

    var fileExtension: String {
        url.pathExtension.uppercased()
    }

    static func == (lhs: ShelfItem, rhs: ShelfItem) -> Bool {
        lhs.id == rhs.id && lhs.url == rhs.url && lhs.displayName == rhs.displayName
    }
}

struct StoredShelfItem: Codable {
    let id: UUID
    let path: String
    let displayName: String
    let fileSize: Int64
    let addedAt: Date
    let isManagedCopy: Bool
}
