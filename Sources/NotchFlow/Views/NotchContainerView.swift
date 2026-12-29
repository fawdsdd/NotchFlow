import SwiftUI
import UniformTypeIdentifiers

struct NotchContainerView: View {
    @ObservedObject var state: NotchState

    var body: some View {
        let size = state.isExpanded ? state.expandedSize : state.compactSize
        let topCorner: CGFloat = state.isExpanded ? 16 : 10
        let bottomCorner: CGFloat = state.isExpanded ? 24 : 15

        VStack(spacing: 0) {
            ZStack(alignment: .top) {
                NotchShape(topCornerRadius: topCorner, bottomCornerRadius: bottomCorner)
                    .fill(Color.black)
                    .overlay(
                        NotchShape(topCornerRadius: topCorner, bottomCornerRadius: bottomCorner)
                            .strokeBorder(
                                state.isDragTargeted
                                    ? Color.cyan.opacity(0.85)
                                    : (state.isExpanded ? Color.white.opacity(0.12) : Color.white.opacity(0.04)),
                                lineWidth: state.isDragTargeted ? 1.8 : 1
                            )
                    )
                    .shadow(
                        color: Color.black.opacity(state.isExpanded ? 0.55 : 0.25),
                        radius: state.isExpanded ? 18 : 6,
                        x: 0,
                        y: state.isExpanded ? 8 : 2
                    )

                if state.isExpanded {
                    ExpandedNotchView(state: state)
                        .padding(.horizontal, topCorner)
                        .transition(.opacity)
                } else {
                    CompactNotchView(
                        state: state,
                        music: state.musicService,
                        lyrics: state.lyricsService,
                        shelf: state.fileShelfService,
                        utilities: state.utilitiesService
                    )
                    .padding(.horizontal, topCorner)
                    .transition(.opacity)
                }
            }
            .frame(width: size.width, height: size.height)
            .animation(.spring(response: 0.34, dampingFraction: 0.84), value: state.isExpanded)
            .animation(.spring(response: 0.30, dampingFraction: 0.86), value: state.shouldShowCompactLyricBar)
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
                            state.fileShelfService.addFileURLs([url])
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
