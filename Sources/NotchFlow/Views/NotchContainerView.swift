import SwiftUI
import UniformTypeIdentifiers

struct NotchContainerView: View {
    @ObservedObject var state: NotchState

    var body: some View {
        let size = state.isExpanded ? state.expandedSize : state.compactSize
        let topCorner: CGFloat = state.isExpanded ? 18 : 10
        let bottomCorner: CGFloat = state.isExpanded ? 26 : 16
        let shape = NotchShape(topCornerRadius: topCorner, bottomCornerRadius: bottomCorner)

        VStack(spacing: 0) {
            ZStack(alignment: .top) {
                // Deep obsidian base + dynamic ambient spotlight glow tied to active tab
                shape
                    .fill(Color.black)
                    .overlay(
                        RadialGradient(
                            colors: [
                                state.activeTab.accentColor.opacity(state.isExpanded ? 0.16 : 0.0),
                                Color.clear
                            ],
                            center: .top,
                            startRadius: 10,
                            endRadius: 280
                        )
                        .clipShape(shape)
                        .animation(.easeInOut(duration: 0.45), value: state.activeTab)
                        .animation(.easeInOut(duration: 0.35), value: state.isExpanded)
                    )
                    .overlay(
                        shape
                            .strokeBorder(
                                state.isDragTargeted
                                    ? LinearGradient(colors: [.cyan, .pink], startPoint: .leading, endPoint: .trailing)
                                    : LinearGradient(
                                        colors: [
                                            Color.white.opacity(state.isExpanded ? 0.16 : 0.05),
                                            state.activeTab.accentColor.opacity(state.isExpanded ? 0.22 : 0.02),
                                            Color.white.opacity(state.isExpanded ? 0.08 : 0.03)
                                        ],
                                        startPoint: .topLeading,
                                        endPoint: .bottomTrailing
                                    ),
                                lineWidth: state.isDragTargeted ? 2.0 : 1.0
                            )
                    )
                    .shadow(
                        color: Color.black.opacity(state.isExpanded ? 0.62 : 0.28),
                        radius: state.isExpanded ? 22 : 6,
                        x: 0,
                        y: state.isExpanded ? 10 : 2
                    )

                if state.isExpanded {
                    ExpandedNotchView(state: state)
                        .padding(.horizontal, topCorner)
                        .transition(.opacity.combined(with: .scale(scale: 0.96, anchor: .top)))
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
            .animation(.spring(response: 0.36, dampingFraction: 0.82), value: state.isExpanded)
            .animation(.spring(response: 0.30, dampingFraction: 0.86), value: state.shouldShowCompactLyricBar)
            .animation(.spring(response: 0.30, dampingFraction: 0.86), value: state.liveLyricsStyle)
            .animation(.spring(response: 0.28, dampingFraction: 0.80), value: state.hasActiveHUD)
            .animation(.spring(response: 0.30, dampingFraction: 0.84), value: state.ledService.isEnabled)
            .animation(.spring(response: 0.30, dampingFraction: 0.84), value: state.hasBelowNotchStrip)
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
