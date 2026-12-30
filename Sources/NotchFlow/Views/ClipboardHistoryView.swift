import AppKit
import SwiftUI

private enum ClipboardFilter: String, CaseIterable, Identifiable {
    case all = "All"
    case pinned = "Pinned"
    case text = "Text"
    case colors = "Colours"
    case images = "Images"
    case files = "Files"

    var id: String { rawValue }
}

struct ClipboardHistoryView: View {
    @ObservedObject var clipboard: ClipboardService
    @State private var searchText: String = ""
    @State private var selectedFilter: ClipboardFilter = .all
    @Namespace private var filterNS

    private var filteredItems: [ClipboardItem] {
        clipboard.items.filter { item in
            let matchesFilter: Bool = {
                switch selectedFilter {
                case .all: return true
                case .pinned: return item.isPinned
                case .text: return item.kind == .text || item.kind == .url
                case .colors: return item.kind == .color
                case .images: return item.kind == .image
                case .files: return item.kind == .file
                }
            }()
            guard matchesFilter else { return false }

            let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
            guard !query.isEmpty else { return true }
            return item.previewTitle.lowercased().contains(query) ||
                   (item.textContent?.lowercased().contains(query) ?? false)
        }
    }

    var body: some View {
        VStack(spacing: 8) {
            // Search & animated filter chips
            HStack(spacing: 8) {
                HStack(spacing: 6) {
                    Image(systemName: "magnifyingglass")
                        .font(.system(size: 11))
                        .foregroundColor(.white.opacity(0.45))

                    TextField("Search text, links, colours…", text: $searchText)
                        .textFieldStyle(.plain)
                        .font(.system(size: 11.5))
                        .foregroundColor(.white)

                    if !searchText.isEmpty {
                        Button(action: { searchText = "" }) {
                            Image(systemName: "xmark.circle.fill")
                                .font(.system(size: 11))
                                .foregroundColor(.white.opacity(0.45))
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 9)
                .padding(.vertical, 5)
                .background(Color.white.opacity(0.08))
                .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                .frame(maxWidth: 215)

                HStack(spacing: 2) {
                    ForEach(ClipboardFilter.allCases) { filter in
                        Button(action: {
                            withAnimation(.spring(response: 0.28, dampingFraction: 0.8)) {
                                selectedFilter = filter
                            }
                        }) {
                            Text(filter.rawValue)
                                .font(.system(size: 10.5, weight: selectedFilter == filter ? .semibold : .medium))
                                .padding(.horizontal, 8)
                                .padding(.vertical, 4)
                                .foregroundColor(selectedFilter == filter ? .white : .white.opacity(0.6))
                                .background {
                                    if selectedFilter == filter {
                                        Capsule()
                                            .fill(Color.purple.opacity(0.35))
                                            .overlay(Capsule().strokeBorder(Color.purple.opacity(0.6), lineWidth: 0.8))
                                            .matchedGeometryEffect(id: "clipFilterPill", in: filterNS)
                                    }
                                }
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(2)
                .background(Color.white.opacity(0.05))
                .clipShape(Capsule())

                Spacer()

                if !clipboard.items.isEmpty {
                    Button(action: {
                        withAnimation(.easeInOut(duration: 0.2)) {
                            clipboard.clearUnpinned()
                        }
                    }) {
                        Text("Clear")
                            .font(.system(size: 10.5, weight: .medium))
                            .foregroundColor(.red.opacity(0.85))
                            .padding(.horizontal, 8)
                            .padding(.vertical, 4)
                            .background(Color.red.opacity(0.14))
                            .clipShape(Capsule())
                    }
                    .buttonStyle(.plain)
                    .help("Clear all unpinned clipboard items")
                }
            }

            // Items list
            if filteredItems.isEmpty {
                VStack(spacing: 6) {
                    Image(systemName: selectedFilter == .colors ? "paintpalette.fill" : "doc.on.clipboard")
                        .font(.system(size: 26))
                        .foregroundColor(.white.opacity(0.3))
                    Text(clipboard.items.isEmpty ? "Clipboard history is empty" : "No matching entries")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundColor(.white.opacity(0.75))
                    Text("Copy text, links, #HEX / RGB colours, images, or files anywhere on your Mac. Passwords are ignored automatically.")
                        .font(.system(size: 10.5))
                        .foregroundColor(.white.opacity(0.45))
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 24)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(Color.white.opacity(0.04))
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            } else {
                ScrollView(.vertical, showsIndicators: false) {
                    LazyVStack(spacing: 6) {
                        ForEach(filteredItems) { item in
                            ClipboardRowView(
                                item: item,
                                isRecentlyCopied: clipboard.lastCopiedID == item.id,
                                onCopy: { clipboard.copyToPasteboard(item) },
                                onCopyFormatted: { text in clipboard.copyCustomString(text, for: item.id) },
                                onPin: { clipboard.togglePin(item) },
                                onDelete: { clipboard.delete(item) }
                            )
                        }
                    }
                }
            }
        }
        .padding(.horizontal, 16)
        .padding(.bottom, 12)
        .padding(.top, 4)
    }
}

private struct ClipboardRowView: View {
    let item: ClipboardItem
    let isRecentlyCopied: Bool
    let onCopy: () -> Void
    let onCopyFormatted: (String) -> Void
    let onPin: () -> Void
    let onDelete: () -> Void

    @State private var isHovered = false

    var body: some View {
        HStack(spacing: 10) {
            leadingPreview

            VStack(alignment: .leading, spacing: 2) {
                Text(item.previewTitle)
                    .font(.system(size: 11.5, weight: .medium, design: item.kind == .color ? .monospaced : .default))
                    .foregroundColor(.white.opacity(0.92))
                    .lineLimit(2)

                HStack(spacing: 6) {
                    Text(kindLabel)
                        .font(.system(size: 9.5, weight: .semibold))
                        .foregroundColor(kindColor)
                    Text("·")
                        .foregroundColor(.white.opacity(0.3))
                    Text(item.relativeTime)
                        .font(.system(size: 9.5))
                        .foregroundColor(.white.opacity(0.45))
                }
            }

            Spacer(minLength: 8)

            if isRecentlyCopied {
                Label("Copied", systemImage: "checkmark.circle.fill")
                    .font(.system(size: 10.5, weight: .semibold))
                    .foregroundColor(.green)
                    .symbolEffect(.bounce, value: isRecentlyCopied)
                    .transition(.scale.combined(with: .opacity))
            } else if isHovered || item.isPinned {
                HStack(spacing: 6) {
                    if isHovered, let color = item.parsedColor {
                        Button(action: { onCopyFormatted(color.hexString) }) {
                            Text("HEX")
                                .font(.system(size: 9, weight: .bold, design: .monospaced))
                                .padding(.horizontal, 6)
                                .padding(.vertical, 2)
                                .background(Color.white.opacity(0.14))
                                .foregroundColor(.white)
                                .clipShape(Capsule())
                        }
                        .buttonStyle(TactileSpringButtonStyle(scale: 0.90))

                        Button(action: { onCopyFormatted(color.rgbString) }) {
                            Text("RGB")
                                .font(.system(size: 9, weight: .bold, design: .monospaced))
                                .padding(.horizontal, 6)
                                .padding(.vertical, 2)
                                .background(Color.white.opacity(0.14))
                                .foregroundColor(.white)
                                .clipShape(Capsule())
                        }
                        .buttonStyle(TactileSpringButtonStyle(scale: 0.90))
                    }

                    Button(action: onPin) {
                        Image(systemName: item.isPinned ? "pin.fill" : "pin")
                            .font(.system(size: 11))
                            .foregroundColor(item.isPinned ? .orange : .white.opacity(0.65))
                    }
                    .buttonStyle(TactileSpringButtonStyle(scale: 0.88))
                    .help(item.isPinned ? "Unpin item" : "Pin item")

                    if isHovered {
                        Button(action: onDelete) {
                            Image(systemName: "trash")
                                .font(.system(size: 11))
                                .foregroundColor(.red.opacity(0.8))
                        }
                        .buttonStyle(TactileSpringButtonStyle(scale: 0.88))
                        .help("Delete entry")
                    }
                }
            }
        }
        .padding(.horizontal, 11)
        .padding(.vertical, 7.5)
        .liquidGlassSurface(
            cornerRadius: 11,
            tint: kindColor,
            tintOpacity: isHovered ? 0.10 : 0.04,
            accentBorder: isHovered ? kindColor : nil
        )
        .cursorSpecularGlow(cornerRadius: 11, color: kindColor)
        .contentShape(Rectangle())
        .scaleEffect(isHovered ? 1.008 : 1.0)
        .animation(NotchSpring.snappy, value: isHovered)
        .animation(NotchSpring.snappy, value: isRecentlyCopied)
        .onTapGesture {
            onCopy()
        }
        .onHover { hovering in
            isHovered = hovering
        }
    }

    @ViewBuilder
    private var leadingPreview: some View {
        if item.kind == .color, let parsed = item.parsedColor {
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .fill(parsed.swiftUIColor)
                .frame(width: 30, height: 30)
                .overlay(
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .strokeBorder(Color.white.opacity(0.35), lineWidth: 1)
                )
                .shadow(color: parsed.swiftUIColor.opacity(0.55), radius: 5, x: 0, y: 2)
        } else if item.kind == .image, let data = item.imageData, let nsImage = NSImage(data: data) {
            Image(nsImage: nsImage)
                .resizable()
                .aspectRatio(contentMode: .fill)
                .frame(width: 34, height: 34)
                .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
        } else {
            ZStack {
                RoundedRectangle(cornerRadius: 7, style: .continuous)
                    .fill(kindColor.opacity(0.18))
                    .frame(width: 28, height: 28)
                Image(systemName: kindIcon)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundColor(kindColor)
            }
        }
    }

    private var kindIcon: String {
        switch item.kind {
        case .text: return "text.alignleft"
        case .url: return "link"
        case .color: return "paintpalette.fill"
        case .image: return "photo"
        case .file: return "doc.fill"
        }
    }

    private var kindLabel: String {
        switch item.kind {
        case .text: return "Text"
        case .url: return "Link"
        case .color: return "Colour"
        case .image: return "Image"
        case .file: return "File"
        }
    }

    private var kindColor: Color {
        switch item.kind {
        case .text: return .blue
        case .url: return .purple
        case .color: return .orange
        case .image: return .pink
        case .file: return .cyan
        }
    }
}
