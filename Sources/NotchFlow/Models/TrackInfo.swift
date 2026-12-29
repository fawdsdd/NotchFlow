import AppKit
import Foundation

struct TrackInfo: Equatable {
    var persistentID: String
    var title: String
    var artist: String
    var album: String
    var duration: TimeInterval
    var position: TimeInterval
    var isPlaying: Bool
    var volume: Int
    var artwork: NSImage?

    static let empty = TrackInfo(
        persistentID: "",
        title: "Not Playing",
        artist: "Open Apple Music to start",
        album: "",
        duration: 0,
        position: 0,
        isPlaying: false,
        volume: 50,
        artwork: nil
    )

    var hasTrack: Bool {
        !persistentID.isEmpty && !title.isEmpty && title != "Not Playing"
    }

    static func == (lhs: TrackInfo, rhs: TrackInfo) -> Bool {
        lhs.persistentID == rhs.persistentID &&
        lhs.title == rhs.title &&
        lhs.artist == rhs.artist &&
        lhs.album == rhs.album &&
        lhs.duration == rhs.duration &&
        lhs.position == rhs.position &&
        lhs.isPlaying == rhs.isPlaying &&
        lhs.volume == rhs.volume &&
        (lhs.artwork === rhs.artwork)
    }
}
