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
        HStack(spacing: 12) {
            // Left: Pomodoro + Quick/Custom Timer creator
            VStack(alignment: .leading, spacing: 9) {
                // Pomodoro 25/5 quick launch card (clean Liquid Glass)
                VStack(alignment: .leading, spacing: 7) {
                    HStack(spacing: 5) {
                        Image(systemName: "flame.fill")
                            .font(.system(size: 10.5))
                            .foregroundColor(.white.opacity(0.85))
                        Text("Pomodoro Focus")
                            .font(.system(size: 11, weight: .semibold, design: .rounded))
                            .foregroundColor(.white.opacity(0.92))
                        Spacer()
                        Text("25 / 5")
                            .font(.system(size: 9.5, weight: .medium, design: .monospaced))
                            .foregroundColor(.white.opacity(0.45))
                    }

                    HStack(spacing: 6) {
                        pomoButton(title: "25m Focus", phase: .focus)
                        pomoButton(title: "5m Break", phase: .shortBreak)
                        pomoButton(title: "15m Long", phase: .longBreak)
                    }
                }
                .padding(10)
                .liquidGlassSurface(cornerRadius: 13, tint: .white, tintOpacity: 0.045)

                // Quick & Custom Timer creator
                VStack(alignment: .leading, spacing: 8) {
                    Text("Quick & Custom Timer")
                        .font(.system(size: 10.5, weight: .semibold, design: .rounded))
                        .foregroundColor(.white.opacity(0.75))

                    HStack(spacing: 5) {
                        ForEach(quickMinutePresets, id: \.self) { mins in
                            Button(action: {
                                timerService.addTimer(label: "\(mins)m Timer", minutes: mins, color: customTimerColor)
                            }) {
                                Text("+\(mins)m")
                                    .font(.system(size: 10, weight: .semibold, design: .rounded))
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 5)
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
                    }

                    HStack(spacing: 6) {
                        TextField("Label (e.g. Tea)", text: $customTimerLabel)
                            .textFieldStyle(.plain)
                            .font(.system(size: 11))
                            .foregroundColor(.white)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 5.5)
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
                    }

                    HStack {
                        HStack(spacing: 6) {
                            ForEach(TimerPresetColor.allCases) { swatch in
                                let selected = (customTimerColor == swatch)
                                Button(action: {
                                    withAnimation(NotchSpring.snappy) {
                                        customTimerColor = swatch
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

                        Button(action: {
                            timerService.addTimer(
                                label: customTimerLabel,
                                minutes: customMinutes,
                                color: customTimerColor
                            )
                            customTimerLabel = ""
                        }) {
                            HStack(spacing: 4.5) {
                                Image(systemName: "play.fill")
                                    .font(.system(size: 8.5, weight: .bold))
                                Text("Start")
                                    .font(.system(size: 10.5, weight: .semibold, design: .rounded))
                            }
                            .padding(.horizontal, 13)
                            .padding(.vertical, 5.5)
                            .background(Color.white.opacity(0.92))
                            .foregroundColor(.black)
                            .clipShape(Capsule())
                        }
                        .buttonStyle(TactileSpringButtonStyle(scale: 0.95))
                    }
                }
                .padding(10)
                .liquidGlassSurface(cornerRadius: 13, tint: .white, tintOpacity: 0.045)

                Spacer(minLength: 0)
            }
            .frame(width: 274)

            // Right: Running & Paused Timers List
            VStack(alignment: .leading, spacing: 6) {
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
                    VStack(spacing: 8) {
                        ZStack {
                            Circle()
                                .fill(Color.white.opacity(0.06))
                                .overlay(Circle().strokeBorder(Color.white.opacity(0.12), lineWidth: 0.8))
                                .frame(width: 40, height: 40)
                            Image(systemName: "timer")
                                .font(.system(size: 17, weight: .medium))
                                .foregroundColor(.white.opacity(0.48))
                        }
                        Text("No active timers")
                            .font(.system(size: 12, weight: .semibold, design: .rounded))
                            .foregroundColor(.white.opacity(0.82))
                        Text("Start a Pomodoro or countdown — its progress ring & live time stay visible beside your notch.")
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
                }
            }
            .frame(maxWidth: .infinity)
        }
    }

    private func pomoButton(title: String, phase: PomodoroPhase) -> some View {
        Button(action: { timerService.startPomodoro(phase: phase) }) {
            HStack(spacing: 4.5) {
                Circle()
                    .fill(phase.accentColor.color.opacity(0.9))
                    .frame(width: 5.5, height: 5.5)
                Text(title)
                    .font(.system(size: 10, weight: .semibold, design: .rounded))
                    .lineLimit(1)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 6.5)
            .background(Color.white.opacity(0.08))
            .overlay(
                RoundedRectangle(cornerRadius: 8.5, style: .continuous)
                    .strokeBorder(
                        LinearGradient(
                            colors: [Color.white.opacity(0.20), Color.white.opacity(0.06)],
                            startPoint: .top,
                            endPoint: .bottom
                        ),
                        lineWidth: 0.8
                    )
            )
            .foregroundColor(.white.opacity(0.92))
            .clipShape(RoundedRectangle(cornerRadius: 8.5, style: .continuous))
        }
        .buttonStyle(TactileSpringButtonStyle(scale: 0.95))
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
