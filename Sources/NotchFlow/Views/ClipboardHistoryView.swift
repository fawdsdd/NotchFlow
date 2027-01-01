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
            // Search & prismatic spatial filter chips
            HStack(spacing: 8) {
                HStack(spacing: 6) {
                    Image(systemName: "magnifyingglass")
                        .font(.system(size: 10.5, weight: .semibold))
                        .foregroundColor(Color(red: 0.64, green: 0.88, blue: 1.0).opacity(0.65))

                    TextField("Search text, links, colours…", text: $searchText)
                        .textFieldStyle(.plain)
                        .font(.system(size: 11))
                        .foregroundColor(.white)

                    if !searchText.isEmpty {
                        Button(action: { searchText = "" }) {
                            Image(systemName: "xmark.circle.fill")
                                .font(.system(size: 11))
                                .foregroundColor(.white.opacity(0.48))
                        }
                        .buttonStyle(TactileSpringButtonStyle(scale: 0.90))
                    }
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 5.5)
                .background(Color(red: 0.02, green: 0.035, blue: 0.07).opacity(0.55))
                .overlay(
                    Capsule()
                        .strokeBorder(
                            LinearGradient(
                                colors: [Color(red: 0.72, green: 0.92, blue: 1.0).opacity(0.24), Color.white.opacity(0.08)],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            ),
                            lineWidth: 0.8
                        )
                )
                .clipShape(Capsule())
                .frame(maxWidth: 215)

                HStack(spacing: 2) {
                    ForEach(ClipboardFilter.allCases) { filter in
                        let isSelected = (selectedFilter == filter)
                        Button(action: {
                            withAnimation(NotchSpring.snappy) {
                                selectedFilter = filter
                            }
                        }) {
                            Text(filter.rawValue)
                                .font(.system(size: 10.5, weight: isSelected ? .semibold : .medium, design: .rounded))
                                .padding(.horizontal, 8.5)
                                .padding(.vertical, 4)
                                .foregroundColor(isSelected ? .white : .white.opacity(0.58))
                                .background {
                                    if isSelected {
                                        Capsule()
                                            .fill(
                                                LinearGradient(
                                                    colors: [
                                                        Color(red: 0.68, green: 0.90, blue: 1.0).opacity(0.22),
                                                        Color(red: 0.62, green: 0.50, blue: 1.0).opacity(0.18)
                                                    ],
                                                    startPoint: .topLeading,
                                                    endPoint: .bottomTrailing
                                                )
                                            )
                                            .overlay(
                                                Capsule()
                                                    .strokeBorder(
                                                        LinearGradient(
                                                            colors: [Color(red: 0.76, green: 0.94, blue: 1.0).opacity(0.55), Color(red: 0.68, green: 0.56, blue: 1.0).opacity(0.28)],
                                                            startPoint: .topLeading,
                                                            endPoint: .bottomTrailing
                                                        ),
                                                        lineWidth: 0.85
                                                    )
                                            )
                                            .matchedGeometryEffect(id: "clipFilterPill", in: filterNS)
                                    }
                                }
                                .contentShape(Capsule())
                        }
                        .buttonStyle(TactileSpringButtonStyle(scale: 0.95))
                    }
                }
                .padding(2.5)
                .background(
                    ZStack {
                        Capsule().fill(Color(red: 0.02, green: 0.03, blue: 0.06).opacity(0.52))
                        Capsule().fill(.ultraThinMaterial)
                    }
                )
                .overlay(
                    Capsule()
                        .strokeBorder(Color(red: 0.70, green: 0.90, blue: 1.0).opacity(0.18), lineWidth: 0.75)
                )
                .clipShape(Capsule())

                Spacer()

                if !clipboard.items.isEmpty {
                    Button(action: {
                        withAnimation(.easeInOut(duration: 0.2)) {
                            clipboard.clearUnpinned()
                        }
                    }) {
                        Text("Clear")
                            .font(.system(size: 10, weight: .semibold, design: .rounded))
                            .foregroundColor(Color(red: 1.0, green: 0.48, blue: 0.52))
                            .padding(.horizontal, 9)
                            .padding(.vertical, 4.5)
                            .background(Color(red: 1.0, green: 0.36, blue: 0.44).opacity(0.14))
                            .overlay(Capsule().strokeBorder(Color(red: 1.0, green: 0.45, blue: 0.50).opacity(0.28), lineWidth: 0.7))
                            .clipShape(Capsule())
                            .contentShape(Capsule())
                    }
                    .buttonStyle(TactileSpringButtonStyle(scale: 0.94))
                    .help("Clear all unpinned clipboard items")
                }
            }

            // Items list wrapped in panel-wide Vertical DistortionWave when Cmd+C captures a new item
            DistortionWaveView(
                trigger: clipboard.externalCopySeq,
                origin: UnitPoint(x: 0.5, y: 0.04),
                type: .vertical,
                palette: .colorful,
                style: .panelSweep,
                cornerRadius: 14
            ) {
                if filteredItems.isEmpty {
                    VStack(spacing: 8) {
                        ZStack {
                            Circle()
                                .stroke(Color(red: 0.62, green: 0.88, blue: 1.0).opacity(0.22), style: StrokeStyle(lineWidth: 0.9, dash: [3, 4]))
                                .frame(width: 52, height: 52)
                            Circle()
                                .fill(Color.white.opacity(0.06))
                                .overlay(Circle().strokeBorder(Color(red: 0.74, green: 0.92, blue: 1.0).opacity(0.24), lineWidth: 0.8))
                                .frame(width: 40, height: 40)
                            Image(systemName: selectedFilter == .colors ? "paintpalette.fill" : "doc.on.clipboard")
                                .font(.system(size: 17, weight: .medium))
                                .foregroundColor(Color(red: 0.68, green: 0.90, blue: 1.0).opacity(0.75))
                        }
                        Text(clipboard.items.isEmpty ? "Clipboard memory ready" : "No matching entries")
                            .font(.system(size: 12, weight: .semibold, design: .rounded))
                            .foregroundColor(.white.opacity(0.86))
                        Text("Copy text, links, #HEX / RGB colours, images, or files anywhere on your Mac. Passwords are ignored automatically.")
                            .font(.system(size: 10.5))
                            .foregroundColor(.white.opacity(0.48))
                            .multilineTextAlignment(.center)
                            .padding(.horizontal, 28)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .liquidGlassSurface(cornerRadius: 14, tint: .cyan, tintOpacity: 0.04)
                } else {
                    ScrollView(.vertical, showsIndicators: false) {
                        LazyVStack(spacing: 6) {
                            ForEach(filteredItems) { item in
                                ClipboardRowView(
                                    item: item,
                                    isRecentlyCopied: clipboard.lastCopiedID == item.id,
                                    externalCaptureSeq: clipboard.lastRecordedItemID == item.id ? clipboard.externalCopySeq : 0,
                                    onCopy: { clipboard.copyToPasteboard(item) },
                                    onCopyFormatted: { text in clipboard.copyCustomString(text, for: item.id) },
                                    onPin: { clipboard.togglePin(item) },
                                    onDelete: { clipboard.delete(item) }
                                )
                                .transition(.autoAnimateItem)
                                .scrollDrivenDepth()
                            }
                        }
                        .autoAnimateList(value: filteredItems.map(\.id))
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
    let externalCaptureSeq: Int
    let onCopy: () -> Void
    let onCopyFormatted: (String) -> Void
    let onPin: () -> Void
    let onDelete: () -> Void

    @State private var isHovered = false
    @State private var rowSize: CGSize = CGSize(width: 480, height: 48)
    @State private var waveTrigger: Int = 0
    @State private var waveOrigin: UnitPoint = UnitPoint(x: 0.14, y: 0.5)
    @State private var waveType: DistortionWaveType = .horizontal

    var body: some View {
        DistortionWaveView(
            trigger: waveTrigger,
            origin: waveOrigin,
            type: waveType,
            palette: .colorful,
            style: .rowCopy,
            cornerRadius: 11
        ) {
            // Bent/refracted card surface & preview content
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

                Spacer(minLength: 94)
            }
            .padding(.horizontal, 11)
            .padding(.vertical, 7.5)
            .liquidGlassSurface(
                cornerRadius: 11,
                tint: isRecentlyCopied ? Color(red: 0.48, green: 0.88, blue: 1.0) : kindColor,
                tintOpacity: isRecentlyCopied ? 0.13 : (isHovered ? 0.10 : 0.04),
                accentBorder: isRecentlyCopied
                    ? Color(red: 0.62, green: 0.92, blue: 1.0).opacity(0.75)
                    : (isHovered ? kindColor : nil)
            )
            .borderBeam(
                size: .line,
                colorVariant: isRecentlyCopied ? .colorful : .ocean,
                strength: isRecentlyCopied ? 0.92 : 0.50,
                active: isRecentlyCopied || isHovered,
                cornerRadius: 11,
                duration: 3.2
            )
            .cursorSpecularGlow(cornerRadius: 11, color: kindColor)
        } overlay: {
            // Live unbent trailing action overlay (stays crisp above the wave)
            HStack {
                Spacer(minLength: 8)
                if isRecentlyCopied {
                    Label("Copied", systemImage: "checkmark.circle.fill")
                        .font(.system(size: 10, weight: .bold, design: .rounded))
                        .foregroundColor(.white)
                        .padding(.horizontal, 8.5)
                        .padding(.vertical, 3.5)
                        .background(
                            LinearGradient(
                                colors: [
                                    Color(red: 0.28, green: 0.82, blue: 1.0).opacity(0.40),
                                    Color(red: 0.66, green: 0.46, blue: 1.0).opacity(0.36)
                                ],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                        .overlay(
                            Capsule()
                                .strokeBorder(
                                    LinearGradient(
                                        colors: [Color.white.opacity(0.65), Color(red: 0.62, green: 0.92, blue: 1.0).opacity(0.55)],
                                        startPoint: .topLeading,
                                        endPoint: .bottomTrailing
                                    ),
                                    lineWidth: 0.8
                                )
                        )
                        .clipShape(Capsule())
                        .shadow(color: Color(red: 0.36, green: 0.86, blue: 1.0).opacity(0.42), radius: 7)
                        .symbolEffect(.bounce, value: isRecentlyCopied)
                        .transition(.scale.combined(with: .opacity))
                } else if isHovered || item.isPinned {
                    HStack(spacing: 6) {
                        if isHovered, let color = item.parsedColor {
                            Button(action: {
                                fireRowWave(origin: UnitPoint(x: 0.78, y: 0.5), type: .center)
                                onCopyFormatted(color.hexString)
                            }) {
                                Text("HEX")
                                    .font(.system(size: 9, weight: .bold, design: .monospaced))
                                    .padding(.horizontal, 6)
                                    .padding(.vertical, 2)
                                    .background(Color.white.opacity(0.14))
                                    .foregroundColor(.white)
                                    .clipShape(Capsule())
                            }
                            .buttonStyle(TactileSpringButtonStyle(scale: 0.90))

                            Button(action: {
                                fireRowWave(origin: UnitPoint(x: 0.85, y: 0.5), type: .center)
                                onCopyFormatted(color.rgbString)
                            }) {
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
        }
        .background(
            GeometryReader { geo in
                Color.clear
                    .onAppear { rowSize = geo.size }
                    .onChange(of: geo.size) { _, newSize in rowSize = newSize }
            }
        )
        .contentShape(Rectangle())
        .scaleEffect(isHovered ? 1.008 : 1.0)
        .animation(NotchSpring.snappy, value: isHovered)
        .animation(NotchSpring.snappy, value: isRecentlyCopied)
        .onTapGesture(coordinateSpace: .local) { location in
            let w = max(1, rowSize.width)
            let h = max(1, rowSize.height)
            let nx = max(0.05, min(0.95, location.x / w))
            let ny = max(0.15, min(0.85, location.y / h))
            fireRowWave(origin: UnitPoint(x: nx, y: ny), type: .horizontal)
            onCopy()
        }
        .onAppear {
            if externalCaptureSeq > 0 && Date().timeIntervalSince(item.createdAt) < 2.0 {
                fireRowWave(origin: UnitPoint(x: 0.08, y: 0.5), type: .horizontal)
            }
        }
        .onChange(of: externalCaptureSeq) { _, newSeq in
            guard newSeq > 0 else { return }
            fireRowWave(origin: UnitPoint(x: 0.08, y: 0.5), type: .horizontal)
        }
        .onHover { hovering in
            isHovered = hovering
        }
    }

    private func fireRowWave(origin: UnitPoint, type: DistortionWaveType) {
        waveOrigin = origin
        waveType = type
        waveTrigger &+= 1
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
