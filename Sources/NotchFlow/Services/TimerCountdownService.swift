import AppKit
import Combine
import Foundation
import SwiftUI

enum TimerPresetColor: String, CaseIterable, Codable, Identifiable {
    case coral = "Coral"
    case cyan = "Cyan"
    case mint = "Mint"
    case purple = "Purple"
    case amber = "Amber"

    var id: String { rawValue }

    var color: Color {
        switch self {
        case .coral: return Color(red: 1.0, green: 0.36, blue: 0.44)
        case .cyan: return .cyan
        case .mint: return .mint
        case .purple: return .purple
        case .amber: return .orange
        }
    }
}

enum PomodoroPhase: String, Codable {
    case focus = "Focus"
    case shortBreak = "Short Break"
    case longBreak = "Long Break"

    var durationSeconds: TimeInterval {
        switch self {
        case .focus: return 25 * 60
        case .shortBreak: return 5 * 60
        case .longBreak: return 15 * 60
        }
    }

    var accentColor: TimerPresetColor {
        switch self {
        case .focus: return .coral
        case .shortBreak: return .mint
        case .longBreak: return .cyan
        }
    }
}

struct FocusTimer: Identifiable, Codable, Equatable {
    let id: UUID
    var label: String
    var totalDuration: TimeInterval
    var remainingSeconds: TimeInterval
    var isRunning: Bool
    var endDate: Date?
    var color: TimerPresetColor
    var isPomodoro: Bool
    var pomodoroPhase: PomodoroPhase?
    var pomodoroCycle: Int

    var progress: Double {
        guard totalDuration > 0 else { return 0 }
        return max(0, min(1, 1.0 - (remainingSeconds / totalDuration)))
    }

    var formattedRemaining: String {
        let secs = max(0, Int(ceil(remainingSeconds)))
        let h = secs / 3600
        let m = (secs % 3600) / 60
        let s = secs % 60
        if h > 0 {
            return String(format: "%d:%02d:%02d", h, m, s)
        }
        return String(format: "%02d:%02d", m, s)
    }
}

struct CountdownEvent: Identifiable, Codable, Equatable {
    let id: UUID
    var title: String
    var emoji: String
    var targetDate: Date
    var color: TimerPresetColor
    var isPinnedToNotch: Bool

    var daysLeft: Int {
        let cal = Calendar.current
        let startToday = cal.startOfDay(for: Date())
        let startTarget = cal.startOfDay(for: targetDate)
        return cal.dateComponents([.day], from: startToday, to: startTarget).day ?? 0
    }

    var daysLabel: String {
        let d = daysLeft
        if d == 0 { return "Today!" }
        if d == 1 { return "1 day left" }
        if d > 1 { return "\(d) days left" }
        let past = abs(d)
        return past == 1 ? "1 day ago" : "\(past) days ago"
    }

    var shortBadge: String {
        let d = daysLeft
        if d == 0 { return "Today" }
        if d > 0 { return "\(d)d" }
        return "+\(abs(d))d"
    }
}

struct TimerAlertEvent: Equatable {
    let id = UUID()
    let title: String
    let subtitle: String
    let color: Color
}

final class TimerCountdownService: ObservableObject {
    @Published private(set) var timers: [FocusTimer] = []
    @Published private(set) var events: [CountdownEvent] = []
    @Published var activeTimerCycleIndex: Int = 0
    @Published var lastCompletedAlert: TimerAlertEvent?

    private var tickTimer: Timer?
    private var cycleCounter: Int = 0
    private let storageDir: URL
    private let eventsURL: URL

    init() {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        storageDir = base.appendingPathComponent("NotchFlow", isDirectory: true)
        eventsURL = storageDir.appendingPathComponent("countdown_events.json")
        try? FileManager.default.createDirectory(at: storageDir, withIntermediateDirectories: true)

        loadEvents()
        startTicker()
    }

    deinit {
        tickTimer?.invalidate()
    }

    var runningTimers: [FocusTimer] {
        timers.filter { $0.isRunning }
    }

    var displayedNotchTimer: FocusTimer? {
        let active = runningTimers
        guard !active.isEmpty else { return nil }
        return active[activeTimerCycleIndex % active.count]
    }

    var pinnedNotchEvent: CountdownEvent? {
        events
            .filter { $0.isPinnedToNotch }
            .sorted { abs($0.daysLeft) < abs($1.daysLeft) }
            .first
    }

    var activePomodoro: FocusTimer? {
        timers.first { $0.isPomodoro }
    }

