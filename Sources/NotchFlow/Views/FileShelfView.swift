import AppKit
import SwiftUI
import UniformTypeIdentifiers

struct FileShelfView: View {
    @ObservedObject var shelf: FileShelfService
    @State private var isDropTargeted = false

    private let columns = [
        GridItem(.flexible(), spacing: 10),
        GridItem(.flexible(), spacing: 10),
        GridItem(.flexible(), spacing: 10),
        GridItem(.flexible(), spacing: 10)
    ]

    var body: some View {
        VStack(spacing: 10) {
            // Top bar
            HStack {
                HStack(spacing: 6) {
                    Image(systemName: "tray.and.arrow.down.fill")
                        .font(.system(size: 11))
                        .foregroundColor(.cyan)
                    Text("Temporary File Shelf")
                        .font(.system(size: 11.5, weight: .semibold))
                        .foregroundColor(.white.opacity(0.9))
                    Text("(\(shelf.items.count))")
                        .font(.system(size: 11, weight: .medium, design: .rounded))
                        .foregroundColor(.white.opacity(0.5))
                }

                Spacer()

                Button(action: pickFilesFromFinder) {
                    Label("Add Files", systemImage: "plus")
                        .font(.system(size: 11, weight: .semibold))
                        .padding(.horizontal, 9)
                        .padding(.vertical, 4)
                        .background(Color.white.opacity(0.12))
                        .foregroundColor(.white)
                        .clipShape(Capsule())
                }
                .buttonStyle(.plain)

                if !shelf.items.isEmpty {
                    Button(action: { shelf.clearAll() }) {
                        Text("Clear All")
                            .font(.system(size: 11, weight: .medium))
                            .foregroundColor(.red.opacity(0.85))
                            .padding(.horizontal, 8)
                            .padding(.vertical, 4)
                            .background(Color.red.opacity(0.14))
                            .clipShape(Capsule())
                    }
                    .buttonStyle(.plain)
                }
            }

            // Shelf dropzone / grid
            ZStack {
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(isDropTargeted ? Color.cyan.opacity(0.14) : Color.white.opacity(0.05))
                    .overlay(
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .strokeBorder(
                                isDropTargeted ? Color.cyan : Color.white.opacity(0.12),
                                style: StrokeStyle(lineWidth: isDropTargeted ? 1.8 : 1, dash: shelf.items.isEmpty ? [6, 5] : [])
                            )
                    )

                if shelf.items.isEmpty {
                    VStack(spacing: 8) {
                        Image(systemName: isDropTargeted ? "arrow.down.circle.fill" : "doc.on.doc.fill")
                            .font(.system(size: 28))
                            .foregroundColor(isDropTargeted ? .cyan : .white.opacity(0.35))
                        Text(isDropTargeted ? "Release to stash in NotchFlow" : "Drag & drop files, screenshots, or text onto the notch")
                            .font(.system(size: 12.5, weight: .semibold))
                            .foregroundColor(.white.opacity(0.82))
                        Text("Hold files temporarily while switching apps, then drag them straight back out.")
                            .font(.system(size: 10.5))
                            .foregroundColor(.white.opacity(0.45))
                    }
                    .padding(16)
                } else {
                    ScrollView(.vertical, showsIndicators: false) {
                        LazyVGrid(columns: columns, spacing: 10) {
                            ForEach(shelf.items) { item in
                                ShelfItemCard(item: item, shelf: shelf)
                            }
                        }
                        .padding(10)
                    }
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .onDrop(of: [.fileURL, .image, .text], isTargeted: $isDropTargeted) { providers in
                handleDrop(providers: providers)
            }
        }
        .padding(.horizontal, 16)
        .padding(.bottom, 12)
        .padding(.top, 4)
    }

    private func pickFilesFromFinder() {
        let panel = NSOpenPanel()
        panel.allowsMultipleSelection = true
        panel.canChooseDirectories = true
        panel.canChooseFiles = true
        panel.level = .floating
        if panel.runModal() == .OK {
            shelf.addFileURLs(panel.urls)
        }
    }

    private func handleDrop(providers: [NSItemProvider]) -> Bool {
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
                    } else if let str = item as? String {
                        resolvedURL = URL(string: str)
                    }
                    if let url = resolvedURL {
                        DispatchQueue.main.async {
                            shelf.addFileURLs([url])
                        }
                    }
                }
            } else if provider.canLoadObject(ofClass: NSImage.self) {
                handled = true
                _ = provider.loadObject(ofClass: NSImage.self) { object, _ in
                    if let image = object as? NSImage {
                        DispatchQueue.main.async {
                            shelf.addImage(image)
                        }
                    }
                }
            } else if provider.hasItemConformingToTypeIdentifier(UTType.plainText.identifier) {
                handled = true
                provider.loadItem(forTypeIdentifier: UTType.plainText.identifier, options: nil) { item, _ in
                    if let text = item as? String {
                        DispatchQueue.main.async {
                            shelf.addTextSnippet(text)
                        }
                    } else if let data = item as? Data, let text = String(data: data, encoding: .utf8) {
                        DispatchQueue.main.async {
                            shelf.addTextSnippet(text)
                        }
                    }
                }
            }
        }
        return handled
    }
}

private struct ShelfItemCard: View {
    let item: ShelfItem
    @ObservedObject var shelf: FileShelfService
    @State private var isHovered = false

    var body: some View {
        VStack(spacing: 6) {
            ZStack(alignment: .topTrailing) {
                Group {
                    if let thumb = item.thumbnail {
                        Image(nsImage: thumb)
                            .resizable()
                            .aspectRatio(contentMode: .fit)
                            .frame(width: 48, height: 48)
                            .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                    } else {
                        Image(systemName: "doc.fill")
                            .font(.system(size: 32))
                            .foregroundColor(.cyan.opacity(0.8))
                            .frame(width: 48, height: 48)
                    }
                }
                .frame(maxWidth: .infinity)
                .padding(.top, 4)

                if isHovered {
                    HStack(spacing: 3) {
                        ShareButton(items: [item.url])
                            .frame(width: 18, height: 18)

                        Button(action: { shelf.removeItem(item) }) {
                            Image(systemName: "xmark.circle.fill")
                                .font(.system(size: 13))
                                .foregroundColor(.white.opacity(0.85))
                        }
                        .buttonStyle(.plain)
                    }
                }
            }

            Text(item.displayName)
                .font(.system(size: 10.5, weight: .medium))
                .foregroundColor(.white.opacity(0.92))
                .lineLimit(1)
                .truncationMode(.middle)

            Text(item.formattedSize)
                .font(.system(size: 9, weight: .regular, design: .rounded))
                .foregroundColor(.white.opacity(0.45))
        }
        .padding(8)
        .background(Color.white.opacity(isHovered ? 0.13 : 0.07))
        .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
        .onHover { hovering in
            isHovered = hovering
        }
        .onTapGesture(count: 2) {
            shelf.openItem(item)
        }
        .onDrag {
            NSItemProvider(contentsOf: item.url) ?? NSItemProvider(object: item.url as NSURL)
        }
        .contextMenu {
            Button("Open") { shelf.openItem(item) }
            Button("Reveal in Finder") { shelf.revealInFinder(item) }
            Button("Copy File") { shelf.copyFileToPasteboard(item) }
            Divider()
            Button("Remove from Shelf", role: .destructive) { shelf.removeItem(item) }
        }
        .help("\(item.displayName) — Drag out to any app, or double-click to open")
    }
}
