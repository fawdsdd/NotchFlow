import Combine
import Foundation
import SwiftUI

enum LiveLyricsStyle: String, CaseIterable, Identifiable {
    case singleLine = "1-Line Pill"
    case twoLineKaraoke = "2-Line Karaoke"
    case off = "Off"

    var id: String { rawValue }
}

enum NotchTab: String, CaseIterable, Identifiable {
    case music = "Music"
    case clipboard = "Clipboard"
    case focus = "Focus"
    case todo = "To-Do"
    case shelf = "Files"
    case system = "System"
    case screenTime = "Screen"
    case currency = "Markets"

    var id: String { rawValue }

    var icon: String {
        switch self {
        case .music: return "music.note.list"
        case .focus: return "timer"
        case .todo: return "checklist"
        case .shelf: return "tray.and.arrow.down.fill"
        case .system: return "cpu"
        case .clipboard: return "doc.on.clipboard"
        case .screenTime: return "chart.pie.fill"
        case .currency: return "chart.line.uptrend.xyaxis"
        }
    }

    var accentColor: Color {
        switch self {
        case .music: return .pink
        case .focus: return Color(red: 1.0, green: 0.42, blue: 0.34)
        case .todo: return Color(red: 0.46, green: 0.88, blue: 1.0)
        case .shelf: return .cyan
        case .system: return .orange
        case .clipboard: return .purple
        case .screenTime: return Color(red: 0.22, green: 0.85, blue: 0.56)
        case .currency: return .mint
        }
    }
}

enum HoverSensitivity: String, CaseIterable, Identifiable {
    case calm = "Low (0.42s Dwell)"
    case balanced = "Medium (0.26s Dwell)"
    case fast = "Fast (0.14s Dwell)"
    case clickOnly = "Click Only (No Hover)"

    var id: String { rawValue }

    var dwellSeconds: TimeInterval? {
        switch self {
        case .calm: return 0.42
        case .balanced: return 0.26
        case .fast: return 0.14
        case .clickOnly: return nil
        }
    }
}

final class NotchState: ObservableObject {
    @Published var isExpanded: Bool = false
    @Published var isHoverPeeking: Bool = false
    @Published var isPinnedOpen: Bool = false
    @Published var activeTab: NotchTab = .music
    @Published var filesSubMode: FilesSubMode = .shelf
    @Published var focusSubMode: FocusSubMode = .timers
    @Published var systemSubMode: SystemSubMode = .displays
    @Published var marketsSubMode: MarketsSubMode = .watchlist
    @Published var isDragTargeted: Bool = false
    @Published var isVisible: Bool = true
    @Published var hideInFullScreen: Bool {
        didSet {
            UserDefaults.standard.set(hideInFullScreen, forKey: "notchflow.hideInFullScreen")
        }
    }

    @Published var liveLyricsStyle: LiveLyricsStyle {
        didSet {
            UserDefaults.standard.set(liveLyricsStyle.rawValue, forKey: "notchflow.liveLyricsStyle")
        }
    }

    @Published var hoverSensitivity: HoverSensitivity {
        didSet {
            UserDefaults.standard.set(hoverSensitivity.rawValue, forKey: "notchflow.hoverSensitivity")
        }
    }

    var expandOnHover: Bool {
        get { hoverSensitivity != .clickOnly }
        set { hoverSensitivity = newValue ? .balanced : .clickOnly }
    }

    var showCompactLyricsTicker: Bool {
        get { liveLyricsStyle != .off }
        set { liveLyricsStyle = newValue ? .singleLine : .off }
    }

    @Published var notchWidth: CGFloat = 200
    @Published var notchHeight: CGFloat = 32
    @Published var hasPhysicalNotch: Bool = true

