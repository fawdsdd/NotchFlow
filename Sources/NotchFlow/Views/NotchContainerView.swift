import SwiftUI
import UniformTypeIdentifiers

struct NotchContainerView: View {
    @ObservedObject var state: NotchState
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var stopShakeCount: CGFloat = 0
    @State private var startBloomScale: CGFloat = 1.0
    @State private var startRippleOpacity: Double = 0.0
    @State private var startRippleColor: Color = .pink

    private var dynamicAccent: Color {
        if state.isDragTargeted {
            return .cyan
        }
        if let hud = state.hudService.activeHUD {
            switch hud {
            case .volume(_, let muted): return muted ? .red : .green
            case .brightness: return .yellow
            case .batteryPluggedIn: return .green
            case .batteryUnplugged: return .white
            case .batteryLow: return .red
            case .timerCompleted(_, _, let color): return color
            }
        }
        if !state.isExpanded && state.ledService.isEnabled {
            return state.ledService.theme.color
        }
        if state.shouldShowExternalAudioBar && (state.activeTab == .music || !state.isExpanded) {
            return state.universalMediaService.externalMedia.source.accentColor
        }
        if state.activeTab == .music || (!state.isExpanded && state.musicService.track.hasTrack) {
            return state.musicService.artworkAccentColor
        }
        return state.activeTab.accentColor
    }

    private var secondaryAmbientAccent: Color {
        switch state.activeTab {
        case .music: return state.shouldShowExternalAudioBar ? .cyan : .purple
        case .focus: return .pink
        case .shelf: return .indigo
        case .system: return .cyan
        case .clipboard: return .blue
        case .screenTime: return .cyan
        case .currency: return .teal
        }
    }

    private var shouldAnimateRim: Bool {
        state.isDragTargeted ||
        state.hasActiveHUD ||
        state.ledService.isEnabled ||
        (state.isExpanded && state.musicService.track.isPlaying) ||
        state.shouldShowExternalAudioBar
    }

