import Combine
import Foundation
import SwiftUI

enum LEDColorTheme: String, CaseIterable, Identifiable {
    case neonPink = "Neon Pink"
    case cyberCyan = "Cyber Cyan"
    case matrixGreen = "Matrix Green"
    case warmAmber = "Warm Amber"
    case electricPurple = "Electric Purple"

    var id: String { rawValue }

    var color: Color {
        switch self {
        case .neonPink: return Color(red: 1.0, green: 0.24, blue: 0.56)
        case .cyberCyan: return Color(red: 0.14, green: 0.88, blue: 1.0)
        case .matrixGreen: return Color(red: 0.22, green: 0.96, blue: 0.48)
        case .warmAmber: return Color(red: 1.0, green: 0.68, blue: 0.16)
        case .electricPurple: return Color(red: 0.72, green: 0.42, blue: 1.0)
        }
    }
}

enum LEDScrollSpeed: String, CaseIterable, Identifiable {
    case slow = "Slow"
    case normal = "Normal"
    case fast = "Fast"

    var id: String { rawValue }

    var pointsPerSecond: Double {
        switch self {
        case .slow: return 34
        case .normal: return 56
        case .fast: return 86
        }
    }
}

final class LEDBannerService: ObservableObject {
    @Published var isEnabled: Bool {
        didSet { UserDefaults.standard.set(isEnabled, forKey: "notchflow.led.enabled") }
    }
    @Published var message: String {
        didSet { UserDefaults.standard.set(message, forKey: "notchflow.led.message") }
    }
    @Published var theme: LEDColorTheme {
        didSet { UserDefaults.standard.set(theme.rawValue, forKey: "notchflow.led.theme") }
    }
    @Published var speed: LEDScrollSpeed {
        didSet { UserDefaults.standard.set(speed.rawValue, forKey: "notchflow.led.speed") }
    }

    static let presets: [String] = [
        "On a call 📞",
        "Deep Focus ⚡",
        "Back in 5 ☕",
        "Do Not Disturb 🔕",
        "Recording Screen 🎥",
        "Coding Mode 💻"
    ]

    init() {
        isEnabled = UserDefaults.standard.bool(forKey: "notchflow.led.enabled")
        message = UserDefaults.standard.string(forKey: "notchflow.led.message") ?? "On a call 📞"
        if let rawTheme = UserDefaults.standard.string(forKey: "notchflow.led.theme"),
           let parsedTheme = LEDColorTheme(rawValue: rawTheme) {
            theme = parsedTheme
        } else {
            theme = .cyberCyan
        }
        if let rawSpeed = UserDefaults.standard.string(forKey: "notchflow.led.speed"),
           let parsedSpeed = LEDScrollSpeed(rawValue: rawSpeed) {
            speed = parsedSpeed
        } else {
            speed = .normal
        }
    }

    func applyPreset(_ text: String) {
        message = text
        isEnabled = true
    }
}
