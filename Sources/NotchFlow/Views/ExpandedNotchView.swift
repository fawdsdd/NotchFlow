import SwiftUI

struct ExpandedNotchView: View {
    @ObservedObject var state: NotchState

    var body: some View {
        VStack(spacing: 0) {
            // Top wing bar flanking the physical camera notch
            HStack(spacing: 0) {
                // Left of notch: Brand + active indicators
                HStack(spacing: 7) {
                    Circle()
                        .fill(
                            LinearGradient(
                                colors: [.pink, .purple],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                        .frame(width: 8, height: 8)
                    Text("NotchFlow")
                        .font(.system(size: 11.5, weight: .bold, design: .rounded))
                        .foregroundColor(.white.opacity(0.88))

                    if state.utilitiesService.isKeepAwakeEnabled {
                        Image(systemName: "cup.and.saucer.fill")
                            .font(.system(size: 10))
                            .foregroundColor(.orange)
                            .help("Keep Awake is active")
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.leading, 18)

                // Clear physical camera notch area
                Color.clear
                    .frame(width: max(state.notchWidth, 160), height: state.notchHeight)

                // Right of notch: Ticker toggle, Pin toggle, Collapse button
                HStack(spacing: 8) {
                    Button(action: { state.showCompactLyricsTicker.toggle() }) {
                        Image(systemName: state.showCompactLyricsTicker ? "quote.bubble.fill" : "quote.bubble")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundColor(state.showCompactLyricsTicker ? .pink : .white.opacity(0.5))
                    }
                    .buttonStyle(.plain)
                    .help("Show live lyrics under notch when collapsed")

                    Button(action: { state.isPinnedOpen.toggle() }) {
                        Image(systemName: state.isPinnedOpen ? "pin.fill" : "pin")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundColor(state.isPinnedOpen ? .orange : .white.opacity(0.5))
                    }
                    .buttonStyle(.plain)
                    .help(state.isPinnedOpen ? "Unpin Dynamic Island" : "Pin Dynamic Island open")

                    Button(action: { state.collapse(force: true) }) {
                        Image(systemName: "chevron.up")
                            .font(.system(size: 11, weight: .bold))
                            .foregroundColor(.white.opacity(0.55))
                    }
                    .buttonStyle(.plain)
                    .help("Collapse Dynamic Island")
                }
                .frame(maxWidth: .infinity, alignment: .trailing)
                .padding(.trailing, 18)
            }
            .frame(height: max(state.notchHeight, 30))

            // Segmented Tab Bar (always completely clear below the hardware notch)
            HStack(spacing: 6) {
                ForEach(NotchTab.allCases) { tab in
                    let isSelected = (state.activeTab == tab)
                    Button(action: {
                        withAnimation(.easeInOut(duration: 0.18)) {
                            state.activeTab = tab
                        }
                        if tab == .monitor {
                            state.monitorService.refreshDisplays()
                            state.monitorService.refreshSystemAudio()
                            state.utilitiesService.refreshDarkModeState()
                            state.utilitiesService.refreshNightShiftState()
                        }
                    }) {
                        HStack(spacing: 5) {
                            Image(systemName: tab.icon)
                                .font(.system(size: 11, weight: .semibold))
                            Text(tab.rawValue)
                                .font(.system(size: 11.5, weight: isSelected ? .semibold : .medium, design: .rounded))

                            if tab == .shelf && !state.fileShelfService.items.isEmpty {
                                Text("\(state.fileShelfService.items.count)")
                                    .font(.system(size: 9.5, weight: .bold, design: .rounded))
                                    .padding(.horizontal, 5)
                                    .padding(.vertical, 1)
                                    .background(Color.cyan.opacity(0.28))
                                    .foregroundColor(.cyan)
                                    .clipShape(Capsule())
                            }
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 5)
                        .background(isSelected ? Color.white.opacity(0.18) : Color.white.opacity(0.05))
                        .foregroundColor(isSelected ? .white : .white.opacity(0.65))
                        .clipShape(Capsule())
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.top, 4)
            .padding(.bottom, 8)

            // Active Tab Content
            Group {
                switch state.activeTab {
                case .music:
                    MusicLyricsView(
                        music: state.musicService,
                        lyrics: state.lyricsService
                    )
                case .shelf:
                    FileShelfView(shelf: state.fileShelfService)
                case .monitor:
                    MonitorControlView(
                        monitor: state.monitorService,
                        utilities: state.utilitiesService
                    )
                case .clipboard:
                    ClipboardHistoryView(clipboard: state.clipboardService)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }
}
