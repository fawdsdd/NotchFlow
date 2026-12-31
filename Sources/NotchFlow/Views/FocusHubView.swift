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

    // Custom timer inputs
    @State private var customTimerLabel: String = ""
    @State private var customMinutes: Int = 10
    @State private var customTimerColor: TimerPresetColor = .cyan

    // New Days-Left event inputs
    @State private var eventTitle: String = ""
    @State private var eventEmoji: String = "✈️"
    @State private var eventDate: Date = Calendar.current.date(byAdding: .day, value: 14, to: Date()) ?? Date()
    @State private var eventColor: TimerPresetColor = .coral
    @State private var pinNewEventToNotch: Bool = true

    private let quickEmojis = ["✈️", "🎂", "🎓", "🚀", "🎉", "❤️", "🏖️", "🎯"]
    private let quickMinutePresets = [1, 5, 10, 15, 30]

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
                        HStack(spacing: 4) {
                            Circle()
                                .fill(pomo.color.color)
                                .frame(width: 5.5, height: 5.5)
                            Text("LIVE")
                                .font(.system(size: 9, weight: .bold, design: .monospaced))
                                .foregroundColor(.white.opacity(0.75))
                        }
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
                        HStack(spacing: 5) {
                            Image(systemName: "play.fill")
                                .font(.system(size: 9, weight: .bold))
                            Text("Start \(pomodoroMinutes)m Focus")
                                .font(.system(size: 11, weight: .semibold, design: .rounded))
                                .contentTransition(.numericText())
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 6.5)
                        .background(Color.white.opacity(0.92))
                        .foregroundColor(.black)
                        .clipShape(Capsule())
                    }
                    .buttonStyle(TactileSpringButtonStyle(scale: 0.95))
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
            .frame(width: 244)
            .frame(maxHeight: .infinity)
            .liquidGlassSurface(cornerRadius: 16, tint: .white, tintOpacity: 0.045)

            // Right: Active Timers + Compact Quick/Custom Timer bar
            VStack(alignment: .leading, spacing: 8) {
                // Active Timers Section
                VStack(alignment: .leading, spacing: 5) {
                    HStack {
                        Text("Active Timers")
                            .font(.system(size: 11, weight: .semibold, design: .rounded))
                            .foregroundColor(.white.opacity(0.86))
                        Spacer()
                        Text("Stays live beside notch")
                            .font(.system(size: 9.5))
                            .foregroundColor(.white.opacity(0.42))
                    }

                    if timerService.timers.isEmpty {
                        VStack(spacing: 6) {
                            ZStack {
                                Circle()
                                    .fill(Color.white.opacity(0.06))
                                    .overlay(Circle().strokeBorder(Color.white.opacity(0.12), lineWidth: 0.8))
                                    .frame(width: 34, height: 34)
                                Image(systemName: "timer")
                                    .font(.system(size: 15, weight: .medium))
                                    .foregroundColor(.white.opacity(0.48))
                            }
                            Text("No active timers")
                                .font(.system(size: 11.5, weight: .semibold, design: .rounded))
                                .foregroundColor(.white.opacity(0.82))
                            Text("Hold & drag the Pomodoro clock dial to set any focus duration (1–60m), or launch a quick timer below.")
                                .font(.system(size: 10))
                                .foregroundColor(.white.opacity(0.45))
                                .multilineTextAlignment(.center)
                                .padding(.horizontal, 18)
                        }
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .liquidGlassSurface(cornerRadius: 14, tint: .white, tintOpacity: 0.035)
                    } else {
                        ScrollView(.vertical, showsIndicators: false) {
                            LazyVStack(spacing: 6) {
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
                .frame(maxHeight: .infinity)

                // Compact Quick & Custom Timer bar
                VStack(spacing: 6.5) {
                    HStack(spacing: 5) {
                        ForEach(quickMinutePresets, id: \.self) { mins in
                            Button(action: {
                                timerService.addTimer(label: "\(mins)m Timer", minutes: mins, color: customTimerColor)
                            }) {
                                Text("+\(mins)m")
                                    .font(.system(size: 10, weight: .semibold, design: .rounded))
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 4.5)
                                    .background(Color.white.opacity(0.08))
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 7.5, style: .continuous)
                                            .strokeBorder(Color.white.opacity(0.11), lineWidth: 0.7)
                                    )
                                    .foregroundColor(.white.opacity(0.88))
                                    .clipShape(RoundedRectangle(cornerRadius: 7.5, style: .continuous))
                            }
                            .buttonStyle(TactileSpringButtonStyle(scale: 0.94))
                        }

                        HStack(spacing: 4.5) {
                            ForEach(TimerPresetColor.allCases) { swatch in
                                let selected = (customTimerColor == swatch)
                                Button(action: {
                                    withAnimation(NotchSpring.snappy) {
                                        customTimerColor = swatch
                                    }
                                }) {
                                    Circle()
                                        .fill(swatch.color.opacity(selected ? 0.95 : 0.62))
                                        .frame(width: 9.5, height: 9.5)
                                        .padding(2)
                                        .overlay(
                                            Circle()
                                                .strokeBorder(Color.white.opacity(selected ? 0.85 : 0), lineWidth: 1.1)
                                        )
                                }
                                .buttonStyle(.plain)
                            }
                        }
                        .padding(.leading, 4)
                    }

                    HStack(spacing: 6) {
                        TextField("Custom timer label (e.g. Tea)", text: $customTimerLabel)
                            .textFieldStyle(.plain)
                            .font(.system(size: 11))
                            .foregroundColor(.white)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 5)
                            .background(Color.black.opacity(0.28))
                            .overlay(
                                RoundedRectangle(cornerRadius: 8, style: .continuous)
                                    .strokeBorder(Color.white.opacity(0.10), lineWidth: 0.75)
                            )
                            .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))

                        HStack(spacing: 3) {
                            Button(action: { customMinutes = max(1, customMinutes - 1) }) {
                                Image(systemName: "minus")
                                    .font(.system(size: 8.5, weight: .bold))
                                    .frame(width: 19, height: 19)
                                    .background(Color.white.opacity(0.09))
                                    .clipShape(Circle())
                            }
                            .buttonStyle(TactileSpringButtonStyle(scale: 0.90))

                            Text("\(customMinutes)m")
                                .font(.system(size: 10.5, weight: .semibold, design: .monospaced))
                                .frame(minWidth: 28)

                            Button(action: { customMinutes = min(180, customMinutes + 1) }) {
                                Image(systemName: "plus")
                                    .font(.system(size: 8.5, weight: .bold))
                                    .frame(width: 19, height: 19)
                                    .background(Color.white.opacity(0.09))
                                    .clipShape(Circle())
                            }
                            .buttonStyle(TactileSpringButtonStyle(scale: 0.90))
                        }
                        .padding(.horizontal, 3)
                        .padding(.vertical, 2)
                        .background(Color.black.opacity(0.22))
                        .overlay(Capsule().strokeBorder(Color.white.opacity(0.09), lineWidth: 0.7))
                        .clipShape(Capsule())
                        .foregroundColor(.white.opacity(0.92))

                        Button(action: {
                            timerService.addTimer(
                                label: customTimerLabel,
                                minutes: customMinutes,
                                color: customTimerColor
                            )
                            customTimerLabel = ""
                        }) {
                            HStack(spacing: 4) {
                                Image(systemName: "play.fill")
                                    .font(.system(size: 8.5, weight: .bold))
                                Text("Add")
                                    .font(.system(size: 10.5, weight: .semibold, design: .rounded))
                            }
                            .padding(.horizontal, 12)
                            .padding(.vertical, 5.5)
                            .background(Color.white.opacity(0.92))
                            .foregroundColor(.black)
                            .clipShape(Capsule())
                        }
                        .buttonStyle(TactileSpringButtonStyle(scale: 0.95))
                    }
                }
                .padding(9)
                .liquidGlassSurface(cornerRadius: 14, tint: .white, tintOpacity: 0.045)
            }
            .frame(maxWidth: .infinity)
        }
    }

    // MARK: - 2. "___ Days Left" Special Event Countdowns

    private var eventsBody: some View {
        HStack(spacing: 12) {
            // Left: Add Special Event form
            VStack(alignment: .leading, spacing: 8) {
                Text("Add Special Countdown")
                    .font(.system(size: 11, weight: .semibold, design: .rounded))
                    .foregroundColor(.white.opacity(0.9))

                HStack(spacing: 6) {
                    Text(eventEmoji)
                        .font(.system(size: 17))
                        .frame(width: 28, height: 28)
                        .background(Color.white.opacity(0.08))
                        .overlay(
                            RoundedRectangle(cornerRadius: 7.5, style: .continuous)
                                .strokeBorder(Color.white.opacity(0.12), lineWidth: 0.7)
                        )
                        .clipShape(RoundedRectangle(cornerRadius: 7.5, style: .continuous))

                    TextField("Event name (e.g. Japan Trip)", text: $eventTitle)
                        .textFieldStyle(.plain)
                        .font(.system(size: 11.5))
                        .foregroundColor(.white)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 6)
                        .background(Color.black.opacity(0.28))
                        .overlay(
                            RoundedRectangle(cornerRadius: 8, style: .continuous)
                                .strokeBorder(Color.white.opacity(0.10), lineWidth: 0.75)
                        )
                        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                }

                // Quick Emoji Strip
                HStack(spacing: 4) {
                    ForEach(quickEmojis, id: \.self) { em in
                        let selected = (eventEmoji == em)
                        Button(action: { eventEmoji = em }) {
                            Text(em)
                                .font(.system(size: 13))
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 3.5)
                                .background(selected ? Color.white.opacity(0.16) : Color.white.opacity(0.04))
                                .overlay(
                                    RoundedRectangle(cornerRadius: 6.5, style: .continuous)
                                        .strokeBorder(Color.white.opacity(selected ? 0.28 : 0.06), lineWidth: 0.7)
                                )
                                .clipShape(RoundedRectangle(cornerRadius: 6.5, style: .continuous))
                        }
                        .buttonStyle(TactileSpringButtonStyle(scale: 0.94))
                    }
                }

                // Target Date Picker
                HStack {
                    Text("Target Date")
                        .font(.system(size: 10.5, weight: .medium))
                        .foregroundColor(.white.opacity(0.62))
                    Spacer()
                    DatePicker("", selection: $eventDate, displayedComponents: .date)
                        .labelsHidden()
                        .datePickerStyle(.field)
                        .colorScheme(.dark)
                        .scaleEffect(0.92, anchor: .trailing)
                }

                HStack {
                    HStack(spacing: 6) {
                        ForEach(TimerPresetColor.allCases) { swatch in
                            let selected = (eventColor == swatch)
                            Button(action: {
                                withAnimation(NotchSpring.snappy) {
                                    eventColor = swatch
                                }
                            }) {
                                Circle()
                                    .fill(swatch.color.opacity(selected ? 0.95 : 0.65))
                                    .frame(width: 10.5, height: 10.5)
                                    .padding(2.5)
                                    .overlay(
                                        Circle()
                                            .strokeBorder(Color.white.opacity(selected ? 0.85 : 0), lineWidth: 1.2)
                                    )
                            }
                            .buttonStyle(.plain)
                        }
                    }

                    Spacer()

                    Toggle("Pin to Notch", isOn: $pinNewEventToNotch)
                        .toggleStyle(.checkbox)
                        .font(.system(size: 10))
                        .foregroundColor(.white.opacity(0.75))
                }

                let isDisabled = eventTitle.trimmingCharacters(in: .whitespaces).isEmpty
                Button(action: {
                    timerService.addEvent(
                        title: eventTitle,
                        emoji: eventEmoji,
                        targetDate: eventDate,
                        color: eventColor,
                        pinToNotch: pinNewEventToNotch
                    )
                    eventTitle = ""
                }) {
                    HStack(spacing: 5) {
                        Image(systemName: "plus.circle.fill")
                        Text("Add Days Left Event")
                    }
                    .font(.system(size: 11, weight: .semibold, design: .rounded))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 7)
                    .background(isDisabled ? Color.white.opacity(0.08) : Color.white.opacity(0.92))
                    .foregroundColor(isDisabled ? .white.opacity(0.35) : .black)
                    .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
                }
                .buttonStyle(TactileSpringButtonStyle(scale: 0.97))
                .disabled(isDisabled)

                Spacer(minLength: 0)
            }
            .padding(10)
            .liquidGlassSurface(cornerRadius: 13, tint: .white, tintOpacity: 0.045)
            .frame(width: 268)

            // Right: Countdown Events List
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text("Your Countdowns (\(timerService.events.count))")
                        .font(.system(size: 11, weight: .semibold, design: .rounded))
                        .foregroundColor(.white.opacity(0.86))
                    Spacer()
                    Text("Pin 1 to peek on notch")
                        .font(.system(size: 9.5))
                        .foregroundColor(.white.opacity(0.42))
                }

                if timerService.events.isEmpty {
                    VStack(spacing: 8) {
                        ZStack {
                            Circle()
                                .fill(Color.white.opacity(0.06))
                                .overlay(Circle().strokeBorder(Color.white.opacity(0.12), lineWidth: 0.8))
                                .frame(width: 40, height: 40)
                            Image(systemName: "calendar.badge.clock")
                                .font(.system(size: 17, weight: .medium))
                                .foregroundColor(.white.opacity(0.48))
                        }
                        Text("No special events yet")
                            .font(.system(size: 12, weight: .semibold, design: .rounded))
                            .foregroundColor(.white.opacity(0.82))
                        Text("Add trips, exams, birthdays, or launches to count down how many days are left.")
                            .font(.system(size: 10.5))
                            .foregroundColor(.white.opacity(0.45))
                            .multilineTextAlignment(.center)
                            .padding(.horizontal, 18)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .liquidGlassSurface(cornerRadius: 13, tint: .white, tintOpacity: 0.035)
                } else {
                    ScrollView(.vertical, showsIndicators: false) {
                        LazyVStack(spacing: 7) {
                            ForEach(timerService.events) { event in
                                CountdownEventCard(
                                    event: event,
                                    onTogglePin: { timerService.togglePinEvent(event.id) },
                                    onDelete: { timerService.deleteEvent(event.id) }
                                )
                            }
                        }
                    }
                }
            }
            .frame(maxWidth: .infinity)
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

    private static let dateFormatter: DateFormatter = {
        let f = DateFormatter()
        f.dateStyle = .medium
        return f
    }()

    var body: some View {
        HStack(spacing: 10) {
            ZStack {
                RoundedRectangle(cornerRadius: 9.5, style: .continuous)
                    .fill(Color.white.opacity(0.08))
                    .overlay(
                        RoundedRectangle(cornerRadius: 9.5, style: .continuous)
                            .strokeBorder(Color.white.opacity(0.12), lineWidth: 0.7)
                    )
                    .frame(width: 34, height: 34)
                Text(event.emoji)
                    .font(.system(size: 17))
            }

            VStack(alignment: .leading, spacing: 2) {
                Text(event.title)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundColor(.white.opacity(0.94))
                    .lineLimit(1)
                Text(Self.dateFormatter.string(from: event.targetDate))
                    .font(.system(size: 10))
                    .foregroundColor(.white.opacity(0.50))
            }

            Spacer()

            Text(event.daysLabel)
                .font(.system(size: 13, weight: .bold, design: .rounded))
                .foregroundColor(event.color.color)

            HStack(spacing: 5) {
                Button(action: onTogglePin) {
                    Image(systemName: event.isPinnedToNotch ? "pin.fill" : "pin")
                        .font(.system(size: 10))
                        .frame(width: 22, height: 22)
                        .background(event.isPinnedToNotch ? Color.white.opacity(0.20) : Color.white.opacity(0.08))
                        .foregroundColor(event.isPinnedToNotch ? .white : .white.opacity(0.60))
                        .clipShape(Circle())
                        .symbolEffect(.bounce, value: event.isPinnedToNotch)
                }
                .buttonStyle(TactileSpringButtonStyle(scale: 0.92))
                .help(event.isPinnedToNotch ? "Unpin from notch" : "Pin countdown to notch")

                Button(action: onDelete) {
                    Image(systemName: "trash")
                        .font(.system(size: 9.5))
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
            tintOpacity: event.isPinnedToNotch ? 0.065 : 0.04
        )
        .cursorSpecularGlow(cornerRadius: 12, color: .white)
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

