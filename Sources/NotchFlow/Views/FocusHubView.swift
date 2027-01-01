import AppKit
import SwiftUI

// MARK: - 1. Unified Focus Hub (Pomodoro & Timers + To-Do List on One Page)

struct FocusHubView: View {
    @ObservedObject var timerService: TimerCountdownService
    @ObservedObject var todoService: TodoService

    // Circular Pomodoro clock dial (default 25 minutes)
    @State private var pomodoroMinutes: Int = 25
    @State private var isScrubbingPomodoro: Bool = false

    var body: some View {
        let activePomo = timerService.activePomodoro
        let extraTimers = timerService.timers.filter { $0.id != activePomo?.id }

        HStack(spacing: 12) {
            // Left Module: Warm Amber-Tinted Pomodoro & Timer Card
            VStack(spacing: 7) {
                HStack(spacing: 6) {
                    ZStack {
                        Circle()
                            .fill(Color(red: 1.0, green: 0.58, blue: 0.34).opacity(0.20))
                            .overlay(
                                Circle()
                                    .strokeBorder(Color(red: 1.0, green: 0.72, blue: 0.46).opacity(0.45), lineWidth: 0.75)
                            )
                            .frame(width: 20, height: 20)
                        Image(systemName: "flame.fill")
                            .font(.system(size: 10, weight: .semibold))
                            .foregroundColor(Color(red: 1.0, green: 0.74, blue: 0.46))
                    }

                    Text("Pomodoro Timer")
                        .font(.system(size: 11.5, weight: .bold, design: .rounded))
                        .foregroundColor(.white.opacity(0.95))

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
                            .font(.system(size: 9, weight: .medium, design: .rounded))
                            .foregroundColor(Color(red: 1.0, green: 0.80, blue: 0.62).opacity(isScrubbingPomodoro ? 0.92 : 0.56))
                    }
                }

                Rectangle()
                    .fill(
                        LinearGradient(
                            colors: [Color(red: 1.0, green: 0.68, blue: 0.42).opacity(0.28), Color.clear],
                            startPoint: .leading,
                            endPoint: .trailing
                        )
                    )
                    .frame(height: 0.75)

                Spacer(minLength: 0)

                PomodoroRadialDial(
                    minutes: $pomodoroMinutes,
                    isScrubbing: $isScrubbingPomodoro,
                    activePomodoro: activePomo,
                    onCommitWhileActive: { updatedMinutes in
                        timerService.adjustActivePomodoro(minutes: updatedMinutes)
                    }
                )
                .frame(width: 164, height: 164)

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
            .liquidGlassSurface(
                cornerRadius: 16,
                tint: Color(red: 1.0, green: 0.62, blue: 0.36),
                tintOpacity: 0.06,
                accentBorder: Color(red: 1.0, green: 0.68, blue: 0.42).opacity(0.26)
            )
            .borderBeam(
                size: .md,
                colorVariant: .sunset,
                strength: isScrubbingPomodoro ? 0.85 : 0.70,
                active: (activePomo?.isRunning == true) || isScrubbingPomodoro,
                cornerRadius: 19,
                duration: 4.8
            )

            // Right Module: Cool Glacier-Cyan To-Do List Card (clearly distinct sibling surface)
            VStack(alignment: .leading, spacing: 7) {
                if !extraTimers.isEmpty {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 6) {
                            ForEach(extraTimers) { timer in
                                HStack(spacing: 6) {
                                    Circle()
                                        .fill(timer.color.color)
                                        .frame(width: 6, height: 6)
                                    Text(timer.label)
                                        .font(.system(size: 10, weight: .semibold, design: .rounded))
                                        .foregroundColor(.white.opacity(0.86))
                                        .lineLimit(1)
                                    Text(timer.formattedRemaining)
                                        .font(.system(size: 10, weight: .bold, design: .monospaced))
                                        .foregroundColor(timer.color.color)
                                    Button(action: { timerService.toggleTimer(timer.id) }) {
                                        Image(systemName: timer.isRunning ? "pause.fill" : "play.fill")
                                            .font(.system(size: 8.5, weight: .bold))
                                            .foregroundColor(.white.opacity(0.85))
                                    }
                                    .buttonStyle(.plain)
                                    Button(action: { timerService.removeTimer(timer.id) }) {
                                        Image(systemName: "xmark")
                                            .font(.system(size: 8, weight: .bold))
                                            .foregroundColor(.white.opacity(0.48))
                                    }
                                    .buttonStyle(.plain)
                                }
                                .padding(.horizontal, 9)
                                .padding(.vertical, 4)
                                .background(Color.white.opacity(0.06))
                                .overlay(Capsule().strokeBorder(timer.color.color.opacity(0.35), lineWidth: 0.75))
                                .clipShape(Capsule())
                            }
                        }
                    }
                    .frame(height: 24)
                }

                TodoListView(todo: todoService, isEmbedded: true)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .liquidGlassSurface(
                cornerRadius: 16,
                tint: Color(red: 0.42, green: 0.86, blue: 1.0),
                tintOpacity: 0.055,
                accentBorder: Color(red: 0.56, green: 0.90, blue: 1.0).opacity(0.26)
            )
        }
        .padding(.horizontal, 16)
        .padding(.bottom, 12)
        .padding(.top, 4)
    }
}

