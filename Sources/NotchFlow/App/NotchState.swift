import Combine
import Foundation
import SwiftUI

enum NotchTab: String, CaseIterable, Identifiable {
    case music = "Music"
    case shelf = "Shelf"
    case monitor = "Monitor"
    case clipboard = "Clipboard"

    var id: String { rawValue }

    var icon: String {
        switch self {
        case .music: return "music.note.list"
        case .shelf: return "tray.and.arrow.down.fill"
        case .monitor: return "display"
        case .clipboard: return "doc.on.clipboard"
        }
    }
}

final class NotchState: ObservableObject {
    @Published var isExpanded: Bool = false
    @Published var isPinnedOpen: Bool = false
    @Published var activeTab: NotchTab = .music
    @Published var isDragTargeted: Bool = false
    @Published var isVisible: Bool = true

    @Published var showCompactLyricsTicker: Bool {
        didSet {
            UserDefaults.standard.set(showCompactLyricsTicker, forKey: "notchflow.showCompactLyricsTicker")
        }
    }

    @Published var notchWidth: CGFloat = 200
    @Published var notchHeight: CGFloat = 32
    @Published var hasPhysicalNotch: Bool = true

    let musicService: AppleMusicService
    let lyricsService: LyricsService
    let fileShelfService: FileShelfService
    let monitorService: MonitorControlService
    let utilitiesService: DisplayUtilitiesService
    let clipboardService: ClipboardService

    private var cancellables = Set<AnyCancellable>()

    init() {
        let savedTicker = UserDefaults.standard.object(forKey: "notchflow.showCompactLyricsTicker") as? Bool
        self.showCompactLyricsTicker = savedTicker ?? true

        let music = AppleMusicService()
        self.musicService = music
        self.lyricsService = LyricsService(musicService: music)
        self.fileShelfService = FileShelfService()
        self.monitorService = MonitorControlService()
        self.utilitiesService = DisplayUtilitiesService()
        self.clipboardService = ClipboardService()

        // Forward nested service changes that impact compact notch sizing
        music.$track
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in self?.objectWillChange.send() }
            .store(in: &cancellables)

        lyricsService.$activeLineIndex
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in self?.objectWillChange.send() }
            .store(in: &cancellables)
    }

    var shouldShowCompactLyricBar: Bool {
        showCompactLyricsTicker &&
        musicService.track.hasTrack &&
        musicService.track.isPlaying &&
        (lyricsService.currentLine?.text.isEmpty == false)
    }

    var expandedSize: CGSize {
        CGSize(width: 660, height: 356)
    }

    var compactSize: CGSize {
        let wingWidth: CGFloat = musicService.track.hasTrack ? 84 : 44
        let baseWidth = max(notchWidth + wingWidth * 2, 270)
        if shouldShowCompactLyricBar {
            return CGSize(width: max(baseWidth, 390), height: notchHeight + 32)
        }
        return CGSize(width: baseWidth, height: notchHeight + 4)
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
        }
        withAnimation(.spring(response: 0.34, dampingFraction: 0.82)) {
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
