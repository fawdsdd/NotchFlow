import AppKit
import Combine
import Foundation
import SwiftUI

final class AppleMusicService: ObservableObject {
    @Published private(set) var track: TrackInfo = .empty
    @Published private(set) var livePosition: TimeInterval = 0
    @Published private(set) var isMusicRunning: Bool = false
    @Published private(set) var artworkAccentColor: Color = .pink

    private let scriptQueue = DispatchQueue(label: "com.fawdsdd.notchflow.applemusic", qos: .userInitiated)
    private var pollTimer: Timer?
    private var interpolationTimer: Timer?
    private var lastSyncDate: Date = Date()
    private var lastArtworkTrackID: String = ""
    private var currentArtwork: NSImage?
    private var currentAccentColor: Color = .pink
    private var notificationObserver: NSObjectProtocol?

    private let artworkTempURL: URL = {
        FileManager.default.temporaryDirectory.appendingPathComponent("notchflow_artwork.img")
    }()

    init() {
        observeMusicNotifications()
        startTimers()
        refreshNow()
    }

    deinit {
        pollTimer?.invalidate()
        interpolationTimer?.invalidate()
        if let observer = notificationObserver {
            DistributedNotificationCenter.default().removeObserver(observer)
        }
    }

    private func observeMusicNotifications() {
        notificationObserver = DistributedNotificationCenter.default().addObserver(
            forName: NSNotification.Name("com.apple.Music.playerInfo"),
            object: nil,
            queue: .main
        ) { [weak self] _ in
            self?.refreshNow()
        }
    }

    private func startTimers() {
        pollTimer = Timer.scheduledTimer(withTimeInterval: 1.5, repeats: true) { [weak self] _ in
            self?.refreshNow()
        }

        interpolationTimer = Timer.scheduledTimer(withTimeInterval: 0.1, repeats: true) { [weak self] _ in
            guard let self = self else { return }
            guard self.track.isPlaying, self.track.duration > 0 else { return }
            let elapsed = Date().timeIntervalSince(self.lastSyncDate)
            let estimated = min(self.track.duration, max(0, self.track.position + elapsed))
            self.livePosition = estimated
        }
    }

    func refreshNow() {
        let running = !NSRunningApplication.runningApplications(withBundleIdentifier: "com.apple.Music").isEmpty
        if !running {
            DispatchQueue.main.async {
                self.isMusicRunning = false
                if self.track != .empty {
                    self.track = .empty
                    self.livePosition = 0
                }
            }
            return
        }

        scriptQueue.async { [weak self] in
            guard let self = self else { return }
            let script = """
            tell application "Music"
                set pState to player state as string
                if pState is "stopped" then
                    return "STOPPED"
                end if
                try
                    set tID to persistent ID of current track as string
                    set tName to name of current track as string
                    set tArtist to artist of current track as string
                    set tAlbum to album of current track as string
                    set tDur to duration of current track as real
                    set tPos to player position as real
                    set tVol to sound volume as integer
                    return pState & "|||" & tID & "|||" & tName & "|||" & tArtist & "|||" & tAlbum & "|||" & (tDur as string) & "|||" & (tPos as string) & "|||" & (tVol as string)
                on error
                    return "STOPPED"
                end try
            end tell
            """

            guard let output = self.runAppleScript(script) else {
                return
            }

            if output == "STOPPED" {
                DispatchQueue.main.async {
                    self.isMusicRunning = true
                    self.track = .empty
                    self.livePosition = 0
                }
                return
            }

            let parts = output.components(separatedBy: "|||")
            guard parts.count >= 8 else { return }

            let playerState = parts[0].lowercased()
            let persistentID = parts[1]
            let title = parts[2]
            let artist = parts[3]
            let album = parts[4]
            let duration = Self.parseLocalizedDouble(parts[5]) ?? 0
            let position = Self.parseLocalizedDouble(parts[6]) ?? 0
            let volume = Int(parts[7].trimmingCharacters(in: .whitespacesAndNewlines)) ?? 50
            let isPlaying = (playerState == "playing")

            var artworkImage = self.currentArtwork
            var accentColor = self.currentAccentColor
            if persistentID != self.lastArtworkTrackID {
                self.lastArtworkTrackID = persistentID
                artworkImage = self.fetchArtworkForCurrentTrack()
                self.currentArtwork = artworkImage
                accentColor = ArtworkColorExtractor.extractAccentColor(from: artworkImage)
                self.currentAccentColor = accentColor
            }

            let updated = TrackInfo(
                persistentID: persistentID,
                title: title,
                artist: artist,
                album: album,
                duration: duration,
                position: position,
                isPlaying: isPlaying,
                volume: volume,
                artwork: artworkImage
            )

            DispatchQueue.main.async {
                self.isMusicRunning = true
                self.lastSyncDate = Date()
                self.track = updated
                self.livePosition = position
                self.artworkAccentColor = accentColor
            }
        }
    }

