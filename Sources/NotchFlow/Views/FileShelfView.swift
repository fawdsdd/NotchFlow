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
            // Top bar with futuristic prismatic Shelf / Convert switcher
            HStack(spacing: 10) {
                HStack(spacing: 2) {
                    ForEach(FilesSubMode.allCases) { mode in
                        let isSelected = (subMode == mode)
                        Button(action: {
                            withAnimation(NotchSpring.snappy) {
                                subMode = mode
                            }
                        }) {
                            HStack(spacing: 5) {
                                Image(systemName: mode == .shelf ? "tray.and.arrow.down.fill" : "wand.and.stars")
                                    .font(.system(size: 10, weight: .semibold))
                                    .foregroundColor(isSelected ? Color(red: 0.78, green: 0.94, blue: 1.0) : .white.opacity(0.56))
                                Text(mode.rawValue)
                                    .font(.system(size: 10.5, weight: isSelected ? .semibold : .medium, design: .rounded))
                                if mode == .shelf && !shelf.items.isEmpty {
                                    Text("\(shelf.items.count)")
                                        .font(.system(size: 9, weight: .bold, design: .monospaced))
                                        .foregroundColor(Color(red: 0.56, green: 0.88, blue: 1.0))
                                }
                                if mode == .convert && !converter.queuedURLs.isEmpty {
                                    Text("\(converter.queuedURLs.count)")
                                        .font(.system(size: 9, weight: .bold, design: .monospaced))
                                        .foregroundColor(Color(red: 1.0, green: 0.52, blue: 0.74))
                                }
                            }
                            .padding(.horizontal, 11)
                            .padding(.vertical, 4.5)
                            .foregroundColor(isSelected ? .white : .white.opacity(0.58))
                            .background {
                                if isSelected {
                                    Capsule()
                                        .fill(
                                            LinearGradient(
                                                colors: [
                                                    Color(red: 0.68, green: 0.90, blue: 1.0).opacity(0.22),
                                                    Color(red: 0.62, green: 0.50, blue: 1.0).opacity(0.16)
                                                ],
                                                startPoint: .topLeading,
                                                endPoint: .bottomTrailing
                                            )
                                        )
                                        .overlay(
                                            Capsule()
                                                .strokeBorder(
                                                    LinearGradient(
                                                        colors: [Color(red: 0.76, green: 0.94, blue: 1.0).opacity(0.54), Color(red: 0.68, green: 0.56, blue: 1.0).opacity(0.26)],
                                                        startPoint: .topLeading,
                                                        endPoint: .bottomTrailing
                                                    ),
                                                    lineWidth: 0.85
                                                )
                                        )
                                        .matchedGeometryEffect(id: "filesModePill", in: modeNS)
                                }
                            }
                            .contentShape(Capsule())
                        }
                        .buttonStyle(TactileSpringButtonStyle(scale: 0.96))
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

                if subMode == .shelf {
                    Button(action: pickFilesForShelf) {
                        Label("Add Files", systemImage: "plus")
                            .font(.system(size: 10.5, weight: .semibold, design: .rounded))
                            .padding(.horizontal, 10)
                            .padding(.vertical, 4.5)
                            .background(Color.white.opacity(0.10))
                            .overlay(Capsule().strokeBorder(Color(red: 0.72, green: 0.92, blue: 1.0).opacity(0.24), lineWidth: 0.75))
                            .foregroundColor(.white)
                            .clipShape(Capsule())
                            .contentShape(Capsule())
                    }
                    .buttonStyle(TactileSpringButtonStyle(scale: 0.95))

                    if !shelf.items.isEmpty {
                        Button(action: { shelf.clearAll() }) {
                            Text("Clear All")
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
                    }
                } else {
                    Button(action: pickFilesForConvert) {
                        Label("Pick Images / PDFs", systemImage: "plus")
                            .font(.system(size: 10.5, weight: .semibold, design: .rounded))
                            .padding(.horizontal, 10)
                            .padding(.vertical, 4.5)
                            .background(Color.white.opacity(0.10))
                            .overlay(Capsule().strokeBorder(Color(red: 0.72, green: 0.92, blue: 1.0).opacity(0.24), lineWidth: 0.75))
                            .foregroundColor(.white)
                            .clipShape(Capsule())
                            .contentShape(Capsule())
                    }
                    .buttonStyle(TactileSpringButtonStyle(scale: 0.95))

                    if !converter.queuedURLs.isEmpty {
                        Button(action: { converter.clearQueue() }) {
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
                    }
                }
            }

            // Content body
            Group {
                if subMode == .shelf {
                    shelfBody
                        .transition(.liquidMorph)
                } else {
                    converterBody
                        .transition(.liquidMorph)
                }
            }
            .animation(NotchSpring.fluid, value: subMode)
        }
        .padding(.horizontal, 16)
        .padding(.bottom, 12)
        .padding(.top, 4)
    }

    // MARK: - Temporary Shelf View

    private var shelfBody: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 17, style: .continuous)
                .fill(isDropTargeted ? Color(red: 0.38, green: 0.82, blue: 1.0).opacity(0.14) : Color(red: 0.025, green: 0.038, blue: 0.072).opacity(0.46))
                .overlay(
                    RoundedRectangle(cornerRadius: 17, style: .continuous)
                        .strokeBorder(
                            isDropTargeted
                                ? Color(red: 0.56, green: 0.90, blue: 1.0)
                                : Color(red: 0.70, green: 0.90, blue: 1.0).opacity(shelf.items.isEmpty ? 0.24 : 0.14),
                            style: StrokeStyle(lineWidth: isDropTargeted ? 1.8 : 1.0, dash: shelf.items.isEmpty ? [6, 5] : [])
                        )
                )

            if shelf.items.isEmpty {
                VStack(spacing: 8) {
                    ZStack {
                        Circle()
                            .stroke(Color(red: 0.58, green: 0.88, blue: 1.0).opacity(isDropTargeted ? 0.65 : 0.24), style: StrokeStyle(lineWidth: 1.0, dash: [3, 4]))
                            .frame(width: 56, height: 56)
                        Circle()
                            .fill(Color.white.opacity(0.06))
                            .overlay(Circle().strokeBorder(Color(red: 0.74, green: 0.92, blue: 1.0).opacity(0.28), lineWidth: 0.85))
                            .frame(width: 42, height: 42)
                        Image(systemName: isDropTargeted ? "arrow.down.circle.fill" : "doc.on.doc.fill")
                            .font(.system(size: 18, weight: .semibold))
                            .foregroundColor(isDropTargeted ? Color(red: 0.56, green: 0.90, blue: 1.0) : Color(red: 0.72, green: 0.90, blue: 1.0).opacity(0.76))
                    }
                    .scaleEffect(isDropTargeted ? 1.12 : 1.0)
                    .animation(NotchSpring.tactile, value: isDropTargeted)
                    Text(isDropTargeted ? "Release to stash in NotchFlow" : "Drag & drop files, screenshots, or text onto the notch")
                        .font(.system(size: 12, weight: .semibold, design: .rounded))
                        .foregroundColor(.white.opacity(0.88))
                    Text("Hold files temporarily while switching apps, AirDrop them, or send images/PDFs to Convert.")
                        .font(.system(size: 10.5))
                        .foregroundColor(.white.opacity(0.48))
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
                                    withAnimation(NotchSpring.snappy) {
                                        subMode = .convert
                                    }
                                }
                            )
                            .transition(.autoAnimateItem)
                            .scrollDrivenDepth()
                        }
                    }
                    .autoAnimateList(value: shelf.items.map(\.id))
                    .padding(10)
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .borderBeam(
            size: .md,
            colorVariant: .colorful,
            strength: 0.82,
            active: isDropTargeted,
            cornerRadius: 17,
            duration: 3.2
        )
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
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .fill(isConvertDropTargeted ? Color(red: 1.0, green: 0.45, blue: 0.68).opacity(0.16) : Color(red: 0.025, green: 0.038, blue: 0.072).opacity(0.46))
                        .overlay(
                            RoundedRectangle(cornerRadius: 16, style: .continuous)
                                .strokeBorder(
                                    isConvertDropTargeted
                                        ? Color(red: 1.0, green: 0.50, blue: 0.72)
                                        : Color(red: 0.70, green: 0.90, blue: 1.0).opacity(converter.queuedURLs.isEmpty ? 0.24 : 0.14),
                                    style: StrokeStyle(lineWidth: isConvertDropTargeted ? 1.8 : 1.0, dash: converter.queuedURLs.isEmpty ? [6, 5] : [])
                                )
                        )

                    if converter.queuedURLs.isEmpty {
                        VStack(spacing: 8) {
                            ZStack {
                                Circle()
                                    .stroke(Color(red: 0.72, green: 0.64, blue: 1.0).opacity(0.26), style: StrokeStyle(lineWidth: 0.9, dash: [3, 4]))
                                    .frame(width: 50, height: 50)
                                Circle()
                                    .fill(Color.white.opacity(0.06))
                                    .overlay(Circle().strokeBorder(Color(red: 0.78, green: 0.92, blue: 1.0).opacity(0.24), lineWidth: 0.8))
                                    .frame(width: 38, height: 38)
                                Image(systemName: isConvertDropTargeted ? "sparkles" : "photo.on.rectangle.angled")
                                    .font(.system(size: 16, weight: .semibold))
                                    .foregroundColor(isConvertDropTargeted ? .pink : Color(red: 0.76, green: 0.88, blue: 1.0).opacity(0.76))
                            }
                            Text("Drop images or PDFs here")
                                .font(.system(size: 12, weight: .semibold, design: .rounded))
                                .foregroundColor(.white.opacity(0.88))
                            Text("Convert between JPG, PNG, HEIC & PDF.\nOutputs land right in Downloads.")
                                .font(.system(size: 10))
                                .foregroundColor(.white.opacity(0.48))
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
                                    .transition(.autoAnimateItem)
                                    .scrollDrivenDepth()
                                }
                            }
                            .autoAnimateList(value: converter.queuedURLs)
                            .padding(8)
                        }
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .borderBeam(
                    size: .md,
                    colorVariant: .colorful,
                    strength: 0.85,
                    active: isConvertDropTargeted || converter.isConverting,
                    cornerRadius: 16,
                    duration: 3.0
                )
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
                .buttonStyle(TactileSpringButtonStyle(scale: 0.97))
                .magneticHover(strength: 2.0)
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
