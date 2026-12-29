import Foundation

struct LyricLine: Identifiable, Equatable, Codable {
    let id: UUID
    let timestamp: TimeInterval
    let text: String

    init(id: UUID = UUID(), timestamp: TimeInterval, text: String) {
        self.id = id
        self.timestamp = timestamp
        self.text = text
    }
}

enum LyricsStatus: Equatable {
    case idle
    case loading
    case synced(source: String)
    case plain(source: String)
    case notFound
    case error(String)
}
