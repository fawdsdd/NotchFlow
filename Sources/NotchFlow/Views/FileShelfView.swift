import AppKit
import SwiftUI
import UniformTypeIdentifiers

enum FilesSubMode: String, CaseIterable, Identifiable {
    case shelf = "Shelf"
    case convert = "Convert"
    var id: String { rawValue }
}

struct FileShelfView: View {
    @ObservedObject var shelf: FileShelfService
    @ObservedObject var converter: FileConverterService
    @Binding var subMode: FilesSubMode

    @State private var isDropTargeted = false
    @State private var isConvertDropTargeted = false
    @Namespace private var modeNS

    private let columns = [
        GridItem(.flexible(), spacing: 10),
        GridItem(.flexible(), spacing: 10),
        GridItem(.flexible(), spacing: 10),
        GridItem(.flexible(), spacing: 10)
    ]

    var body: some View {
        VStack(spacing: 10) {
            // Top bar with animated Shelf / Convert segmented switcher
            HStack(spacing: 10) {
                HStack(spacing: 2) {
                    ForEach(FilesSubMode.allCases) { mode in
                        Button(action: {
                            withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) {
                                subMode = mode
                            }
                        }) {
                            HStack(spacing: 5) {
                                Image(systemName: mode == .shelf ? "tray.and.arrow.down.fill" : "wand.and.stars")
                                    .font(.system(size: 10.5, weight: .semibold))
                                Text(mode.rawValue)
                                    .font(.system(size: 11, weight: subMode == mode ? .semibold : .medium))
                                if mode == .shelf && !shelf.items.isEmpty {
                                    Text("\(shelf.items.count)")
                                        .font(.system(size: 9.5, weight: .bold, design: .rounded))
                                        .foregroundColor(.cyan)
                                }
                                if mode == .convert && !converter.queuedURLs.isEmpty {
                                    Text("\(converter.queuedURLs.count)")
                                        .font(.system(size: 9.5, weight: .bold, design: .rounded))
                                        .foregroundColor(.pink)
                                }
                            }
                            .padding(.horizontal, 11)
                            .padding(.vertical, 4.5)
                            .foregroundColor(subMode == mode ? .white : .white.opacity(0.58))
                            .background {
                                if subMode == mode {
                                    Capsule()
                                        .fill(mode == .shelf ? Color.cyan.opacity(0.28) : Color.pink.opacity(0.28))
                                        .overlay(
                                            Capsule().strokeBorder(
                                                mode == .shelf ? Color.cyan.opacity(0.6) : Color.pink.opacity(0.6),
                                                lineWidth: 0.8
                                            )
                                        )
                                        .matchedGeometryEffect(id: "filesModePill", in: modeNS)
                                }
                            }
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(2)
                .background(Color.white.opacity(0.06))
                .clipShape(Capsule())

                Spacer()

                if subMode == .shelf {
                    Button(action: pickFilesForShelf) {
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
                } else {
                    Button(action: pickFilesForConvert) {
                        Label("Pick Images / PDFs", systemImage: "plus")
                            .font(.system(size: 11, weight: .semibold))
                            .padding(.horizontal, 9)
                            .padding(.vertical, 4)
                            .background(Color.white.opacity(0.12))
                            .foregroundColor(.white)
                            .clipShape(Capsule())
                    }
                    .buttonStyle(.plain)

                    if !converter.queuedURLs.isEmpty {
                        Button(action: { converter.clearQueue() }) {
                            Text("Clear")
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
            }

            // Content body
            Group {
                if subMode == .shelf {
                    shelfBody
                        .transition(.asymmetric(insertion: .opacity.combined(with: .scale(scale: 0.98)), removal: .opacity))
                } else {
                    converterBody
                        .transition(.asymmetric(insertion: .opacity.combined(with: .scale(scale: 0.98)), removal: .opacity))
                }
            }
            .animation(.spring(response: 0.32, dampingFraction: 0.84), value: subMode)
        }
        .padding(.horizontal, 16)
        .padding(.bottom, 12)
        .padding(.top, 4)
    }

    // MARK: - Temporary Shelf View

    private var shelfBody: some View {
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
                        .scaleEffect(isDropTargeted ? 1.12 : 1.0)
                        .animation(.spring(response: 0.25, dampingFraction: 0.7), value: isDropTargeted)
                    Text(isDropTargeted ? "Release to stash in NotchFlow" : "Drag & drop files, screenshots, or text onto the notch")
                        .font(.system(size: 12.5, weight: .semibold))
                        .foregroundColor(.white.opacity(0.84))
                    Text("Hold files temporarily while switching apps, AirDrop them, or send images/PDFs to Convert.")
                        .font(.system(size: 10.5))
                        .foregroundColor(.white.opacity(0.45))
                }
                .padding(16)
            } else {
                ScrollView(.vertical, showsIndicators: false) {
                    LazyVGrid(columns: columns, spacing: 10) {
                        ForEach(shelf.items) { item in
                            ShelfItemCard(
                                item: item,
                                shelf: shelf,
                                onSendToConverter: { url in
                                    converter.enqueue([url])
                                    withAnimation(.spring(response: 0.3, dampingFraction: 0.82)) {
                                        subMode = .convert
                                    }
                                }
                            )
                        }
                    }
                    .padding(10)
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .onDrop(of: [.fileURL, .image, .text], isTargeted: $isDropTargeted) { providers in
            handleShelfDrop(providers: providers)
        }
    }

    // MARK: - In-Notch File Converter View (JPG / PNG / HEIC / PDF -> Downloads)

    private var converterBody: some View {
        HStack(spacing: 12) {
            // Left: Dropzone & Queued Files
            VStack(spacing: 8) {
                ZStack {
                    RoundedRectangle(cornerRadius: 13, style: .continuous)
                        .fill(isConvertDropTargeted ? Color.pink.opacity(0.16) : Color.white.opacity(0.05))
                        .overlay(
                            RoundedRectangle(cornerRadius: 13, style: .continuous)
                                .strokeBorder(
                                    isConvertDropTargeted ? Color.pink : Color.white.opacity(0.14),
                                    style: StrokeStyle(lineWidth: isConvertDropTargeted ? 1.8 : 1, dash: converter.queuedURLs.isEmpty ? [6, 5] : [])
                                )
                        )

                    if converter.queuedURLs.isEmpty {
                        VStack(spacing: 7) {
                            Image(systemName: isConvertDropTargeted ? "sparkles" : "photo.on.rectangle.angled")
                                .font(.system(size: 26))
                                .foregroundColor(isConvertDropTargeted ? .pink : .white.opacity(0.38))
                            Text("Drop images or PDFs here")
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundColor(.white.opacity(0.84))
                            Text("Convert between JPG, PNG, HEIC & PDF.\nOutputs land right in Downloads.")
                                .font(.system(size: 10))
                                .foregroundColor(.white.opacity(0.45))
                                .multilineTextAlignment(.center)
                        }
                        .padding(12)
                    } else {
                        ScrollView(.vertical, showsIndicators: false) {
                            VStack(spacing: 6) {
                                ForEach(converter.queuedURLs, id: \.self) { url in
                                    HStack(spacing: 8) {
                                        Image(nsImage: NSWorkspace.shared.icon(forFile: url.path))
                                            .resizable()
                                            .aspectRatio(contentMode: .fit)
                                            .frame(width: 24, height: 24)

                                        VStack(alignment: .leading, spacing: 1) {
                                            Text(url.lastPathComponent)
                                                .font(.system(size: 11, weight: .medium))
                                                .foregroundColor(.white.opacity(0.92))
                                                .lineLimit(1)
                                                .truncationMode(.middle)
                                            Text(url.pathExtension.uppercased())
                                                .font(.system(size: 9, weight: .bold))
                                                .foregroundColor(.pink.opacity(0.85))
                                        }

                                        Spacer()

                                        Button(action: { converter.removeQueued(url) }) {
                                            Image(systemName: "xmark.circle.fill")
                                                .font(.system(size: 12))
                                                .foregroundColor(.white.opacity(0.45))
                                        }
                                        .buttonStyle(.plain)
                                    }
                                    .padding(.horizontal, 9)
                                    .padding(.vertical, 6)
                                    .background(Color.white.opacity(0.07))
                                    .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
                                }
                            }
                            .padding(8)
                        }
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .onDrop(of: [.fileURL], isTargeted: $isConvertDropTargeted) { providers in
                    handleConverterDrop(providers: providers)
                }

                // Result or Error banner
                if let result = converter.lastResult {
                    HStack(spacing: 8) {
                        Image(systemName: "checkmark.circle.fill")
                            .font(.system(size: 12))
                            .foregroundColor(.green)
                        Text(result.summary)
                            .font(.system(size: 10.5, weight: .medium))
                            .foregroundColor(.white.opacity(0.9))
                            .lineLimit(1)
                        Spacer()
                        Button(action: { converter.revealLastResultInFinder() }) {
                            Text("Show in Finder")
                                .font(.system(size: 10, weight: .semibold))
                                .foregroundColor(.cyan)
                        }
                        .buttonStyle(.plain)
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(Color.green.opacity(0.14))
                    .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
                    .transition(.move(edge: .bottom).combined(with: .opacity))
                } else if let error = converter.lastError {
                    Text(error)
                        .font(.system(size: 10.5))
                        .foregroundColor(.red.opacity(0.9))
                        .lineLimit(1)
                }
            }
            .frame(maxWidth: .infinity)

            // Right: Format, Quality, Size & Convert Action
            VStack(alignment: .leading, spacing: 10) {
                // Format Picker
                VStack(alignment: .leading, spacing: 4) {
                    Text("Output Format")
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundColor(.white.opacity(0.55))

                    HStack(spacing: 5) {
                        ForEach(ConversionOutputFormat.allCases) { fmt in
                            Button(action: {
                                withAnimation(.spring(response: 0.25, dampingFraction: 0.8)) {
                                    converter.outputFormat = fmt
                                }
                            }) {
                                Text(fmt.rawValue)
                                    .font(.system(size: 11, weight: .bold, design: .rounded))
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 6)
                                    .background(converter.outputFormat == fmt ? Color.pink : Color.white.opacity(0.08))
                                    .foregroundColor(converter.outputFormat == fmt ? .white : .white.opacity(0.7))
                                    .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }

                // Size Preset Picker
                VStack(alignment: .leading, spacing: 4) {
                    Text("Output Size")
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundColor(.white.opacity(0.55))

                    HStack(spacing: 4) {
                        ForEach(ConversionSizePreset.allCases) { preset in
                            Button(action: { converter.sizePreset = preset }) {
                                Text(preset.rawValue)
                                    .font(.system(size: 9.5, weight: .semibold))
                                    .padding(.horizontal, 7)
                                    .padding(.vertical, 4.5)
                                    .background(converter.sizePreset == preset ? Color.white.opacity(0.22) : Color.white.opacity(0.06))
                                    .foregroundColor(converter.sizePreset == preset ? .white : .white.opacity(0.65))
                                    .clipShape(Capsule())
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }

                // Quality Slider (for JPG / HEIC) or Merge PDF toggle
                if converter.outputFormat.supportsQuality {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Quality")
                            .font(.system(size: 10, weight: .semibold))
                            .foregroundColor(.white.opacity(0.55))

                        CustomSliderView(
                            value: converter.quality,
                            accentColor: .pink,
                            leadingIcon: "sparkles",
                            onChange: { val in
                                converter.quality = max(0.2, min(1.0, val))
                            }
                        )
                    }
                } else if converter.outputFormat == .pdf && converter.queuedURLs.count > 1 {
                    Toggle(isOn: $converter.mergeImagesIntoSinglePDF) {
                        Text("Merge images into 1 PDF")
                            .font(.system(size: 11, weight: .medium))
                            .foregroundColor(.white.opacity(0.85))
                    }
                    .toggleStyle(.switch)
                    .controlSize(.small)
                }

                Spacer(minLength: 0)

                // Convert CTA Button
                Button(action: { converter.convertQueuedFiles() }) {
                    HStack(spacing: 6) {
                        if converter.isConverting {
                            ProgressView()
                                .controlSize(.small)
                                .colorScheme(.dark)
                        } else {
                            Image(systemName: "arrow.down.doc.fill")
                                .font(.system(size: 12, weight: .bold))
                        }
                        Text(converter.isConverting ? "Converting…" : "Convert to \(converter.outputFormat.rawValue) → Downloads")
                            .font(.system(size: 11.5, weight: .bold, design: .rounded))
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 9)
                    .background(
                        LinearGradient(
                            colors: converter.queuedURLs.isEmpty
                                ? [Color.white.opacity(0.1), Color.white.opacity(0.08)]
                                : [.pink, .purple],
                            startPoint: .leading,
                            endPoint: .trailing
                        )
                    )
                    .foregroundColor(converter.queuedURLs.isEmpty ? .white.opacity(0.4) : .white)
                    .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
                    .shadow(color: converter.queuedURLs.isEmpty ? .clear : Color.pink.opacity(0.35), radius: 8, y: 3)
                }
                .buttonStyle(.plain)
                .disabled(converter.queuedURLs.isEmpty || converter.isConverting)
            }
            .frame(width: 266)
        }
    }

    // MARK: - Pickers & Drop Handlers

    private func pickFilesForShelf() {
        let panel = NSOpenPanel()
        panel.allowsMultipleSelection = true
        panel.canChooseDirectories = true
        panel.canChooseFiles = true
        panel.level = .floating
        if panel.runModal() == .OK {
            shelf.addFileURLs(panel.urls)
        }
    }

    private func pickFilesForConvert() {
        let panel = NSOpenPanel()
        panel.allowsMultipleSelection = true
        panel.canChooseDirectories = false
        panel.canChooseFiles = true
        panel.allowedContentTypes = [.image, .pdf]
        panel.level = .floating
        if panel.runModal() == .OK {
            converter.enqueue(panel.urls)
        }
    }

    private func handleShelfDrop(providers: [NSItemProvider]) -> Bool {
        var handled = false
        for provider in providers {
            if provider.hasItemConformingToTypeIdentifier(UTType.fileURL.identifier) {
                handled = true
                provider.loadItem(forTypeIdentifier: UTType.fileURL.identifier, options: nil) { item, _ in
                    if let url = extractURL(from: item) {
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

    private func handleConverterDrop(providers: [NSItemProvider]) -> Bool {
        var handled = false
        for provider in providers where provider.hasItemConformingToTypeIdentifier(UTType.fileURL.identifier) {
            handled = true
            provider.loadItem(forTypeIdentifier: UTType.fileURL.identifier, options: nil) { item, _ in
                if let url = extractURL(from: item) {
                    DispatchQueue.main.async {
                        converter.enqueue([url])
                    }
                }
            }
        }
        return handled
    }

    private func extractURL(from item: NSSecureCoding?) -> URL? {
        if let data = item as? Data {
            return URL(dataRepresentation: data, relativeTo: nil)
        } else if let url = item as? URL {
            return url
        } else if let str = item as? String {
            return URL(string: str)
        }
        return nil
    }
}

private struct ShelfItemCard: View {
    let item: ShelfItem
    @ObservedObject var shelf: FileShelfService
    let onSendToConverter: (URL) -> Void
    @State private var isHovered = false

    private var isConvertible: Bool {
        FileConverterService.isConvertibleURL(item.url)
    }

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
                        if isConvertible {
                            Button(action: { onSendToConverter(item.url) }) {
                                Image(systemName: "wand.and.stars")
                                    .font(.system(size: 11, weight: .semibold))
                                    .foregroundColor(.pink)
                            }
                            .buttonStyle(.plain)
                            .help("Convert JPG/PNG/HEIC/PDF")
                        }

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
        .liquidGlassSurface(
            cornerRadius: 12,
            tint: .cyan,
            tintOpacity: isHovered ? 0.11 : 0.05,
            accentBorder: isHovered ? .cyan : nil
        )
        .cursorSpecularGlow(cornerRadius: 12, color: .cyan)
        .scaleEffect(isHovered ? 1.025 : 1.0)
        .animation(NotchSpring.snappy, value: isHovered)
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
            if isConvertible {
                Button("Convert (JPG / PNG / HEIC / PDF)…") { onSendToConverter(item.url) }
            }
            Button("Reveal in Finder") { shelf.revealInFinder(item) }
            Button("Copy File") { shelf.copyFileToPasteboard(item) }
            Divider()
            Button("Remove from Shelf", role: .destructive) { shelf.removeItem(item) }
        }
        .help("\(item.displayName) — Drag out to any app, or double-click to open")
    }
}
