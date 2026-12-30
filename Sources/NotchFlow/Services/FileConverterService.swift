import AppKit
import Combine
import Foundation
import ImageIO
import PDFKit
import UniformTypeIdentifiers

enum ConversionOutputFormat: String, CaseIterable, Identifiable {
    case jpg = "JPG"
    case png = "PNG"
    case heic = "HEIC"
    case gif = "GIF"
    case pdf = "PDF"

    var id: String { rawValue }

    var fileExtension: String {
        switch self {
        case .jpg: return "jpg"
        case .png: return "png"
        case .heic: return "heic"
        case .gif: return "gif"
        case .pdf: return "pdf"
        }
    }

    var utType: UTType {
        switch self {
        case .jpg: return .jpeg
        case .png: return .png
        case .heic: return .heic
        case .gif: return .gif
        case .pdf: return .pdf
        }
    }

    var supportsQuality: Bool {
        self == .jpg || self == .heic
    }
}

enum ConversionSizePreset: String, CaseIterable, Identifiable {
    case original = "Original"
    case large = "75%"
    case medium = "50%"
    case max1920 = "1920px"
    case max1280 = "1280px"

    var id: String { rawValue }

    func targetSize(for originalSize: CGSize) -> CGSize {
        guard originalSize.width > 0, originalSize.height > 0 else { return originalSize }
        switch self {
        case .original:
            return originalSize
        case .large:
            return CGSize(width: round(originalSize.width * 0.75), height: round(originalSize.height * 0.75))
        case .medium:
            return CGSize(width: round(originalSize.width * 0.5), height: round(originalSize.height * 0.5))
        case .max1920:
            return Self.fitMaxDimension(originalSize, maxDim: 1920)
        case .max1280:
            return Self.fitMaxDimension(originalSize, maxDim: 1280)
        }
    }

    private static func fitMaxDimension(_ size: CGSize, maxDim: CGFloat) -> CGSize {
        let longest = max(size.width, size.height)
        guard longest > maxDim else { return size }
        let ratio = maxDim / longest
        return CGSize(width: round(size.width * ratio), height: round(size.height * ratio))
    }
}

struct ConversionResult: Identifiable, Equatable {
    let id = UUID()
    let outputURLs: [URL]
    let summary: String
    let timestamp = Date()
}

final class FileConverterService: ObservableObject {
    @Published var queuedURLs: [URL] = []
    @Published var outputFormat: ConversionOutputFormat = .jpg
    @Published var quality: Double = 0.85 // 0.2 ... 1.0
    @Published var sizePreset: ConversionSizePreset = .original
    @Published var mergeImagesIntoSinglePDF: Bool = true
    @Published private(set) var isConverting: Bool = false
    @Published private(set) var lastResult: ConversionResult?
    @Published private(set) var lastError: String?

    private let workQueue = DispatchQueue(label: "com.fawdsdd.notchflow.converter", qos: .userInitiated)

    private static let supportedExtensions: Set<String> = [
        "jpg", "jpeg", "png", "heic", "heif", "webp", "tiff", "tif", "bmp", "gif", "pdf"
    ]

    static func isConvertibleURL(_ url: URL) -> Bool {
        supportedExtensions.contains(url.pathExtension.lowercased())
    }

    func enqueue(_ urls: [URL]) {
        let valid = urls.filter { $0.isFileURL && Self.isConvertibleURL($0) }
        guard !valid.isEmpty else { return }

        for url in valid {
            if !queuedURLs.contains(where: { $0.standardizedFileURL == url.standardizedFileURL }) {
                queuedURLs.append(url)
            }
        }
        lastError = nil

        // Smart default output format so user isn't converting JPG -> JPG by accident
        if queuedURLs.count == 1, let firstExt = queuedURLs.first?.pathExtension.lowercased() {
            if firstExt == "pdf" && outputFormat == .pdf {
                outputFormat = .png
            } else if (firstExt == "jpg" || firstExt == "jpeg") && outputFormat == .jpg {
                outputFormat = .png
            } else if firstExt == "png" && outputFormat == .png {
                outputFormat = .jpg
            } else if (firstExt == "heic" || firstExt == "heif") && outputFormat == .heic {
                outputFormat = .jpg
            }
        }
    }

    func removeQueued(_ url: URL) {
        queuedURLs.removeAll { $0.standardizedFileURL == url.standardizedFileURL }
    }

    func clearQueue() {
        queuedURLs.removeAll()
        lastError = nil
    }

