import AppKit
import SwiftUI

enum FocusSubMode: String, CaseIterable, Identifiable {
    case timers = "Timers & Pomodoro"
    case events = "Days Left"
    case led = "LED Banner"

    var id: String { rawValue }

    var icon: String {
        switch self {
        case .timers: return "timer"
        case .events: return "calendar.badge.clock"
        case .led: return "sparkles.rectangle.stack.fill"
        }
    }
}

struct FocusHubView: View {
    @ObservedObject var timerService: TimerCountdownService
    @ObservedObject var ledService: LEDBannerService
    @Binding var subMode: FocusSubMode

    @Namespace private var modeNS

    // Circular Pomodoro clock dial (default 25 minutes)
    @State private var pomodoroMinutes: Int = 25
    @State private var isScrubbingPomodoro: Bool = false

    // New Days-Left event inputs (random futuristic accent color auto-assigned)
    @State private var eventTitle: String = ""
    @State private var eventEmoji: String = "✈️"
    @State private var eventDate: Date = Calendar.current.date(byAdding: .day, value: 14, to: Date()) ?? Date()
    @State private var pinNewEventToNotch: Bool = true

    private let quickEmojis = ["✈️", "🎂", "🎓", "🚀", "🎉", "❤️", "🏖️", "🎯"]

