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
    case focus = "Focus"
    case shelf = "Files"
    case system = "System"
    case clipboard = "Clipboard"
    case screenTime = "Screen"
    case currency = "Currency"

    var id: String { rawValue }

    var icon: String {
        switch self {
        case .music: return "music.note.list"
        case .focus: return "timer"
        case .shelf: return "tray.and.arrow.down.fill"
        case .system: return "cpu"
        case .clipboard: return "doc.on.clipboard"
        case .screenTime: return "chart.pie.fill"
        case .currency: return "dollarsign.arrow.circlepath"
        }
    }

    var accentColor: Color {
        switch self {
        case .music: return .pink
        case .focus: return Color(red: 1.0, green: 0.42, blue: 0.34)
        case .shelf: return .cyan
        case .system: return .orange
        case .clipboard: return .purple
        case .screenTime: return Color(red: 0.22, green: 0.85, blue: 0.56)
        case .currency: return .mint
        }
    }
}

final class NotchState: ObservableObject {
    @Published var isExpanded: Bool = false
    @Published var isPinnedOpen: Bool = false
    @Published var activeTab: NotchTab = .music
    @Published var filesSubMode: FilesSubMode = .shelf
    @Published var focusSubMode: FocusSubMode = .timers
    @Published var systemSubMode: SystemSubMode = .displays
    @Published var isDragTargeted: Bool = false
    @Published var isVisible: Bool = true

    @Published var liveLyricsStyle: LiveLyricsStyle {
        didSet {
            UserDefaults.standard.set(liveLyricsStyle.rawValue, forKey: "notchflow.liveLyricsStyle")
        }
    }

    @Published var expandOnHover: Bool {
        didSet {
            UserDefaults.standard.set(expandOnHover, forKey: "notchflow.expandOnHover")
        }
    }

    var showCompactLyricsTicker: Bool {
        get { liveLyricsStyle != .off }
        set { liveLyricsStyle = newValue ? .singleLine : .off }
    }

    @Published var notchWidth: CGFloat = 200
    @Published var notchHeight: CGFloat = 32
    @Published var hasPhysicalNotch: Bool = true

    let musicService: AppleMusicService
    let lyricsService: LyricsService
    let fileShelfService: FileShelfService
    let fileConverterService: FileConverterService
    let monitorService: MonitorControlService
    let utilitiesService: DisplayUtilitiesService
    let clipboardService: ClipboardService
    let screenTimeService: ScreenTimeService
    let currencyService: CurrencyService
    let timerService: TimerCountdownService
    let statsService: SystemStatsService
    let ledService: LEDBannerService
    let hudService: NotchHUDService

    private var cancellables = Set<AnyCancellable>()

    init() {
        if let savedRaw = UserDefaults.standard.string(forKey: "notchflow.liveLyricsStyle"),
           let parsed = LiveLyricsStyle(rawValue: savedRaw) {
            self.liveLyricsStyle = parsed
        } else {
            self.liveLyricsStyle = .singleLine
        }

        let savedHover = UserDefaults.standard.object(forKey: "notchflow.expandOnHover") as? Bool
        self.expandOnHover = savedHover ?? true

        let music = AppleMusicService()
        let monitor = MonitorControlService()
        let stats = SystemStatsService()
        let timers = TimerCountdownService()
        let hud = NotchHUDService(monitorService: monitor, statsService: stats, timerService: timers)

        self.musicService = music
        self.lyricsService = LyricsService(musicService: music)
        self.fileShelfService = FileShelfService()
        self.fileConverterService = FileConverterService()
        self.monitorService = monitor
        self.utilitiesService = DisplayUtilitiesService()
        self.clipboardService = ClipboardService()
        self.screenTimeService = ScreenTimeService()
        self.currencyService = CurrencyService()
        self.timerService = timers
        self.statsService = stats
        self.ledService = LEDBannerService()
        self.hudService = hud

        // Forward live-activity changes that impact compact Dynamic Island sizing
        music.$track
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

        ledService.$isEnabled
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
    }

    var shouldShowCompactLyricBar: Bool {
        liveLyricsStyle != .off && musicService.track.hasTrack
    }

    var hasActiveHUD: Bool {
        hudService.activeHUD != nil
    }

    var hasBelowNotchStrip: Bool {
        hasActiveHUD ||
        ledService.isEnabled ||
        shouldShowCompactLyricBar ||
        (timerService.displayedNotchTimer != nil) ||
        (timerService.pinnedNotchEvent != nil)
    }

    var expandedSize: CGSize {
        CGSize(width: 724, height: 392)
    }

    var compactSize: CGSize {
        if let hud = hudService.activeHUD {
            let hudHeight: CGFloat = hud.isSliderHUD ? 36 : 40
            return CGSize(width: max(notchWidth + 190, 380), height: notchHeight + hudHeight)
        }

        if ledService.isEnabled {
            return CGSize(width: max(notchWidth + 210, 420), height: notchHeight + 32)
        }

        let hasWingsContent = musicService.track.hasTrack ||
            timerService.displayedNotchTimer != nil ||
            timerService.pinnedNotchEvent != nil
        let wingWidth: CGFloat = hasWingsContent ? 90 : 48
        let baseWidth = max(notchWidth + wingWidth * 2, 280)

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

    func expand(tab: NotchTab? = nil) {
        if let tab = tab {
            activeTab = tab
        }
        if activeTab == .system {
            monitorService.refreshDisplays()
            monitorService.refreshSystemAudio()
            utilitiesService.refreshDarkModeState()
            utilitiesService.refreshNightShiftState()
            statsService.sampleAll()
        } else if activeTab == .currency {
            currencyService.refreshRatesIfStale()
        }
        withAnimation(.spring(response: 0.36, dampingFraction: 0.80)) {
            isExpanded = true
        }
    }

    func collapse(force: Bool = false) {
        if isPinnedOpen && !force { return }
        withAnimation(.spring(response: 0.32, dampingFraction: 0.86)) {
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
