import AppKit
import SwiftUI

private enum ClipboardFilter: String, CaseIterable, Identifiable {
    case all = "All"
    case pinned = "Pinned"
    case text = "Text"
    case images = "Images"
    case files = "Files"

    var id: String { rawValue }
}

struct ClipboardHistoryView: View {
    @ObservedObject var clipboard: ClipboardService
    @State private var searchText: String = ""
    @State private var selectedFilter: ClipboardFilter = .all

    private var filteredItems: [ClipboardItem] {
        clipboard.items.filter { item in
            let matchesFilter: Bool = {
                switch selectedFilter {
                case .all: return true
                case .pinned: return item.isPinned
                case .text: return item.kind == .text || item.kind == .url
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
            // Search & filter bar
            HStack(spacing: 8) {
                HStack(spacing: 6) {
                    Image(systemName: "magnifyingglass")
                        .font(.system(size: 11))
                        .foregroundColor(.white.opacity(0.45))

                    TextField("Search clipboard history…", text: $searchText)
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
                .frame(maxWidth: 230)

                HStack(spacing: 4) {
                    ForEach(ClipboardFilter.allCases) { filter in
                        Button(action: { selectedFilter = filter }) {
                            Text(filter.rawValue)
                                .font(.system(size: 10.5, weight: selectedFilter == filter ? .semibold : .medium))
                                .padding(.horizontal, 8)
                                .padding(.vertical, 4)
                                .background(selectedFilter == filter ? Color.white.opacity(0.2) : Color.white.opacity(0.06))
                                .foregroundColor(selectedFilter == filter ? .white : .white.opacity(0.65))
                                .clipShape(Capsule())
                        }
                        .buttonStyle(.plain)
                    }
                }

                Spacer()

                if !clipboard.items.isEmpty {
                    Button(action: { clipboard.clearUnpinned() }) {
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
                    Image(systemName: "doc.on.clipboard")
                        .font(.system(size: 26))
                        .foregroundColor(.white.opacity(0.3))
                    Text(clipboard.items.isEmpty ? "Clipboard history is empty" : "No matching clipboard entries")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundColor(.white.opacity(0.75))
                    Text("Copy text, links, images, or files anywhere on your Mac — passwords are ignored automatically.")
                        .font(.system(size: 10.5))
                        .foregroundColor(.white.opacity(0.45))
                        .multilineTextAlignment(.center)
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
    let onPin: () -> Void
    let onDelete: () -> Void

    @State private var isHovered = false

    var body: some View {
        HStack(spacing: 10) {
            // Leading preview badge or thumbnail
            leadingPreview

            // Content preview
            VStack(alignment: .leading, spacing: 2) {
                Text(item.previewTitle)
                    .font(.system(size: 11.5, weight: .medium))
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
                    .transition(.opacity)
            } else if isHovered || item.isPinned {
                HStack(spacing: 6) {
                    Button(action: onPin) {
                        Image(systemName: item.isPinned ? "pin.fill" : "pin")
                            .font(.system(size: 11))
                            .foregroundColor(item.isPinned ? .orange : .white.opacity(0.65))
                    }
                    .buttonStyle(.plain)
                    .help(item.isPinned ? "Unpin item" : "Pin item")

                    if isHovered {
                        Button(action: onDelete) {
                            Image(systemName: "trash")
                                .font(.system(size: 11))
                                .foregroundColor(.red.opacity(0.8))
                        }
                        .buttonStyle(.plain)
                        .help("Delete entry")
                    }
                }
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 7)
        .background(isHovered ? Color.white.opacity(0.11) : Color.white.opacity(0.05))
        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
        .contentShape(Rectangle())
        .onTapGesture {
            onCopy()
        }
        .onHover { hovering in
            isHovered = hovering
        }
    }

    @ViewBuilder
    private var leadingPreview: some View {
        if item.kind == .image, let data = item.imageData, let nsImage = NSImage(data: data) {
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
        case .image: return "photo"
        case .file: return "doc.fill"
        }
    }

    private var kindLabel: String {
        switch item.kind {
        case .text: return "Text"
        case .url: return "URL"
        case .image: return "Image"
        case .file: return "File"
        }
    }

    private var kindColor: Color {
        switch item.kind {
        case .text: return .blue
        case .url: return .purple
        case .image: return .pink
        case .file: return .cyan
        }
    }
}