    let musicService: AppleMusicService
    let universalMediaService: UniversalMediaService
    let lyricsService: LyricsService
    let fileShelfService: FileShelfService
    let fileConverterService: FileConverterService
    let monitorService: MonitorControlService
    let utilitiesService: DisplayUtilitiesService
    let clipboardService: ClipboardService
    let screenTimeService: ScreenTimeService
    let currencyService: CurrencyService
    let marketService: MarketWatchService
    let timerService: TimerCountdownService
    let todoService: TodoService
    let statsService: SystemStatsService
    let hudService: NotchHUDService

    private var cancellables = Set<AnyCancellable>()

    init() {
        if let savedHideFS = UserDefaults.standard.object(forKey: "notchflow.hideInFullScreen") as? Bool {
            self.hideInFullScreen = savedHideFS
        } else {
            self.hideInFullScreen = true
        }

        if let savedRaw = UserDefaults.standard.string(forKey: "notchflow.liveLyricsStyle"),
           let parsed = LiveLyricsStyle(rawValue: savedRaw) {
            self.liveLyricsStyle = parsed
        } else {
            self.liveLyricsStyle = .singleLine
        }

        if let savedSens = UserDefaults.standard.string(forKey: "notchflow.hoverSensitivity"),
           let parsedSens = HoverSensitivity(rawValue: savedSens) {
            self.hoverSensitivity = parsedSens
        } else if let legacyHover = UserDefaults.standard.object(forKey: "notchflow.expandOnHover") as? Bool {
            self.hoverSensitivity = legacyHover ? .balanced : .clickOnly
        } else {
            self.hoverSensitivity = .balanced
        }

        let music = AppleMusicService()
        let universalMedia = UniversalMediaService(appleMusic: music)
        let monitor = MonitorControlService()
        let stats = SystemStatsService()
        let timers = TimerCountdownService()
        let hud = NotchHUDService(monitorService: monitor, statsService: stats, timerService: timers)

        self.musicService = music
        self.universalMediaService = universalMedia
        self.lyricsService = LyricsService(musicService: music)
        self.fileShelfService = FileShelfService()
        self.fileConverterService = FileConverterService()
        self.monitorService = monitor
        self.utilitiesService = DisplayUtilitiesService()
        self.clipboardService = ClipboardService()
        self.screenTimeService = ScreenTimeService()
        self.currencyService = CurrencyService()
        self.marketService = MarketWatchService()
        self.timerService = timers
        self.todoService = TodoService()
        self.statsService = stats
        self.hudService = hud

        // Forward live-activity changes that impact compact Dynamic Island sizing
        music.$track
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in self?.objectWillChange.send() }
            .store(in: &cancellables)