    // MARK: - Timers & Pomodoro

    func startPomodoro(phase: PomodoroPhase = .focus, cycle: Int = 1) {
        // Replace existing Pomodoro if one exists so user doesn't stack duplicates unintentionally
        timers.removeAll { $0.isPomodoro }
        let dur = phase.durationSeconds
        let timer = FocusTimer(
            id: UUID(),
            label: "Pomodoro · \(phase.rawValue)",
            totalDuration: dur,
            remainingSeconds: dur,
            isRunning: true,
            endDate: Date().addingTimeInterval(dur),
            color: phase.accentColor,
            isPomodoro: true,
            pomodoroPhase: phase,
            pomodoroCycle: cycle
        )
        timers.insert(timer, at: 0)
    }

    func nextRandomColor() -> TimerPresetColor {
        let lastColor = timers.first?.color
        let candidates = TimerPresetColor.allCases.filter { $0 != lastColor }
        return candidates.randomElement() ?? TimerPresetColor.allCases.randomElement() ?? .cyan
    }

    /// Starts (or replaces) a Pomodoro timer with any user-dialed duration (1...60 minutes) and a random accent color.
    func startPomodoro(minutes: Int, cycle: Int = 1) {
        let clamped = max(1, min(60, minutes))
        let chosenColor = nextRandomColor()
        timers.removeAll { $0.isPomodoro }
        let dur = TimeInterval(clamped * 60)
        let phase: PomodoroPhase = clamped <= 10 ? .shortBreak : .focus
        let label = clamped == 25 ? "Pomodoro · Focus" : "Pomodoro · \(clamped)m"
        let timer = FocusTimer(
            id: UUID(),
            label: label,
            totalDuration: dur,
            remainingSeconds: dur,
            isRunning: true,
            endDate: Date().addingTimeInterval(dur),
            color: chosenColor,
            isPomodoro: true,
            pomodoroPhase: phase,
            pomodoroCycle: cycle
        )
        timers.insert(timer, at: 0)
    }

    /// Updates an already-active Pomodoro timer when the user holds & drags the circular clock bar.
    func adjustActivePomodoro(minutes: Int) {
        let clamped = max(1, min(60, minutes))
        guard let idx = timers.firstIndex(where: { $0.isPomodoro }) else { return }
        let dur = TimeInterval(clamped * 60)
        let wasRunning = timers[idx].isRunning
        let phase: PomodoroPhase = clamped <= 10 ? .shortBreak : .focus
        timers[idx].label = clamped == 25 ? "Pomodoro · Focus" : "Pomodoro · \(clamped)m"
        timers[idx].totalDuration = dur
        timers[idx].remainingSeconds = dur
        timers[idx].pomodoroPhase = phase
        timers[idx].endDate = wasRunning ? Date().addingTimeInterval(dur) : nil
    }

    func addTimer(label: String, minutes: Int, seconds: Int = 0, color: TimerPresetColor = .cyan) {
        let total = TimeInterval(max(5, minutes * 60 + seconds))
        let cleanLabel = label.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            ? "\(minutes)m Timer"
            : label.trimmingCharacters(in: .whitespacesAndNewlines)

        let timer = FocusTimer(
            id: UUID(),
            label: cleanLabel,
            totalDuration: total,
            remainingSeconds: total,
            isRunning: true,
            endDate: Date().addingTimeInterval(total),
            color: color,
            isPomodoro: false,
            pomodoroPhase: nil,
            pomodoroCycle: 0
        )
        timers.insert(timer, at: 0)
    }

    func toggleTimer(_ id: UUID) {
        guard let idx = timers.firstIndex(where: { $0.id == id }) else { return }
        if timers[idx].isRunning {
            if let end = timers[idx].endDate {
                timers[idx].remainingSeconds = max(0, end.timeIntervalSinceNow)
            }
            timers[idx].isRunning = false
            timers[idx].endDate = nil
        } else {
            let rem = timers[idx].remainingSeconds > 0 ? timers[idx].remainingSeconds : timers[idx].totalDuration
            timers[idx].remainingSeconds = rem
            timers[idx].endDate = Date().addingTimeInterval(rem)
            timers[idx].isRunning = true
        }
    }

    func resetTimer(_ id: UUID) {
        guard let idx = timers.firstIndex(where: { $0.id == id }) else { return }
        timers[idx].remainingSeconds = timers[idx].totalDuration
        timers[idx].isRunning = false
        timers[idx].endDate = nil
    }

