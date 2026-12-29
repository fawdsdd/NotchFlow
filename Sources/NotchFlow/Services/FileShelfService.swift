import AppKit
import Combine
import Foundation
import QuickLookThumbnailing

final class FileShelfService: ObservableObject {
    @Published private(set) var items: [ShelfItem] = []

    private let appSupportDir: URL
    private let managedFilesDir: URL
    private let metadataURL: URL

    init() {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        appSupportDir = base.appendingPathComponent("NotchFlow", isDirectory: true)
        managedFilesDir = appSupportDir.appendingPathComponent("Shelf", isDirectory: true)
        metadataURL = appSupportDir.appendingPathComponent("shelf.json")

        try? FileManager.default.createDirectory(at: managedFilesDir, withIntermediateDirectories: true)
        loadSavedItems()
    }

    func addFileURLs(_ urls: [URL]) {
        var addedAny = false
        for url in urls {
            guard url.isFileURL else { continue }
            guard FileManager.default.fileExists(atPath: url.path) else { continue }

            // Avoid duplicate references to the exact same path
            if items.contains(where: { $0.url.standardizedFileURL == url.standardizedFileURL }) {
                continue
            }

            let size = fileSize(at: url)
            let item = ShelfItem(
                id: UUID(),
                url: url,
                displayName: url.lastPathComponent,
                fileSize: size,
                addedAt: Date(),
                isManagedCopy: false,
                thumbnail: NSWorkspace.shared.icon(forFile: url.path)
            )
            items.insert(item, at: 0)
            loadThumbnail(for: item)
            addedAny = true
        }
        if addedAny {
            saveMetadata()
        }
    }

    func addImage(_ image: NSImage, preferredName: String? = nil) {
        guard let tiff = image.tiffRepresentation,
              let bitmap = NSBitmapImageRep(data: tiff),
              let pngData = bitmap.representation(using: .png, properties: [:]) else {
            return
        }

        let timestamp = Self.filenameTimestamp()
        let filename = preferredName ?? "Image_\(timestamp).png"
        let destination = managedFilesDir.appendingPathComponent(filename)
        do {
            try pngData.write(to: destination, options: .atomic)
            let item = ShelfItem(
                id: UUID(),
                url: destination,
                displayName: filename,
                fileSize: Int64(pngData.count),
                addedAt: Date(),
                isManagedCopy: true,
                thumbnail: image
            )
            items.insert(item, at: 0)
            saveMetadata()
        } catch {
            return
        }
    }

    func addTextSnippet(_ text: String) {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }

        let filename = "Snippet_\(Self.filenameTimestamp()).txt"
        let destination = managedFilesDir.appendingPathComponent(filename)
        do {
            try trimmed.write(to: destination, atomically: true, encoding: .utf8)
            let size = fileSize(at: destination)
            let item = ShelfItem(
                id: UUID(),
                url: destination,
                displayName: filename,
                fileSize: size,
                addedAt: Date(),
                isManagedCopy: true,
                thumbnail: NSWorkspace.shared.icon(forFile: destination.path)
            )
            items.insert(item, at: 0)
            saveMetadata()
        } catch {
            return
        }
    }

    func removeItem(_ item: ShelfItem) {
        items.removeAll { $0.id == item.id }
        if item.isManagedCopy {
            try? FileManager.default.removeItem(at: item.url)
        }
        saveMetadata()
    }

    func clearAll() {
        for item in items where item.isManagedCopy {
            try? FileManager.default.removeItem(at: item.url)
        }
        items.removeAll()
        saveMetadata()
    }

    func openItem(_ item: ShelfItem) {
        NSWorkspace.shared.open(item.url)
    }

    func revealInFinder(_ item: ShelfItem) {
        NSWorkspace.shared.activateFileViewerSelecting([item.url])
    }

    func copyFileToPasteboard(_ item: ShelfItem) {
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        pasteboard.writeObjects([item.url as NSURL])
    }

    private func loadThumbnail(for item: ShelfItem) {
        let request = QLThumbnailGenerator.Request(
            fileAt: item.url,
            size: CGSize(width: 96, height: 96),
            scale: NSScreen.main?.backingScaleFactor ?? 2.0,
            representationTypes: .thumbnail
        )
        QLThumbnailGenerator.shared.generateBestRepresentation(for: request) { [weak self] representation, _ in
            guard let cgImage = representation?.cgImage else { return }
            let image = NSImage(cgImage: cgImage, size: NSSize(width: 48, height: 48))
            DispatchQueue.main.async {
                guard let self = self,
                      let index = self.items.firstIndex(where: { $0.id == item.id }) else { return }
                self.items[index].thumbnail = image
            }
        }
    }

    private func loadSavedItems() {
        guard let data = try? Data(contentsOf: metadataURL),
              let stored = try? JSONDecoder().decode([StoredShelfItem].self, from: data) else {
            return
        }

        var restored: [ShelfItem] = []
        for entry in stored {
            let url = URL(fileURLWithPath: entry.path)
            guard FileManager.default.fileExists(atPath: url.path) else { continue }
            let item = ShelfItem(
                id: entry.id,
                url: url,
                displayName: entry.displayName,
                fileSize: entry.fileSize,
                addedAt: entry.addedAt,
                isManagedCopy: entry.isManagedCopy,
                thumbnail: NSWorkspace.shared.icon(forFile: url.path)
            )
            restored.append(item)
        }

        items = restored
        for item in restored {
            loadThumbnail(for: item)
        }
    }

    private func saveMetadata() {
        let stored = items.map {
            StoredShelfItem(
                id: $0.id,
                path: $0.url.path,
                displayName: $0.displayName,
                fileSize: $0.fileSize,
                addedAt: $0.addedAt,
                isManagedCopy: $0.isManagedCopy
            )
        }
        if let data = try? JSONEncoder().encode(stored) {
            try? data.write(to: metadataURL, options: .atomic)
        }
    }

    private func fileSize(at url: URL) -> Int64 {
        let values = try? url.resourceValues(forKeys: [.fileSizeKey, .totalFileAllocatedSizeKey])
        if let size = values?.fileSize {
            return Int64(size)
        }
        return Int64(values?.totalFileAllocatedSize ?? 0)
    }

    private static func filenameTimestamp() -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "HHmmss"
        return formatter.string(from: Date())
    }
}
