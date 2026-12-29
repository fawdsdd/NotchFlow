import AppKit
import Foundation
import SwiftUI

enum ClipboardItemKind: String, Codable, Equatable {
    case text
    case url
    case color
    case image
    case file
}

struct ParsedColorValue: Equatable {
    let red: Double   // 0...1
    let green: Double // 0...1
    let blue: Double  // 0...1
    let alpha: Double // 0...1

    var hexString: String {
        let r = Int(round(red * 255))
        let g = Int(round(green * 255))
        let b = Int(round(blue * 255))
        return String(format: "#%02X%02X%02X", r, g, b)
    }

    var rgbString: String {
        let r = Int(round(red * 255))
        let g = Int(round(green * 255))
        let b = Int(round(blue * 255))
        if alpha < 0.995 {
            return String(format: "rgba(%d, %d, %d, %.2f)", r, g, b, alpha)
        }
        return "rgb(\(r), \(g), \(b))"
    }

    var swiftUIColor: Color {
        Color(red: red, green: green, blue: blue, opacity: alpha)
    }

    static func parse(_ raw: String) -> ParsedColorValue? {
        let s = raw.trimmingCharacters(in: .whitespacesAndNewlines)

        // HEX: #RGB, #RRGGBB, #RRGGBBAA
        if s.hasPrefix("#") {
            let hex = String(s.dropFirst())
            let validHex = hex.allSatisfy { $0.isHexDigit }
            guard validHex else { return nil }
            if hex.count == 3 {
                let chars = Array(hex)
                guard let r = Int(String([chars[0], chars[0]]), radix: 16),
                      let g = Int(String([chars[1], chars[1]]), radix: 16),
                      let b = Int(String([chars[2], chars[2]]), radix: 16) else { return nil }
                return ParsedColorValue(red: Double(r) / 255, green: Double(g) / 255, blue: Double(b) / 255, alpha: 1.0)
            } else if hex.count == 6 || hex.count == 8 {
                let scanner = Scanner(string: hex)
                var value: UInt64 = 0
                guard scanner.scanHexInt64(&value) else { return nil }
                if hex.count == 6 {
                    let r = Double((value >> 16) & 0xFF) / 255.0
                    let g = Double((value >> 8) & 0xFF) / 255.0
                    let b = Double(value & 0xFF) / 255.0
                    return ParsedColorValue(red: r, green: g, blue: b, alpha: 1.0)
                } else {
                    let r = Double((value >> 24) & 0xFF) / 255.0
                    let g = Double((value >> 16) & 0xFF) / 255.0
                    let b = Double((value >> 8) & 0xFF) / 255.0
                    let a = Double(value & 0xFF) / 255.0
                    return ParsedColorValue(red: r, green: g, blue: b, alpha: a)
                }
            }
            return nil
        }

        // rgb(r, g, b) or rgba(r, g, b, a)
        let lower = s.lowercased()
        if lower.hasPrefix("rgb(") || lower.hasPrefix("rgba("), lower.hasSuffix(")") {
            guard let open = lower.firstIndex(of: "("), let close = lower.lastIndex(of: ")") else { return nil }
            let inner = lower[lower.index(after: open)..<close]
            let parts = inner.split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) }
            guard parts.count == 3 || parts.count == 4,
                  let r = Double(parts[0]), let g = Double(parts[1]), let b = Double(parts[2]),
                  r >= 0, r <= 255, g >= 0, g <= 255, b >= 0, b <= 255 else {
                return nil
            }
            let a = (parts.count == 4 ? (Double(parts[3]) ?? 1.0) : 1.0)
            return ParsedColorValue(red: r / 255.0, green: g / 255.0, blue: b / 255.0, alpha: max(0, min(1, a)))
        }

        // hsl(h, s%, l%) or hsla(h, s%, l%, a)
        if lower.hasPrefix("hsl(") || lower.hasPrefix("hsla("), lower.hasSuffix(")") {
            guard let open = lower.firstIndex(of: "("), let close = lower.lastIndex(of: ")") else { return nil }
            let inner = lower[lower.index(after: open)..<close]
            let parts = inner.split(separator: ",").map {
                $0.trimmingCharacters(in: .whitespaces).replacingOccurrences(of: "%", with: "")
            }
            guard parts.count == 3 || parts.count == 4,
                  let hRaw = Double(parts[0]),
                  let sRaw = Double(parts[1]),
                  let lRaw = Double(parts[2]) else { return nil }
            let h = ((hRaw.truncatingRemainder(dividingBy: 360)) + 360).truncatingRemainder(dividingBy: 360) / 360.0
            let sat = max(0, min(1, sRaw / 100.0))
            let light = max(0, min(1, lRaw / 100.0))
            let a = (parts.count == 4 ? (Double(parts[3]) ?? 1.0) : 1.0)
            let (r, g, b) = hslToRGB(h: h, s: sat, l: light)
            return ParsedColorValue(red: r, green: g, blue: b, alpha: max(0, min(1, a)))
        }

        return nil
    }

    private static func hslToRGB(h: Double, s: Double, l: Double) -> (Double, Double, Double) {
        if s == 0 { return (l, l, l) }
        let q = l < 0.5 ? l * (1 + s) : l + s - l * s
        let p = 2 * l - q
        func hue2rgb(_ tRaw: Double) -> Double {
            var t = tRaw
            if t < 0 { t += 1 }
            if t > 1 { t -= 1 }
            if t < 1.0 / 6.0 { return p + (q - p) * 6 * t }
            if t < 1.0 / 2.0 { return q }
            if t < 2.0 / 3.0 { return p + (q - p) * (2.0 / 3.0 - t) * 6 }
            return p
        }
        return (hue2rgb(h + 1.0 / 3.0), hue2rgb(h), hue2rgb(h - 1.0 / 3.0))
    }
}

struct ClipboardItem: Identifiable, Equatable {
    let id: UUID
    let kind: ClipboardItemKind
    let textContent: String?
    let fileURL: URL?
    let imageData: Data?
    let createdAt: Date
    var isPinned: Bool

    var parsedColor: ParsedColorValue? {
        guard kind == .color, let text = textContent else { return nil }
        return ParsedColorValue.parse(text)
    }

    var previewTitle: String {
        switch kind {
        case .text:
            return (textContent ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        case .url:
            return textContent ?? "Link"
        case .color:
            if let parsed = parsedColor {
                return "\(parsed.hexString)  ·  \(parsed.rgbString)"
            }
            return textContent ?? "Color"
        case .image:
            if let data = imageData, let img = NSImage(data: data) {
                return "Image (\(Int(img.size.width))×\(Int(img.size.height)))"
            }
            return "Copied Image"
        case .file:
            return fileURL?.lastPathComponent ?? textContent ?? "File"
        }
    }

    var relativeTime: String {
        let formatter = RelativeDateTimeFormatter()
        formatter.unitsStyle = .abbreviated
        return formatter.localizedString(for: createdAt, relativeTo: Date())
    }

    static func == (lhs: ClipboardItem, rhs: ClipboardItem) -> Bool {
        lhs.id == rhs.id && lhs.isPinned == rhs.isPinned && lhs.createdAt == rhs.createdAt
    }
}

struct StoredClipboardItem: Codable {
    let id: UUID
    let kind: ClipboardItemKind
    let textContent: String?
    let filePath: String?
    let imageFileName: String?
    let createdAt: Date
    let isPinned: Bool
}