    private func fetchArtworkForCurrentTrack() -> NSImage? {
        let path = artworkTempURL.path
        let escapedPath = path.replacingOccurrences(of: "\"", with: "\\\"")
        let script = """
        tell application "Music"
            try
                if (count of artworks of current track) > 0 then
                    set rawBytes to raw data of artwork 1 of current track
                    set outFile to open for access POSIX file "\(escapedPath)" with write permission
                    set eof of outFile to 0
                    write rawBytes to outFile
                    close access outFile
                    return "OK"
                end if
            on error
                try
                    close access POSIX file "\(escapedPath)"
                end try
            end try
        end tell
        return "NONE"
        """

        guard runAppleScript(script) == "OK" else { return nil }
        guard let data = try? Data(contentsOf: artworkTempURL) else { return nil }
        return NSImage(data: data)
    }

    func fetchEmbeddedLyrics(completion: @escaping (String?) -> Void) {
        let running = !NSRunningApplication.runningApplications(withBundleIdentifier: "com.apple.Music").isEmpty
        guard running else {
            completion(nil)
            return
        }

        scriptQueue.async { [weak self] in
            let script = """
            tell application "Music"
                try
                    return lyrics of current track as string
                on error
                    return ""
                end try
            end tell
            """
            let result = self?.runAppleScript(script)?.trimmingCharacters(in: .whitespacesAndNewlines)
            DispatchQueue.main.async {
                completion((result?.isEmpty == false) ? result : nil)
            }
        }
    }

    func togglePlayPause() {
        runMusicCommand("playpause")
    }

    func nextTrack() {
        runMusicCommand("next track")
    }

    func previousTrack() {
        runMusicCommand("previous track")
    }

    func seek(to seconds: TimeInterval) {
        let clamped = max(0, min(track.duration, seconds))
        DispatchQueue.main.async {
            self.lastSyncDate = Date()
            self.livePosition = clamped
            self.track.position = clamped
        }
        let formatted = String(format: "%.2f", clamped)
        runMusicCommand("set player position to \(formatted)")
    }

    func setMusicVolume(_ volume: Int) {
        let clamped = max(0, min(100, volume))
        DispatchQueue.main.async {
            self.track.volume = clamped
        }
        runMusicCommand("set sound volume to \(clamped)")
    }

    func openAppleMusic() {
        if let appURL = NSWorkspace.shared.urlForApplication(withBundleIdentifier: "com.apple.Music") {
            NSWorkspace.shared.openApplication(at: appURL, configuration: NSWorkspace.OpenConfiguration())
        }
    }

    private func runMusicCommand(_ command: String) {
        scriptQueue.async { [weak self] in
            let script = """
            tell application "Music"
                \(command)
            end tell
            """
            _ = self?.runAppleScript(script)
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) {
                self?.refreshNow()
            }
        }
    }

    private func runAppleScript(_ source: String) -> String? {
        var errorDict: NSDictionary?
        guard let appleScript = NSAppleScript(source: source) else { return nil }
        let descriptor = appleScript.executeAndReturnError(&errorDict)
        if errorDict != nil {
            return nil
        }
        return descriptor.stringValue
    }

    private static func parseLocalizedDouble(_ raw: String) -> Double? {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if let val = Double(trimmed) {
            return val
        }
        let normalized = trimmed.replacingOccurrences(of: ",", with: ".")
        return Double(normalized)
    }
}
