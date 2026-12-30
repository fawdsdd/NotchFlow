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
            // Animated sub-mode switcher
            HStack {
                HStack(spacing: 2) {
                    ForEach(FocusSubMode.allCases) { mode in
                        Button(action: {
                            withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) {
                                subMode = mode
                            }
                        }) {
                            HStack(spacing: 5) {
                                Image(systemName: mode.icon)
                                    .font(.system(size: 10, weight: .semibold))
                                Text(mode.rawValue)
                                    .font(.system(size: 10.5, weight: subMode == mode ? .semibold : .medium))

                                if mode == .timers && !timerService.runningTimers.isEmpty {
                                    Text("\(timerService.runningTimers.count)")
                                        .font(.system(size: 9, weight: .bold, design: .rounded))
                                        .foregroundColor(.orange)
                                } else if mode == .led && ledService.isEnabled {
                                    Circle()
                                        .fill(ledService.theme.color)
                                        .frame(width: 6, height: 6)
                                        .shadow(color: ledService.theme.color, radius: 4)
                                }
                            }
                            .padding(.horizontal, 10)
                            .padding(.vertical, 4.5)
                            .foregroundColor(subMode == mode ? .white : .white.opacity(0.58))
                            .background {
                                if subMode == mode {
                                    Capsule()
                                        .fill(Color.orange.opacity(0.28))
                                        .overlay(Capsule().strokeBorder(Color.orange.opacity(0.55), lineWidth: 0.8))
                                        .matchedGeometryEffect(id: "focusSubPill", in: modeNS)
                                }
                            }
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(2)
                .background(Color.white.opacity(0.06))
                .clipShape(Capsule())

                Spacer()
            }

            // Sub-mode content
            Group {
                switch subMode {
                case .timers:
                    timersBody
                        .transition(.asymmetric(insertion: .opacity.combined(with: .scale(scale: 0.98)), removal: .opacity))
                case .events:
                    eventsBody
                        .transition(.asymmetric(insertion: .opacity.combined(with: .scale(scale: 0.98)), removal: .opacity))
                case .led:
                    ledBannerBody
                        .transition(.asymmetric(insertion: .opacity.combined(with: .scale(scale: 0.98)), removal: .opacity))
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .animation(.spring(response: 0.30, dampingFraction: 0.84), value: subMode)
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
                // Pomodoro 25/5 quick launch card
                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Image(systemName: "flame.fill")
                            .font(.system(size: 11))
                            .foregroundColor(Color(red: 1.0, green: 0.36, blue: 0.44))
                        Text("Pomodoro Focus (25 / 5)")
                            .font(.system(size: 11, weight: .bold))
                            .foregroundColor(.white)
                    }

                    HStack(spacing: 6) {
                        pomoButton(title: "25m Focus", phase: .focus)
                        pomoButton(title: "5m Break", phase: .shortBreak)
                        pomoButton(title: "15m Long", phase: .longBreak)
                    }
                }
                .padding(9)
                .background(
                    LinearGradient(
                        colors: [Color.orange.opacity(0.14), Color.pink.opacity(0.10)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .strokeBorder(Color.orange.opacity(0.32), lineWidth: 1)
                )
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))

                // Quick Timer creator
                VStack(alignment: .leading, spacing: 7) {
                    Text("Quick & Custom Timer")
                        .font(.system(size: 10.5, weight: .semibold))
                        .foregroundColor(.white.opacity(0.75))

                    HStack(spacing: 5) {
                        ForEach(quickMinutePresets, id: \.self) { mins in
                            Button(action: {
                                timerService.addTimer(label: "\(mins)m Timer", minutes: mins, color: customTimerColor)
                            }) {
                                Text("+\(mins)m")
                                    .font(.system(size: 10, weight: .bold, design: .rounded))
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 5)
                                    .background(Color.white.opacity(0.09))
                                    .foregroundColor(.white.opacity(0.9))
                                    .clipShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
                            }
                            .buttonStyle(.plain)
                        }
                    }

                    HStack(spacing: 6) {
                        TextField("Label (e.g. Tea)", text: $customTimerLabel)
                            .textFieldStyle(.plain)
                            .font(.system(size: 11))
                            .foregroundColor(.white)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 5)
                            .background(Color.white.opacity(0.08))
                            .clipShape(RoundedRectangle(cornerRadius: 7, style: .continuous))

                        HStack(spacing: 4) {
                            Button(action: { customMinutes = max(1, customMinutes - 1) }) {
                                Image(systemName: "minus")
                                    .font(.system(size: 9, weight: .bold))
                                    .frame(width: 18, height: 18)
                                    .background(Color.white.opacity(0.1))
                                    .clipShape(Circle())
                            }
                            .buttonStyle(.plain)

                            Text("\(customMinutes)m")
                                .font(.system(size: 11, weight: .bold, design: .monospaced))
                                .frame(minWidth: 28)

                            Button(action: { customMinutes = min(180, customMinutes + 1) }) {
                                Image(systemName: "plus")
                                    .font(.system(size: 9, weight: .bold))
                                    .frame(width: 18, height: 18)
                                    .background(Color.white.opacity(0.1))
                                    .clipShape(Circle())
                            }
                            .buttonStyle(.plain)
                        }
                        .foregroundColor(.white)
                    }

                    HStack {
                        HStack(spacing: 5) {
                            ForEach(TimerPresetColor.allCases) { swatch in
                                Circle()
                                    .fill(swatch.color)
                                    .frame(width: 13, height: 13)
                                    .overlay(
                                        Circle()
                                            .strokeBorder(Color.white, lineWidth: customTimerColor == swatch ? 1.8 : 0)
                                    )
                                    .onTapGesture { customTimerColor = swatch }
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
                            Label("Start", systemImage: "play.fill")
                                .font(.system(size: 10.5, weight: .bold))
                                .padding(.horizontal, 12)
                                .padding(.vertical, 5)
                                .background(customTimerColor.color)
                                .foregroundColor(.black)
                                .clipShape(Capsule())
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(9)
                .background(Color.white.opacity(0.05))
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))

                Spacer(minLength: 0)
            }
            .frame(width: 268)

            // Right: Running & Paused Timers List
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text("Active Timers")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundColor(.white.opacity(0.82))
                    Spacer()
                    Text("Stays live beside notch")
                        .font(.system(size: 9.5))
                        .foregroundColor(.white.opacity(0.42))
                }

                if timerService.timers.isEmpty {
                    VStack(spacing: 6) {
                        Image(systemName: "timer")
                            .font(.system(size: 26))
                            .foregroundColor(.white.opacity(0.28))
                        Text("No active timers")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundColor(.white.opacity(0.75))
                        Text("Start a Pomodoro or countdown — its glowing ring & live time stay visible beside your notch.")
                            .font(.system(size: 10.5))
                            .foregroundColor(.white.opacity(0.45))
                            .multilineTextAlignment(.center)
                            .padding(.horizontal, 14)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(Color.white.opacity(0.04))
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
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
            Text(title)
                .font(.system(size: 10, weight: .bold, design: .rounded))
                .frame(maxWidth: .infinity)
                .padding(.vertical, 6)
                .background(phase.accentColor.color.opacity(0.24))
                .overlay(
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .strokeBorder(phase.accentColor.color.opacity(0.5), lineWidth: 0.8)
                )
                .foregroundColor(.white)
                .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
        }
        .buttonStyle(.plain)
    }

    // MARK: - 2. "___ Days Left" Special Event Countdowns

    private var eventsBody: some View {
        HStack(spacing: 12) {
            // Left: Add Special Event form
            VStack(alignment: .leading, spacing: 8) {
                Text("Add Special Countdown")
                    .font(.system(size: 11, weight: .bold))
                    .foregroundColor(.white.opacity(0.9))

                HStack(spacing: 6) {
                    Text(eventEmoji)
                        .font(.system(size: 18))
                        .frame(width: 28, height: 28)
                        .background(Color.white.opacity(0.1))
                        .clipShape(RoundedRectangle(cornerRadius: 7, style: .continuous))

                    TextField("Event name (e.g. Japan Trip)", text: $eventTitle)
                        .textFieldStyle(.plain)
                        .font(.system(size: 11.5))
                        .foregroundColor(.white)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 6)
                        .background(Color.white.opacity(0.08))
                        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                }

                // Quick Emoji Strip
                HStack(spacing: 4) {
                    ForEach(quickEmojis, id: \.self) { em in
                        Button(action: { eventEmoji = em }) {
                            Text(em)
                                .font(.system(size: 13))
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 3)
                                .background(eventEmoji == em ? Color.white.opacity(0.2) : Color.white.opacity(0.04))
                                .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
                        }
                        .buttonStyle(.plain)
                    }
                }

                // Target Date Picker
                HStack {
                    Text("Date")
                        .font(.system(size: 10.5, weight: .medium))
                        .foregroundColor(.white.opacity(0.65))
                    Spacer()
                    DatePicker("", selection: $eventDate, displayedComponents: .date)
                        .labelsHidden()
                        .datePickerStyle(.field)
                        .colorScheme(.dark)
                        .scaleEffect(0.92, anchor: .trailing)
                }

                HStack {
                    HStack(spacing: 5) {
                        ForEach(TimerPresetColor.allCases) { swatch in
                            Circle()
                                .fill(swatch.color)
                                .frame(width: 13, height: 13)
                                .overlay(
                                    Circle()
                                        .strokeBorder(Color.white, lineWidth: eventColor == swatch ? 1.8 : 0)
                                )
                                .onTapGesture { eventColor = swatch }
                        }
                    }

                    Spacer()

                    Toggle("Pin to Notch", isOn: $pinNewEventToNotch)
                        .toggleStyle(.checkbox)
                        .font(.system(size: 10))
                        .foregroundColor(.white.opacity(0.75))
                }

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
                    .font(.system(size: 11, weight: .bold))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 7)
                    .background(eventTitle.trimmingCharacters(in: .whitespaces).isEmpty ? Color.white.opacity(0.1) : eventColor.color)
                    .foregroundColor(eventTitle.trimmingCharacters(in: .whitespaces).isEmpty ? .white.opacity(0.4) : .black)
                    .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
                }
                .buttonStyle(.plain)
                .disabled(eventTitle.trimmingCharacters(in: .whitespaces).isEmpty)

                Spacer(minLength: 0)
            }
            .padding(10)
            .background(Color.white.opacity(0.05))
            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            .frame(width: 264)

            // Right: Countdown Events List
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text("Your Countdowns (\(timerService.events.count))")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundColor(.white.opacity(0.85))
                    Spacer()
                    Text("Pin 1 to peek on notch")
                        .font(.system(size: 9.5))
                        .foregroundColor(.white.opacity(0.42))
                }

                if timerService.events.isEmpty {
                    VStack(spacing: 6) {
                        Image(systemName: "calendar.badge.clock")
                            .font(.system(size: 26))
                            .foregroundColor(.white.opacity(0.28))
                        Text("No special events yet")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundColor(.white.opacity(0.75))
                        Text("Add trips, exams, birthdays, or launches to count down how many days are left.")
                            .font(.system(size: 10.5))
                            .foregroundColor(.white.opacity(0.45))
                            .multilineTextAlignment(.center)
                            .padding(.horizontal, 14)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(Color.white.opacity(0.04))
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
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
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(Color.black)
                    .overlay(
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .strokeBorder(ledService.theme.color.opacity(ledService.isEnabled ? 0.65 : 0.22), lineWidth: 1.2)
                    )
                    .shadow(color: ledService.theme.color.opacity(ledService.isEnabled ? 0.28 : 0.0), radius: 10)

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
                        .foregroundColor(ledService.theme.color)
                    TextField("Type your LED status message…", text: $ledService.message)
                        .textFieldStyle(.plain)
                        .font(.system(size: 12, weight: .medium))
                        .foregroundColor(.white)
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 7)
                .background(Color.white.opacity(0.08))
                .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))

                Button(action: {
                    withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) {
                        ledService.isEnabled.toggle()
                    }
                }) {
                    HStack(spacing: 6) {
                        Circle()
                            .fill(ledService.isEnabled ? Color.black : ledService.theme.color)
                            .frame(width: 7, height: 7)
                        Text(ledService.isEnabled ? "LED Active on Notch" : "Show on Notch")
                            .font(.system(size: 11.5, weight: .bold))
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 7.5)
                    .background(ledService.isEnabled ? ledService.theme.color : Color.white.opacity(0.12))
                    .foregroundColor(ledService.isEnabled ? .black : .white)
                    .clipShape(Capsule())
                    .shadow(color: ledService.isEnabled ? ledService.theme.color.opacity(0.45) : .clear, radius: 8)
                }
                .buttonStyle(.plain)
            }

            // Quick Presets
            HStack(spacing: 6) {
                ForEach(LEDBannerService.presets, id: \.self) { preset in
                    Button(action: { ledService.applyPreset(preset) }) {
                        Text(preset)
                            .font(.system(size: 10, weight: .medium))
                            .lineLimit(1)
                            .padding(.horizontal, 9)
                            .padding(.vertical, 5)
                            .background(ledService.message == preset ? ledService.theme.color.opacity(0.24) : Color.white.opacity(0.06))
                            .foregroundColor(.white.opacity(0.9))
                            .clipShape(Capsule())
                    }
                    .buttonStyle(.plain)
                }
            }

            // Color & Speed controls
            HStack(spacing: 16) {
                HStack(spacing: 8) {
                    Text("Glow Color")
                        .font(.system(size: 10.5, weight: .semibold))
                        .foregroundColor(.white.opacity(0.6))
                    ForEach(LEDColorTheme.allCases) { theme in
                        Circle()
                            .fill(theme.color)
                            .frame(width: 17, height: 17)
                            .overlay(
                                Circle()
                                    .strokeBorder(Color.white, lineWidth: ledService.theme == theme ? 2 : 0)
                            )
                            .shadow(color: theme.color.opacity(ledService.theme == theme ? 0.7 : 0), radius: 5)
                            .onTapGesture {
                                withAnimation(.easeInOut(duration: 0.2)) {
                                    ledService.theme = theme
                                }
                            }
                    }
                }

                Spacer()

                HStack(spacing: 5) {
                    Text("Speed")
                        .font(.system(size: 10.5, weight: .semibold))
                        .foregroundColor(.white.opacity(0.6))
                    ForEach(LEDScrollSpeed.allCases) { spd in
                        Button(action: { ledService.speed = spd }) {
                            Text(spd.rawValue)
                                .font(.system(size: 10, weight: .semibold))
                                .padding(.horizontal, 8)
                                .padding(.vertical, 4)
                                .background(ledService.speed == spd ? Color.white.opacity(0.22) : Color.white.opacity(0.06))
                                .foregroundColor(ledService.speed == spd ? .white : .white.opacity(0.6))
                                .clipShape(Capsule())
                        }
                        .buttonStyle(.plain)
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
                    .stroke(Color.white.opacity(0.12), lineWidth: 3.5)
                Circle()
                    .trim(from: 0, to: max(0.02, 1.0 - timer.progress))
                    .stroke(timer.color.color, style: StrokeStyle(lineWidth: 3.5, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                    .shadow(color: timer.color.color.opacity(0.55), radius: 4)
                    .animation(.linear(duration: 0.45), value: timer.progress)
                Image(systemName: timer.isPomodoro ? "flame.fill" : "timer")
                    .font(.system(size: 10, weight: .bold))
                    .foregroundColor(timer.color.color)
            }
            .frame(width: 30, height: 30)

            VStack(alignment: .leading, spacing: 2) {
                Text(timer.label)
                    .font(.system(size: 11.5, weight: .semibold))
                    .foregroundColor(.white.opacity(0.92))
                    .lineLimit(1)
                Text(timer.isRunning ? "Running · Live on notch" : "Paused")
                    .font(.system(size: 9.5))
                    .foregroundColor(timer.isRunning ? timer.color.color : .white.opacity(0.45))
            }

            Spacer()

            Text(timer.formattedRemaining)
                .font(.system(size: 15, weight: .bold, design: .monospaced))
                .foregroundColor(.white)
                .contentTransition(.numericText())

            HStack(spacing: 5) {
                Button(action: onToggle) {
                    Image(systemName: timer.isRunning ? "pause.fill" : "play.fill")
                        .font(.system(size: 11, weight: .bold))
                        .frame(width: 24, height: 24)
                        .background(timer.color.color.opacity(0.24))
                        .foregroundColor(timer.color.color)
                        .clipShape(Circle())
                        .contentTransition(.symbolEffect(.replace))
                }
                .buttonStyle(TactileSpringButtonStyle(scale: 0.92))

                Button(action: onReset) {
                    Image(systemName: "arrow.counterclockwise")
                        .font(.system(size: 10, weight: .semibold))
                        .frame(width: 22, height: 22)
                        .background(Color.white.opacity(0.08))
                        .foregroundColor(.white.opacity(0.75))
                        .clipShape(Circle())
                }
                .buttonStyle(TactileSpringButtonStyle(scale: 0.92))

                Button(action: onDelete) {
                    Image(systemName: "xmark")
                        .font(.system(size: 9.5, weight: .bold))
                        .frame(width: 22, height: 22)
                        .background(Color.red.opacity(0.16))
                        .foregroundColor(.red.opacity(0.85))
                        .clipShape(Circle())
                }
                .buttonStyle(TactileSpringButtonStyle(scale: 0.92))
            }
        }
        .padding(.horizontal, 11)
        .padding(.vertical, 8)
        .liquidGlassSurface(
            cornerRadius: 12,
            tint: timer.color.color,
            tintOpacity: timer.isRunning ? 0.09 : 0.05,
            accentBorder: timer.isRunning ? timer.color.color : nil
        )
        .cursorSpecularGlow(cornerRadius: 12, color: timer.color.color)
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
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(event.color.color.opacity(0.2))
                    .frame(width: 34, height: 34)
                Text(event.emoji)
                    .font(.system(size: 18))
            }

            VStack(alignment: .leading, spacing: 2) {
                Text(event.title)
                    .font(.system(size: 12, weight: .bold))
                    .foregroundColor(.white)
                    .lineLimit(1)
                Text(Self.dateFormatter.string(from: event.targetDate))
                    .font(.system(size: 10))
                    .foregroundColor(.white.opacity(0.54))
            }

            Spacer()

            VStack(alignment: .trailing, spacing: 2) {
                Text(event.daysLabel)
                    .font(.system(size: 13.5, weight: .heavy, design: .rounded))
                    .foregroundColor(event.color.color)
            }

            HStack(spacing: 5) {
                Button(action: onTogglePin) {
                    Image(systemName: event.isPinnedToNotch ? "pin.fill" : "pin")
                        .font(.system(size: 10.5))
                        .frame(width: 22, height: 22)
                        .background(event.isPinnedToNotch ? Color.orange.opacity(0.26) : Color.white.opacity(0.08))
                        .foregroundColor(event.isPinnedToNotch ? .orange : .white.opacity(0.65))
                        .clipShape(Circle())
                        .symbolEffect(.bounce, value: event.isPinnedToNotch)
                }
                .buttonStyle(TactileSpringButtonStyle(scale: 0.92))
                .help(event.isPinnedToNotch ? "Unpin from notch" : "Pin countdown to notch")

                Button(action: onDelete) {
                    Image(systemName: "trash")
                        .font(.system(size: 10))
                        .frame(width: 22, height: 22)
                        .background(Color.red.opacity(0.14))
                        .foregroundColor(.red.opacity(0.8))
                        .clipShape(Circle())
                }
                .buttonStyle(TactileSpringButtonStyle(scale: 0.92))
            }
        }
        .padding(.horizontal, 11)
        .padding(.vertical, 8)
        .liquidGlassSurface(
            cornerRadius: 12,
            tint: event.color.color,
            tintOpacity: event.isPinnedToNotch ? 0.10 : 0.05,
            accentBorder: event.isPinnedToNotch ? event.color.color : nil
        )
        .cursorSpecularGlow(cornerRadius: 12, color: event.color.color)
    }
}
