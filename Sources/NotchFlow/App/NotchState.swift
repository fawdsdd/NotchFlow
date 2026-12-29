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
    case shelf = "Files"
    case monitor = "Monitor"
    case clipboard = "Clipboard"
    case screenTime = "Screen"
    case currency = "Currency"

    var id: String { rawValue }

    var icon: String {
        switch self {
        case .music: return "music.note.list"
        case .shelf: return "tray.and.arrow.down.fill"
        case .monitor: return "display"
        case .clipboard: return "doc.on.clipboard"
        case .screenTime: return "chart.pie.fill"
        case .currency: return "dollarsign.arrow.circlepath"
        }
    }

    var accentColor: Color {
        switch self {
        case .music: return .pink
        case .shelf: return .cyan
        case .monitor: return .orange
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
        self.musicService = music
        self.lyricsService = LyricsService(musicService: music)
        self.fileShelfService = FileShelfService()
        self.fileConverterService = FileConverterService()
        self.monitorService = MonitorControlService()
        self.utilitiesService = DisplayUtilitiesService()
        self.clipboardService = ClipboardService()
        self.screenTimeService = ScreenTimeService()
        self.currencyService = CurrencyService()

        // Forward nested service changes that impact compact Dynamic Island sizing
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
    }

    /// Always stay alive like iPhone Dynamic Island whenever Apple Music has an active track
    var shouldShowCompactLyricBar: Bool {
        liveLyricsStyle != .off && musicService.track.hasTrack
    }

    var expandedSize: CGSize {
        CGSize(width: 700, height: 376)
    }

    var compactSize: CGSize {
        let wingWidth: CGFloat = musicService.track.hasTrack ? 86 : 46
        let baseWidth = max(notchWidth + wingWidth * 2, 276)
        if shouldShowCompactLyricBar {
            let extraHeight: CGFloat = (liveLyricsStyle == .twoLineKaraoke) ? 48 : 34
            return CGSize(width: max(baseWidth, 446), height: notchHeight + extraHeight)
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
        if activeTab == .monitor {
            monitorService.refreshDisplays()
            monitorService.refreshSystemAudio()
            utilitiesService.refreshDarkModeState()
            utilitiesService.refreshNightShiftState()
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