// MARK: - 2. Standalone Futuristic Apple-Style "Days Left" Spatial Countdowns Page

struct DaysLeftHubView: View {
    @ObservedObject var timerService: TimerCountdownService

    // New Days-Left event inputs (random futuristic accent color auto-assigned)
    @State private var eventTitle: String = ""
    @State private var eventEmoji: String = "✈️"
    @State private var eventDate: Date = Calendar.current.date(byAdding: .day, value: 14, to: Date()) ?? Date()
    @State private var pinNewEventToNotch: Bool = true
    @State private var countdownWaveTrigger: Int = 0
    @State private var countdownListWaveTrigger: Int = 0
    @State private var recentlyAddedCountdown: Bool = false
    @State private var isCalendarOpen: Bool = false
    @State private var hoveredEmoji: String? = nil
    @FocusState private var isEventInputFocused: Bool
    @Namespace private var emojiPillNS

    private let quickEmojis = ["✈️", "🎂", "🎓", "🚀", "🎉", "❤️", "🏖️", "🎯"]

    var body: some View {
        eventsBody
            .padding(.horizontal, 16)
            .padding(.bottom, 12)
            .padding(.top, 4)
    }

    private var eventsBody: some View {
        HStack(spacing: 12) {
            // Left: Sleek macOS Liquid Glass Countdown Composer with Vertical Distortion Wave rising from the bottom Add Countdown button
            DistortionWaveView(
                trigger: countdownWaveTrigger,
                origin: UnitPoint(x: 0.5, y: 0.89),
                type: .vertical,
                palette: .colorful,
                style: .panelSweep,
                cornerRadius: 16
            ) {
                VStack(alignment: .leading, spacing: 10) {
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

                    // Integrated Selected Emoji + Event Name Liquid Glass Input (soft focus glow only when active)
                    HStack(spacing: 7) {
                        Text(eventEmoji)
                            .font(.system(size: 15))
                            .id(eventEmoji)
                            .transition(.scale(scale: 0.72).combined(with: .opacity))
                            .frame(width: 20, height: 20)

                        TextField("Event name (e.g. Japan Trip)", text: $eventTitle)
                            .textFieldStyle(.plain)
                            .font(.system(size: 11.5, weight: .medium, design: .rounded))
                            .foregroundColor(.white.opacity(0.94))
                            .focused($isEventInputFocused)
                            .onChange(of: eventTitle) { _, newValue in
                                if newValue.count > 42 {
                                    eventTitle = String(newValue.prefix(42))
                                }
                            }
                            .onKeyPress(.escape) {
                                guard !eventTitle.isEmpty else { return .ignored }
                                eventTitle = ""
                                return .handled
                            }

                        if !eventTitle.isEmpty {
                            Button(action: {
                                eventTitle = ""
                                isEventInputFocused = true
                            }) {
                                Image(systemName: "xmark.circle.fill")
                                    .font(.system(size: 11.5, weight: .medium))
                                    .foregroundColor(.white.opacity(0.42))
                            }
                            .buttonStyle(.plain)
                            .help("Clear (Esc)")
                            .transition(.scale(scale: 0.75).combined(with: .opacity))
                        }
                    }
                    .padding(.horizontal, 10)
                    .frame(height: 31)
                    .frame(maxWidth: .infinity)
                    .background(
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .fill(Color.white.opacity(isEventInputFocused ? 0.085 : 0.06))
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .strokeBorder(
                                isEventInputFocused
                                    ? Color(red: 0.62, green: 0.90, blue: 1.0).opacity(0.42)
                                    : Color.white.opacity(0.09),
                                lineWidth: isEventInputFocused ? 1.0 : 0.75
                            )
                    )
                    .shadow(
                        color: isEventInputFocused ? Color(red: 0.46, green: 0.88, blue: 1.0).opacity(0.22) : .clear,
                        radius: isEventInputFocused ? 7 : 0
                    )
                    .contentShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                    .onTapGesture {
                        isEventInputFocused = true
                    }
                    .animation(.easeOut(duration: 0.16), value: isEventInputFocused)
                    .animation(NotchSpring.snappy, value: eventEmoji)

                    // Borderless Emoji Row on a Single Subtle Translucent Liquid Glass Pill Track
                    HStack(spacing: 0) {
                        ForEach(quickEmojis, id: \.self) { em in
                            let selected = (eventEmoji == em)
                            let hovered = (hoveredEmoji == em && !selected)

                            Button(action: {
                                NSHapticFeedbackManager.defaultPerformer.perform(.generic, performanceTime: .default)
                                withAnimation(.spring(response: 0.32, dampingFraction: 0.74)) {
                                    eventEmoji = em
                                }
                            }) {
                                ZStack {
                                    if selected {
                                        // Subtle radial glow behind the active emoji
                                        Circle()
                                            .fill(
                                                RadialGradient(
                                                    colors: [
                                                        Color(red: 0.56, green: 0.90, blue: 1.0).opacity(0.30),
                                                        Color.clear
                                                    ],
                                                    center: .center,
                                                    startRadius: 1,
                                                    endRadius: 15
                                                )
                                            )
                                            .frame(width: 28, height: 28)

                                        // Sliding frosted-glass pill animated via matchedGeometryEffect
                                        Capsule(style: .continuous)
                                            .fill(Color.white.opacity(0.15))
                                            .overlay(
                                                Capsule(style: .continuous)
                                                    .strokeBorder(
                                                        LinearGradient(
                                                            colors: [Color.white.opacity(0.28), Color.white.opacity(0.08)],
                                                            startPoint: .top,
                                                            endPoint: .bottom
                                                        ),
                                                        lineWidth: 0.75
                                                    )
                                            )
                                            .matchedGeometryEffect(id: "selectedEmojiGlassPill", in: emojiPillNS)
                                    }

                                    Text(em)
                                        .font(.system(size: 13.5))
                                        .scaleEffect(selected ? 1.12 : (hovered ? 1.04 : 0.95))
                                        .opacity(selected ? 1.0 : (hovered ? 0.90 : 0.55))
                                }
                                .frame(maxWidth: .infinity)
                                .frame(height: 26)
                                .contentShape(Capsule())
                            }
                            .buttonStyle(.plain)
                            .onHover { isOver in
                                withAnimation(.easeOut(duration: 0.14)) {
                                    hoveredEmoji = isOver ? em : (hoveredEmoji == em ? nil : hoveredEmoji)
                                }
                            }
                        }
                    }
                    .padding(3)
                    .frame(maxWidth: .infinity)
                    .background(
                        Capsule(style: .continuous)
                            .fill(Color.white.opacity(0.05))
                    )
                    .overlay(
                        Capsule(style: .continuous)
                            .strokeBorder(Color.white.opacity(0.08), lineWidth: 0.7)
                    )

                    // Date Trigger Pill (primary date + understated delta) + High-Contrast Primary Pin CTA
                    HStack(spacing: 7) {
                        Button(action: {
                            withAnimation(NotchSpring.fluid) {
                                isCalendarOpen.toggle()
                            }
                            NSHapticFeedbackManager.defaultPerformer.perform(.generic, performanceTime: .default)
                        }) {
                            HStack(spacing: 6) {
                                Image(systemName: "calendar")
                                    .font(.system(size: 10, weight: .semibold))
                                    .foregroundColor(
                                        isCalendarOpen
                                            ? Color(red: 0.62, green: 0.92, blue: 1.0)
                                            : .white.opacity(0.58)
                                    )

                                Text(formattedEventDateChip)
                                    .font(.system(size: 11, weight: .semibold, design: .rounded))
                                    .foregroundColor(.white.opacity(0.95))
                                    .lineLimit(1)

                                Text(eventDeltaShortBadge)
                                    .font(.system(size: 8.5, weight: .medium, design: .monospaced))
                                    .padding(.horizontal, 4.5)
                                    .padding(.vertical, 1)
                                    .background(Color.white.opacity(0.06))
                                    .foregroundColor(.white.opacity(0.48))
                                    .clipShape(Capsule())

                                Spacer(minLength: 0)

                                Image(systemName: isCalendarOpen ? "chevron.right" : "chevron.down")
                                    .font(.system(size: 8, weight: .bold))
                                    .foregroundColor(.white.opacity(0.38))
                            }
                            .padding(.horizontal, 10)
                            .frame(height: 30)
                            .frame(maxWidth: .infinity)
                            .background(
                                Capsule(style: .continuous)
                                    .fill(Color.white.opacity(isCalendarOpen ? 0.11 : 0.06))
                            )
                            .overlay(
                                Capsule(style: .continuous)
                                    .strokeBorder(
                                        isCalendarOpen
                                            ? Color(red: 0.62, green: 0.90, blue: 1.0).opacity(0.36)
                                            : Color.white.opacity(0.09),
                                        lineWidth: 0.75
                                    )
                            )
                            .contentShape(Capsule())
                        }
                        .buttonStyle(TactileSpringButtonStyle(scale: 0.96))
                        .help("Open futuristic calendar picker")

                        // High-Contrast Primary Pin CTA
                        Button(action: {
                            NSHapticFeedbackManager.defaultPerformer.perform(.alignment, performanceTime: .default)
                            withAnimation(NotchSpring.snappy) {
                                pinNewEventToNotch.toggle()
                            }
                        }) {
                            HStack(spacing: 4) {
                                Image(systemName: pinNewEventToNotch ? "pin.fill" : "pin")
                                    .font(.system(size: 9.5, weight: .bold))
                                Text("Pin")
                                    .font(.system(size: 10.5, weight: .bold, design: .rounded))
                            }
                            .padding(.horizontal, 11)
                            .frame(height: 30)
                            .background(
                                Capsule(style: .continuous)
                                    .fill(
                                        pinNewEventToNotch
                                            ? Color.white.opacity(0.95)
                                            : Color.white.opacity(0.07)
                                    )
                            )
                            .overlay(
                                Capsule(style: .continuous)
                                    .strokeBorder(
                                        pinNewEventToNotch
                                            ? Color.white.opacity(0.35)
                                            : Color.white.opacity(0.10),
                                        lineWidth: 0.75
                                    )
                            )
                            .foregroundColor(
                                pinNewEventToNotch
                                    ? Color(red: 0.05, green: 0.07, blue: 0.12)
                                    : .white.opacity(0.76)
                            )
                            .shadow(
                                color: pinNewEventToNotch ? Color.white.opacity(0.16) : .clear,
                                radius: pinNewEventToNotch ? 6 : 0
                            )
                            .contentShape(Capsule())
                        }
                        .buttonStyle(TactileSpringButtonStyle(scale: 0.96))
                        .help("Pin countdown to collapsed notch")
                    }

                    // Reserve bottom slot for the unbent overlay "Add Countdown" button
                    Spacer(minLength: 36)
                }
                .padding(11)
                .frame(width: 266)
                .frame(maxHeight: .infinity)
                .liquidGlassSurface(
                    cornerRadius: 16,
                    tint: .white,
                    tintOpacity: 0.045,
                    accentBorder: Color.white.opacity(0.10)
                )
            } overlay: {
                // Live unbent source button anchored at bottom (wave opens upward from here!)
                VStack {
                    Spacer(minLength: 0)
                    let isDisabled = eventTitle.trimmingCharacters(in: .whitespaces).isEmpty
                    Button(action: {
                        let trimmed = eventTitle.trimmingCharacters(in: .whitespacesAndNewlines)
                        guard !trimmed.isEmpty else { return }
                        let randomColor = TimerPresetColor.allCases.randomElement() ?? .cyan
                        NSHapticFeedbackManager.defaultPerformer.perform(.alignment, performanceTime: .default)

                        // Launch colourful vertical Distortion Wave upward from the button
                        countdownWaveTrigger &+= 1
                        let waveSnapshot = countdownWaveTrigger
                        withAnimation(NotchSpring.snappy) {
                            recentlyAddedCountdown = true
                            isCalendarOpen = false
                        }

                        timerService.addEvent(
                            title: trimmed,
                            emoji: eventEmoji,
                            targetDate: eventDate,
                            color: randomColor,
                            pinToNotch: pinNewEventToNotch
                        )
                        eventTitle = ""

                        // Carry the colourful wave horizontally across into the Days Left list
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.06) {
                            countdownListWaveTrigger &+= 1
                        }
                        DispatchQueue.main.asyncAfter(deadline: .now() + 1.15) {
                            if countdownWaveTrigger == waveSnapshot {
                                withAnimation(NotchSpring.snappy) {
                                    recentlyAddedCountdown = false
                                }
                            }
                        }
                    }) {
                        if recentlyAddedCountdown {
                            HStack(spacing: 5) {
                                Image(systemName: "checkmark.circle.fill")
                                    .font(.system(size: 10.5, weight: .bold))
                                    .symbolEffect(.bounce, value: countdownWaveTrigger)
                                Text("Added to Horizon")
                                    .font(.system(size: 10.5, weight: .bold, design: .rounded))
                            }
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 7)
                            .background(
                                LinearGradient(
                                    colors: [
                                        Color(red: 0.28, green: 0.84, blue: 1.0).opacity(0.36),
                                        Color(red: 0.66, green: 0.46, blue: 1.0).opacity(0.34)
                                    ],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                )
                            )
                            .overlay(
                                Capsule()
                                    .strokeBorder(
                                        LinearGradient(
                                            colors: [Color.white.opacity(0.65), Color(red: 0.56, green: 0.90, blue: 1.0).opacity(0.55)],
                                            startPoint: .topLeading,
                                            endPoint: .bottomTrailing
                                        ),
                                        lineWidth: 0.85
                                    )
                            )
                            .foregroundColor(.white)
                            .clipShape(Capsule())
                            .shadow(color: Color(red: 0.36, green: 0.86, blue: 1.0).opacity(0.45), radius: 8)
                        } else if isDisabled {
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
                    .disabled(isDisabled && !recentlyAddedCountdown)
                }
                .padding(11)
            }
            .frame(width: 266)
            .frame(maxHeight: .infinity)

            // Right: Futuristic Apple Spatial Countdowns Column (or Spatial Calendar Picker when open)
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 6) {
                    Text(isCalendarOpen ? "Select Target Date" : "Days Left")
                        .font(.system(size: 11, weight: .semibold, design: .rounded))
                        .foregroundColor(.white.opacity(0.90))
                    MetalBadge(
                        text: isCalendarOpen ? "CALENDAR" : "\(timerService.events.count)",
                        preset: isCalendarOpen ? .chromatic : .silver
                    )
                    Spacer()
                    Text(isCalendarOpen ? "TAP ANY DAY OR QUICK JUMP" : "PIN 1 TO PEEK ON NOTCH")
                        .font(.system(size: 8.5, weight: .bold, design: .monospaced))
                        .tracking(0.8)
                        .foregroundColor(Color(red: 0.66, green: 0.88, blue: 1.0).opacity(0.46))
                }

                if isCalendarOpen {
                    SpatialCalendarView(
                        selectedDate: $eventDate,
                        onClose: {
                            withAnimation(NotchSpring.fluid) {
                                isCalendarOpen = false
                            }
                        }
                    )
                    .transition(.liquidMorph)
                } else {
                    DistortionWaveView(
                        trigger: countdownListWaveTrigger,
                        origin: UnitPoint(x: 0.04, y: 0.84),
                        type: .horizontal,
                        palette: .colorful,
                        style: .panelSweep,
                        cornerRadius: 15
                    ) {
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
                                        .transition(.autoAnimateItem)
                                        .scrollDrivenDepth()
                                    }
                                }
                                .autoAnimateList(value: timerService.events.map(\.id))
                                .padding(.vertical, 1)
                            }
                            .frame(maxHeight: .infinity)
                        }
                    }
                    .transition(.liquidMorph)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .animation(NotchSpring.fluid, value: isCalendarOpen)
        }
    }

    private var formattedEventDateChip: String {
        Self.eventChipFormatter.string(from: eventDate)
    }

    private var eventDeltaShortBadge: String {
        let cal = Calendar.current
        let days = cal.dateComponents([.day], from: cal.startOfDay(for: Date()), to: cal.startOfDay(for: eventDate)).day ?? 0
        if days == 0 { return "TODAY" }
        return days > 0 ? "+\(days)d" : "\(days)d"
    }

    private static let eventChipFormatter: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "MMM d, yyyy"
        return f
    }()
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

