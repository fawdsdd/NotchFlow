import AppKit
import SwiftUI

struct ExpandedNotchView: View {
    @ObservedObject var state: NotchState
    @Namespace private var tabNS
    @Namespace private var hoverNS
    @State private var hoveredTab: NotchTab? = nil
    @State private var tabSlideForward: Bool = true
    @State private var previousTabIndex: Int = 0
    @State private var confirmingQuit: Bool = false
    @State private var quitResetWorkItem: DispatchWorkItem? = nil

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

                    MetalText(
                        text: "NOTCHFLOW",
                        preset: .chromatic,
                        size: 10.5,
                        weight: .bold,
                        tracking: 1.4
                    )

                    if state.utilitiesService.isKeepAwakeEnabled {
                        Image(systemName: "cup.and.saucer.fill")
                            .font(.system(size: 9.5))
                            .foregroundColor(.orange)
                            .help("Keep Awake is active")
                    }

                    if let activeTimer = state.timerService.displayedNotchTimer {
                        MetalBadge(
                            text: activeTimer.formattedRemaining,
                            preset: .gold,
                            dotColor: activeTimer.color.color
                        )
                    } else {
                        MetalBadge(
                            text: state.activeTab.rawValue.uppercased(),
                            preset: .silver
                        )
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.leading, 18)

                // Clear physical camera notch area
                Color.clear
                    .frame(width: max(state.notchWidth, 160), height: state.notchHeight)

