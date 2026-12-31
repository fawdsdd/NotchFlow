import SwiftUI

struct ExpandedNotchView: View {
    @ObservedObject var state: NotchState
    @Namespace private var tabNS
    @Namespace private var hoverNS
    @State private var hoveredTab: NotchTab? = nil

    var body: some View {
        VStack(spacing: 0) {
            // Top futuristic telemetry wing bar flanking the physical camera notch
            HStack(spacing: 0) {
                // Left of notch: Holographic orbital core + tracked wordmark + live telemetry chip
                HStack(spacing: 8) {
                    ZStack {
                        Circle()
                            .strokeBorder(
                                LinearGradient(
                                    colors: [
                                        Color(red: 0.56, green: 0.88, blue: 1.0).opacity(0.65),
                                        state.activeTab.accentColor.opacity(0.35)
                                    ],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                ),
                                lineWidth: 1.0
                            )
                            .frame(width: 13, height: 13)

                        Circle()
                            .fill(
                                LinearGradient(
                                    colors: [.white, Color(red: 0.56, green: 0.88, blue: 1.0), state.activeTab.accentColor],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                )
                            )
                            .frame(width: 6, height: 6)
                            .shadow(color: Color(red: 0.56, green: 0.88, blue: 1.0).opacity(0.75), radius: 4)
                    }
                    .animation(.easeInOut(duration: 0.32), value: state.activeTab)

                    Text("NOTCHFLOW")
                        .font(.system(size: 10.5, weight: .bold, design: .rounded))
                        .tracking(1.3)
                        .foregroundStyle(
                            LinearGradient(
                                colors: [.white, Color(red: 0.78, green: 0.90, blue: 1.0).opacity(0.84)],
                                startPoint: .leading,
                                endPoint: .trailing
                            )
                        )

                    if state.utilitiesService.isKeepAwakeEnabled {
                        Image(systemName: "cup.and.saucer.fill")
                            .font(.system(size: 9.5))
                            .foregroundColor(.orange)
                            .help("Keep Awake is active")
                    }

                    if let activeTimer = state.timerService.displayedNotchTimer {
                        HStack(spacing: 3.5) {
                            Circle()
                                .fill(activeTimer.color.color)
                                .frame(width: 4.5, height: 4.5)
                            Text(activeTimer.formattedRemaining)
                                .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                                .foregroundColor(.white.opacity(0.92))
                        }
                        .padding(.horizontal, 6.5)
                        .padding(.vertical, 2)
                        .background(activeTimer.color.color.opacity(0.18))
                        .overlay(
                            Capsule()
                                .strokeBorder(activeTimer.color.color.opacity(0.45), lineWidth: 0.65)
                        )
                        .clipShape(Capsule())
                    } else {
                        Text(state.activeTab.rawValue.uppercased())
                            .font(.system(size: 8.5, weight: .semibold, design: .monospaced))
                            .tracking(0.8)
                            .foregroundColor(Color(red: 0.66, green: 0.88, blue: 1.0).opacity(0.68))
                            .padding(.horizontal, 6)
                            .padding(.vertical, 1.5)
                            .background(Color.white.opacity(0.055))
                            .overlay(
                                Capsule()
                                    .strokeBorder(Color(red: 0.60, green: 0.88, blue: 1.0).opacity(0.20), lineWidth: 0.6)
                            )
                            .clipShape(Capsule())
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.leading, 18)

                // Clear physical camera notch area
                Color.clear
                    .frame(width: max(state.notchWidth, 160), height: state.notchHeight)

                // Right of notch: Unified titanium-glass control capsule
                HStack {
                    Spacer(minLength: 0)
                    HStack(spacing: 2) {
                        Button(action: { state.cycleLiveLyricsStyle() }) {
                            HStack(spacing: 2.5) {
                                Image(systemName: state.liveLyricsStyle == .off ? "quote.bubble" : "quote.bubble.fill")
                                    .font(.system(size: 10.5, weight: .semibold))
                                if state.liveLyricsStyle == .twoLineKaraoke {
                                    Text("2L")
                                        .font(.system(size: 8, weight: .bold, design: .monospaced))
                                }
                            }
                            .padding(.horizontal, 6)
                            .frame(minWidth: 24, minHeight: 22)
                            .foregroundColor(state.liveLyricsStyle == .off ? .white.opacity(0.50) : Color(red: 1.0, green: 0.48, blue: 0.72))
                            .contentShape(Capsule())
                        }
                        .buttonStyle(TactileSpringButtonStyle(scale: 0.92))
                        .help("Always-on Live Lyrics: \(state.liveLyricsStyle.rawValue)")

                        Button(action: { state.ledService.isEnabled.toggle() }) {
                            Image(systemName: "sparkles.rectangle.stack.fill")
                                .font(.system(size: 10.5, weight: .semibold))
                                .frame(width: 24, height: 22)
                                .foregroundColor(state.ledService.isEnabled ? state.ledService.theme.color : .white.opacity(0.50))
                                .contentShape(Circle())
                        }
                        .buttonStyle(TactileSpringButtonStyle(scale: 0.92))
                        .help(state.ledService.isEnabled ? "Turn off LED Banner" : "Show Scrolling LED Banner")

                        Button(action: { state.isPinnedOpen.toggle() }) {
                            Image(systemName: state.isPinnedOpen ? "pin.fill" : "pin")
                                .font(.system(size: 10.5, weight: .semibold))
                                .frame(width: 24, height: 22)
                                .foregroundColor(state.isPinnedOpen ? Color(red: 0.62, green: 0.90, blue: 1.0) : .white.opacity(0.50))
                                .contentShape(Circle())
                        }
                        .buttonStyle(TactileSpringButtonStyle(scale: 0.92))
                        .help(state.isPinnedOpen ? "Unpin Dynamic Island" : "Pin Dynamic Island open")

                        Button(action: { state.collapse(force: true) }) {
                            Image(systemName: "chevron.up")
                                .font(.system(size: 10.5, weight: .bold))
                                .frame(width: 24, height: 22)
                                .foregroundColor(.white.opacity(0.60))
                                .contentShape(Circle())
                        }
                        .buttonStyle(TactileSpringButtonStyle(scale: 0.92))
                        .help("Collapse Dynamic Island")
                    }
                    .padding(.horizontal, 4)
                    .padding(.vertical, 2)
                    .background(Color.white.opacity(0.055))
                    .overlay(
                        Capsule()
                            .strokeBorder(
                                LinearGradient(
                                    colors: [
                                        Color(red: 0.72, green: 0.92, blue: 1.0).opacity(0.24),
                                        Color.white.opacity(0.06)
                                    ],
                                    startPoint: .top,
                                    endPoint: .bottom
                                ),
                                lineWidth: 0.7
                            )
                    )
                    .clipShape(Capsule())
                }
                .frame(maxWidth: .infinity, alignment: .trailing)
                .padding(.trailing, 16)
            }
            .frame(height: max(state.notchHeight, 30))

            // Futuristic Spatial Prismatic Tab Bar with luminous filament active lens + magnetic hover capsule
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
                                        ? Color(red: 0.78, green: 0.95, blue: 1.0)
                                        : (isHovered ? .white.opacity(0.88) : .white.opacity(0.56))
                                )
                            Text(tab.rawValue)
                                .font(.system(size: 10.5, weight: isSelected ? .semibold : .medium, design: .rounded))
                                .tracking(isSelected ? 0.25 : 0.0)

                            if tab == .shelf && !state.fileShelfService.items.isEmpty {
                                Text("\(state.fileShelfService.items.count)")
                                    .font(.system(size: 8.5, weight: .bold, design: .monospaced))
                                    .padding(.horizontal, 4.5)
                                    .padding(.vertical, 0.5)
                                    .background(Color(red: 0.56, green: 0.88, blue: 1.0).opacity(0.24))
                                    .foregroundColor(.white)
                                    .clipShape(Capsule())
                            } else if tab == .focus && !state.timerService.runningTimers.isEmpty {
                                Circle()
                                    .fill(Color(red: 1.0, green: 0.44, blue: 0.52))
                                    .frame(width: 5, height: 5)
                                    .shadow(color: Color(red: 1.0, green: 0.44, blue: 0.52).opacity(0.8), radius: 3)
                            }
                        }
                        .padding(.horizontal, 11)
                        .padding(.vertical, 6.5)
                        .foregroundColor(
                            isSelected
                                ? .white
                                : (isHovered ? .white.opacity(0.92) : .white.opacity(0.64))
                        )
                        .background {
                            if isSelected {
                                // Sculpted Prismatic Spatial Lens Capsule + Luminous Bottom Filament
                                ZStack(alignment: .bottom) {
                                    ZStack {
                                        Capsule()
                                            .fill(.ultraThinMaterial)
                                        Capsule()
                                            .fill(
                                                LinearGradient(
                                                    stops: [
                                                        .init(color: Color(red: 0.72, green: 0.92, blue: 1.0).opacity(0.24), location: 0.0),
                                                        .init(color: Color.white.opacity(0.12), location: 0.46),
                                                        .init(color: Color(red: 0.62, green: 0.52, blue: 1.0).opacity(0.14), location: 1.0)
                                                    ],
                                                    startPoint: .topLeading,
                                                    endPoint: .bottomTrailing
                                                )
                                            )
                                        Capsule()
                                            .strokeBorder(
                                                LinearGradient(
                                                    stops: [
                                                        .init(color: Color(red: 0.76, green: 0.95, blue: 1.0).opacity(0.68), location: 0.0),
                                                        .init(color: Color.white.opacity(0.18), location: 0.48),
                                                        .init(color: Color(red: 0.68, green: 0.56, blue: 1.0).opacity(0.36), location: 1.0)
                                                    ],
                                                    startPoint: .topLeading,
                                                    endPoint: .bottomTrailing
                                                ),
                                                lineWidth: 0.95
                                            )
                                    }

                                    // Razor-thin glowing spatial filament beam anchored on the active tab lens
                                    Capsule()
                                        .fill(
                                            LinearGradient(
                                                colors: [
                                                    Color(red: 0.56, green: 0.88, blue: 1.0).opacity(0.2),
                                                    Color.white.opacity(0.95),
                                                    Color(red: 0.56, green: 0.88, blue: 1.0).opacity(0.2)
                                                ],
                                                startPoint: .leading,
                                                endPoint: .trailing
                                            )
                                        )
                                        .frame(width: 24, height: 1.8)
                                        .shadow(color: Color(red: 0.56, green: 0.88, blue: 1.0).opacity(0.85), radius: 3)
                                        .padding(.bottom, 0.8)
                                }
                                .shadow(color: Color.black.opacity(0.32), radius: 7, x: 0, y: 2.5)
                                .matchedGeometryEffect(id: "activeTabPill", in: tabNS)
                            } else if isHovered {
                                // Sliding spring holographic hover pill
                                Capsule()
                                    .fill(Color(red: 0.62, green: 0.88, blue: 1.0).opacity(0.08))
                                    .overlay(
                                        Capsule()
                                            .strokeBorder(Color(red: 0.70, green: 0.92, blue: 1.0).opacity(0.22), lineWidth: 0.65)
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
                    Capsule().fill(Color(red: 0.02, green: 0.03, blue: 0.06).opacity(0.54))
                    Capsule().fill(.ultraThinMaterial)
                    Capsule().fill(
                        LinearGradient(
                            colors: [
                                Color(red: 0.62, green: 0.88, blue: 1.0).opacity(0.07),
                                Color.white.opacity(0.015),
                                Color(red: 0.56, green: 0.44, blue: 1.0).opacity(0.05)
                            ],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                }
            )
            .overlay(
                Capsule()
                    .strokeBorder(
                        LinearGradient(
                            stops: [
                                .init(color: Color(red: 0.72, green: 0.92, blue: 1.0).opacity(0.32), location: 0.0),
                                .init(color: Color.white.opacity(0.08), location: 0.5),
                                .init(color: Color(red: 0.66, green: 0.54, blue: 1.0).opacity(0.20), location: 1.0)
                            ],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        lineWidth: 0.9
                    )
            )
            .shadow(color: Color.black.opacity(0.36), radius: 12, x: 0, y: 4)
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
