import AppKit
import SwiftUI

/// Futuristic Apple Spatial Prism Obsidian Calendar for selecting Days Left countdown dates.
/// Lives natively inside the expanded notch (no legacy AppKit DatePicker or focus-stealing popover).
struct SpatialCalendarView: View {
    @Binding var selectedDate: Date
    let onClose: () -> Void

    @State private var displayedMonth: Date
    @State private var hoveredDay: Date? = nil
    @State private var monthForward: Bool = true
    @State private var monthStepID: Int = 0

    private let calendar: Calendar = {
        var cal = Calendar.current
        cal.firstWeekday = 1 // Sunday
        return cal
    }()

    private let weekdays = ["S", "M", "T", "W", "T", "F", "S"]
    private let quickOffsets: [(label: String, days: Int)] = [
        ("+7d", 7),
        ("+14d", 14),
        ("+30d", 30),
        ("+90d", 90),
        ("+180d", 180),
        ("+1y", 365)
    ]

    init(selectedDate: Binding<Date>, onClose: @escaping () -> Void) {
        self._selectedDate = selectedDate
        self.onClose = onClose
        let comps = Calendar.current.dateComponents([.year, .month], from: selectedDate.wrappedValue)
        let startOfMonth = Calendar.current.date(from: comps) ?? selectedDate.wrappedValue
        self._displayedMonth = State(initialValue: startOfMonth)
    }

