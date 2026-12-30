import SwiftUI
import UniformTypeIdentifiers

struct NotchContainerView: View {
    @ObservedObject var state: NotchState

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
        if state.activeTab == .music || (!state.isExpanded && state.musicService.track.hasTrack) {
            return state.musicService.artworkAccentColor
        }
        return state.activeTab.accentColor
    }

    private var shouldAnimateRim: Bool {
        state.isDragTargeted ||
        state.hasActiveHUD ||
        state.ledService.isEnabled ||
        (state.isExpanded && state.musicService.track.isPlaying)
    }

    var body: some View {
        let size = state.isExpanded ? state.expandedSize : state.compactSize
        let topCorner: CGFloat = state.isExpanded ? 18 : 10
        let bottomCorner: CGFloat = state.isExpanded ? 26 : 16
        let shape = NotchShape(topCornerRadius: topCorner, bottomCornerRadius: bottomCorner)

        VStack(spacing: 0) {
            ZStack(alignment: .top) {
                // Deep obsidian base + dynamic ambient spotlight glow tied to active tab or album cover
                shape
                    .fill(Color.black)
                    .overlay(
                        RadialGradient(
                            colors: [
                                dynamicAccent.opacity(state.isExpanded ? 0.20 : (state.hasActiveHUD ? 0.16 : 0.0)),
                                Color.clear
                            ],
                            center: .top,
                            startRadius: 10,
                            endRadius: state.isExpanded ? 300 : 180
                        )
                        .clipShape(shape)
                        .animation(.easeInOut(duration: 0.55), value: dynamicAccent)
                        .animation(.easeInOut(duration: 0.35), value: state.isExpanded)
                    )
                    .overlay(
                        NotchRimShimmer(
                            shape: shape,
                            accentColor: dynamicAccent,
                            isActive: shouldAnimateRim
                        )
                    )
                    .shadow(
                        color: Color.black.opacity(state.isExpanded ? 0.65 : 0.30),
                        radius: state.isExpanded ? 24 : 7,
                        x: 0,
                        y: state.isExpanded ? 11 : 2
                    )
                    .shadow(
                        color: dynamicAccent.opacity(state.hasActiveHUD || state.isDragTargeted ? 0.24 : 0.0),
                        radius: 14,
                        x: 0,
                        y: 4
                    )

                if state.isExpanded {
                    ExpandedNotchView(state: state)
                        .padding(.horizontal, topCorner)
                        .transition(.liquidMorph)
                } else {
                    CompactNotchView(
                        state: state,
                        music: state.musicService,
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
            .animation(.spring(response: 0.36, dampingFraction: 0.80), value: state.isExpanded)
            .animation(.spring(response: 0.30, dampingFraction: 0.84), value: state.shouldShowCompactLyricBar)
            .animation(.spring(response: 0.30, dampingFraction: 0.84), value: state.liveLyricsStyle)
            .animation(.spring(response: 0.28, dampingFraction: 0.78), value: state.hasActiveHUD)
            .animation(.spring(response: 0.30, dampingFraction: 0.82), value: state.ledService.isEnabled)
            .animation(.spring(response: 0.30, dampingFraction: 0.82), value: state.hasBelowNotchStrip)
            .onDrop(of: [.fileURL, .image, .text], isTargeted: $state.isDragTargeted) { providers in
                handleCompactDrop(providers: providers)
            }

            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .preferredColorScheme(.dark)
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
