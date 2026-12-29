import AppKit
import Combine
import CoreGraphics
import Foundation
import SwiftUI

enum AppCategory: String, CaseIterable, Codable, Identifiable {
    case coding = "Coding"
    case browsing = "Browsing"
    case communication = "Communication"
    case media = "Media"
    case productivity = "Productivity"
    case design = "Design"
    case other = "Other"

    var id: String { rawValue }

    var icon: String {
        switch self {
        case .coding: return "chevron.left.forwardslash.chevron.right"
        case .browsing: return "globe"
        case .communication: return "bubble.left.and.bubble.right.fill"
        case .media: return "play.rectangle.fill"
        case .productivity: return "doc.text.fill"
        case .design: return "paintbrush.pointed.fill"
        case .other: return "square.grid.2x2.fill"
        }
    }

    var color: Color {
        switch self {
        case .coding: return .cyan
        case .browsing: return .blue
        case .communication: return .green
        case .media: return .pink
        case .productivity: return .orange
        case .design: return .purple
        case .other: return .gray
        }
    }

    static func classify(bundleID: String, appName: String) -> AppCategory {
        let id = bundleID.lowercased()
        let name = appName.lowercased()

        let codingTokens = ["xcode", "vscode", "visual studio", "cursor", "terminal", "iterm", "warp", "ghostty", "jetbrains", "intellij", "pycharm", "webstorm", "sublime", "github", "docker", "postman", "antigravity", "zed", "nova", "alacritty", "kitty"]
        if codingTokens.contains(where: { id.contains($0) || name.contains($0) }) { return .coding }

        let browserTokens = ["safari", "chrome", "arc", "firefox", "brave", "edge", "opera", "vivaldi", "orion", "dia", "zen"]
        if browserTokens.contains(where: { id.contains($0) || name.contains($0) }) { return .browsing }

        let commTokens = ["slack", "discord", "messages", "mail", "whatsapp", "telegram", "wechat", "weixin", "zoom", "teams", "facetime", "skype", "signal", "messenger", "spark", "line"]
        if commTokens.contains(where: { id.contains($0) || name.contains($0) }) { return .communication }

        let mediaTokens = ["music", "spotify", "tv", "photos", "vlc", "quicktime", "podcasts", "iina", "netflix", "youtube", "plex", "infuse", "books"]
        if mediaTokens.contains(where: { id.contains($0) || name.contains($0) }) { return .media }

        let designTokens = ["figma", "sketch", "photoshop", "illustrator", "aftereffects", "premiere", "finalcut", "logic", "blender", "canva", "pixelmator", "affinity", "davinci", "procreate"]
        if designTokens.contains(where: { id.contains($0) || name.contains($0) }) { return .design }

        let prodTokens = ["notes", "notion", "obsidian", "pages", "numbers", "keynote", "word", "excel", "powerpoint", "calendar", "reminders", "preview", "finder", "linear", "todoist", "things", "bear", "craft", "raycast"]
        if prodTokens.contains(where: { id.contains($0) || name.contains($0) }) { return .productivity }

        return .other
    }
}

struct AppUsageEntry: Codable, Identifiable, Equatable {
    let bundleID: String
    var appName: String
    var category: AppCategory
    var seconds: TimeInterval
    var appPath: String?

    var id: String { bundleID }
}

struct DailyUsageRecord: Codable {
    let dateKey: String // yyyy-MM-dd
    var apps: [String: AppUsageEntry] // keyed by bundleID

    var totalSeconds: TimeInterval {
        apps.values.reduce(0) { $0 + $1.seconds }
    }
}

struct DayChartPoint: Identifiable {
    let id: String
    let dateKey: String
    let shortWeekday: String
    let totalSeconds: TimeInterval
    let isToday: Bool
}

struct CategoryBreakdown: Identifiable {
    let category: AppCategory
    let seconds: TimeInterval
    let fraction: Double
    var id: AppCategory { category }
}

final class ScreenTimeService: ObservableObject {
    @Published private(set) var todayRecord: DailyUsageRecord
    @Published private(set) var weeklyRecords: [DailyUsageRecord] = []
    @Published private(set) var activeAppName: String = "macOS"
    @Published private(set) var activeAppCategory: AppCategory = .other

