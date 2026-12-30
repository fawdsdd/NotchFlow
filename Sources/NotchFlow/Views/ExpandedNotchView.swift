import SwiftUI

struct ExpandedNotchView: View {
    @ObservedObject var state: NotchState
    @Namespace private var tabNS

    var body: some View {
        VStack(spacing: 0) {
            // Top wing bar flanking the physical camera notch
            HStack(spacing: 0) {
                // Left of notch: Brand + active indicators
                HStack(spacing: 7) {
                    Circle()
                        .fill(
                            LinearGradient(
                                colors: [state.activeTab.accentColor, .purple],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                        .frame(width: 8, height: 8)
                        .shadow(color: state.activeTab.accentColor.opacity(0.7), radius: 5)
                        .animation(.easeInOut(duration: 0.35), value: state.activeTab)

                    Text("NotchFlow")
                        .font(.system(size: 11.5, weight: .bold, design: .rounded))
                        .foregroundColor(.white.opacity(0.9))

                    if state.utilitiesService.isKeepAwakeEnabled {
                        Image(systemName: "cup.and.saucer.fill")
                            .font(.system(size: 10))
                            .foregroundColor(.orange)
                            .help("Keep Awake is active")
                    }

                    if let activeTimer = state.timerService.displayedNotchTimer {
                        Text(activeTimer.formattedRemaining)
                            .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                            .foregroundColor(activeTimer.color.color)
                            .padding(.horizontal, 5)
                            .padding(.vertical, 1.5)
                            .background(activeTimer.color.color.opacity(0.18))
                            .clipShape(Capsule())
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.leading, 18)

                // Clear physical camera notch area
                Color.clear
                    .frame(width: max(state.notchWidth, 160), height: state.notchHeight)

                // Right of notch: Live Lyrics Pill mode toggle, LED quick toggle, Pin toggle, Collapse
                HStack(spacing: 9) {
                    Button(action: { state.cycleLiveLyricsStyle() }) {
                        HStack(spacing: 3) {
                            Image(systemName: state.liveLyricsStyle == .off ? "quote.bubble" : "quote.bubble.fill")
                                .font(.system(size: 11, weight: .semibold))
                            if state.liveLyricsStyle == .twoLineKaraoke {
                                Text("2L")
                                    .font(.system(size: 8.5, weight: .bold, design: .rounded))
                            }
                        }
                        .foregroundColor(state.liveLyricsStyle == .off ? .white.opacity(0.45) : .pink)
                    }
                    .buttonStyle(.plain)
                    .help("Always-on Live Lyrics: \(state.liveLyricsStyle.rawValue)")

                    Button(action: { state.ledService.isEnabled.toggle() }) {
                        Image(systemName: "sparkles.rectangle.stack.fill")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundColor(state.ledService.isEnabled ? state.ledService.theme.color : .white.opacity(0.45))
                    }
                    .buttonStyle(.plain)
                    .help(state.ledService.isEnabled ? "Turn off LED Banner" : "Show Scrolling LED Banner")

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

            // Liquid Glass segmented tab bar with sliding specular capsule
            HStack(spacing: 3) {
                ForEach(NotchTab.allCases) { tab in
                    let isSelected = (state.activeTab == tab)
                    Button(action: {
                        withAnimation(NotchSpring.snappy) {
                            state.activeTab = tab
                        }
                        if tab == .system {
                            state.monitorService.refreshDisplays()
                            state.monitorService.refreshSystemAudio()
                            state.utilitiesService.refreshDarkModeState()
                            state.utilitiesService.refreshNightShiftState()
                            state.statsService.sampleAll()
                        } else if tab == .currency {
                            state.currencyService.refreshRatesIfStale()
                        }
                    }) {
                        HStack(spacing: 4.5) {
                            Image(systemName: tab.icon)
                                .font(.system(size: 10, weight: .semibold))
                                .foregroundColor(isSelected ? tab.accentColor : .white.opacity(0.60))
                            Text(tab.rawValue)
                                .font(.system(size: 10.5, weight: isSelected ? .semibold : .medium, design: .rounded))

                            if tab == .shelf && !state.fileShelfService.items.isEmpty {
                                Text("\(state.fileShelfService.items.count)")
                                    .font(.system(size: 8.5, weight: .bold, design: .rounded))
                                    .padding(.horizontal, 4)
                                    .padding(.vertical, 0.5)
                                    .background(Color.cyan.opacity(0.28))
                                    .foregroundColor(.cyan)
                                    .clipShape(Capsule())
                            } else if tab == .focus && !state.timerService.runningTimers.isEmpty {
                                Circle()
                                    .fill(Color.orange)
                                    .frame(width: 5, height: 5)
                                    .shadow(color: .orange.opacity(0.8), radius: 3)
                            }
                        }
                        .padding(.horizontal, 9.5)
                        .padding(.vertical, 5.5)
                        .foregroundColor(isSelected ? .white : .white.opacity(0.68))
                        .background {
                            if isSelected {
                                Capsule()
                                    .fill(.ultraThinMaterial)
                                    .overlay(
                                        Capsule()
                                            .fill(
                                                LinearGradient(
                                                    colors: [Color.white.opacity(0.18), tab.accentColor.opacity(0.14)],
                                                    startPoint: .top,
                                                    endPoint: .bottom
                                                )
                                            )
                                    )
                                    .overlay(
                                        Capsule()
                                            .strokeBorder(
                                                LinearGradient(
                                                    colors: [Color.white.opacity(0.36), tab.accentColor.opacity(0.45), Color.white.opacity(0.08)],
                                                    startPoint: .top,
                                                    endPoint: .bottom
                                                ),
                                                lineWidth: 0.9
                                            )
                                    )
                                    .shadow(color: tab.accentColor.opacity(0.24), radius: 7, y: 1)
                                    .matchedGeometryEffect(id: "activeTabPill", in: tabNS)
                            }
                        }
                    }
                    .buttonStyle(TactileSpringButtonStyle(scale: 0.96))
                }
            }
            .padding(3.5)
            .background(
                ZStack {
                    Capsule().fill(Color.black.opacity(0.34))
                    Capsule().fill(.ultraThinMaterial)
                }
            )
            .overlay(
                Capsule()
                    .strokeBorder(
                        LinearGradient(
                            colors: [Color.white.opacity(0.22), Color.white.opacity(0.06)],
                            startPoint: .top,
                            endPoint: .bottom
                        ),
                        lineWidth: 0.85
                    )
            )
            .padding(.top, 4)
            .padding(.bottom, 8)

            // Active Tab Content with liquid blur-scale spring transition
            ZStack {
                switch state.activeTab {
                case .music:
                    MusicLyricsView(
                        music: state.musicService,
                        universalMedia: state.universalMediaService,
                        lyrics: state.lyricsService
                    )
                    .transition(.liquidMorph)
                case .focus:
                    FocusHubView(
                        timerService: state.timerService,
                        ledService: state.ledService,
                        subMode: $state.focusSubMode
                    )
                    .transition(.liquidMorph)
                case .shelf:
                    FileShelfView(
                        shelf: state.fileShelfService,
                        converter: state.fileConverterService,
                        subMode: $state.filesSubMode
                    )
                    .transition(.liquidMorph)
                case .system:
                    SystemHubView(
                        monitor: state.monitorService,
                        utilities: state.utilitiesService,
                        stats: state.statsService,
                        hud: state.hudService,
                        subMode: $state.systemSubMode
                    )
                    .transition(.liquidMorph)
                case .clipboard:
                    ClipboardHistoryView(clipboard: state.clipboardService)
                        .transition(.liquidMorph)
                case .screenTime:
                    ScreenTimeView(screenTime: state.screenTimeService)
                        .transition(.liquidMorph)
                case .currency:
                    CurrencyView(currency: state.currencyService)
                        .transition(.liquidMorph)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .animation(.spring(response: 0.34, dampingFraction: 0.82), value: state.activeTab)
        }
    }
}