        universalMedia.$externalMedia
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in self?.objectWillChange.send() }
            .store(in: &cancellables)

        lyricsService.$activeLineIndex
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in self?.objectWillChange.send() }
            .store(in: &cancellables)

        lyricsService.$status
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in self?.objectWillChange.send() }
            .store(in: &cancellables)

        hud.$activeHUD
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in self?.objectWillChange.send() }
            .store(in: &cancellables)

        timers.$timers
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in self?.objectWillChange.send() }
            .store(in: &cancellables)

        timers.$events
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in self?.objectWillChange.send() }
            .store(in: &cancellables)

        todoService.$items
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in self?.objectWillChange.send() }
            .store(in: &cancellables)

        todoService.$completingIDs
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in self?.objectWillChange.send() }
            .store(in: &cancellables)

        marketService.$items
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in self?.objectWillChange.send() }
            .store(in: &cancellables)
    }

    var shouldShowCompactLyricBar: Bool {
        liveLyricsStyle != .off && musicService.track.hasTrack
    }

    var shouldShowExternalAudioBar: Bool {
        !musicService.track.isPlaying && universalMediaService.externalMedia.isActive
    }

    var hasActiveHUD: Bool {
        hudService.activeHUD != nil
    }

    var hasBelowNotchStrip: Bool {
        hasActiveHUD ||
        shouldShowExternalAudioBar ||
        shouldShowCompactLyricBar ||
        (timerService.displayedNotchTimer != nil) ||
        (timerService.pinnedNotchEvent != nil) ||
        (marketService.pinnedNotchItem != nil)
    }

    var expandedSize: CGSize {
        CGSize(width: 744, height: 400)
    }

    var compactSize: CGSize {
        if let hud = hudService.activeHUD {
            let hudHeight: CGFloat = hud.isSliderHUD ? 26 : 38
            return CGSize(width: max(notchWidth + 170, 360), height: notchHeight + hudHeight)
        }

        let hasWingsContent = musicService.track.hasTrack ||
            shouldShowExternalAudioBar ||
            timerService.displayedNotchTimer != nil ||
            timerService.pinnedNotchEvent != nil ||
            marketService.pinnedNotchItem != nil ||
            todoService.pendingCount > 0
        let wingWidth: CGFloat = hasWingsContent ? 92 : 48
        let baseWidth = max(notchWidth + wingWidth * 2, 280)

        if shouldShowExternalAudioBar {
            return CGSize(width: max(baseWidth, 420), height: notchHeight + 30)
        }

        if shouldShowCompactLyricBar {
            let extraHeight: CGFloat = (liveLyricsStyle == .twoLineKaraoke) ? 48 : 34
            return CGSize(width: max(baseWidth, 452), height: notchHeight + extraHeight)
        }

        if timerService.displayedNotchTimer != nil {
            return CGSize(width: max(baseWidth, 356), height: notchHeight + 28)
        }

        if timerService.pinnedNotchEvent != nil {
            return CGSize(width: max(baseWidth, 344), height: notchHeight + 26)
        }

        if marketService.pinnedNotchItem != nil {
            return CGSize(width: max(baseWidth, 352), height: notchHeight + 26)
        }

        return CGSize(width: baseWidth, height: notchHeight + 4)
    }

    func cycleLiveLyricsStyle() {
        withAnimation(.spring(response: 0.34, dampingFraction: 0.84)) {
            switch liveLyricsStyle {
            case .singleLine: liveLyricsStyle = .twoLineKaraoke
            case .twoLineKaraoke: liveLyricsStyle = .off
            case .off: liveLyricsStyle = .singleLine
            }
        }
    }

    var isAnyAudioPlaying: Bool {
        musicService.track.isPlaying ||
        universalMediaService.externalMedia.isPlaying ||
        universalMediaService.isAnyAudioPlaying
    }

    var onWillExpand: (() -> Void)?

    func expand(tab: NotchTab? = nil) {
        if let tab = tab {
            activeTab = tab
        } else {
            // When toggling the notch without an explicit target, open Clipboard if silent or Music if audio is playing
            activeTab = isAnyAudioPlaying ? .music : .clipboard
        }
        // Synchronously size the NSPanel to its expanded canvas BEFORE the SwiftUI spring starts
        // so frame 0 has zero window-resize stutter or clipping.
        onWillExpand?()

        withAnimation(NotchSpring.notchMorph) {
            isHoverPeeking = false
            isExpanded = true
        }

        // Defer hardware/network refreshes until after the bloom animation settles for locked 120fps motion
        let targetTab = activeTab
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.28) { [weak self] in
            guard let self = self, self.isExpanded else { return }
            if targetTab == .system {
                self.monitorService.refreshDisplays()
                self.monitorService.refreshSystemAudio()
                self.utilitiesService.refreshDarkModeState()
                self.utilitiesService.refreshNightShiftState()
                self.statsService.sampleAll()
            } else if targetTab == .currency {
                self.marketService.refreshIfStale()
                self.currencyService.refreshRatesIfStale()
            }
        }
    }

    func collapse(force: Bool = false) {
        if isPinnedOpen && !force { return }
        withAnimation(NotchSpring.notchMorph) {
            isHoverPeeking = false
            isExpanded = false
            isDragTargeted = false
        }
    }

    func toggleExpanded() {
        if isExpanded {
            collapse(force: true)
        } else {
            expand()
        }
    }
}