    func convertQueuedFiles() {
        let inputs = queuedURLs
        guard !inputs.isEmpty, !isConverting else { return }

        let targetFormat = outputFormat
        let targetQuality = max(0.2, min(1.0, quality))
        let targetSizePreset = sizePreset
        let mergePDF = mergeImagesIntoSinglePDF

        isConverting = true
        lastError = nil

        workQueue.async { [weak self] in
            guard let self = self else { return }
            let downloadsDir = FileManager.default.urls(for: .downloadsDirectory, in: .userDomainMask).first
                ?? FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Downloads")

            var createdURLs: [URL] = []
            var errors: [String] = []

            if targetFormat == .pdf && mergePDF && inputs.allSatisfy({ $0.pathExtension.lowercased() != "pdf" }) && inputs.count > 1 {
                if let merged = self.convertImagesToSinglePDF(inputs: inputs, sizePreset: targetSizePreset, downloadsDir: downloadsDir) {
                    createdURLs.append(merged)
                } else {
                    errors.append("Failed to merge images into PDF")
                }
            } else {
                for url in inputs {
                    let ext = url.pathExtension.lowercased()
                    if ext == "pdf" {
                        let outputs = self.convertPDF(
                            url: url,
                            to: targetFormat,
                            quality: targetQuality,
                            sizePreset: targetSizePreset,
                            downloadsDir: downloadsDir
                        )
                        if outputs.isEmpty {
                            errors.append("Could not convert \(url.lastPathComponent)")
                        } else {
                            createdURLs.append(contentsOf: outputs)
                        }
                    } else {
                        if let out = self.convertImage(
                            url: url,
                            to: targetFormat,
                            quality: targetQuality,
                            sizePreset: targetSizePreset,
                            downloadsDir: downloadsDir
                        ) {
                            createdURLs.append(out)
                        } else {
                            errors.append("Could not convert \(url.lastPathComponent)")
                        }
                    }
                }
            }

            DispatchQueue.main.async {
                self.isConverting = false
                if !createdURLs.isEmpty {
                    let countText = createdURLs.count == 1
                        ? "Saved \(createdURLs[0].lastPathComponent) to Downloads"
                        : "Saved \(createdURLs.count) \(targetFormat.rawValue) files to Downloads"
                    self.lastResult = ConversionResult(outputURLs: createdURLs, summary: countText)
                    self.queuedURLs.removeAll()
                }
                if !errors.isEmpty {
                    self.lastError = errors.joined(separator: " · ")
                }
            }
        }
    }

    func revealLastResultInFinder() {
        guard let urls = lastResult?.outputURLs, !urls.isEmpty else { return }
        NSWorkspace.shared.activateFileViewerSelecting(urls)
    }

    // MARK: - Image Conversion

    private func convertImage(
        url: URL,
        to format: ConversionOutputFormat,
        quality: Double,
        sizePreset: ConversionSizePreset,
        downloadsDir: URL
    ) -> URL? {
        guard let cgImage = loadCGImage(from: url) else { return nil }
        let resized = resizeCGImage(cgImage, using: sizePreset)
        let baseName = url.deletingPathExtension().lastPathComponent

        if format == .pdf {
            let nsImage = NSImage(cgImage: resized, size: NSSize(width: resized.width, height: resized.height))
            guard let page = PDFPage(image: nsImage) else { return nil }
            let doc = PDFDocument()
            doc.insert(page, at: 0)
            let outURL = uniqueURL(in: downloadsDir, baseName: baseName, ext: "pdf")
            return doc.write(to: outURL) ? outURL : nil
        }

        let outURL = uniqueURL(in: downloadsDir, baseName: baseName, ext: format.fileExtension)
        return writeCGImage(resized, to: outURL, format: format, quality: quality) ? outURL : nil
    }

    private func convertImagesToSinglePDF(
        inputs: [URL],
        sizePreset: ConversionSizePreset,
        downloadsDir: URL
    ) -> URL? {
        let doc = PDFDocument()
        for url in inputs {
            guard let cgImage = loadCGImage(from: url) else { continue }
            let resized = resizeCGImage(cgImage, using: sizePreset)
            let nsImage = NSImage(cgImage: resized, size: NSSize(width: resized.width, height: resized.height))
            if let page = PDFPage(image: nsImage) {
                doc.insert(page, at: doc.pageCount)
            }
        }
        guard doc.pageCount > 0 else { return nil }
        let baseName = inputs.first?.deletingPathExtension().lastPathComponent ?? "Converted"
        let outURL = uniqueURL(in: downloadsDir, baseName: "\(baseName)_merged", ext: "pdf")
        return doc.write(to: outURL) ? outURL : nil
    }

    // MARK: - PDF Conversion

