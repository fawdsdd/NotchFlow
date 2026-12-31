import SwiftUI
import UniformTypeIdentifiers

struct NotchContainerView: View {
    @ObservedObject var state: NotchState
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var stopShakeCount: CGFloat = 0
    @State private var startBloomScale: CGFloat = 1.0
    @State private var startRippleOpacity: Double = 0.0
    @State private var startRippleColor: Color = .pink
    @State private var expandedContentRevealed: Bool = false
    @State private var expansionSweepProgress: CGFloat = -0.35
    @State private var expansionSweepOpacity: Double = 0.0
    @State private var rimBloomPulse: Double = 0.0
    @State private var revealWorkItem: DispatchWorkItem?
    @State private var pulseFadeWorkItem: DispatchWorkItem?

    private var dynamicAccent: Color {
        if state.isDragTargeted {
            return .cyan
        }
        if let hud = state.hudService.activeHUD {
            switch hud {
            case .volume, .brightness: return .white
            case .batteryPluggedIn: return Color(red: 0.25, green: 0.82, blue: 0.48)
            case .batteryUnplugged: return .white
            case .batteryLow: return Color(red: 0.96, green: 0.32, blue: 0.32)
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

    var body: some View {
        // 3-Stage Dynamic Island Morphing:
        // 1. Idle / Collapsed (pure #000000 hardware-notch fusion)
        // 2. Hover / Magnetic Peek (+14pt width, +4pt height tactile stretch)
        // 3. Expanded (zero-lag 120fps interruptible bloom with gentle overshoot)
        let isPeeking = !state.isExpanded && state.isHoverPeeking && !reduceMotion
        let size: CGSize = {
            if state.isExpanded {
                return state.expandedSize
            }
            if isPeeking {
                return CGSize(
                    width: state.compactSize.width + 14,
                    height: state.compactSize.height + 4
                )
            }
            return state.compactSize
        }()

        let topCorner: CGFloat = state.isExpanded ? 24 : (isPeeking ? 14 : 12)
        let bottomCorner: CGFloat = state.isExpanded ? 38 : (isPeeking ? 24 : (state.hasBelowNotchStrip ? 23 : 20))
        let shape = NotchShape(topCornerRadius: topCorner, bottomCornerRadius: bottomCorner)

        VStack(spacing: 0) {
            ZStack(alignment: .top) {
                // Layered Liquid Glass shell (persistent NSVisualEffectView eliminates frame-0 allocation hitch)
                ZStack {
                    VibrantGlassBackdrop(material: .hudWindow, blendingMode: .behindWindow)
                        .opacity(state.isExpanded ? 1.0 : 0.0)

                    // Pure pitch-black physical camera notch fusion -> deep obsidian-sapphire optical chamber
                    LinearGradient(
                        stops: state.isExpanded
                            ? [
                                .init(color: Color.black, location: 0.0),
                                .init(color: Color(red: 0.015, green: 0.022, blue: 0.045).opacity(0.96), location: 0.12),
                                .init(color: Color(red: 0.020, green: 0.032, blue: 0.068).opacity(0.80), location: 0.45),
                                .init(color: Color(red: 0.015, green: 0.024, blue: 0.052).opacity(0.74), location: 1.0)
                            ]
                            : [
                                .init(color: Color.black, location: 0.0),
                                .init(color: Color.black.opacity(0.98), location: 1.0)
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
                        .opacity(expandedContentRevealed ? 0.78 : 0.0)
                        .animation(.easeOut(duration: 0.22), value: expandedContentRevealed)

                        // Futuristic architectural crosshair reticle matrix
                        TechMicroGridOverlay()
                            .opacity(expandedContentRevealed ? 1.0 : 0.0)
                            .animation(.easeOut(duration: 0.24), value: expandedContentRevealed)

                        // Subtle spatial corner telemetry L-brackets
                        SpatialCornerReticles(
                            accentColor: Color(red: 0.60, green: 0.88, blue: 1.0),
                            opacity: 0.24
                        )
                        .opacity(expandedContentRevealed ? 1.0 : 0.0)
                        .animation(.easeOut(duration: 0.26), value: expandedContentRevealed)
                    } else if state.isDragTargeted || state.shouldShowExternalAudioBar {
                        RadialGradient(
                            colors: [dynamicAccent.opacity(0.12), .clear],
                            center: .bottom,
                            startRadius: 4,
                            endRadius: 140
                        )
                    }

                    // Precision single-pass optical horizon scanline + prismatic refraction sweep
                    if expansionSweepOpacity > 0.01 && !reduceMotion {
                        GeometryReader { geo in
                            VStack(spacing: 0) {
                                LinearGradient(
                                    stops: [
                                        .init(color: .clear, location: 0.0),
                                        .init(color: Color(red: 0.48, green: 0.84, blue: 1.0).opacity(0.16 * expansionSweepOpacity), location: 0.42),
                                        .init(color: Color(red: 0.68, green: 0.56, blue: 1.0).opacity(0.12 * expansionSweepOpacity), location: 0.78),
                                        .init(color: Color.white.opacity(0.30 * expansionSweepOpacity), location: 1.0)
                                    ],
                                    startPoint: .top,
                                    endPoint: .bottom
                                )
                                .frame(height: 68)

                                // Crisp 1pt optical laser scanline leading edge
                                Rectangle()
                                    .fill(
                                        LinearGradient(
                                            colors: [
                                                .clear,
                                                Color(red: 0.56, green: 0.88, blue: 1.0).opacity(0.58 * expansionSweepOpacity),
                                                Color.white.opacity(0.82 * expansionSweepOpacity),
                                                Color(red: 0.56, green: 0.88, blue: 1.0).opacity(0.58 * expansionSweepOpacity),
                                                .clear
                                            ],
                                            startPoint: .leading,
                                            endPoint: .trailing
                                        )
                                    )
                                    .frame(height: 1.2)
                            }
                            .offset(y: expansionSweepProgress * geo.size.height)
                        }
                        .allowsHitTesting(false)
                    }

                    // Brief elastic bloom aura when audio starts playing
                    if startRippleOpacity > 0.01 {
                        RadialGradient(
                            colors: [startRippleColor.opacity(0.28 * startRippleOpacity), .clear],
                            center: .center,
                            startRadius: 4,
                            endRadius: 190
                        )
                        .allowsHitTesting(false)
                    }
                }
                .clipShape(shape)
                .overlay(
                    NotchRimShimmer(
                        shape: shape,
                        accentColor: dynamicAccent,
                        isHighlighted: state.isDragTargeted,
                        isExpanded: state.isExpanded,
                        isPeeking: isPeeking,
                        bloomPulse: rimBloomPulse
                    )
                )
                .shadow(
                    color: Color.black.opacity(state.isExpanded ? 0.58 : (isPeeking ? 0.36 : 0.28)),
                    radius: state.isExpanded ? 24 : (isPeeking ? 10 : 6),
                    x: 0,
                    y: state.isExpanded ? 11 : (isPeeking ? 3.5 : 2)
                )

                // Inner content clipped cleanly to the morphing NotchShape (pure GPU transforms, zero blur lag)
                ZStack(alignment: .top) {
                    if state.isExpanded {
                        ExpandedNotchView(state: state)
                            .padding(.horizontal, 24)
                            .padding(.bottom, 6)
                            .frame(width: state.expandedSize.width, height: state.expandedSize.height, alignment: .top)
                            .compositingGroup()
                            .opacity(expandedContentRevealed || reduceMotion ? 1 : 0)
                            .scaleEffect(expandedContentRevealed || reduceMotion ? 1.0 : 0.965, anchor: .top)
                            .offset(y: expandedContentRevealed || reduceMotion ? 0 : -6)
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
                            hudService: state.hudService,
                            marketService: state.marketService
                        )
                        .padding(.horizontal, topCorner)
                        .scaleEffect(isPeeking ? 1.018 : 1.0, anchor: .top)
                        .transition(.opacity)
                    }
                }
                .frame(width: size.width, height: size.height, alignment: .top)
                .clipShape(shape)
            }
            .frame(width: size.width, height: size.height)
            // Elastic start bloom + damped stop micro-vibration right on the Dynamic Island
            .scaleEffect(startBloomScale, anchor: .top)
            .modifier(VibrationShakeEffect(shakes: stopShakeCount, amplitude: reduceMotion ? 0 : 5.5))
            .animation(reduceMotion ? .easeOut(duration: 0.15) : NotchSpring.notchMorph, value: state.isExpanded)
            .animation(reduceMotion ? .easeOut(duration: 0.12) : NotchSpring.magneticPeek, value: state.isHoverPeeking)
            .animation(reduceMotion ? .easeOut(duration: 0.15) : NotchSpring.snappy, value: state.shouldShowCompactLyricBar)
            .animation(reduceMotion ? .easeOut(duration: 0.15) : NotchSpring.snappy, value: state.shouldShowExternalAudioBar)
            .animation(reduceMotion ? .easeOut(duration: 0.15) : NotchSpring.snappy, value: state.liveLyricsStyle)
            .animation(reduceMotion ? .easeOut(duration: 0.15) : NotchSpring.snappy, value: state.hasActiveHUD)
            .animation(reduceMotion ? .easeOut(duration: 0.15) : NotchSpring.snappy, value: state.ledService.isEnabled)
            .animation(reduceMotion ? .easeOut(duration: 0.15) : NotchSpring.snappy, value: state.hasBelowNotchStrip)
            .onChange(of: state.isExpanded) { _, expanded in
                choreographExpandedContent(expanded)
            }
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

    private func choreographExpandedContent(_ expanded: Bool) {
        revealWorkItem?.cancel()
        revealWorkItem = nil
        pulseFadeWorkItem?.cancel()
        pulseFadeWorkItem = nil

        if expanded {
            if reduceMotion {
                expandedContentRevealed = true
                return
            }

            // 1. Trigger single-pass high-tech Liquid Glass horizon light sweep + specular rim pulse
            expansionSweepProgress = -0.25
            expansionSweepOpacity = 1.0
            withAnimation(.easeOut(duration: 0.16)) {
                rimBloomPulse = 1.0
            }
            withAnimation(.timingCurve(0.22, 1.0, 0.36, 1.0, duration: 0.44)) {
                expansionSweepProgress = 1.15
            }

            let pulseFade = DispatchWorkItem {
                withAnimation(.easeOut(duration: 0.28)) {
                    rimBloomPulse = 0.0
                    expansionSweepOpacity = 0.0
                }
            }
            pulseFadeWorkItem = pulseFade
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.22, execute: pulseFade)

            // 2. Choreographed pure-GPU content reveal 45ms after shell starts blooming
            expandedContentRevealed = false
            let item = DispatchWorkItem {
                guard state.isExpanded else { return }
                withAnimation(NotchSpring.fluid) {
                    expandedContentRevealed = true
                }
            }
            revealWorkItem = item
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.045, execute: item)
        } else {
            // Immediate interruptible fade-out so collapse reverses cleanly at 120fps
            withAnimation(.easeOut(duration: 0.09)) {
                expandedContentRevealed = false
                rimBloomPulse = 0.0
                expansionSweepOpacity = 0.0
            }
        }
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
