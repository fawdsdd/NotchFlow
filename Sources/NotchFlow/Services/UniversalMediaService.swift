import AppKit
import Combine
import CoreAudio
import Darwin
import Foundation
import SwiftUI

enum MediaSourceKind: Equatable {
    case none
    case appleMusic
    case spotify
    case youtube(browser: String)
    case browser(name: String)
    case systemAudio(appName: String)

    var displayName: String {
        switch self {
        case .none: return "Idle"
        case .appleMusic: return "Apple Music"
        case .spotify: return "Spotify"
        case .youtube(let browser): return "YouTube · \(browser)"
        case .browser(let name): return name
        case .systemAudio(let appName): return appName
        }
    }

    var badgeIcon: String {
        switch self {
        case .none: return "music.note"
        case .appleMusic: return "music.note"
        case .spotify: return "waveform.circle.fill"
        case .youtube: return "play.rectangle.fill"
        case .browser: return "globe"
        case .systemAudio: return "speaker.wave.3.fill"
        }
    }

    var accentColor: Color {
        switch self {
        case .none: return .pink
        case .appleMusic: return .pink
        case .spotify: return Color(red: 0.12, green: 0.84, blue: 0.38)
        case .youtube: return Color(red: 1.0, green: 0.22, blue: 0.26)
        case .browser: return .cyan
        case .systemAudio: return Color(red: 0.42, green: 0.58, blue: 1.0)
        }
    }

    var isExternalAudio: Bool {
        switch self {
        case .none, .appleMusic: return false
        default: return true
        }
    }
}

struct ExternalMediaInfo: Equatable {
    var source: MediaSourceKind
    var title: String
    var subtitle: String
    var isPlaying: Bool
    var duration: TimeInterval
    var position: TimeInterval
    var artwork: NSImage?
    var canSeek: Bool

    static let empty = ExternalMediaInfo(
        source: .none,
        title: "",
        subtitle: "",
        isPlaying: false,
        duration: 0,
        position: 0,
        artwork: nil,
        canSeek: false
    )

    var isActive: Bool {
        source != .none && (!title.isEmpty || isPlaying)
    }

    static func == (lhs: ExternalMediaInfo, rhs: ExternalMediaInfo) -> Bool {
        lhs.source == rhs.source &&
        lhs.title == rhs.title &&
        lhs.subtitle == rhs.subtitle &&
        lhs.isPlaying == rhs.isPlaying &&
        Int(lhs.duration) == Int(rhs.duration) &&
        lhs.canSeek == rhs.canSeek &&
        (lhs.artwork === rhs.artwork)
    }
}

enum AudioPlaybackTransition: Equatable {
    case started(color: Color)
    case stopped
}

// MARK: - Dynamic MediaRemote C Bridge (Zero Private Headers)

private typealias MRSendCommandFn = @convention(c) (UInt32, CFDictionary?) -> Bool
private typealias MRGetNowPlayingInfoFn = @convention(c) (DispatchQueue, @convention(block) (CFDictionary?) -> Void) -> Void

final class UniversalMediaService: ObservableObject {
    @Published private(set) var externalMedia: ExternalMediaInfo = .empty
    @Published private(set) var isAnyAudioPlaying: Bool = false
    @Published private(set) var isHardwareAudioRunning: Bool = false

    let transitionPublisher = PassthroughSubject<AudioPlaybackTransition, Never>()

    private weak var appleMusic: AppleMusicService?
    private let workQueue = DispatchQueue(label: "com.fawdsdd.notchflow.universalmedia", qos: .utility)
    private var pollTimer: Timer?
    private var cancellables = Set<AnyCancellable>()

    private var mediaRemoteHandle: UnsafeMutableRawPointer?
    private var mrSendCommand: MRSendCommandFn?
    private var mrGetNowPlayingInfo: MRGetNowPlayingInfoFn?

    private var spotifyObserver: NSObjectProtocol?
    private var cachedSpotifyArtURL: String = ""
    private var cachedSpotifyArtwork: NSImage?

    private var hasInitializedPlaybackState = false
    private var lastUnifiedPlaying = false
    private var silentTickCount = 0

    init(appleMusic: AppleMusicService) {
        self.appleMusic = appleMusic
        loadMediaRemoteSymbols()
        observeSpotifyNotifications()

        appleMusic.$track
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in
                self?.reconcileUnifiedPlaybackState()
            }
            .store(in: &cancellables)

