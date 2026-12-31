import SwiftUI

struct ExpandedNotchView: View {
    @ObservedObject var state: NotchState
    @Namespace private var tabNS
    @Namespace private var hoverNS
    @State private var hoveredTab: NotchTab? = nil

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
                HStack(spacing: 4) {
                    Button(action: { state.cycleLiveLyricsStyle() }) {
                        HStack(spacing: 2.5) {
                            Image(systemName: state.liveLyricsStyle == .off ? "quote.bubble" : "quote.bubble.fill")
                                .font(.system(size: 11, weight: .semibold))
                            if state.liveLyricsStyle == .twoLineKaraoke {
                                Text("2L")
                                    .font(.system(size: 8.5, weight: .bold, design: .rounded))
                            }
                        }
                        .padding(.horizontal, 5)
                        .frame(minWidth: 24, minHeight: 24)
                        .foregroundColor(state.liveLyricsStyle == .off ? .white.opacity(0.48) : .pink)
                        .contentShape(Capsule())
                    }
                    .buttonStyle(TactileSpringButtonStyle(scale: 0.92))
                    .help("Always-on Live Lyrics: \(state.liveLyricsStyle.rawValue)")

                    Button(action: { state.ledService.isEnabled.toggle() }) {
                        Image(systemName: "sparkles.rectangle.stack.fill")
                            .font(.system(size: 11, weight: .semibold))
                            .frame(width: 24, height: 24)
                            .foregroundColor(state.ledService.isEnabled ? state.ledService.theme.color : .white.opacity(0.48))
                            .contentShape(Circle())
                    }
                    .buttonStyle(TactileSpringButtonStyle(scale: 0.92))
                    .help(state.ledService.isEnabled ? "Turn off LED Banner" : "Show Scrolling LED Banner")

                    Button(action: { state.isPinnedOpen.toggle() }) {
                        Image(systemName: state.isPinnedOpen ? "pin.fill" : "pin")
                            .font(.system(size: 11, weight: .semibold))
                            .frame(width: 24, height: 24)
                            .foregroundColor(state.isPinnedOpen ? .white : .white.opacity(0.48))
                            .contentShape(Circle())
                    }
                    .buttonStyle(TactileSpringButtonStyle(scale: 0.92))
                    .help(state.isPinnedOpen ? "Unpin Dynamic Island" : "Pin Dynamic Island open")

                    Button(action: { state.collapse(force: true) }) {
                        Image(systemName: "chevron.up")
                            .font(.system(size: 11, weight: .bold))
                            .frame(width: 24, height: 24)
                            .foregroundColor(.white.opacity(0.55))
                            .contentShape(Circle())
                    }
                    .buttonStyle(TactileSpringButtonStyle(scale: 0.92))
                    .help("Collapse Dynamic Island")
                }
                .frame(maxWidth: .infinity, alignment: .trailing)
                .padding(.trailing, 14)
            }
            .frame(height: max(state.notchHeight, 30))

            // Apple Liquid Glass refractive tab bar with sliding water-drop lens + magnetic hover pill
            HStack(spacing: 3) {
                ForEach(NotchTab.allCases) { tab in
                    let isSelected = (state.activeTab == tab)
                    let isHovered = (hoveredTab == tab && !isSelected)
                    Button(action: {
                        withAnimation(NotchSpring.fluid) {
                            state.activeTab = tab
                        }
                        if tab == .system {
                            state.monitorService.refreshDisplays()
                            state.monitorService.refreshSystemAudio()
                            state.utilitiesService.refreshDarkModeState()
                            state.utilitiesService.refreshNightShiftState()
                            state.statsService.sampleAll()
                        } else if tab == .currency {
                            state.marketService.refreshIfStale()
                            state.currencyService.refreshRatesIfStale()
                        }
                    }) {
                        HStack(spacing: 5) {
                            Image(systemName: tab.icon)
                                .font(.system(size: 10.5, weight: .semibold))
                                .foregroundColor(
                                    isSelected
                                        ? .white
                                        : (isHovered ? .white.opacity(0.86) : .white.opacity(0.58))
                                )
                            Text(tab.rawValue)
                                .font(.system(size: 10.5, weight: isSelected ? .semibold : .medium, design: .rounded))

                            if tab == .shelf && !state.fileShelfService.items.isEmpty {
                                Text("\(state.fileShelfService.items.count)")
                                    .font(.system(size: 8.5, weight: .bold, design: .rounded))
                                    .padding(.horizontal, 4.5)
                                    .padding(.vertical, 0.5)
                                    .background(Color.white.opacity(0.18))
                                    .foregroundColor(.white)
                                    .clipShape(Capsule())
                            } else if tab == .focus && !state.timerService.runningTimers.isEmpty {
                                Circle()
                                    .fill(Color.white.opacity(0.9))
                                    .frame(width: 5, height: 5)
                            }
                        }
                        .padding(.horizontal, 11)
                        .padding(.vertical, 6.5)
                        .foregroundColor(
                            isSelected
                                ? .white
                                : (isHovered ? .white.opacity(0.90) : .white.opacity(0.66))
                        )
                        .background {
                            if isSelected {
                                // Sculpted Apple Liquid Glass lens capsule
                                ZStack {
                                    Capsule()
                                        .fill(.ultraThinMaterial)
                                    Capsule()
                                        .fill(
                                            LinearGradient(
                                                stops: [
                                                    .init(color: Color.white.opacity(0.32), location: 0.0),
                                                    .init(color: Color.white.opacity(0.14), location: 0.45),
                                                    .init(color: Color.white.opacity(0.08), location: 0.80),
                                                    .init(color: Color.white.opacity(0.18), location: 1.0)
                                                ],
                                                startPoint: .top,
                                                endPoint: .bottom
                                            )
                                        )
                                    // Crisp overhead liquid refraction rim + subtle bottom bounce
                                    Capsule()
                                        .strokeBorder(
                                            LinearGradient(
                                                stops: [
                                                    .init(color: Color.white.opacity(0.62), location: 0.0),
                                                    .init(color: Color.white.opacity(0.16), location: 0.48),
                                                    .init(color: Color.white.opacity(0.28), location: 1.0)
                                                ],
                                                startPoint: .top,
                                                endPoint: .bottom
                                            ),
                                            lineWidth: 0.95
                                        )
                                }
                                .shadow(color: Color.black.opacity(0.28), radius: 6, x: 0, y: 2)
                                .shadow(color: Color.white.opacity(0.10), radius: 3, x: 0, y: -0.5)
                                .matchedGeometryEffect(id: "activeTabPill", in: tabNS)
                            } else if isHovered {
                                // Motion Primitives AnimatedBackground-style sliding spring hover highlight
                                Capsule()
                                    .fill(Color.white.opacity(0.09))
                                    .overlay(
                                        Capsule()
                                            .strokeBorder(Color.white.opacity(0.16), lineWidth: 0.65)
                                    )
                                    .matchedGeometryEffect(id: "hoveredTabPill", in: hoverNS)
                            }
                        }
                        .contentShape(Capsule())
                    }
                    .buttonStyle(TactileSpringButtonStyle(scale: 0.96))
                    .onHover { hovering in
                        withAnimation(NotchSpring.snappy) {
                            hoveredTab = hovering ? tab : (hoveredTab == tab ? nil : hoveredTab)
                        }
                    }
                }
            }
            .padding(3.5)
            .background(
                ZStack {
                    Capsule().fill(Color.black.opacity(0.26))
                    Capsule().fill(.ultraThinMaterial)
                    Capsule().fill(
                        LinearGradient(
                            colors: [
                                Color.white.opacity(0.09),
                                Color.white.opacity(0.02),
                                Color.white.opacity(0.05)
                            ],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
                }
            )
            .overlay(
                Capsule()
                    .strokeBorder(
                        LinearGradient(
                            stops: [
                                .init(color: Color.white.opacity(0.30), location: 0.0),
                                .init(color: Color.white.opacity(0.08), location: 0.5),
                                .init(color: Color.white.opacity(0.16), location: 1.0)
                            ],
                            startPoint: .top,
                            endPoint: .bottom
                        ),
                        lineWidth: 0.9
                    )
            )
            .shadow(color: Color.black.opacity(0.30), radius: 10, x: 0, y: 3)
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
                    MarketsHubView(
                        marketService: state.marketService,
                        currencyService: state.currencyService,
                        subMode: $state.marketsSubMode
                    )
                    .transition(.liquidMorph)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .animation(.spring(response: 0.34, dampingFraction: 0.82), value: state.activeTab)
        }
    }
}