    func removeTimer(_ id: UUID) {
        timers.removeAll { $0.id == id }
    }

    func dismissAlert() {
        lastCompletedAlert = nil
    }

    // MARK: - "Days Left" Special Event Countdowns

    func addEvent(title: String, emoji: String, targetDate: Date, color: TimerPresetColor, pinToNotch: Bool = false) {
        let cleanTitle = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleanTitle.isEmpty else { return }
        let cleanEmoji = emoji.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "🎯" : emoji

        if pinToNotch {
            for i in events.indices {
                events[i].isPinnedToNotch = false
            }
        }

        let newEvent = CountdownEvent(
            id: UUID(),
            title: cleanTitle,
            emoji: cleanEmoji,
            targetDate: targetDate,
            color: color,
            isPinnedToNotch: pinToNotch
        )
        events.append(newEvent)
        sortAndSaveEvents()
    }

    func togglePinEvent(_ id: UUID) {
        guard let idx = events.firstIndex(where: { $0.id == id }) else { return }
        let newPin = !events[idx].isPinnedToNotch
        for i in events.indices {
            events[i].isPinnedToNotch = false
        }
        events[idx].isPinnedToNotch = newPin
        sortAndSaveEvents()
    }

    func deleteEvent(_ id: UUID) {
        events.removeAll { $0.id == id }
        sortAndSaveEvents()
    }

    // MARK: - Ticker

    private func startTicker() {
        tickTimer = Timer.scheduledTimer(withTimeInterval: 0.5, repeats: true) { [weak self] _ in
            self?.tick()
        }
    }

    private func tick() {
        let now = Date()
        var completedIndices: [Int] = []

        for i in timers.indices where timers[i].isRunning {
            guard let end = timers[i].endDate else { continue }
            let rem = end.timeIntervalSince(now)
            if rem <= 0 {
                timers[i].remainingSeconds = 0
                timers[i].isRunning = false
                timers[i].endDate = nil
                completedIndices.append(i)
            } else {
                timers[i].remainingSeconds = rem
            }
        }

        for idx in completedIndices.reversed() {
            let finished = timers[idx]
            NSSound(named: NSSound.Name("Glass"))?.play()

            if finished.isPomodoro, let phase = finished.pomodoroPhase {
                let nextPhase: PomodoroPhase
                let nextCycle: Int
                if phase == .focus {
                    nextPhase = (finished.pomodoroCycle % 4 == 0) ? .longBreak : .shortBreak
                    nextCycle = finished.pomodoroCycle
                } else {
                    nextPhase = .focus
                    nextCycle = finished.pomodoroCycle + 1
                }

                lastCompletedAlert = TimerAlertEvent(
                    title: "\(phase.rawValue) Complete!",
                    subtitle: "Next up: \(nextPhase.rawValue) (\(Int(nextPhase.durationSeconds / 60))m)",
                    color: finished.color.color
                )
                // Queue next Pomodoro phase paused so user starts when ready
                timers[idx] = FocusTimer(
                    id: finished.id,
                    label: "Pomodoro · \(nextPhase.rawValue)",
                    totalDuration: nextPhase.durationSeconds,
                    remainingSeconds: nextPhase.durationSeconds,
                    isRunning: false,
                    endDate: nil,
                    color: nextPhase.accentColor,
                    isPomodoro: true,
                    pomodoroPhase: nextPhase,
                    pomodoroCycle: nextCycle
                )
            } else {
                lastCompletedAlert = TimerAlertEvent(
                    title: "Timer Complete!",
                    subtitle: finished.label,
                    color: finished.color.color
                )
            }
        }

        // Cycle displayed timer beside notch every 4 seconds when multiple are running
        cycleCounter += 1
        if cycleCounter >= 8 {
            cycleCounter = 0
            if runningTimers.count > 1 {
                activeTimerCycleIndex = (activeTimerCycleIndex + 1) % runningTimers.count
            }
        }
    }

    private func loadEvents() {
        guard let data = try? Data(contentsOf: eventsURL),
              let decoded = try? JSONDecoder().decode([CountdownEvent].self, from: data) else {
            return
        }
        events = decoded.sorted { $0.targetDate < $1.targetDate }
    }

    private func sortAndSaveEvents() {
        events.sort { $0.targetDate < $1.targetDate }
        if let data = try? JSONEncoder().encode(events) {
            try? data.write(to: eventsURL, options: .atomic)
        }
    }
}