        pollTimer = Timer.scheduledTimer(withTimeInterval: 1.1, repeats: true) { [weak self] _ in
            self?.pollExternalAudio()
        }
        pollExternalAudio()
    }

    deinit {
        pollTimer?.invalidate()
        if let obs = spotifyObserver {
            DistributedNotificationCenter.default().removeObserver(obs)
        }
    }

    // MARK: - Universal Media Controls

    func togglePlayPause() {
        switch externalMedia.source {
        case .spotify:
            runSpotifyScript("playpause")
        case .appleMusic:
            appleMusic?.togglePlayPause()
        case .youtube, .browser, .systemAudio:
            if !sendMediaRemoteCommand(2) {
                toggleBrowserMediaFallback()
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) { [weak self] in
                self?.pollExternalAudio()
            }
        case .none:
            _ = sendMediaRemoteCommand(2)
        }
    }

    func nextTrack() {
        switch externalMedia.source {
        case .spotify:
            runSpotifyScript("next track")
        case .appleMusic:
            appleMusic?.nextTrack()
        default:
            _ = sendMediaRemoteCommand(4)
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) { [weak self] in
                self?.pollExternalAudio()
            }
        }
    }

    func previousTrack() {
        switch externalMedia.source {
        case .spotify:
            runSpotifyScript("previous track")
        case .appleMusic:
            appleMusic?.previousTrack()
        default:
            _ = sendMediaRemoteCommand(5)
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) { [weak self] in
                self?.pollExternalAudio()
            }
        }
    }

    func seekSpotify(to seconds: TimeInterval) {
        guard externalMedia.source == .spotify else { return }
        let formatted = String(format: "%.2f", max(0, seconds))
        runSpotifyScript("set player position to \(formatted)")
    }

    func openCurrentSourceApp() {
        switch externalMedia.source {
        case .spotify:
            if let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: "com.spotify.client") {
                NSWorkspace.shared.openApplication(at: url, configuration: NSWorkspace.OpenConfiguration())
            }
        case .youtube(let browser), .browser(let browser):
            activateApp(named: browser)
        case .systemAudio(let appName):
            activateApp(named: appName)
        case .appleMusic:
            appleMusic?.openAppleMusic()
        case .none:
            break
        }
    }

    // MARK: - Polling Pipeline

    private func pollExternalAudio() {
        let appleIsPlaying = appleMusic?.track.isPlaying ?? false

        workQueue.async { [weak self] in
            guard let self = self else { return }
            let hardwareRunning = self.checkDefaultOutputAudioRunning()

            // If Apple Music is actively playing, let AppleMusicService own the foreground
            if appleIsPlaying {
                DispatchQueue.main.async {
                    self.isHardwareAudioRunning = hardwareRunning
                    if self.externalMedia != .empty {
                        self.externalMedia = .empty
                    }
                    self.reconcileUnifiedPlaybackState()
                }
                return
            }

            // 1. Check Spotify (only if Spotify is already running)
            if let spotifyInfo = self.pollSpotifyIfRunning() {
                DispatchQueue.main.async {
                    self.isHardwareAudioRunning = hardwareRunning
                    self.externalMedia = spotifyInfo
                    self.reconcileUnifiedPlaybackState()
                }
                return
            }

            // 2. Check MediaRemote (works on macOS 14/15 for browsers, VLC, Podcasts, etc.)
            if hardwareRunning {
                self.queryMediaRemoteInfo { [weak self] mrInfo in
                    guard let self = self else { return }
                    if let mrInfo = mrInfo, !mrInfo.title.isEmpty {
                        DispatchQueue.main.async {
                            self.isHardwareAudioRunning = true
                            self.externalMedia = mrInfo
                            self.reconcileUnifiedPlaybackState()
                        }
                        return
                    }

                    // 3. Fallback: inspect already-running browser tabs (YouTube, SoundCloud, Bilibili, etc.)
                    // or report the active audio app cleanly
                    let detected = self.detectBrowserOrSystemAudio()
                    DispatchQueue.main.async {
                        self.isHardwareAudioRunning = true
                        self.externalMedia = detected
                        self.reconcileUnifiedPlaybackState()
                    }
                }
            } else {
                // Hardware audio stopped — keep paused metadata briefly or mark paused
                DispatchQueue.main.async {
                    self.isHardwareAudioRunning = false
                    if self.externalMedia.isPlaying {
                        self.externalMedia.isPlaying = false
                    } else if self.externalMedia.isActive {
                        // Clear generic system audio after a short pause so notch returns clean
                        self.silentTickCount += 1
                        if self.silentTickCount >= 4 {
                            self.silentTickCount = 0
                            self.externalMedia = .empty
                        }
                    }
                    self.reconcileUnifiedPlaybackState()
                }
            }
        }
    }

    private func reconcileUnifiedPlaybackState() {
        let applePlaying = appleMusic?.track.isPlaying ?? false
        let extPlaying = externalMedia.isPlaying || (isHardwareAudioRunning && !applePlaying)
        let nowPlaying = applePlaying || extPlaying

        if nowPlaying {
            silentTickCount = 0
        }

        isAnyAudioPlaying = nowPlaying

        if !hasInitializedPlaybackState {
            hasInitializedPlaybackState = true
            lastUnifiedPlaying = nowPlaying
            return
        }

        if nowPlaying != lastUnifiedPlaying {
            lastUnifiedPlaying = nowPlaying
            if nowPlaying {
                let accent = applePlaying
                    ? (appleMusic?.artworkAccentColor ?? .pink)
                    : externalMedia.source.accentColor
                transitionPublisher.send(.started(color: accent))
            } else {
                transitionPublisher.send(.stopped)
            }
        }
    }

    // MARK: - CoreAudio Hardware Playback Check (100% Public API)

    private func checkDefaultOutputAudioRunning() -> Bool {
        var deviceID = AudioDeviceID(0)
        var size = UInt32(MemoryLayout<AudioDeviceID>.size)
        var defaultAddr = AudioObjectPropertyAddress(
            mSelector: kAudioHardwarePropertyDefaultOutputDevice,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )

        guard AudioObjectGetPropertyData(
            AudioObjectID(kAudioObjectSystemObject),
            &defaultAddr,
            0,
            nil,
            &size,
            &deviceID
        ) == noErr, deviceID != 0 else {
            return false
        }

        var isRunning: UInt32 = 0
        var runSize = UInt32(MemoryLayout<UInt32>.size)
        var runAddr = AudioObjectPropertyAddress(
            mSelector: kAudioDevicePropertyDeviceIsRunningSomewhere,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )

        guard AudioObjectHasProperty(deviceID, &runAddr) else { return false }
        let status = AudioObjectGetPropertyData(deviceID, &runAddr, 0, nil, &runSize, &isRunning)
        return status == noErr && isRunning != 0
    }

    // MARK: - Spotify Integration

    private func observeSpotifyNotifications() {
        spotifyObserver = DistributedNotificationCenter.default().addObserver(
            forName: NSNotification.Name("com.spotify.client.PlaybackStateChanged"),
            object: nil,
            queue: .main
        ) { [weak self] _ in
            self?.pollExternalAudio()
        }
    }

    private func pollSpotifyIfRunning() -> ExternalMediaInfo? {
        guard !NSRunningApplication.runningApplications(withBundleIdentifier: "com.spotify.client").isEmpty else {
            return nil
        }

        let script = """
        tell application "Spotify"
            set pState to player state as string
            if pState is "stopped" then
                return "STOPPED"
            end if
            try
                set tName to name of current track as string
                set tArtist to artist of current track as string
                set tDur to duration of current track as real
                set tPos to player position as real
                set tArt to artwork url of current track as string
                return pState & "|||" & tName & "|||" & tArtist & "|||" & (tDur as string) & "|||" & (tPos as string) & "|||" & tArt
            on error
                return "STOPPED"
            end try
        end tell
        """

        guard let output = runAppleScript(script), output != "STOPPED" else { return nil }
        let parts = output.components(separatedBy: "|||")
        guard parts.count >= 6 else { return nil }

        let isPlaying = parts[0].lowercased() == "playing"
        let title = parts[1]
        let artist = parts[2]
        let rawDuration = Double(parts[3].replacingOccurrences(of: ",", with: ".")) ?? 0
        // Spotify AppleScript duration is in milliseconds
        let duration = rawDuration > 1000 ? rawDuration / 1000.0 : rawDuration
        let position = Double(parts[4].replacingOccurrences(of: ",", with: ".")) ?? 0
        let artURL = parts[5].trimmingCharacters(in: .whitespacesAndNewlines)

        // Only surface Spotify if it's actively playing or if we were already tracking Spotify
        guard isPlaying || externalMedia.source == .spotify else { return nil }

        if artURL != cachedSpotifyArtURL, let url = URL(string: artURL) {
            cachedSpotifyArtURL = artURL
            if let data = try? Data(contentsOf: url), let img = NSImage(data: data) {
                cachedSpotifyArtwork = img
            } else {
                cachedSpotifyArtwork = nil
            }
        }

        return ExternalMediaInfo(
            source: .spotify,
            title: title,
            subtitle: artist,
            isPlaying: isPlaying,
            duration: duration,
            position: position,
            artwork: cachedSpotifyArtwork,
            canSeek: true
        )
    }

    private func runSpotifyScript(_ command: String) {
        workQueue.async { [weak self] in
            let script = """
            tell application "Spotify"
                \(command)
            end tell
            """
            _ = self?.runAppleScript(script)
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.18) {
                self?.pollExternalAudio()
            }
        }
    }

    // MARK: - MediaRemote Private Bridge

    private func loadMediaRemoteSymbols() {
        guard let handle = dlopen("/System/Library/PrivateFrameworks/MediaRemote.framework/MediaRemote", RTLD_LAZY) else {
            return
        }
        mediaRemoteHandle = handle
        if let sym = dlsym(handle, "MRMediaRemoteSendCommand") {
            mrSendCommand = unsafeBitCast(sym, to: MRSendCommandFn.self)
        }
        if let sym = dlsym(handle, "MRMediaRemoteGetNowPlayingInfo") {
            mrGetNowPlayingInfo = unsafeBitCast(sym, to: MRGetNowPlayingInfoFn.self)
        }
    }

    private func sendMediaRemoteCommand(_ command: UInt32) -> Bool {
        guard let fn = mrSendCommand else { return false }
        return fn(command, nil)
    }

    private func queryMediaRemoteInfo(completion: @escaping (ExternalMediaInfo?) -> Void) {
        guard let getInfo = mrGetNowPlayingInfo else {
            completion(nil)
            return
        }

        getInfo(workQueue) { dict in
            guard let raw = dict as? [String: Any], !raw.isEmpty else {
                completion(nil)
                return
            }

            let title = (raw["kMRMediaRemoteNowPlayingInfoTitle"] as? String ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            guard !title.isEmpty else {
                completion(nil)
                return
            }

            let artist = (raw["kMRMediaRemoteNowPlayingInfoArtist"] as? String ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            let album = (raw["kMRMediaRemoteNowPlayingInfoAlbum"] as? String ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            let duration = raw["kMRMediaRemoteNowPlayingInfoDuration"] as? Double ?? 0
            let elapsed = raw["kMRMediaRemoteNowPlayingInfoElapsedTime"] as? Double ?? 0
            let rate = raw["kMRMediaRemoteNowPlayingInfoPlaybackRate"] as? Double ?? 1.0
            var artImage: NSImage? = nil
            if let artData = raw["kMRMediaRemoteNowPlayingInfoArtworkData"] as? Data {
                artImage = NSImage(data: artData)
            }

            let isYT = title.localizedCaseInsensitiveContains("youtube") || album.localizedCaseInsensitiveContains("youtube")
            let source: MediaSourceKind = isYT ? .youtube(browser: "Web") : .systemAudio(appName: "Now Playing")

            completion(
                ExternalMediaInfo(
                    source: source,
                    title: title,
                    subtitle: artist.isEmpty ? (album.isEmpty ? "Playing Audio" : album) : artist,
                    isPlaying: rate > 0.01,
                    duration: duration,
                    position: elapsed,
                    artwork: artImage,
                    canSeek: false
                )
            )
        }
    }

    // MARK: - Browser Media Tab & Active Audio App Detection

    private func detectBrowserOrSystemAudio() -> ExternalMediaInfo {
        let browsers: [(bundleID: String, appName: String, isSafari: Bool)] = [
            ("com.google.Chrome", "Google Chrome", false),
            ("company.thebrowser.Browser", "Arc", false),
            ("com.apple.Safari", "Safari", true),
            ("com.brave.Browser", "Brave Browser", false),
            ("com.microsoft.edgemac", "Microsoft Edge", false)
        ]

        let mediaHints = ["youtube", "soundcloud", "bilibili", "spotify", "netflix", "twitch", "music", "podcast", "vimeo", "disney", "vimeo", "radio"]

        var fallbackBrowserInfo: ExternalMediaInfo?

        for browser in browsers {
            guard !NSRunningApplication.runningApplications(withBundleIdentifier: browser.bundleID).isEmpty else {
                continue
            }

            let script: String
            if browser.isSafari {
                script = """
                tell application "Safari"
                    if (count of windows) > 0 then
                        return name of current tab of front window as string
                    end if
                end tell
                return ""
                """
            } else {
                script = """
                tell application "\(browser.appName)"
                    if (count of windows) > 0 then
                        return title of active tab of front window as string
                    end if
                end tell
                return ""
                """
            }

            if let rawTitle = runAppleScript(script)?.trimmingCharacters(in: .whitespacesAndNewlines),
               !rawTitle.isEmpty {
                let lower = rawTitle.lowercased()
                let isYouTube = lower.contains("youtube")
                let cleanTitle = rawTitle
                    .replacingOccurrences(of: " - YouTube", with: "")
                    .replacingOccurrences(of: " - YouTube Music", with: "")
                    .trimmingCharacters(in: .whitespacesAndNewlines)

                let shortBrowser = browser.appName.replacingOccurrences(of: "Google ", with: "").replacingOccurrences(of: " Browser", with: "")
                let info = ExternalMediaInfo(
                    source: isYouTube ? .youtube(browser: shortBrowser) : .browser(name: shortBrowser),
                    title: cleanTitle.isEmpty ? rawTitle : cleanTitle,
                    subtitle: isYouTube ? "YouTube · \(shortBrowser)" : "Playing in \(shortBrowser)",
                    isPlaying: true,
                    duration: 0,
                    position: 0,
                    artwork: nil,
                    canSeek: false
                )

                if mediaHints.contains(where: { lower.contains($0) }) {
                    return info
                }
                if fallbackBrowserInfo == nil {
                    fallbackBrowserInfo = info
                }
            }
        }

        if let browserInfo = fallbackBrowserInfo {
            return browserInfo
        }

        let frontApp = NSWorkspace.shared.frontmostApplication?.localizedName ?? "System Audio"
        return ExternalMediaInfo(
            source: .systemAudio(appName: frontApp),
            title: "Playing Audio",
            subtitle: frontApp,
            isPlaying: true,
            duration: 0,
            position: 0,
            artwork: nil,
            canSeek: false
        )
    }

    private func toggleBrowserMediaFallback() {
        // Fallback space-key / play toggle isn't needed if MediaRemote works;
        // try direct Chrome/Safari HTML5 video/audio pause toggle if allowed
        workQueue.async { [weak self] in
            guard let self = self else { return }
            let js = "var m=document.querySelector('video,audio'); if(m){ m.paused ? m.play() : m.pause(); }"
            if !NSRunningApplication.runningApplications(withBundleIdentifier: "com.google.Chrome").isEmpty {
                let s = """
                tell application "Google Chrome"
                    try
                        execute active tab of front window javascript "\(js)"
                    end try
                end tell
                """
                _ = self.runAppleScript(s)
            } else if !NSRunningApplication.runningApplications(withBundleIdentifier: "com.apple.Safari").isEmpty {
                let s = """
                tell application "Safari"
                    try
                        do JavaScript "\(js)" in current tab of front window
                    end try
                end tell
                """
                _ = self.runAppleScript(s)
            }
        }
    }

    private func activateApp(named name: String) {
        for app in NSWorkspace.shared.runningApplications {
            if let loc = app.localizedName,
               loc.localizedCaseInsensitiveContains(name) {
                app.activate(options: [])
                return
            }
        }
    }

    private func runAppleScript(_ source: String) -> String? {
        var errorDict: NSDictionary?
        guard let script = NSAppleScript(source: source) else { return nil }
        let res = script.executeAndReturnError(&errorDict)
        if errorDict != nil { return nil }
        return res.stringValue
    }
}