    private func convertPDF(
        url: URL,
        to format: ConversionOutputFormat,
        quality: Double,
        sizePreset: ConversionSizePreset,
        downloadsDir: URL
    ) -> [URL] {
        guard let pdfDoc = PDFDocument(url: url), pdfDoc.pageCount > 0 else { return [] }
        let baseName = url.deletingPathExtension().lastPathComponent

        // Re-export PDF (optimized / resized pages)
        if format == .pdf {
            let newDoc = PDFDocument()
            for index in 0..<pdfDoc.pageCount {
                guard let page = pdfDoc.page(at: index),
                      let cgImg = renderPDFPage(page, scale: 2.0) else { continue }
                let resized = resizeCGImage(cgImg, using: sizePreset)
                let nsImage = NSImage(cgImage: resized, size: NSSize(width: resized.width, height: resized.height))
                if let newPage = PDFPage(image: nsImage) {
                    newDoc.insert(newPage, at: newDoc.pageCount)
                }
            }
            guard newDoc.pageCount > 0 else { return [] }
            let outURL = uniqueURL(in: downloadsDir, baseName: "\(baseName)_converted", ext: "pdf")
            return newDoc.write(to: outURL) ? [outURL] : []
        }

        // Render each PDF page to JPG / PNG / HEIC
        var outputs: [URL] = []
        let renderScale: CGFloat = (sizePreset == .medium) ? 1.5 : 2.0

        for index in 0..<pdfDoc.pageCount {
            guard let page = pdfDoc.page(at: index),
                  let cgImg = renderPDFPage(page, scale: renderScale) else { continue }
            let resized = resizeCGImage(cgImg, using: sizePreset)
            let pageSuffix = pdfDoc.pageCount > 1 ? "_p\(index + 1)" : ""
            let outURL = uniqueURL(in: downloadsDir, baseName: "\(baseName)\(pageSuffix)", ext: format.fileExtension)
            if writeCGImage(resized, to: outURL, format: format, quality: quality) {
                outputs.append(outURL)
            }
        }
        return outputs
    }

    private func renderPDFPage(_ page: PDFPage, scale: CGFloat) -> CGImage? {
        let bounds = page.bounds(for: .mediaBox)
        let pixelWidth = max(1, Int(round(bounds.width * scale)))
        let pixelHeight = max(1, Int(round(bounds.height * scale)))

        guard let colorSpace = CGColorSpace(name: CGColorSpace.sRGB),
              let ctx = CGContext(
                data: nil,
                width: pixelWidth,
                height: pixelHeight,
                bitsPerComponent: 8,
                bytesPerRow: 0,
                space: colorSpace,
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
              ) else {
            return nil
        }

        ctx.setFillColor(NSColor.white.cgColor)
        ctx.fill(CGRect(x: 0, y: 0, width: pixelWidth, height: pixelHeight))
        ctx.scaleBy(x: scale, y: scale)
        page.draw(with: .mediaBox, to: ctx)
        return ctx.makeImage()
    }

    // MARK: - CoreGraphics / ImageIO Helpers

    private func loadCGImage(from url: URL) -> CGImage? {
        guard let source = CGImageSourceCreateWithURL(url as CFURL, nil) else { return nil }
        return CGImageSourceCreateImageAtIndex(source, 0, nil)
    }

    private func resizeCGImage(_ image: CGImage, using preset: ConversionSizePreset) -> CGImage {
        let origSize = CGSize(width: image.width, height: image.height)
        let target = preset.targetSize(for: origSize)
        let targetW = max(1, Int(target.width))
        let targetH = max(1, Int(target.height))

        guard targetW != image.width || targetH != image.height else { return image }
        guard let colorSpace = image.colorSpace ?? CGColorSpace(name: CGColorSpace.sRGB),
              let ctx = CGContext(
                data: nil,
                width: targetW,
                height: targetH,
                bitsPerComponent: 8,
                bytesPerRow: 0,
                space: colorSpace,
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
              ) else {
            return image
        }

        ctx.interpolationQuality = .high
        ctx.draw(image, in: CGRect(x: 0, y: 0, width: targetW, height: targetH))
        return ctx.makeImage() ?? image
    }

    private func writeCGImage(_ image: CGImage, to url: URL, format: ConversionOutputFormat, quality: Double) -> Bool {
        guard let destination = CGImageDestinationCreateWithURL(
            url as CFURL,
            format.utType.identifier as CFString,
            1,
            nil
        ) else {
            return false
        }

        var properties: [CFString: Any] = [:]
        if format.supportsQuality {
            properties[kCGImageDestinationLossyCompressionQuality] = quality
        }

        // Flatten alpha onto white background when exporting to JPEG
        let finalImage: CGImage
        if format == .jpg {
            finalImage = flattenAlphaOnWhite(image) ?? image
        } else {
            finalImage = image
        }

        CGImageDestinationAddImage(destination, finalImage, properties as CFDictionary)
        return CGImageDestinationFinalize(destination)
    }

    private func flattenAlphaOnWhite(_ image: CGImage) -> CGImage? {
        guard let colorSpace = CGColorSpace(name: CGColorSpace.sRGB),
              let ctx = CGContext(
                data: nil,
                width: image.width,
                height: image.height,
                bitsPerComponent: 8,
                bytesPerRow: 0,
                space: colorSpace,
                bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue
              ) else {
            return nil
        }
        ctx.setFillColor(NSColor.white.cgColor)
        ctx.fill(CGRect(x: 0, y: 0, width: image.width, height: image.height))
        ctx.draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height))
        return ctx.makeImage()
    }

    private func uniqueURL(in directory: URL, baseName: String, ext: String) -> URL {
        let fm = FileManager.default
        var candidate = directory.appendingPathComponent("\(baseName).\(ext)")
        var counter = 2
        while fm.fileExists(atPath: candidate.path) {
            candidate = directory.appendingPathComponent("\(baseName)_\(counter).\(ext)")
            counter += 1
        }
        return candidate
    }
}