    var body: some View {
        VStack(spacing: 10) {
            // Unified Liquid Glass sub-mode switcher
            HStack {
                HStack(spacing: 2) {
                    ForEach(FocusSubMode.allCases) { mode in
                        let isSelected = (subMode == mode)
                        Button(action: {
                            withAnimation(NotchSpring.snappy) {
                                subMode = mode
                            }
                        }) {
                            HStack(spacing: 5) {
                                Image(systemName: mode.icon)
                                    .font(.system(size: 10, weight: .semibold))
                                    .foregroundColor(isSelected ? .white : .white.opacity(0.55))
                                Text(mode.rawValue)
                                    .font(.system(size: 10.5, weight: isSelected ? .semibold : .medium, design: .rounded))

                                if mode == .timers && !timerService.runningTimers.isEmpty {
                                    Text("\(timerService.runningTimers.count)")
                                        .font(.system(size: 9, weight: .bold, design: .rounded))
                                        .padding(.horizontal, 4.5)
                                        .padding(.vertical, 0.5)
                                        .background(Color.white.opacity(0.16))
                                        .foregroundColor(.white)
                                        .clipShape(Capsule())
                                } else if mode == .led && ledService.isEnabled {
                                    Circle()
                                        .fill(ledService.theme.color)
                                        .frame(width: 5.5, height: 5.5)
                                        .shadow(color: ledService.theme.color.opacity(0.75), radius: 3)
                                }
                            }
                            .padding(.horizontal, 10)
                            .padding(.vertical, 4.5)
                            .foregroundColor(isSelected ? .white : .white.opacity(0.58))
                            .background {
                                if isSelected {
                                    Capsule()
                                        .fill(Color.white.opacity(0.15))
                                        .overlay(
                                            Capsule()
                                                .strokeBorder(
                                                    LinearGradient(
                                                        colors: [Color.white.opacity(0.32), Color.white.opacity(0.08)],
                                                        startPoint: .top,
                                                        endPoint: .bottom
                                                    ),
                                                    lineWidth: 0.85
                                                )
                                        )
                                        .matchedGeometryEffect(id: "focusSubPill", in: modeNS)
                                }
                            }
                        }
                        .buttonStyle(TactileSpringButtonStyle(scale: 0.96))
                    }
                }
                .padding(2.5)
                .background(
                    ZStack {
                        Capsule().fill(Color.black.opacity(0.32))
                        Capsule().fill(.ultraThinMaterial)
                    }
                )
                .overlay(
                    Capsule()
                        .strokeBorder(
                            LinearGradient(
                                colors: [Color.white.opacity(0.18), Color.white.opacity(0.05)],
                                startPoint: .top,
                                endPoint: .bottom
                            ),
                            lineWidth: 0.8
                        )
                )

                Spacer()
            }

            // Sub-mode content
            Group {
                switch subMode {
                case .timers:
                    timersBody
                        .transition(.liquidMorph)
                case .events:
                    eventsBody
                        .transition(.liquidMorph)
                case .led:
                    ledBannerBody
                        .transition(.liquidMorph)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .animation(NotchSpring.snappy, value: subMode)
        }
        .padding(.horizontal, 16)
        .padding(.bottom, 12)
        .padding(.top, 4)
    }

    // MARK: - 1. Timers & Pomodoro Body

    private var timersBody: some View {
        let activePomo = timerService.activePomodoro

        return HStack(spacing: 12) {
            // Left: Interactive Circular Pomodoro Clock Dial (default 25 min, hold & drag ring)
            VStack(spacing: 7) {
                HStack(spacing: 5) {
                    Image(systemName: "flame.fill")
                        .font(.system(size: 10.5))
                        .foregroundColor(.white.opacity(0.86))
                    Text("Pomodoro")
                        .font(.system(size: 11, weight: .semibold, design: .rounded))
                        .foregroundColor(.white.opacity(0.92))

                    Spacer()

                    if activePomo == nil && pomodoroMinutes != 25 {
                        Button(action: {
                            withAnimation(NotchSpring.snappy) {
                                pomodoroMinutes = 25
                            }
                        }) {
                            Text("25m")
                                .font(.system(size: 9.5, weight: .semibold, design: .monospaced))
                                .padding(.horizontal, 6.5)
                                .padding(.vertical, 2)
                                .background(Color.white.opacity(0.11))
                                .overlay(
                                    Capsule()
                                        .strokeBorder(Color.white.opacity(0.18), lineWidth: 0.7)
                                )
                                .foregroundColor(.white.opacity(0.85))
                                .clipShape(Capsule())
                        }
                        .buttonStyle(TactileSpringButtonStyle(scale: 0.93))
                        .help("Reset back to 25 minutes")
                    } else if let pomo = activePomo, pomo.isRunning && !isScrubbingPomodoro {
                        MetalBadge(text: "LIVE", preset: .gold, dotColor: pomo.color.color)
                    } else {
                        Text(isScrubbingPomodoro ? "\(pomodoroMinutes) min" : "Hold ring")
                            .font(.system(size: 9.5, weight: .medium, design: .rounded))
                            .foregroundColor(.white.opacity(isScrubbingPomodoro ? 0.85 : 0.44))
                    }
                }

                Spacer(minLength: 0)

                PomodoroRadialDial(
                    minutes: $pomodoroMinutes,
                    isScrubbing: $isScrubbingPomodoro,
                    activePomodoro: activePomo,
                    onCommitWhileActive: { updatedMinutes in
                        timerService.adjustActivePomodoro(minutes: updatedMinutes)
                    }
                )
                .frame(width: 170, height: 170)

                Spacer(minLength: 0)

                // Primary Pomodoro control row
                if let pomo = activePomo, !isScrubbingPomodoro {
                    HStack(spacing: 6) {
                        Button(action: { timerService.toggleTimer(pomo.id) }) {
                            HStack(spacing: 5) {
                                Image(systemName: pomo.isRunning ? "pause.fill" : "play.fill")
                                    .font(.system(size: 9.5, weight: .bold))
                                    .contentTransition(.symbolEffect(.replace))
                                Text(pomo.isRunning ? "Pause" : "Resume")
                                    .font(.system(size: 10.5, weight: .semibold, design: .rounded))
                            }
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 6.5)
                            .background(Color.white.opacity(pomo.isRunning ? 0.14 : 0.92))
                            .overlay(
                                Capsule()
                                    .strokeBorder(Color.white.opacity(pomo.isRunning ? 0.20 : 0.0), lineWidth: 0.75)
                            )
                            .foregroundColor(pomo.isRunning ? .white : .black)
                            .clipShape(Capsule())
                        }
                        .buttonStyle(TactileSpringButtonStyle(scale: 0.95))

                        Button(action: { timerService.resetTimer(pomo.id) }) {
                            Image(systemName: "arrow.counterclockwise")
                                .font(.system(size: 10, weight: .semibold))
                                .frame(width: 28, height: 28)
                                .background(Color.white.opacity(0.09))
                                .overlay(Circle().strokeBorder(Color.white.opacity(0.14), lineWidth: 0.7))
                                .foregroundColor(.white.opacity(0.84))
                                .clipShape(Circle())
                        }
                        .buttonStyle(TactileSpringButtonStyle(scale: 0.92))
                        .help("Reset Pomodoro")

                        Button(action: { timerService.removeTimer(pomo.id) }) {
                            Image(systemName: "xmark")
                                .font(.system(size: 9.5, weight: .bold))
                                .frame(width: 28, height: 28)
                                .background(Color.white.opacity(0.08))
                                .overlay(Circle().strokeBorder(Color.white.opacity(0.12), lineWidth: 0.7))
                                .foregroundColor(.white.opacity(0.68))
                                .clipShape(Circle())
                        }
                        .buttonStyle(TactileSpringButtonStyle(scale: 0.92))
                        .help("Clear Pomodoro")
                    }
                } else {
                    Button(action: {
                        timerService.startPomodoro(minutes: pomodoroMinutes)
                    }) {
                        MetalFx(preset: .gold, variant: .button, strength: 0.88, innerShadow: true) {
                            HStack(spacing: 5) {
                                Image(systemName: "play.fill")
                                    .font(.system(size: 9, weight: .bold))
                                Text("Start \(pomodoroMinutes)m Focus")
                                    .font(.system(size: 11, weight: .bold, design: .rounded))
                                    .contentTransition(.numericText())
                            }
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 6.5)
                            .foregroundColor(.black.opacity(0.92))
                        }
                        .contentShape(Capsule())
                    }
                    .buttonStyle(TactileSpringButtonStyle(scale: 0.95))
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
            .frame(width: 244)
            .frame(maxHeight: .infinity)
            .liquidGlassSurface(cornerRadius: 16, tint: .white, tintOpacity: 0.045)
            .borderBeam(
                size: .md,
                colorVariant: .sunset,
                strength: isScrubbingPomodoro ? 0.85 : 0.70,
                active: (activePomo?.isRunning == true) || isScrubbingPomodoro,
                cornerRadius: 19,
                duration: 4.8
            )

            // Right: Clean full-height Active Timers column (no bottom-right clutter)
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text("Active Timers")
                        .font(.system(size: 11, weight: .semibold, design: .rounded))
                        .foregroundColor(.white.opacity(0.88))
                    Spacer()
                    Text("STAYS LIVE BESIDE NOTCH")
                        .font(.system(size: 8.5, weight: .bold, design: .monospaced))
                        .tracking(0.8)
                        .foregroundColor(Color(red: 0.66, green: 0.88, blue: 1.0).opacity(0.46))
                }

                if timerService.timers.isEmpty {
                    VStack(spacing: 9) {
                        ZStack {
                            Circle()
                                .stroke(Color(red: 0.62, green: 0.88, blue: 1.0).opacity(0.24), style: StrokeStyle(lineWidth: 0.9, dash: [3, 4]))
                                .frame(width: 52, height: 52)
                            Circle()
                                .fill(Color.white.opacity(0.06))
                                .overlay(Circle().strokeBorder(Color(red: 0.74, green: 0.92, blue: 1.0).opacity(0.24), lineWidth: 0.8))
                                .frame(width: 38, height: 38)
                            Image(systemName: "timer")
                                .font(.system(size: 16, weight: .medium))
                                .foregroundColor(Color(red: 0.68, green: 0.90, blue: 1.0).opacity(0.76))
                        }
                        Text("No active timers")
                            .font(.system(size: 12, weight: .semibold, design: .rounded))
                            .foregroundColor(.white.opacity(0.86))
                        Text("Hold & drag the Pomodoro clock dial to pick any duration (1–60m). Each timer gets a fresh color automatically.")
                            .font(.system(size: 10.5))
                            .foregroundColor(.white.opacity(0.48))
                            .multilineTextAlignment(.center)
                            .padding(.horizontal, 24)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .liquidGlassSurface(cornerRadius: 15, tint: .cyan, tintOpacity: 0.035)
                } else {
                    ScrollView(.vertical, showsIndicators: false) {
                        LazyVStack(spacing: 7) {
                            ForEach(timerService.timers) { timer in
                                TimerRowCard(
                                    timer: timer,
                                    onToggle: { timerService.toggleTimer(timer.id) },
                                    onReset: { timerService.resetTimer(timer.id) },
                                    onDelete: { timerService.removeTimer(timer.id) }
                                )
                            }
                        }
                    }
                    .frame(maxHeight: .infinity)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }

    // MARK: - 2. Futuristic Apple-Style "Days Left" Spatial Countdowns

    private var eventsBody: some View {
        HStack(spacing: 12) {
            // Left: Sleek Futuristic Apple Countdown Composer
            VStack(alignment: .leading, spacing: 9) {
                HStack {
                    MetalText(
                        text: "NEW MILESTONE",
                        preset: .chromatic,
                        size: 9.5,
                        weight: .bold,
                        tracking: 1.3
                    )
                    Spacer()
                    MetalBadge(text: "HORIZON", preset: .silver)
                }

                // Orbital Emoji Emblem + Obsidian Capsule Event Title Field
                HStack(spacing: 7) {
                    ZStack {
                        Circle()
                            .fill(Color(red: 0.02, green: 0.035, blue: 0.07).opacity(0.68))
                            .overlay(
                                Circle()
                                    .strokeBorder(
                                        LinearGradient(
                                            colors: [Color(red: 0.72, green: 0.92, blue: 1.0).opacity(0.42), Color.white.opacity(0.08)],
                                            startPoint: .topLeading,
                                            endPoint: .bottomTrailing
                                        ),
                                        lineWidth: 0.85
                                    )
                            )
                            .frame(width: 32, height: 32)
                        Text(eventEmoji)
                            .font(.system(size: 16))
                    }

                    TextField("Event name (e.g. Japan Trip)", text: $eventTitle)
                        .textFieldStyle(.plain)
                        .font(.system(size: 11.5, weight: .medium, design: .rounded))
                        .foregroundColor(.white)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6.5)
                        .background(Color(red: 0.02, green: 0.035, blue: 0.07).opacity(0.58))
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
                }

                // Floating Apple Squircle Emoji Strip
                HStack(spacing: 4) {
                    ForEach(quickEmojis, id: \.self) { em in
                        let selected = (eventEmoji == em)
                        Button(action: {
                            withAnimation(NotchSpring.snappy) {
                                eventEmoji = em
                            }
                        }) {
                            Text(em)
                                .font(.system(size: 13))
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 4)
                                .background(
                                    selected
                                        ? Color(red: 0.56, green: 0.88, blue: 1.0).opacity(0.18)
                                        : Color.white.opacity(0.04)
                                )
                                .overlay(
                                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                                        .strokeBorder(
                                            selected
                                                ? Color(red: 0.72, green: 0.94, blue: 1.0).opacity(0.55)
                                                : Color.white.opacity(0.07),
                                            lineWidth: 0.75
                                        )
                                )
                                .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                                .contentShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                        }
                        .buttonStyle(TactileSpringButtonStyle(scale: 0.93))
                    }
                }

                // Target Date Capsule + Sleek Tactile Pin-to-Notch Pill (no old checkbox!)
                HStack(spacing: 6) {
                    HStack(spacing: 5) {
                        Text("DATE")
                            .font(.system(size: 8.5, weight: .bold, design: .monospaced))
                            .tracking(0.8)
                            .foregroundColor(Color(red: 0.66, green: 0.88, blue: 1.0).opacity(0.62))
                        DatePicker("", selection: $eventDate, displayedComponents: .date)
                            .labelsHidden()
                            .datePickerStyle(.field)
                            .colorScheme(.dark)
                            .scaleEffect(0.88, anchor: .leading)
                    }
                    .padding(.horizontal, 9)
                    .padding(.vertical, 3.5)
                    .background(Color(red: 0.02, green: 0.035, blue: 0.07).opacity(0.54))
                    .overlay(Capsule().strokeBorder(Color(red: 0.70, green: 0.90, blue: 1.0).opacity(0.18), lineWidth: 0.75))
                    .clipShape(Capsule())

                    Spacer(minLength: 0)

                    Button(action: {
                        withAnimation(NotchSpring.snappy) {
                            pinNewEventToNotch.toggle()
                        }
                    }) {
                        HStack(spacing: 4) {
                            Image(systemName: pinNewEventToNotch ? "pin.fill" : "pin")
                                .font(.system(size: 9, weight: .semibold))
                            Text("Pin")
                                .font(.system(size: 10, weight: .semibold, design: .rounded))
                        }
                        .padding(.horizontal, 9)
                        .padding(.vertical, 5.5)
                        .background(
                            pinNewEventToNotch
                                ? Color(red: 0.50, green: 0.86, blue: 1.0).opacity(0.18)
                                : Color.white.opacity(0.06)
                        )
                        .overlay(
                            Capsule()
                                .strokeBorder(
                                    pinNewEventToNotch
                                        ? Color(red: 0.68, green: 0.92, blue: 1.0).opacity(0.45)
                                        : Color.white.opacity(0.10),
                                    lineWidth: 0.75
                                )
                        )
                        .foregroundColor(pinNewEventToNotch ? Color(red: 0.78, green: 0.95, blue: 1.0) : .white.opacity(0.55))
                        .clipShape(Capsule())
                        .contentShape(Capsule())
                    }
                    .buttonStyle(TactileSpringButtonStyle(scale: 0.94))
                    .help("Pin countdown to collapsed notch")
                }

                Spacer(minLength: 0)

                // Liquid-Metal Chromatic Create Button
                let isDisabled = eventTitle.trimmingCharacters(in: .whitespaces).isEmpty
                Button(action: {
                    let randomColor = TimerPresetColor.allCases.randomElement() ?? .cyan
                    timerService.addEvent(
                        title: eventTitle,
                        emoji: eventEmoji,
                        targetDate: eventDate,
                        color: randomColor,
                        pinToNotch: pinNewEventToNotch
                    )
                    eventTitle = ""
                }) {
                    if isDisabled {
                        HStack(spacing: 5) {
                            Image(systemName: "plus")
                                .font(.system(size: 9.5, weight: .bold))
                            Text("Add Countdown")
                                .font(.system(size: 10.5, weight: .semibold, design: .rounded))
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 7)
                        .background(Color.white.opacity(0.07))
                        .overlay(Capsule().strokeBorder(Color.white.opacity(0.10), lineWidth: 0.7))
                        .foregroundColor(.white.opacity(0.36))
                        .clipShape(Capsule())
                    } else {
                        MetalFx(preset: .chromatic, variant: .button, strength: 0.88, innerShadow: true) {
                            HStack(spacing: 5) {
                                Image(systemName: "plus")
                                    .font(.system(size: 9.5, weight: .bold))
                                Text("Add Countdown")
                                    .font(.system(size: 10.5, weight: .bold, design: .rounded))
                            }
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 7)
                            .foregroundColor(.black.opacity(0.92))
                        }
                        .contentShape(Capsule())
                    }
                }
                .buttonStyle(TactileSpringButtonStyle(scale: 0.96))
                .disabled(isDisabled)
            }
            .padding(11)
            .frame(width: 266)
            .frame(maxHeight: .infinity)
            .liquidGlassSurface(cornerRadius: 16, tint: .cyan, tintOpacity: 0.045)

            // Right: Futuristic Apple Spatial Countdowns Column
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 6) {
                    Text("Days Left")
                        .font(.system(size: 11, weight: .semibold, design: .rounded))
                        .foregroundColor(.white.opacity(0.90))
                    MetalBadge(text: "\(timerService.events.count)", preset: .silver)
                    Spacer()
                    Text("PIN 1 TO PEEK ON NOTCH")
                        .font(.system(size: 8.5, weight: .bold, design: .monospaced))
                        .tracking(0.8)
                        .foregroundColor(Color(red: 0.66, green: 0.88, blue: 1.0).opacity(0.46))
                }

                if timerService.events.isEmpty {
                    VStack(spacing: 9) {
                        ZStack {
                            Circle()
                                .stroke(Color(red: 0.62, green: 0.88, blue: 1.0).opacity(0.24), style: StrokeStyle(lineWidth: 0.9, dash: [3, 4]))
                                .frame(width: 52, height: 52)
                            Circle()
                                .fill(Color.white.opacity(0.06))
                                .overlay(Circle().strokeBorder(Color(red: 0.74, green: 0.92, blue: 1.0).opacity(0.24), lineWidth: 0.8))
                                .frame(width: 38, height: 38)
                            Image(systemName: "calendar.badge.clock")
                                .font(.system(size: 16, weight: .medium))
                                .foregroundColor(Color(red: 0.68, green: 0.90, blue: 1.0).opacity(0.76))
                        }
                        Text("No milestones scheduled")
                            .font(.system(size: 12, weight: .semibold, design: .rounded))
                            .foregroundColor(.white.opacity(0.86))
                        Text("Track trips, launches, exams, or birthdays with Apple-style spatial countdown cards pinned right beside your notch.")
                            .font(.system(size: 10.5))
                            .foregroundColor(.white.opacity(0.48))
                            .multilineTextAlignment(.center)
                            .padding(.horizontal, 22)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .liquidGlassSurface(cornerRadius: 15, tint: .cyan, tintOpacity: 0.035)
                } else {
                    ScrollView(.vertical, showsIndicators: false) {
                        LazyVStack(spacing: 8) {
                            ForEach(Array(timerService.events.enumerated()), id: \.element.id) { idx, event in
                                CountdownEventCard(
                                    event: event,
                                    onTogglePin: { timerService.togglePinEvent(event.id) },
                                    onDelete: { timerService.deleteEvent(event.id) }
                                )
                                .staggeredEntrance(index: idx)
                            }
                        }
                        .padding(.vertical, 1)
                    }
                    .frame(maxHeight: .infinity)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }

    // MARK: - 3. Scrolling LED Status Banner Body

    private var ledBannerBody: some View {
        VStack(spacing: 10) {
            // Live Glowing LED Preview Strip
            ZStack {
                RoundedRectangle(cornerRadius: 13, style: .continuous)
                    .fill(Color.black.opacity(0.85))
                    .overlay(
                        RoundedRectangle(cornerRadius: 13, style: .continuous)
                            .strokeBorder(
                                ledService.isEnabled
                                    ? ledService.theme.color.opacity(0.45)
                                    : Color.white.opacity(0.14),
                                lineWidth: 1.0
                            )
                    )

                LEDMarqueeStrip(
                    message: ledService.message,
                    color: ledService.theme.color,
                    pointsPerSecond: ledService.speed.pointsPerSecond,
                    fontSize: 15
                )
                .padding(.horizontal, 12)
            }
            .frame(height: 46)

            // Message input + Live Toggle
            HStack(spacing: 10) {
                HStack(spacing: 7) {
                    Image(systemName: "text.bubble.fill")
                        .font(.system(size: 11))
                        .foregroundColor(.white.opacity(0.65))
                    TextField("Type your LED status message…", text: $ledService.message)
                        .textFieldStyle(.plain)
                        .font(.system(size: 12, weight: .medium))
                        .foregroundColor(.white)
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 7)
                .background(Color.black.opacity(0.28))
                .overlay(
                    RoundedRectangle(cornerRadius: 9, style: .continuous)
                        .strokeBorder(Color.white.opacity(0.11), lineWidth: 0.8)
                )
                .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))

                Button(action: {
                    withAnimation(NotchSpring.snappy) {
                        ledService.isEnabled.toggle()
                    }
                }) {
                    HStack(spacing: 6) {
                        Circle()
                            .fill(ledService.isEnabled ? ledService.theme.color : Color.white.opacity(0.45))
                            .frame(width: 6.5, height: 6.5)
                        Text(ledService.isEnabled ? "Active on Notch" : "Show on Notch")
                            .font(.system(size: 11, weight: .semibold, design: .rounded))
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 7.5)
                    .background(ledService.isEnabled ? Color.white.opacity(0.92) : Color.white.opacity(0.10))
                    .overlay(
                        Capsule()
                            .strokeBorder(Color.white.opacity(ledService.isEnabled ? 0 : 0.16), lineWidth: 0.8)
                    )
                    .foregroundColor(ledService.isEnabled ? .black : .white.opacity(0.92))
                    .clipShape(Capsule())
                }
                .buttonStyle(TactileSpringButtonStyle(scale: 0.96))
            }

            // Quick Presets
            HStack(spacing: 6) {
                ForEach(LEDBannerService.presets, id: \.self) { preset in
                    let isSelected = (ledService.message == preset)
                    Button(action: { ledService.applyPreset(preset) }) {
                        Text(preset)
                            .font(.system(size: 10, weight: .medium))
                            .lineLimit(1)
                            .padding(.horizontal, 9.5)
                            .padding(.vertical, 5)
                            .background(isSelected ? Color.white.opacity(0.16) : Color.white.opacity(0.06))
                            .overlay(
                                Capsule()
                                    .strokeBorder(Color.white.opacity(isSelected ? 0.28 : 0.08), lineWidth: 0.7)
                            )
                            .foregroundColor(isSelected ? .white : .white.opacity(0.75))
                            .clipShape(Capsule())
                    }
                    .buttonStyle(TactileSpringButtonStyle(scale: 0.95))
                }
            }

            // Color & Speed controls
            HStack(spacing: 16) {
                HStack(spacing: 7) {
                    Text("Color")
                        .font(.system(size: 10.5, weight: .medium))
                        .foregroundColor(.white.opacity(0.55))
                    ForEach(LEDColorTheme.allCases) { theme in
                        let selected = (ledService.theme == theme)
                        Button(action: {
                            withAnimation(.easeInOut(duration: 0.2)) {
                                ledService.theme = theme
                            }
                        }) {
                            Circle()
                                .fill(theme.color.opacity(selected ? 1.0 : 0.65))
                                .frame(width: 13, height: 13)
                                .padding(2.5)
                                .overlay(
                                    Circle()
                                        .strokeBorder(Color.white.opacity(selected ? 0.9 : 0), lineWidth: 1.3)
                                )
                        }
                        .buttonStyle(.plain)
                    }
                }

                Spacer()

                HStack(spacing: 5) {
                    Text("Speed")
                        .font(.system(size: 10.5, weight: .medium))
                        .foregroundColor(.white.opacity(0.55))
                    ForEach(LEDScrollSpeed.allCases) { spd in
                        let selected = (ledService.speed == spd)
                        Button(action: { ledService.speed = spd }) {
                            Text(spd.rawValue)
                                .font(.system(size: 10, weight: .semibold, design: .rounded))
                                .padding(.horizontal, 8.5)
                                .padding(.vertical, 4)
                                .background(selected ? Color.white.opacity(0.18) : Color.white.opacity(0.06))
                                .overlay(
                                    Capsule()
                                        .strokeBorder(Color.white.opacity(selected ? 0.28 : 0.08), lineWidth: 0.7)
                                )
                                .foregroundColor(selected ? .white : .white.opacity(0.60))
                                .clipShape(Capsule())
                        }
                        .buttonStyle(TactileSpringButtonStyle(scale: 0.95))
                    }
                }
            }
            .padding(.top, 2)

            Spacer(minLength: 0)
        }
    }
}

private struct TimerRowCard: View {
    let timer: FocusTimer
    let onToggle: () -> Void
    let onReset: () -> Void
    let onDelete: () -> Void