    var body: some View {
        HStack(spacing: 10) {
            // Left Telemetry & Quick-Horizon Rail
            VStack(alignment: .leading, spacing: 7) {
                VStack(alignment: .leading, spacing: 1) {
                    Text(deltaCaption)
                        .font(.system(size: 8, weight: .bold, design: .monospaced))
                        .tracking(1.0)
                        .foregroundColor(Color(red: 0.56, green: 0.90, blue: 1.0).opacity(0.75))

                    HStack(alignment: .firstTextBaseline, spacing: 3) {
                        Text("\(abs(daysFromToday))")
                            .font(.system(size: 24, weight: .bold, design: .rounded))
                            .monospacedDigit()
                            .foregroundStyle(
                                LinearGradient(
                                    colors: [
                                        .white,
                                        Color(red: 0.54, green: 0.90, blue: 1.0),
                                        Color(red: 0.72, green: 0.60, blue: 1.0)
                                    ],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                )
                            )
                            .contentTransition(.numericText())
                        Text(abs(daysFromToday) == 1 ? "DAY" : "DAYS")
                            .font(.system(size: 8.5, weight: .bold, design: .monospaced))
                            .foregroundColor(.white.opacity(0.55))
                    }

                    Text(formattedFullTarget)
                        .font(.system(size: 9.5, weight: .semibold, design: .rounded))
                        .foregroundColor(.white.opacity(0.78))
                        .lineLimit(1)
                }

                Rectangle()
                    .fill(
                        LinearGradient(
                            colors: [Color(red: 0.56, green: 0.88, blue: 1.0).opacity(0.32), Color.clear],
                            startPoint: .leading,
                            endPoint: .trailing
                        )
                    )
                    .frame(height: 0.8)

                Text("QUICK JUMP")
                    .font(.system(size: 7.5, weight: .bold, design: .monospaced))
                    .tracking(0.9)
                    .foregroundColor(.white.opacity(0.42))

                LazyVGrid(
                    columns: [GridItem(.flexible(), spacing: 4), GridItem(.flexible(), spacing: 4)],
                    spacing: 4
                ) {
                    ForEach(quickOffsets, id: \.days) { preset in
                        let isMatch = (daysFromToday == preset.days)
                        Button(action: { selectOffsetDays(preset.days) }) {
                            Text(preset.label)
                                .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 4)
                                .background(
                                    isMatch
                                        ? LinearGradient(
                                            colors: [
                                                Color(red: 0.42, green: 0.86, blue: 1.0).opacity(0.28),
                                                Color(red: 0.62, green: 0.48, blue: 1.0).opacity(0.24)
                                            ],
                                            startPoint: .topLeading,
                                            endPoint: .bottomTrailing
                                        )
                                        : LinearGradient(
                                            colors: [Color.white.opacity(0.06), Color.white.opacity(0.04)],
                                            startPoint: .topLeading,
                                            endPoint: .bottomTrailing
                                        )
                                )
                                .overlay(
                                    RoundedRectangle(cornerRadius: 7, style: .continuous)
                                        .strokeBorder(
                                            isMatch
                                                ? Color(red: 0.66, green: 0.92, blue: 1.0).opacity(0.62)
                                                : Color.white.opacity(0.10),
                                            lineWidth: 0.75
                                        )
                                )
                                .foregroundColor(isMatch ? .white : .white.opacity(0.74))
                                .clipShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
                                .contentShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
                        }
                        .buttonStyle(TactileSpringButtonStyle(scale: 0.92))
                    }
                }

                Spacer(minLength: 0)
            }
            .frame(width: 106)

            // Vertical Specular Prism Divider
            Rectangle()
                .fill(
                    LinearGradient(
                        colors: [
                            Color.clear,
                            Color(red: 0.62, green: 0.90, blue: 1.0).opacity(0.24),
                            Color.clear
                        ],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
                .frame(width: 0.8)

            // Right Interactive Spatial Month Grid
            VStack(spacing: 4.5) {
                // Header: Month/Year + Today + Nav + Done
                HStack(spacing: 5) {
                    MetalText(
                        text: monthYearTitle.uppercased(),
                        preset: .chromatic,
                        size: 10.5,
                        weight: .bold,
                        tracking: 1.0
                    )

                    Spacer(minLength: 4)

                    Button(action: jumpToToday) {
                        Text("Today")
                            .font(.system(size: 8.5, weight: .bold, design: .rounded))
                            .padding(.horizontal, 6.5)
                            .padding(.vertical, 3)
                            .background(Color.white.opacity(0.07))
                            .overlay(Capsule().strokeBorder(Color.white.opacity(0.14), lineWidth: 0.7))
                            .foregroundColor(.white.opacity(0.78))
                            .clipShape(Capsule())
                    }
                    .buttonStyle(TactileSpringButtonStyle(scale: 0.92))

                    Button(action: { shiftMonth(by: -1) }) {
                        Image(systemName: "chevron.left")
                            .font(.system(size: 9, weight: .bold))
                            .frame(width: 20, height: 20)
                            .background(Color.white.opacity(0.07))
                            .overlay(Circle().strokeBorder(Color.white.opacity(0.14), lineWidth: 0.7))
                            .foregroundColor(.white.opacity(0.84))
                            .clipShape(Circle())
                    }
                    .buttonStyle(TactileSpringButtonStyle(scale: 0.90))

                    Button(action: { shiftMonth(by: 1) }) {
                        Image(systemName: "chevron.right")
                            .font(.system(size: 9, weight: .bold))
                            .frame(width: 20, height: 20)
                            .background(Color.white.opacity(0.07))
                            .overlay(Circle().strokeBorder(Color.white.opacity(0.14), lineWidth: 0.7))
                            .foregroundColor(.white.opacity(0.84))
                            .clipShape(Circle())
                    }
                    .buttonStyle(TactileSpringButtonStyle(scale: 0.90))

                    Button(action: onClose) {
                        HStack(spacing: 3) {
                            Image(systemName: "checkmark")
                                .font(.system(size: 8, weight: .bold))
                            Text("Done")
                                .font(.system(size: 9, weight: .bold, design: .rounded))
                        }
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(
                            LinearGradient(
                                colors: [
                                    Color(red: 0.44, green: 0.88, blue: 1.0).opacity(0.28),
                                    Color(red: 0.64, green: 0.50, blue: 1.0).opacity(0.24)
                                ],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                        .overlay(
                            Capsule()
                                .strokeBorder(Color(red: 0.72, green: 0.94, blue: 1.0).opacity(0.55), lineWidth: 0.75)
                        )
                        .foregroundColor(.white)
                        .clipShape(Capsule())
                    }
                    .buttonStyle(TactileSpringButtonStyle(scale: 0.93))
                }

                // Weekday labels
                HStack(spacing: 2) {
                    ForEach(Array(weekdays.enumerated()), id: \.offset) { _, day in
                        Text(day)
                            .font(.system(size: 8, weight: .bold, design: .monospaced))
                            .foregroundColor(Color(red: 0.62, green: 0.88, blue: 1.0).opacity(0.52))
                            .frame(maxWidth: .infinity)
                    }
                }

                // 7x6 Spatial Day Matrix
                let cells = monthDayCells()
                LazyVGrid(
                    columns: Array(repeating: GridItem(.flexible(), spacing: 2), count: 7),
                    spacing: 2
                ) {
                    ForEach(cells) { cell in
                        dayCellView(cell)
                    }
                }
                .id(monthStepID)
                .transition(.directionalSlide(forward: monthForward))
                .animation(NotchSpring.snappy, value: monthStepID)

                Spacer(minLength: 0)
            }
            .frame(maxWidth: .infinity)
        }
        .padding(9)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .liquidGlassSurface(
            cornerRadius: 15,
            tint: Color(red: 0.44, green: 0.86, blue: 1.0),
            tintOpacity: 0.06,
            accentBorder: Color(red: 0.64, green: 0.92, blue: 1.0).opacity(0.32)
        )
    }

    // MARK: - Day Cell

    private struct DayCell: Identifiable {
        let id: Date
        let date: Date
        let dayNumber: Int
        let isInDisplayedMonth: Bool
    }

    @ViewBuilder
    private func dayCellView(_ cell: DayCell) -> some View {
        let todayStart = calendar.startOfDay(for: Date())
        let selectedStart = calendar.startOfDay(for: selectedDate)
        let cellStart = calendar.startOfDay(for: cell.date)

        let isSelected = (cellStart == selectedStart)
        let isToday = (cellStart == todayStart)
        let isInHorizonSpan = (cellStart > todayStart && cellStart < selectedStart)
        let isPast = (cellStart < todayStart)
        let isHovered = (hoveredDay == cellStart)

        Button(action: { selectDate(cell.date) }) {
            ZStack {
                // Soft luminous horizon span trail connecting Today -> Selected Target Date
                if isInHorizonSpan {
                    RoundedRectangle(cornerRadius: 5.5, style: .continuous)
                        .fill(
                            LinearGradient(
                                colors: [
                                    Color(red: 0.42, green: 0.86, blue: 1.0).opacity(cell.isInDisplayedMonth ? 0.14 : 0.06),
                                    Color(red: 0.64, green: 0.50, blue: 1.0).opacity(cell.isInDisplayedMonth ? 0.12 : 0.05)
                                ],
                                startPoint: .leading,
                                endPoint: .trailing
                            )
                        )
                        .frame(height: 18)
                }

                // Selected glowing Spatial Prism orb
                if isSelected {
                    RoundedRectangle(cornerRadius: 6.5, style: .continuous)
                        .fill(
                            LinearGradient(
                                colors: [
                                    Color(red: 0.46, green: 0.88, blue: 1.0),
                                    Color(red: 0.66, green: 0.52, blue: 1.0)
                                ],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 6.5, style: .continuous)
                                .strokeBorder(Color.white.opacity(0.65), lineWidth: 0.8)
                        )
                        .shadow(color: Color(red: 0.46, green: 0.88, blue: 1.0).opacity(0.55), radius: 4.5)
                        .frame(width: 25, height: 19)
                } else if isHovered {
                    RoundedRectangle(cornerRadius: 6.5, style: .continuous)
                        .fill(Color.white.opacity(0.12))
                        .overlay(
                            RoundedRectangle(cornerRadius: 6.5, style: .continuous)
                                .strokeBorder(Color(red: 0.72, green: 0.94, blue: 1.0).opacity(0.40), lineWidth: 0.7)
                        )
                        .frame(width: 25, height: 19)
                } else if isToday {
                    RoundedRectangle(cornerRadius: 6.5, style: .continuous)
                        .strokeBorder(Color(red: 0.52, green: 0.88, blue: 1.0).opacity(0.75), lineWidth: 1.0)
                        .frame(width: 25, height: 19)
                }

                Text("\(cell.dayNumber)")
                    .font(.system(size: 9.5, weight: isSelected ? .bold : (isToday ? .semibold : .medium), design: .rounded))
                    .monospacedDigit()
                    .foregroundColor(
                        isSelected
                            ? Color(red: 0.03, green: 0.05, blue: 0.10)
                            : (!cell.isInDisplayedMonth
                                ? .white.opacity(0.20)
                                : (isPast ? .white.opacity(0.36) : .white.opacity(0.92)))
                    )
            }
            .frame(maxWidth: .infinity)
            .frame(height: 19.5)
            .contentShape(Rectangle())
        }
        .buttonStyle(TactileSpringButtonStyle(scale: 0.90))
        .onHover { hovering in
            hoveredDay = hovering ? cellStart : (hoveredDay == cellStart ? nil : hoveredDay)
        }
    }

    // MARK: - Actions & Date Calculations

    private func selectDate(_ date: Date) {
        NSHapticFeedbackManager.defaultPerformer.perform(.alignment, performanceTime: .default)
        withAnimation(NotchSpring.snappy) {
            selectedDate = date
        }
        let targetMonth = startOfMonth(for: date)
        if targetMonth != displayedMonth {
            monthForward = targetMonth > displayedMonth
            displayedMonth = targetMonth
            monthStepID &+= 1
        }
    }

    private func selectOffsetDays(_ days: Int) {
        let today = calendar.startOfDay(for: Date())
        guard let target = calendar.date(byAdding: .day, value: days, to: today) else { return }
        selectDate(target)
    }

    private func jumpToToday() {
        let today = calendar.startOfDay(for: Date())
        let targetMonth = startOfMonth(for: today)
        if targetMonth != displayedMonth {
            monthForward = targetMonth > displayedMonth
            displayedMonth = targetMonth
            monthStepID &+= 1
        }
        NSHapticFeedbackManager.defaultPerformer.perform(.generic, performanceTime: .default)
    }

    private func shiftMonth(by delta: Int) {
        guard let next = calendar.date(byAdding: .month, value: delta, to: displayedMonth) else { return }
        monthForward = delta > 0
        displayedMonth = startOfMonth(for: next)
        monthStepID &+= 1
        NSHapticFeedbackManager.defaultPerformer.perform(.generic, performanceTime: .default)
    }

    private func startOfMonth(for date: Date) -> Date {
        let comps = calendar.dateComponents([.year, .month], from: date)
        return calendar.date(from: comps) ?? date
    }

    private func monthDayCells() -> [DayCell] {
        let monthStart = startOfMonth(for: displayedMonth)
        let weekdayOfFirst = calendar.component(.weekday, from: monthStart) // 1 = Sun ... 7 = Sat
        let leadingPad = (weekdayOfFirst - calendar.firstWeekday + 7) % 7

        guard let gridStart = calendar.date(byAdding: .day, value: -leadingPad, to: monthStart) else {
            return []
        }

        let targetMonthComp = calendar.component(.month, from: monthStart)
        let targetYearComp = calendar.component(.year, from: monthStart)

        return (0..<42).compactMap { offset in
            guard let date = calendar.date(byAdding: .day, value: offset, to: gridStart) else { return nil }
            let dayNum = calendar.component(.day, from: date)
            let inMonth = calendar.component(.month, from: date) == targetMonthComp &&
                          calendar.component(.year, from: date) == targetYearComp
            return DayCell(id: date, date: date, dayNumber: dayNum, isInDisplayedMonth: inMonth)
        }
    }

    private var daysFromToday: Int {
        let today = calendar.startOfDay(for: Date())
        let target = calendar.startOfDay(for: selectedDate)
        return calendar.dateComponents([.day], from: today, to: target).day ?? 0
    }

    private var deltaCaption: String {
        let d = daysFromToday
        if d == 0 { return "TARGET · TODAY" }
        if d > 0 { return "HORIZON DELTA" }
        return "DAYS AGO"
    }

    private var monthYearTitle: String {
        Self.monthYearFormatter.string(from: displayedMonth)
    }

    private var formattedFullTarget: String {
        Self.targetDateFormatter.string(from: selectedDate)
    }

    private static let monthYearFormatter: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "MMMM yyyy"
        return f
    }()

    private static let targetDateFormatter: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "EEE · MMM d, yyyy"
        return f
    }()
}