    var body: some View {
        let size = state.isExpanded ? state.expandedSize : state.compactSize
        let topCorner: CGFloat = state.isExpanded ? 18 : 10
        let bottomCorner: CGFloat = state.isExpanded ? 26 : 16
        let shape = NotchShape(topCornerRadius: topCorner, bottomCornerRadius: bottomCorner)

        VStack(spacing: 0) {
            ZStack(alignment: .top) {
                // Layered Liquid Glass shell
                ZStack {
                    if state.isExpanded {
                        VibrantGlassBackdrop(material: .hudWindow, blendingMode: .behindWindow)
                    }

                    // Pure pitch-black physical camera notch fusion -> smoked Liquid Glass below
                    LinearGradient(
                        stops: state.isExpanded
                            ? [
                                .init(color: Color.black, location: 0.0),
                                .init(color: Color.black.opacity(0.95), location: 0.11),
                                .init(color: Color.black.opacity(0.76), location: 0.40),
                                .init(color: Color.black.opacity(0.70), location: 1.0)
                            ]
                            : [
                                .init(color: Color.black, location: 0.0),
                                .init(color: Color.black.opacity(0.96), location: 1.0)
                            ],
                        startPoint: .top,
                        endPoint: .bottom
                    )

                    if state.isExpanded {
                        LivingAmbientBackdrop(
                            primaryColor: dynamicAccent,
                            secondaryColor: secondaryAmbientAccent,
                            isActive: state.isExpanded
                        )
                        .opacity(0.85)
                    } else if state.hasActiveHUD || state.isDragTargeted || state.shouldShowExternalAudioBar {
                        RadialGradient(
                            colors: [dynamicAccent.opacity(0.18), .clear],
                            center: .bottom,
                            startRadius: 4,
                            endRadius: 150
                        )
                    }

                    // Brief elastic bloom aura when audio starts playing
                    if startRippleOpacity > 0.01 {
                        RadialGradient(
                            colors: [startRippleColor.opacity(0.36 * startRippleOpacity), .clear],
                            center: .center,
                            startRadius: 4,
                            endRadius: 210
                        )
                        .allowsHitTesting(false)
                    }
                }
                .clipShape(shape)
                .overlay(
                    NotchRimShimmer(
                        shape: shape,
                        accentColor: dynamicAccent,
                        isActive: shouldAnimateRim,
                        isExpanded: state.isExpanded
                    )
                )
                .shadow(
                    color: Color.black.opacity(state.isExpanded ? 0.62 : 0.30),
                    radius: state.isExpanded ? 26 : 7,
                    x: 0,
                    y: state.isExpanded ? 12 : 2
                )
                .shadow(
                    color: dynamicAccent.opacity(
                        startRippleOpacity > 0.05
                            ? 0.38
                            : (state.hasActiveHUD || state.isDragTargeted ? 0.24 : (state.isExpanded ? 0.10 : 0.0))
                    ),
                    radius: 16,
                    x: 0,
                    y: 4
                )

                if state.isExpanded {
                    ExpandedNotchView(state: state)
                        .padding(.horizontal, topCorner)
                        .transition(reduceMotion ? .opacity : .liquidMorph)
                } else {
                    CompactNotchView(
                        state: state,
                        music: state.musicService,
                        universalMedia: state.universalMediaService,
                        lyrics: state.lyricsService,
                        shelf: state.fileShelfService,
                        utilities: state.utilitiesService,
                        timerService: state.timerService,
                        ledService: state.ledService,
                        hudService: state.hudService
                    )
                    .padding(.horizontal, topCorner)
                    .transition(.opacity)
                }
            }
            .frame(width: size.width, height: size.height)
            // Elastic start bloom + damped stop micro-vibration right on the Dynamic Island
            .scaleEffect(startBloomScale, anchor: .top)
            .modifier(VibrationShakeEffect(shakes: stopShakeCount, amplitude: reduceMotion ? 0 : 5.5))
            .animation(reduceMotion ? .easeOut(duration: 0.15) : NotchSpring.fluid, value: state.isExpanded)
            .animation(reduceMotion ? .easeOut(duration: 0.15) : NotchSpring.snappy, value: state.shouldShowCompactLyricBar)
            .animation(reduceMotion ? .easeOut(duration: 0.15) : NotchSpring.snappy, value: state.shouldShowExternalAudioBar)
            .animation(reduceMotion ? .easeOut(duration: 0.15) : NotchSpring.snappy, value: state.liveLyricsStyle)
            .animation(reduceMotion ? .easeOut(duration: 0.15) : NotchSpring.snappy, value: state.hasActiveHUD)
            .animation(reduceMotion ? .easeOut(duration: 0.15) : NotchSpring.snappy, value: state.ledService.isEnabled)
            .animation(reduceMotion ? .easeOut(duration: 0.15) : NotchSpring.snappy, value: state.hasBelowNotchStrip)
            .onReceive(state.universalMediaService.transitionPublisher) { transition in
                handleAudioTransition(transition)
            }
            .onDrop(of: [.fileURL, .image, .text], isTargeted: $state.isDragTargeted) { providers in
                handleCompactDrop(providers: providers)
            }

            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .preferredColorScheme(.dark)
    }

    private func handleAudioTransition(_ transition: AudioPlaybackTransition) {
        switch transition {
        case .started(let color):
            startRippleColor = color
            withAnimation(.spring(response: 0.24, dampingFraction: 0.58)) {
                startBloomScale = reduceMotion ? 1.0 : 1.042
                startRippleOpacity = 1.0
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.24) {
                withAnimation(.spring(response: 0.36, dampingFraction: 0.78)) {
                    startBloomScale = 1.0
                }
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.48) {
                withAnimation(.easeOut(duration: 0.35)) {
                    startRippleOpacity = 0.0
                }
            }

        case .stopped:
            if reduceMotion {
                withAnimation(.easeOut(duration: 0.18)) {
                    startRippleOpacity = 0.0
                }
            } else {
                // Crisp tactile damped micro-vibration when audio stops/pauses
                withAnimation(.easeOut(duration: 0.38)) {
                    stopShakeCount += 1.0
                }
            }
        }
    }

    private func handleCompactDrop(providers: [NSItemProvider]) -> Bool {
        state.expand(tab: .shelf)
        var handled = false
        for provider in providers {
            if provider.hasItemConformingToTypeIdentifier(UTType.fileURL.identifier) {
                handled = true
                provider.loadItem(forTypeIdentifier: UTType.fileURL.identifier, options: nil) { item, _ in
                    var resolvedURL: URL?
                    if let data = item as? Data {
                        resolvedURL = URL(dataRepresentation: data, relativeTo: nil)
                    } else if let url = item as? URL {
                        resolvedURL = url
                    }
                    if let url = resolvedURL {
                        DispatchQueue.main.async {
                            if state.filesSubMode == .convert && FileConverterService.isConvertibleURL(url) {
                                state.fileConverterService.enqueue([url])
                            } else {
                                state.fileShelfService.addFileURLs([url])
                                if FileConverterService.isConvertibleURL(url) {
                                    state.fileConverterService.enqueue([url])
                                }
                            }
                        }
                    }
                }
            } else if provider.canLoadObject(ofClass: NSImage.self) {
                handled = true
                _ = provider.loadObject(ofClass: NSImage.self) { object, _ in
                    if let image = object as? NSImage {
                        DispatchQueue.main.async {
                            state.fileShelfService.addImage(image)
                        }
                    }
                }
            } else if provider.hasItemConformingToTypeIdentifier(UTType.plainText.identifier) {
                handled = true
                provider.loadItem(forTypeIdentifier: UTType.plainText.identifier, options: nil) { item, _ in
                    if let text = item as? String {
                        DispatchQueue.main.async {
                            state.fileShelfService.addTextSnippet(text)
                        }
                    }
                }
            }
        }
        return handled
    }
}