    var body: some View {
        HStack(spacing: 10) {
            ZStack {
                Circle()
                    .stroke(Color.white.opacity(0.12), lineWidth: 3.0)
                Circle()
                    .trim(from: 0, to: max(0.02, 1.0 - timer.progress))
                    .stroke(timer.color.color, style: StrokeStyle(lineWidth: 3.0, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                    .animation(.linear(duration: 0.45), value: timer.progress)
                Image(systemName: timer.isPomodoro ? "flame.fill" : "timer")
                    .font(.system(size: 9.5, weight: .bold))
                    .foregroundColor(.white.opacity(0.88))
            }
            .frame(width: 28, height: 28)

            VStack(alignment: .leading, spacing: 2) {
                Text(timer.label)
                    .font(.system(size: 11.5, weight: .semibold))
                    .foregroundColor(.white.opacity(0.92))
                    .lineLimit(1)
                Text(timer.isRunning ? "Running · Live on notch" : "Paused")
                    .font(.system(size: 9.5))
                    .foregroundColor(timer.isRunning ? .white.opacity(0.62) : .white.opacity(0.40))
            }

            Spacer()

            Text(timer.formattedRemaining)
                .font(.system(size: 14.5, weight: .bold, design: .monospaced))
                .foregroundColor(.white)
                .contentTransition(.numericText())

            HStack(spacing: 5) {
                Button(action: onToggle) {
                    Image(systemName: timer.isRunning ? "pause.fill" : "play.fill")
                        .font(.system(size: 10.5, weight: .bold))
                        .frame(width: 24, height: 24)
                        .background(Color.white.opacity(timer.isRunning ? 0.14 : 0.90))
                        .foregroundColor(timer.isRunning ? .white : .black)
                        .clipShape(Circle())
                        .contentTransition(.symbolEffect(.replace))
                }
                .buttonStyle(TactileSpringButtonStyle(scale: 0.92))

                Button(action: onReset) {
                    Image(systemName: "arrow.counterclockwise")
                        .font(.system(size: 9.5, weight: .semibold))
                        .frame(width: 22, height: 22)
                        .background(Color.white.opacity(0.08))
                        .foregroundColor(.white.opacity(0.75))
                        .clipShape(Circle())
                }
                .buttonStyle(TactileSpringButtonStyle(scale: 0.92))

                Button(action: onDelete) {
                    Image(systemName: "xmark")
                        .font(.system(size: 9, weight: .bold))
                        .frame(width: 22, height: 22)
                        .background(Color.white.opacity(0.08))
                        .foregroundColor(.white.opacity(0.60))
                        .clipShape(Circle())
                }
                .buttonStyle(TactileSpringButtonStyle(scale: 0.92))
            }
        }
        .padding(.horizontal, 11)
        .padding(.vertical, 8)
        .liquidGlassSurface(
            cornerRadius: 12,
            tint: .white,
            tintOpacity: timer.isRunning ? 0.065 : 0.04
        )
        .cursorSpecularGlow(cornerRadius: 12, color: .white)
    }
}

private struct CountdownEventCard: View {
    let event: CountdownEvent
    let onTogglePin: () -> Void
    let onDelete: () -> Void

    @State private var isHovered: Bool = false

    private static let dateFormatter: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "MMM d, yyyy"
        return f
    }()

    /// Visual proximity fill on a 60-day spatial horizon (closer dates shine fuller).
    private var horizonProgress: Double {
        let d = event.daysLeft
        if d <= 0 { return 1.0 }
        return max(0.08, min(1.0, 1.0 - (Double(min(d, 60)) / 60.0)))
    }

    private var heroUnitCaption: String {
        let d = event.daysLeft
        if d == 0 { return "LIVE" }
        if d == 1 { return "DAY LEFT" }
        if d > 1 { return "DAYS LEFT" }
        return abs(d) == 1 ? "DAY AGO" : "DAYS AGO"
    }

    var body: some View {
        let accent = event.color.color

        HStack(spacing: 11) {
            // Left: Machined Circular Orbital Emoji Emblem
            ZStack {
                Circle()
                    .stroke(
                        accent.opacity(event.isPinnedToNotch ? 0.55 : 0.25),
                        style: StrokeStyle(lineWidth: 0.9, dash: [2.5, 3.5])
                    )
                    .frame(width: 40, height: 40)

                Circle()
                    .fill(
                        RadialGradient(
                            colors: [accent.opacity(0.22), Color(red: 0.02, green: 0.035, blue: 0.07).opacity(0.76)],
                            center: .center,
                            startRadius: 2,
                            endRadius: 18
                        )
                    )
                    .overlay(
                        Circle()
                            .strokeBorder(
                                LinearGradient(
                                    colors: [Color.white.opacity(0.32), accent.opacity(0.25)],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                ),
                                lineWidth: 0.8
                            )
                    )
                    .frame(width: 32, height: 32)

                Text(event.emoji)
                    .font(.system(size: 16))
            }

            // Center: Title, Monospaced Target Date & Horizon Proximity Bar
            VStack(alignment: .leading, spacing: 3.5) {
                HStack(spacing: 5) {
                    Text(event.title)
                        .font(.system(size: 12.5, weight: .semibold, design: .rounded))
                        .foregroundColor(.white.opacity(0.95))
                        .lineLimit(1)

                    if event.isPinnedToNotch {
                        MetalBadge(text: "PINNED", preset: .silver, dotColor: accent)
                    }
                }

                Text(Self.dateFormatter.string(from: event.targetDate).uppercased())
                    .font(.system(size: 8.5, weight: .semibold, design: .monospaced))
                    .tracking(0.8)
                    .foregroundColor(Color(red: 0.70, green: 0.88, blue: 1.0).opacity(0.55))

                // Sleek 2.5pt Apple optical proximity gauge
                GeometryReader { geo in
                    let fillW = max(8, geo.size.width * CGFloat(horizonProgress))
                    ZStack(alignment: .leading) {
                        Capsule()
                            .fill(Color.white.opacity(0.08))
                        Capsule()
                            .fill(
                                LinearGradient(
                                    colors: [accent.opacity(0.85), Color.white.opacity(0.92)],
                                    startPoint: .leading,
                                    endPoint: .trailing
                                )
                            )
                            .frame(width: fillW)
                            .shadow(color: accent.opacity(0.45), radius: 3)
                    }
                }
                .frame(height: 2.5)
                .frame(maxWidth: 120)
            }

            Spacer(minLength: 6)

            // Right: Oversized Apple-Style Futuristic Day Counter Block
            VStack(alignment: .trailing, spacing: 1) {
                if event.daysLeft == 0 {
                    MetalBadge(text: "TODAY", preset: .gold, dotColor: accent)
                } else {
                    Text("\(abs(event.daysLeft))")
                        .font(.system(size: 21, weight: .bold, design: .rounded))
                        .monospacedDigit()
                        .foregroundStyle(
                            LinearGradient(
                                colors: [.white, Color(red: 0.76, green: 0.92, blue: 1.0), accent],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        )
                        .shadow(color: accent.opacity(0.32), radius: 5)
                    Text(heroUnitCaption)
                        .font(.system(size: 7.5, weight: .bold, design: .monospaced))
                        .tracking(0.9)
                        .foregroundColor(.white.opacity(0.52))
                }
            }
            .padding(.trailing, 2)

            // Compact Circular Titanium-Glass Action Stack
            VStack(spacing: 4) {
                Button(action: onTogglePin) {
                    Image(systemName: event.isPinnedToNotch ? "pin.fill" : "pin")
                        .font(.system(size: 9.5, weight: .semibold))
                        .frame(width: 21, height: 21)
                        .background(
                            event.isPinnedToNotch
                                ? Color(red: 0.56, green: 0.88, blue: 1.0).opacity(0.24)
                                : Color.white.opacity(isHovered ? 0.11 : 0.06)
                        )
                        .overlay(
                            Circle()
                                .strokeBorder(
                                    event.isPinnedToNotch
                                        ? Color(red: 0.72, green: 0.94, blue: 1.0).opacity(0.45)
                                        : Color.white.opacity(0.10),
                                    lineWidth: 0.7
                                )
                        )
                        .foregroundColor(event.isPinnedToNotch ? Color(red: 0.80, green: 0.96, blue: 1.0) : .white.opacity(0.62))
                        .clipShape(Circle())
                        .symbolEffect(.bounce, value: event.isPinnedToNotch)
                }
                .buttonStyle(TactileSpringButtonStyle(scale: 0.90))
                .help(event.isPinnedToNotch ? "Unpin from notch" : "Pin countdown to notch")

                Button(action: onDelete) {
                    Image(systemName: "trash")
                        .font(.system(size: 9, weight: .semibold))
                        .frame(width: 21, height: 21)
                        .background(Color.white.opacity(isHovered ? 0.11 : 0.05))
                        .overlay(Circle().strokeBorder(Color.white.opacity(0.08), lineWidth: 0.65))
                        .foregroundColor(.white.opacity(isHovered ? 0.78 : 0.45))
                        .clipShape(Circle())
                }
                .buttonStyle(TactileSpringButtonStyle(scale: 0.90))
                .help("Delete countdown")
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 9)
        .liquidGlassSurface(
            cornerRadius: 13.5,
            tint: accent,
            tintOpacity: event.isPinnedToNotch ? 0.075 : 0.04,
            accentBorder: event.isPinnedToNotch ? Color(red: 0.68, green: 0.92, blue: 1.0) : nil
        )
        .borderBeam(
            size: .sm,
            colorVariant: .ocean,
            strength: 0.68,
            active: event.isPinnedToNotch,
            cornerRadius: 16.5,
            duration: 5.2
        )
        .cursorSpecularGlow(cornerRadius: 13.5, color: accent)
        .onHover { hovering in
            withAnimation(.easeOut(duration: 0.15)) {
                isHovered = hovering
            }
        }
    }
}

// MARK: - Interactive Circular Pomodoro Clock Dial

/// Apple Watch / Liquid Glass radial clock timer (1–60 minutes, default 25 min).
/// Hold and drag anywhere along the circular timer bar to smoothly adjust duration
/// with subtle MacBook Pro Force Touch trackpad tick haptics.
private struct PomodoroRadialDial: View {
    @Binding var minutes: Int
    @Binding var isScrubbing: Bool
    let activePomodoro: FocusTimer?
    let onCommitWhileActive: (Int) -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var didEngageRing: Bool = false
    @State private var hasAppliedInitialTouch: Bool = false
    @State private var isHoveringRing: Bool = false

    private var displayedFraction: Double {
        if let pomo = activePomodoro, !isScrubbing {
            return max(0.0, min(1.0, pomo.remainingSeconds / 3600.0))
        }
        return Double(max(1, min(60, minutes))) / 60.0
    }

    private var isBreakRange: Bool {
        if isScrubbing {
            return minutes <= 10
        }
        if let pomo = activePomodoro {
            return pomo.pomodoroPhase == .shortBreak
        }
        return minutes <= 10
    }

    private var accentStart: Color {
        isBreakRange
            ? Color(red: 0.32, green: 0.80, blue: 0.98)
            : Color(red: 1.0, green: 0.38, blue: 0.46)
    }

    private var accentMid: Color {
        isBreakRange
            ? Color(red: 0.62, green: 0.91, blue: 1.0)
            : Color(red: 1.0, green: 0.62, blue: 0.56)
    }

    private var centerTimeText: String {
        if let pomo = activePomodoro, !isScrubbing {
            return pomo.formattedRemaining
        }
        return String(format: "%02d:00", minutes)
    }

    private var centerSubtitle: String {
        if isScrubbing {
            return minutes <= 10 ? "Break · Release" : "Focus · Release"
        }
        if let pomo = activePomodoro {
            if !pomo.isRunning { return "Paused · Drag ring" }
            return pomo.pomodoroPhase == .shortBreak ? "Break · Drag ring" : "Focusing"
        }
        return "Drag timer bar"
    }

    private func arcGradient(for fraction: Double) -> AngularGradient {
        let clamped = max(0.06, min(0.995, fraction))
        var stops: [Gradient.Stop] = [
            .init(color: accentStart, location: 0.0),
            .init(color: accentMid, location: clamped * 0.72),
            .init(color: Color.white.opacity(0.96), location: clamped)
        ]
        if fraction < 0.99 {
            stops.append(.init(color: accentStart, location: 1.0))
        }
        return AngularGradient(
            gradient: Gradient(stops: stops),
            center: .center,
            startAngle: .degrees(0),
            endAngle: .degrees(360)
        )
    }

    var body: some View {
        GeometryReader { geo in
            let size = min(geo.size.width, geo.size.height)
            let center = CGPoint(x: geo.size.width / 2, y: geo.size.height / 2)
            let ringRadius = max(44, size / 2 - 14)
            let ringDiameter = ringRadius * 2
            let strokeWidth: CGFloat = isScrubbing ? 11.5 : 10.0
            let fraction = displayedFraction
            let tipAngle = fraction * 2.0 * .pi - (.pi / 2.0)
            let knobPosition = CGPoint(
                x: center.x + CGFloat(cos(tipAngle)) * ringRadius,
                y: center.y + CGFloat(sin(tipAngle)) * ringRadius
            )

            ZStack {
                // Outer precision orbital telemetry hairline
                Circle()
                    .stroke(
                        Color(red: 0.62, green: 0.88, blue: 1.0).opacity(isScrubbing ? 0.34 : 0.16),
                        style: StrokeStyle(lineWidth: 0.8, dash: [2, 5])
                    )
                    .frame(width: ringDiameter + 16, height: ringDiameter + 16)
                    .allowsHitTesting(false)

                // Recessed Liquid Glass clock face disc
                Circle()
                    .fill(
                        RadialGradient(
                            colors: [
                                Color(red: 0.56, green: 0.86, blue: 1.0).opacity(0.055),
                                Color(red: 0.02, green: 0.03, blue: 0.06).opacity(0.46)
                            ],
                            center: .center,
                            startRadius: 6,
                            endRadius: ringRadius
                        )
                    )
                    .overlay(
                        Circle()
                            .strokeBorder(
                                LinearGradient(
                                    colors: [
                                        Color(red: 0.72, green: 0.92, blue: 1.0).opacity(0.26),
                                        Color.white.opacity(0.05),
                                        Color(red: 0.66, green: 0.54, blue: 1.0).opacity(0.14)
                                    ],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                ),
                                lineWidth: 0.8
                            )
                    )
                    .frame(width: ringDiameter - 14, height: ringDiameter - 14)

                // Single-pass GPU 60-minute precision clock tick ring
                Canvas { context, canvasSize in
                    let c = CGPoint(x: canvasSize.width / 2, y: canvasSize.height / 2)
                    let outerTickR = ringRadius - 11.0
                    for i in 0..<60 {
                        let tickFraction = Double(i) / 60.0
                        let isMajor = (i % 5 == 0)
                        let tickLen: CGFloat = isMajor ? 6.0 : 3.0
                        let angle = tickFraction * 2.0 * .pi - (.pi / 2.0)
                        let cosA = CGFloat(cos(angle))
                        let sinA = CGFloat(sin(angle))

                        let p1 = CGPoint(x: c.x + cosA * outerTickR, y: c.y + sinA * outerTickR)
                        let p2 = CGPoint(x: c.x + cosA * (outerTickR - tickLen), y: c.y + sinA * (outerTickR - tickLen))

                        var path = Path()
                        path.move(to: p1)
                        path.addLine(to: p2)

                        let isSwept = (i == 0 && fraction > 0) || (tickFraction > 0 && tickFraction <= fraction + 0.001)
                        let opacity: Double
                        if isSwept {
                            opacity = isMajor ? 0.88 : 0.42
                        } else {
                            opacity = isMajor ? 0.28 : 0.11
                        }
                        context.stroke(
                            path,
                            with: .color(Color.white.opacity(opacity)),
                            style: StrokeStyle(lineWidth: isMajor ? 1.35 : 0.85, lineCap: .round)
                        )
                    }
                }
                .allowsHitTesting(false)

                // Cardinal clock numerals (60, 15, 30, 45)
                Group {
                    cardinalLabel("60", angle: -.pi / 2, radius: ringRadius - 24.5, center: center)
                    cardinalLabel("15", angle: 0, radius: ringRadius - 24.5, center: center)
                    cardinalLabel("30", angle: .pi / 2, radius: ringRadius - 24.5, center: center)
                    cardinalLabel("45", angle: .pi, radius: ringRadius - 24.5, center: center)
                }
                .allowsHitTesting(false)

                // Frosted background circular track trough
                Circle()
                    .stroke(Color.black.opacity(0.36), lineWidth: strokeWidth + 2)
                    .frame(width: ringDiameter, height: ringDiameter)

                Circle()
                    .stroke(Color.white.opacity(isHoveringRing || isScrubbing ? 0.14 : 0.09), lineWidth: strokeWidth)
                    .frame(width: ringDiameter, height: ringDiameter)

                // Luminous circular Pomodoro timer bar
                Circle()
                    .trim(from: 0, to: max(0.005, fraction))
                    .stroke(
                        arcGradient(for: fraction),
                        style: StrokeStyle(lineWidth: strokeWidth, lineCap: .round)
                    )
                    .rotationEffect(.degrees(-90))
                    .frame(width: ringDiameter, height: ringDiameter)
                    .shadow(
                        color: accentStart.opacity(isScrubbing ? 0.42 : 0.22),
                        radius: isScrubbing ? 6 : 3
                    )

                // Draggable Liquid Glass thumb handle at the arc tip
                ZStack {
                    if isScrubbing {
                        Circle()
                            .fill(accentStart.opacity(0.28))
                            .frame(width: 28, height: 28)
                    }

                    Circle()
                        .fill(
                            LinearGradient(
                                colors: [Color.white, Color.white.opacity(0.84)],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                        .frame(width: 17, height: 17)
                        .overlay(
                            Circle()
                                .strokeBorder(Color.white.opacity(0.9), lineWidth: 0.9)
                        )
                        .shadow(color: .black.opacity(0.45), radius: 3, y: 1)

                    Circle()
                        .fill(accentStart)
                        .frame(width: 6, height: 6)
                }
                .scaleEffect(isScrubbing ? 1.18 : (isHoveringRing ? 1.07 : 1.0))
                .position(knobPosition)
                .animation(reduceMotion ? nil : NotchSpring.tactile, value: isScrubbing)
                .animation(reduceMotion ? nil : NotchSpring.tactile, value: isHoveringRing)

                // Center digital clock readout
                VStack(spacing: 2) {
                    Text(centerTimeText)
                        .font(.system(size: 24, weight: .bold, design: .rounded))
                        .monospacedDigit()
                        .foregroundColor(.white)
                        .contentTransition(.numericText())
                        .animation(reduceMotion ? nil : .easeOut(duration: 0.12), value: centerTimeText)

                    Text(centerSubtitle)
                        .font(.system(size: 9, weight: .medium, design: .rounded))
                        .foregroundColor(.white.opacity(isScrubbing ? 0.84 : 0.48))
                        .lineLimit(1)
                }
                .allowsHitTesting(false)
            }
            .frame(width: geo.size.width, height: geo.size.height)
            .contentShape(Circle())
            .onHover { hovering in
                isHoveringRing = hovering
            }
            .gesture(
                DragGesture(minimumDistance: 0, coordinateSpace: .local)
                    .onChanged { value in
                        let dx = value.location.x - center.x
                        let dy = value.location.y - center.y
                        let dist = hypot(dx, dy)

                        if !didEngageRing {
                            // Allow clicking/holding anywhere on the circular ring or ticks (outside tiny dead-center)
                            guard dist >= 22 else { return }
                            didEngageRing = true
                            hasAppliedInitialTouch = false
                            if let pomo = activePomodoro, !isScrubbing {
                                minutes = max(1, min(60, Int(ceil(pomo.remainingSeconds / 60.0))))
                            }
                            isScrubbing = true
                        }

                        updateMinutes(dx: dx, dy: dy, isContinuousDrag: hasAppliedInitialTouch)
                        hasAppliedInitialTouch = true
                    }
                    .onEnded { _ in
                        let committed = didEngageRing
                        didEngageRing = false
                        hasAppliedInitialTouch = false
                        isScrubbing = false
                        if committed && activePomodoro != nil {
                            onCommitWhileActive(minutes)
                        }
                    }
            )
        }
    }

    private func cardinalLabel(_ text: String, angle: Double, radius: CGFloat, center: CGPoint) -> some View {
        Text(text)
            .font(.system(size: 8, weight: .medium, design: .monospaced))
            .foregroundColor(.white.opacity(0.32))
            .position(
                x: center.x + CGFloat(cos(angle)) * radius,
                y: center.y + CGFloat(sin(angle)) * radius
            )
    }

    private func updateMinutes(dx: CGFloat, dy: CGFloat, isContinuousDrag: Bool) {
        // 0 radians = 12 o'clock, increasing clockwise up to 2π
        var radians = atan2(Double(dx), Double(-dy))
        if radians < 0 {
            radians += 2.0 * .pi
        }
        let raw = Int((radians / (2.0 * .pi)) * 60.0 + 0.5)
        var candidate = raw == 0 ? 60 : min(60, max(1, raw))

        // Prevent abrupt 60 ↔ 1 wraparound jitter when dragging continuously across 12 o'clock
        if isContinuousDrag {
            if minutes >= 52 && candidate <= 8 {
                candidate = 60
            } else if minutes <= 8 && candidate >= 52 {
                candidate = 1
            }
        }

        if candidate != minutes {
            minutes = candidate
            NSHapticFeedbackManager.defaultPerformer.perform(.alignment, performanceTime: .default)
        }
    }
}