                // Right of notch: Unified titanium-glass control capsule + Power / Quit button
                HStack(spacing: 6) {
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
                        .magneticHover(strength: 1.8)
                        .help("Always-on Live Lyrics: \(state.liveLyricsStyle.rawValue)")

                        Button(action: { state.isPinnedOpen.toggle() }) {
                            Image(systemName: state.isPinnedOpen ? "pin.fill" : "pin")
                                .font(.system(size: 10.5, weight: .semibold))
                                .frame(width: 24, height: 22)
                                .foregroundColor(state.isPinnedOpen ? Color(red: 0.62, green: 0.90, blue: 1.0) : .white.opacity(0.50))
                                .contentShape(Circle())
                        }
                        .buttonStyle(TactileSpringButtonStyle(scale: 0.92))
                        .magneticHover(strength: 1.8)
                        .help(state.isPinnedOpen ? "Unpin Dynamic Island" : "Pin Dynamic Island open")

                        Button(action: { state.collapse(force: true) }) {
                            Image(systemName: "chevron.up")
                                .font(.system(size: 10.5, weight: .bold))
                                .frame(width: 24, height: 22)
                                .foregroundColor(.white.opacity(0.60))
                                .contentShape(Circle())
                        }
                        .buttonStyle(TactileSpringButtonStyle(scale: 0.92))
                        .magneticHover(strength: 1.8)
                        .help("Collapse Dynamic Island")

                        Rectangle()
                            .fill(Color.white.opacity(0.14))
                            .frame(width: 0.75, height: 12)
                            .padding(.horizontal, 2)

                        // Turn Off / Quit App button (1st click arms "Quit?", 2nd click quits cleanly)
                        Button(action: handleQuitTap) {
                            HStack(spacing: 3.5) {
                                Image(systemName: "power")
                                    .font(.system(size: 10, weight: .bold))
                                if confirmingQuit {
                                    Text("Quit?")
                                        .font(.system(size: 9.5, weight: .bold, design: .rounded))
                                        .transition(.opacity.combined(with: .scale(scale: 0.85)))
                                }
                            }
                            .padding(.horizontal, confirmingQuit ? 7 : 0)
                            .frame(minWidth: 24, minHeight: 22)
                            .background(
                                Capsule()
                                    .fill(confirmingQuit ? Color(red: 1.0, green: 0.34, blue: 0.38).opacity(0.28) : Color.clear)
                            )
                            .overlay(
                                Capsule()
                                    .strokeBorder(
                                        confirmingQuit ? Color(red: 1.0, green: 0.48, blue: 0.50).opacity(0.65) : Color.clear,
                                        lineWidth: 0.75
                                    )
                            )
                            .foregroundColor(
                                confirmingQuit
                                    ? Color(red: 1.0, green: 0.72, blue: 0.74)
                                    : Color(red: 1.0, green: 0.46, blue: 0.50).opacity(0.82)
                            )
                            .contentShape(Capsule())
                        }
                        .buttonStyle(TactileSpringButtonStyle(scale: 0.92))
                        .help(confirmingQuit ? "Click again to quit NotchFlow" : "Turn off / Quit NotchFlow")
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
                    .animation(NotchSpring.snappy, value: confirmingQuit)
                }
                .frame(maxWidth: .infinity, alignment: .trailing)
                .padding(.trailing, 16)
            }
            .frame(height: max(state.notchHeight, 30))

            // Futuristic Spatial Prismatic Tab Bar with luminous filament active lens + magnetic hover capsule
            HStack(spacing: 2) {
                ForEach(NotchTab.allCases) { tab in
                    let isSelected = (state.activeTab == tab)
                    let isHovered = (hoveredTab == tab && !isSelected)
                    Button(action: {
                        let targetIdx = NotchTab.allCases.firstIndex(of: tab) ?? 0
                        let currentIdx = NotchTab.allCases.firstIndex(of: state.activeTab) ?? 0
                        tabSlideForward = targetIdx >= currentIdx
                        previousTabIndex = targetIdx
                        withAnimation(NotchSpring.fluid) {
                            state.activeTab = tab
                        }
                        if tab == .system {
                            state.monitorService.refreshDisplays()
                            state.monitorService.refreshSystemAudio()
                            state.utilitiesService.refreshDarkModeState()
                            state.utilitiesService.refreshNightShiftState()
                            state.statsService.sampleAll(forceDeviceScan: true)
                        } else if tab == .currency {
                            state.marketService.refreshIfStale()
                            state.currencyService.refreshRatesIfStale()
                        }
                    }) {
                        HStack(spacing: 4.5) {
                            Image(systemName: tab.icon)
                                .font(.system(size: 10, weight: .semibold))
                                .foregroundColor(
                                    isSelected
                                        ? Color(red: 0.78, green: 0.95, blue: 1.0)
                                        : (isHovered ? .white.opacity(0.88) : .white.opacity(0.56))
                                )
                            Text(tab.rawValue)
                                .font(.system(size: 10, weight: isSelected ? .semibold : .medium, design: .rounded))
                                .tracking(isSelected ? 0.2 : 0.0)
                                .lineLimit(1)

                            if tab == .shelf && !state.fileShelfService.items.isEmpty {
                                Text("\(state.fileShelfService.items.count)")
                                    .font(.system(size: 8.5, weight: .bold, design: .monospaced))
                                    .padding(.horizontal, 4.5)
                                    .padding(.vertical, 0.5)
                                    .background(Color(red: 0.56, green: 0.88, blue: 1.0).opacity(0.24))
                                    .foregroundColor(.white)
                                    .clipShape(Capsule())
                            } else if tab == .focus {
                                if !state.timerService.runningTimers.isEmpty {
                                    Circle()
                                        .fill(Color(red: 1.0, green: 0.44, blue: 0.52))
                                        .frame(width: 5, height: 5)
                                        .shadow(color: Color(red: 1.0, green: 0.44, blue: 0.52).opacity(0.8), radius: 3)
                                }
                                if state.todoService.pendingCount > 0 {
                                    Text("\(state.todoService.pendingCount)")
                                        .font(.system(size: 8.5, weight: .bold, design: .monospaced))
                                        .padding(.horizontal, 4.5)
                                        .padding(.vertical, 0.5)
                                        .background(Color(red: 0.46, green: 0.88, blue: 1.0).opacity(0.24))
                                        .foregroundColor(.white)
                                        .clipShape(Capsule())
                                        .contentTransition(.numericText())
                                }
                            } else if tab == .daysLeft && !state.timerService.events.isEmpty {
                                Text("\(state.timerService.events.count)")
                                    .font(.system(size: 8.5, weight: .bold, design: .monospaced))
                                    .padding(.horizontal, 4.5)
                                    .padding(.vertical, 0.5)
                                    .background(Color(red: 0.46, green: 0.88, blue: 1.0).opacity(0.20))
                                    .foregroundColor(.white)
                                    .clipShape(Capsule())
                            }
                        }
                        .padding(.horizontal, 8)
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
            .borderBeam(
                size: .line,
                colorVariant: .ocean,
                strength: 0.45,
                active: state.isExpanded,
                isCapsule: true,
                duration: 7.5
            )
            .shadow(color: Color.black.opacity(0.36), radius: 12, x: 0, y: 4)
            .padding(.top, 4)
            .padding(.bottom, 8)

            // Active Tab Content with Motion-style directional shared-axis slide transition
            ZStack {
                let tabTransition = AnyTransition.directionalSlide(forward: tabSlideForward)
                switch state.activeTab {
                case .music:
                    MusicLyricsView(
                        music: state.musicService,
                        universalMedia: state.universalMediaService,
                        lyrics: state.lyricsService
                    )
                    .transition(tabTransition)
                case .focus:
                    FocusHubView(
                        timerService: state.timerService,
                        todoService: state.todoService
                    )
                    .transition(tabTransition)
                case .daysLeft:
                    DaysLeftHubView(timerService: state.timerService)
                        .transition(tabTransition)
                case .shelf:
                    FileShelfView(
                        shelf: state.fileShelfService,
                        converter: state.fileConverterService,
                        subMode: $state.filesSubMode
                    )
                    .transition(tabTransition)
                case .system:
                    SystemHubView(
                        monitor: state.monitorService,
                        utilities: state.utilitiesService,
                        stats: state.statsService,
                        hud: state.hudService,
                        subMode: $state.systemSubMode
                    )
                    .transition(tabTransition)
                case .clipboard:
                    ClipboardHistoryView(clipboard: state.clipboardService)
                        .transition(tabTransition)
                case .screenTime:
                    ScreenTimeView(screenTime: state.screenTimeService)
                        .transition(tabTransition)
                case .currency:
                    MarketsHubView(
                        marketService: state.marketService,
                        currencyService: state.currencyService,
                        subMode: $state.marketsSubMode
                    )
                    .transition(tabTransition)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .clipped()
            .animation(.spring(response: 0.34, dampingFraction: 0.82), value: state.activeTab)
            .onChange(of: state.activeTab) { _, newTab in
                let newIndex = NotchTab.allCases.firstIndex(of: newTab) ?? 0
                tabSlideForward = newIndex >= previousTabIndex
                previousTabIndex = newIndex
            }
            .onAppear {
                previousTabIndex = NotchTab.allCases.firstIndex(of: state.activeTab) ?? 0
            }
            .onDisappear {
                quitResetWorkItem?.cancel()
                confirmingQuit = false
            }
        }
    }

    private func handleQuitTap() {
        if confirmingQuit {
            quitResetWorkItem?.cancel()
            NSHapticFeedbackManager.defaultPerformer.perform(.alignment, performanceTime: .default)
            NSApp.terminate(nil)
        } else {
            NSHapticFeedbackManager.defaultPerformer.perform(.generic, performanceTime: .default)
            withAnimation(NotchSpring.snappy) {
                confirmingQuit = true
            }
            quitResetWorkItem?.cancel()
            let work = DispatchWorkItem {
                withAnimation(NotchSpring.snappy) {
                    confirmingQuit = false
                }
            }
            quitResetWorkItem = work
            DispatchQueue.main.asyncAfter(deadline: .now() + 3.0, execute: work)
        }
    }
}