    private let storageDir: URL
    private var tickTimer: Timer?
    private var activationObserver: NSObjectProtocol?
    private var ticksSinceSave: Int = 0
    private var iconCache: [String: NSImage] = [:]

    init() {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        storageDir = base.appendingPathComponent("NotchFlow/ScreenTime", isDirectory: true)
        try? FileManager.default.createDirectory(at: storageDir, withIntermediateDirectories: true)

        let todayKey = Self.dateKey(for: Date())
        self.todayRecord = Self.loadRecord(for: todayKey, in: storageDir)
            ?? DailyUsageRecord(dateKey: todayKey, apps: [:])

        loadWeeklyRecords()
        updateActiveAppSnapshot()
        startTracking()
    }

    deinit {
        tickTimer?.invalidate()
        if let observer = activationObserver {
            NSWorkspace.shared.notificationCenter.removeObserver(observer)
        }
        saveToday()
    }

    func flushToDisk() {
        saveToday()
    }

    func resetToday() {
        let key = Self.dateKey(for: Date())
        todayRecord = DailyUsageRecord(dateKey: key, apps: [:])
        saveToday()
        loadWeeklyRecords()
    }

    func appIcon(for entry: AppUsageEntry) -> NSImage {
        if let cached = iconCache[entry.bundleID] {
            return cached
        }
        let icon: NSImage
        if let path = entry.appPath, FileManager.default.fileExists(atPath: path) {
            icon = NSWorkspace.shared.icon(forFile: path)
        } else if let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: entry.bundleID) {
            icon = NSWorkspace.shared.icon(forFile: url.path)
        } else {
            icon = NSImage(systemSymbolName: entry.category.icon, accessibilityDescription: entry.appName)
                ?? NSImage()
        }
        iconCache[entry.bundleID] = icon
        return icon
    }

    // MARK: - Aggregations

    func appsBreakdown(weekly: Bool) -> [AppUsageEntry] {
        let sourceRecords = weekly ? weeklyRecords : [todayRecord]
        var merged: [String: AppUsageEntry] = [:]
        for record in sourceRecords {
            for (bundleID, entry) in record.apps {
                if var existing = merged[bundleID] {
                    existing.seconds += entry.seconds
                    if existing.appPath == nil { existing.appPath = entry.appPath }
                    merged[bundleID] = existing
                } else {
                    merged[bundleID] = entry
                }
            }
        }
        return merged.values.sorted { $0.seconds > $1.seconds }
    }

    func categoriesBreakdown(weekly: Bool) -> [CategoryBreakdown] {
        let apps = appsBreakdown(weekly: weekly)
        let total = max(1, apps.reduce(0) { $0 + $1.seconds })
        var totals: [AppCategory: TimeInterval] = [:]
        for app in apps {
            totals[app.category, default: 0] += app.seconds
        }
        return totals
            .filter { $0.value > 0 }
            .map { CategoryBreakdown(category: $0.key, seconds: $0.value, fraction: $0.value / total) }
            .sorted { $0.seconds > $1.seconds }
    }

    func totalDuration(weekly: Bool) -> TimeInterval {
        if weekly {
            return weeklyRecords.reduce(0) { $0 + $1.totalSeconds }
        }
        return todayRecord.totalSeconds
    }

    func weeklyChartPoints() -> [DayChartPoint] {
        let calendar = Calendar.current
        let today = Date()
        let todayKey = Self.dateKey(for: today)
        let recordByKey = Dictionary(uniqueKeysWithValues: weeklyRecords.map { ($0.dateKey, $0) })

        let weekdayFormatter = DateFormatter()
        weekdayFormatter.dateFormat = "EEE"

        return (0..<7).reversed().compactMap { offset -> DayChartPoint? in
            guard let date = calendar.date(byAdding: .day, value: -offset, to: today) else { return nil }
            let key = Self.dateKey(for: date)
            let secs = (key == todayKey) ? todayRecord.totalSeconds : (recordByKey[key]?.totalSeconds ?? 0)
            return DayChartPoint(
                id: key,
                dateKey: key,
                shortWeekday: weekdayFormatter.string(from: date),
                totalSeconds: secs,
                isToday: key == todayKey
            )
        }
    }

    // MARK: - Tracking Loop

    private func startTracking() {
        activationObserver = NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didActivateApplicationNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            self?.updateActiveAppSnapshot()
        }

        tickTimer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { [weak self] _ in
            self?.recordTick()
        }
    }

    private func updateActiveAppSnapshot() {
        guard let front = NSWorkspace.shared.frontmostApplication else { return }
        let name = front.localizedName ?? "Unknown"
        let bundleID = front.bundleIdentifier ?? name
        activeAppName = name
        activeAppCategory = AppCategory.classify(bundleID: bundleID, appName: name)
    }

    private func recordTick() {
        // Pause counting if user has been idle > 2 minutes
        let anyInput = CGEventType(rawValue: ~0) ?? .null
        let idleSeconds = CGEventSource.secondsSinceLastEventType(.combinedSessionState, eventType: anyInput)
        guard idleSeconds < 120 else { return }

        // Handle midnight rollover cleanly
        let currentKey = Self.dateKey(for: Date())
        if currentKey != todayRecord.dateKey {
            saveToday()
            todayRecord = Self.loadRecord(for: currentKey, in: storageDir)
                ?? DailyUsageRecord(dateKey: currentKey, apps: [:])
            loadWeeklyRecords()
        }

        guard let front = NSWorkspace.shared.frontmostApplication else { return }
        let name = front.localizedName ?? "Unknown"
        let bundleID = front.bundleIdentifier ?? name
        let appPath = front.bundleURL?.path
        let category = AppCategory.classify(bundleID: bundleID, appName: name)

        activeAppName = name
        activeAppCategory = category

        if var existing = todayRecord.apps[bundleID] {
            existing.seconds += 1.0
            existing.appName = name
            if existing.appPath == nil { existing.appPath = appPath }
            todayRecord.apps[bundleID] = existing
        } else {
            todayRecord.apps[bundleID] = AppUsageEntry(
                bundleID: bundleID,
                appName: name,
                category: category,
                seconds: 1.0,
                appPath: appPath
            )
        }

        // Keep weeklyRecords today entry synced
        if let idx = weeklyRecords.firstIndex(where: { $0.dateKey == currentKey }) {
            weeklyRecords[idx] = todayRecord
        } else {
            weeklyRecords.append(todayRecord)
        }

        ticksSinceSave += 1
        if ticksSinceSave >= 15 {
            ticksSinceSave = 0
            saveToday()
        }
    }

    // MARK: - Persistence

    private func loadWeeklyRecords() {
        let calendar = Calendar.current
        let today = Date()
        let todayKey = Self.dateKey(for: today)

        var loaded: [DailyUsageRecord] = []
        for offset in (0..<7).reversed() {
            guard let date = calendar.date(byAdding: .day, value: -offset, to: today) else { continue }
            let key = Self.dateKey(for: date)
            if key == todayKey {
                loaded.append(todayRecord)
            } else if let rec = Self.loadRecord(for: key, in: storageDir) {
                loaded.append(rec)
            } else {
                loaded.append(DailyUsageRecord(dateKey: key, apps: [:]))
            }
        }
        weeklyRecords = loaded
    }

    private func saveToday() {
        let url = storageDir.appendingPathComponent("\(todayRecord.dateKey).json")
        if let data = try? JSONEncoder().encode(todayRecord) {
            try? data.write(to: url, options: .atomic)
        }
    }

    private static func loadRecord(for dateKey: String, in dir: URL) -> DailyUsageRecord? {
        let url = dir.appendingPathComponent("\(dateKey).json")
        guard let data = try? Data(contentsOf: url) else { return nil }
        return try? JSONDecoder().decode(DailyUsageRecord.self, from: data)
    }

    private static func dateKey(for date: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter.string(from: date)
    }

    static func formatDuration(_ seconds: TimeInterval) -> String {
        let total = max(0, Int(seconds))
        let hours = total / 3600
        let minutes = (total % 3600) / 60
        let secs = total % 60
        if hours > 0 {
            return "\(hours)h \(minutes)m"
        } else if minutes > 0 {
            return "\(minutes)m \(secs)s"
        } else {
            return "\(secs)s"
        }
    }
}
