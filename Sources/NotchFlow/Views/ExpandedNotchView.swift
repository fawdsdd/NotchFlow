import SwiftUI

struct ExpandedNotchView: View {
    @ObservedObject var state: NotchState
    @Namespace private var tabNS

    var body: some View {
        VStack(spacing: 0) {
            // Top wing bar flanking the physical camera notch
            HStack(spacing: 0) {
                // Left of notch: Brand + active status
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
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.leading, 18)

                // Clear physical camera notch area
                Color.clear
                    .frame(width: max(state.notchWidth, 160), height: state.notchHeight)

                // Right of notch: Live Lyrics Pill mode toggle, Pin toggle, Collapse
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
                    .help("Always-on Live Lyrics: \(state.liveLyricsStyle.rawValue) (click to switch 1-Line / 2-Line / Off)")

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

            // Matched-geometry animated sliding tab bar (clear below hardware notch)
            HStack(spacing: 4) {
                ForEach(NotchTab.allCases) { tab in
                    let isSelected = (state.activeTab == tab)
                    Button(action: {
                        withAnimation(.spring(response: 0.32, dampingFraction: 0.78)) {
                            state.activeTab = tab
                        }
                        if tab == .monitor {
                            state.monitorService.refreshDisplays()
                            state.monitorService.refreshSystemAudio()
                            state.utilitiesService.refreshDarkModeState()
                            state.utilitiesService.refreshNightShiftState()
                        } else if tab == .currency {
                            state.currencyService.refreshRatesIfStale()
                        }
                    }) {
                        HStack(spacing: 5) {
                            Image(systemName: tab.icon)
                                .font(.system(size: 10.5, weight: .semibold))
                                .foregroundColor(isSelected ? tab.accentColor : .white.opacity(0.55))
                            Text(tab.rawValue)
                                .font(.system(size: 11, weight: isSelected ? .semibold : .medium, design: .rounded))

                            if tab == .shelf && !state.fileShelfService.items.isEmpty {
                                Text("\(state.fileShelfService.items.count)")
                                    .font(.system(size: 9, weight: .bold, design: .rounded))
                                    .padding(.horizontal, 4.5)
                                    .padding(.vertical, 1)
                                    .background(Color.cyan.opacity(0.28))
                                    .foregroundColor(.cyan)
                                    .clipShape(Capsule())
                            }
                        }
                        .padding(.horizontal, 11)
                        .padding(.vertical, 5.5)
                        .foregroundColor(isSelected ? .white : .white.opacity(0.62))
                        .background {
                            if isSelected {
                                Capsule()
                                    .fill(Color.white.opacity(0.14))
                                    .overlay(
                                        Capsule()
                                            .strokeBorder(tab.accentColor.opacity(0.45), lineWidth: 0.9)
                                    )
                                    .shadow(color: tab.accentColor.opacity(0.25), radius: 6, y: 1)
                                    .matchedGeometryEffect(id: "activeTabPill", in: tabNS)
                            }
                        }
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(3)
            .background(Color.white.opacity(0.05))
            .clipShape(Capsule())
            .padding(.top, 4)
            .padding(.bottom, 8)

            // Active Tab Content with smooth spring transition
            ZStack {
                switch state.activeTab {
                case .music:
                    MusicLyricsView(
                        music: state.musicService,
                        lyrics: state.lyricsService
                    )
                    .transition(.asymmetric(insertion: .opacity.combined(with: .scale(scale: 0.975)), removal: .opacity))
                case .shelf:
                    FileShelfView(
                        shelf: state.fileShelfService,
                        converter: state.fileConverterService,
                        subMode: $state.filesSubMode
                    )
                    .transition(.asymmetric(insertion: .opacity.combined(with: .scale(scale: 0.975)), removal: .opacity))
                case .monitor:
                    MonitorControlView(
                        monitor: state.monitorService,
                        utilities: state.utilitiesService
                    )
                    .transition(.asymmetric(insertion: .opacity.combined(with: .scale(scale: 0.975)), removal: .opacity))
                case .clipboard:
                    ClipboardHistoryView(clipboard: state.clipboardService)
                        .transition(.asymmetric(insertion: .opacity.combined(with: .scale(scale: 0.975)), removal: .opacity))
                case .screenTime:
                    ScreenTimeView(screenTime: state.screenTimeService)
                        .transition(.asymmetric(insertion: .opacity.combined(with: .scale(scale: 0.975)), removal: .opacity))
                case .currency:
                    CurrencyView(currency: state.currencyService)
                        .transition(.asymmetric(insertion: .opacity.combined(with: .scale(scale: 0.975)), removal: .opacity))
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .animation(.spring(response: 0.30, dampingFraction: 0.84), value: state.activeTab)
        }
    }
}
