import SwiftUI

private enum ScreenTimePeriod: String, CaseIterable, Identifiable {
    case daily = "Daily"
    case weekly = "Weekly"
    var id: String { rawValue }
}

private enum ScreenTimeGrouping: String, CaseIterable, Identifiable {
    case byApp = "Apps"
    case byCategory = "Categories"
    var id: String { rawValue }
}

struct ScreenTimeView: View {
    @ObservedObject var screenTime: ScreenTimeService
    @State private var period: ScreenTimePeriod = .daily
    @State private var grouping: ScreenTimeGrouping = .byApp
    @Namespace private var periodNS
    @Namespace private var groupNS

    private var isWeekly: Bool { period == .weekly }

    var body: some View {
        let apps = screenTime.appsBreakdown(weekly: isWeekly)
        let categories = screenTime.categoriesBreakdown(weekly: isWeekly)
        let total = screenTime.totalDuration(weekly: isWeekly)

        HStack(spacing: 14) {
            // Left visual column: Donut (Daily) or 7-Day Bar Chart (Weekly)
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 6) {
                    // Daily / Weekly prismatic pill
                    HStack(spacing: 2) {
                        ForEach(ScreenTimePeriod.allCases) { item in
                            let isSelected = (period == item)
                            Button(action: {
                                withAnimation(NotchSpring.snappy) {
                                    period = item
                                }
                            }) {
                                Text(item.rawValue)
                                    .font(.system(size: 10.5, weight: isSelected ? .semibold : .medium, design: .rounded))
                                    .foregroundColor(isSelected ? .white : .white.opacity(0.56))
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 4)
                                    .background {
                                        if isSelected {
                                            Capsule()
                                                .fill(
                                                    LinearGradient(
                                                        colors: [
                                                            Color(red: 0.68, green: 0.90, blue: 1.0).opacity(0.22),
                                                            Color(red: 0.62, green: 0.50, blue: 1.0).opacity(0.16)
                                                        ],
                                                        startPoint: .topLeading,
                                                        endPoint: .bottomTrailing
                                                    )
                                                )
                                                .overlay(
                                                    Capsule()
                                                        .strokeBorder(
                                                            LinearGradient(
                                                                colors: [Color(red: 0.76, green: 0.94, blue: 1.0).opacity(0.54), Color(red: 0.68, green: 0.56, blue: 1.0).opacity(0.26)],
                                                                startPoint: .topLeading,
                                                                endPoint: .bottomTrailing
                                                            ),
                                                            lineWidth: 0.85
                                                        )
                                                )
                                                .matchedGeometryEffect(id: "periodPill", in: periodNS)
                                        }
                                    }
                                    .contentShape(Capsule())
                            }
                            .buttonStyle(TactileSpringButtonStyle(scale: 0.96))
                        }
                    }
                    .padding(2.5)
                    .background(
                        ZStack {
                            Capsule().fill(Color(red: 0.02, green: 0.03, blue: 0.06).opacity(0.52))
                            Capsule().fill(.ultraThinMaterial)
                        }
                    )
                    .overlay(Capsule().strokeBorder(Color(red: 0.70, green: 0.90, blue: 1.0).opacity(0.18), lineWidth: 0.75))
                    .clipShape(Capsule())

                    Spacer()

                    // Live tracking pulse indicator
                    HStack(spacing: 5) {
                        Circle()
                            .fill(screenTime.activeAppCategory.color)
                            .frame(width: 6, height: 6)
                            .shadow(color: screenTime.activeAppCategory.color, radius: 4)
                        Text(screenTime.activeAppName)
                            .font(.system(size: 10, weight: .medium, design: .rounded))
                            .foregroundColor(.white.opacity(0.76))
                            .lineLimit(1)
                    }
                    .padding(.horizontal, 8.5)
                    .padding(.vertical, 3.5)
                    .background(Color(red: 0.025, green: 0.04, blue: 0.075).opacity(0.54))
                    .overlay(Capsule().strokeBorder(Color(red: 0.70, green: 0.90, blue: 1.0).opacity(0.18), lineWidth: 0.7))
                    .clipShape(Capsule())
                }

                // Spatial Obsidian Chart Chamber
                ZStack {
                    if isWeekly {
                        WeeklyBarChartView(
                            points: screenTime.weeklyChartPoints(),
                            totalSeconds: total
                        )
                        .padding(12)
                        .transition(.liquidMorph)
                    } else {
                        CategoryDonutChartView(
                            categories: categories,
                            totalSeconds: total
                        )
                        .padding(10)
                        .transition(.liquidMorph)
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .liquidGlassSurface(cornerRadius: 15, tint: .cyan, tintOpacity: 0.05)
                .animation(NotchSpring.fluid, value: isWeekly)
            }
            .frame(width: 248)

            // Fading prismatic optical filament divider
            Rectangle()
                .fill(
                    LinearGradient(
                        colors: [.clear, Color(red: 0.62, green: 0.89, blue: 1.0).opacity(0.24), Color.white.opacity(0.14), .clear],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
                .frame(width: 1)
                .padding(.vertical, 8)

            // Right column: Breakdown by App or Category
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    HStack(spacing: 2) {
                        ForEach(ScreenTimeGrouping.allCases) { item in
                            let isSelected = (grouping == item)
                            Button(action: {
                                withAnimation(NotchSpring.snappy) {
                                    grouping = item
                                }
                            }) {
                                Text(item.rawValue)
                                    .font(.system(size: 10.5, weight: isSelected ? .semibold : .medium, design: .rounded))
                                    .foregroundColor(isSelected ? .white : .white.opacity(0.58))
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 4)
                                    .background {
                                        if isSelected {
                                            Capsule()
                                                .fill(Color.white.opacity(0.16))
                                                .overlay(Capsule().strokeBorder(Color(red: 0.74, green: 0.92, blue: 1.0).opacity(0.32), lineWidth: 0.75))
                                                .matchedGeometryEffect(id: "groupPill", in: groupNS)
                                        }
                                    }
                                    .contentShape(Capsule())
                            }
                            .buttonStyle(TactileSpringButtonStyle(scale: 0.96))
                        }
                    }
                    .padding(2.5)
                    .background(Color(red: 0.02, green: 0.03, blue: 0.06).opacity(0.52))
                    .overlay(Capsule().strokeBorder(Color(red: 0.70, green: 0.90, blue: 1.0).opacity(0.18), lineWidth: 0.75))
                    .clipShape(Capsule())

                    Spacer()

                    if !isWeekly && total > 0 {
                        Button(action: { screenTime.resetToday() }) {
                            Text("Reset Today")
                                .font(.system(size: 10, weight: .medium, design: .rounded))
                                .foregroundColor(.white.opacity(0.48))
                        }
                        .buttonStyle(TactileSpringButtonStyle(scale: 0.95))
                    }
                }

                if (grouping == .byApp && apps.isEmpty) || (grouping == .byCategory && categories.isEmpty) {
                    VStack(spacing: 8) {
                        ZStack {
                            Circle()
                                .stroke(Color(red: 0.62, green: 0.88, blue: 1.0).opacity(0.24), style: StrokeStyle(lineWidth: 0.9, dash: [3, 4]))
                                .frame(width: 48, height: 48)
                            Image(systemName: "chart.pie.fill")
                                .font(.system(size: 18))
                                .foregroundColor(Color(red: 0.68, green: 0.90, blue: 1.0).opacity(0.70))
                        }
                        Text("Tracking your day…")
                            .font(.system(size: 12, weight: .semibold, design: .rounded))
                            .foregroundColor(.white.opacity(0.84))
                        Text("Use your Mac normally and your app & category breakdown appears here live.")
                            .font(.system(size: 10.5))
                            .foregroundColor(.white.opacity(0.46))
                            .multilineTextAlignment(.center)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .liquidGlassSurface(cornerRadius: 13, tint: .cyan, tintOpacity: 0.04)
                } else {
                    ScrollView(.vertical, showsIndicators: false) {
                        LazyVStack(spacing: 7) {
                            if grouping == .byApp {
                                let maxAppSecs = max(1, apps.first?.seconds ?? 1)
                                ForEach(Array(apps.prefix(12).enumerated()), id: \.element.id) { idx, app in
                                    AppUsageRow(
                                        entry: app,
                                        icon: screenTime.appIcon(for: app),
                                        ratio: app.seconds / maxAppSecs
                                    )
                                    .staggeredEntrance(index: idx)
                                    .transition(.autoAnimateItem)
                                    .scrollDrivenDepth()
                                }
                            } else {
                                ForEach(Array(categories.enumerated()), id: \.element.id) { idx, cat in
                                    CategoryUsageRow(breakdown: cat)
                                        .staggeredEntrance(index: idx)
                                        .transition(.autoAnimateItem)
                                        .scrollDrivenDepth()
                                }
                            }
                        }
                        .autoAnimateList(value: grouping)
                        .padding(.vertical, 2)
                    }
                }
            }
            .frame(maxWidth: .infinity)
        }
        .padding(.horizontal, 16)
        .padding(.bottom, 12)
        .padding(.top, 4)
    }
}

private struct CategoryDonutChartView: View {
    let categories: [CategoryBreakdown]
    let totalSeconds: TimeInterval

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var sweepProgress: CGFloat = 0

    var body: some View {
        VStack(spacing: 9) {
            ZStack {
                // Futuristic outer orbital telemetry ring
                Circle()
                    .stroke(
                        Color(red: 0.62, green: 0.88, blue: 1.0).opacity(0.20),
                        style: StrokeStyle(lineWidth: 0.8, dash: [2, 5])
                    )
                    .frame(width: 146, height: 146)

                // Recessed obsidian dial face
                Circle()
                    .fill(Color(red: 0.02, green: 0.03, blue: 0.06).opacity(0.50))
                    .overlay(Circle().strokeBorder(Color.white.opacity(0.08), lineWidth: 0.7))
                    .frame(width: 108, height: 108)

                Circle()
                    .stroke(Color.white.opacity(0.08), lineWidth: 13)

                ForEach(Array(slices.enumerated()), id: \.offset) { _, slice in
                    let factor = reduceMotion ? 1.0 : sweepProgress
                    let targetEnd = max(slice.start, slice.end - 0.012)
                    let animatedStart = slice.start * factor
                    let animatedEnd = targetEnd * factor
                    Circle()
                        .trim(from: animatedStart, to: max(animatedStart, animatedEnd))
                        .stroke(
                            slice.color,
                            style: StrokeStyle(lineWidth: 13, lineCap: .round)
                        )
                        .rotationEffect(.degrees(-90))
                        .shadow(color: slice.color.opacity(0.45), radius: 5)
                        .animation(.spring(response: 0.55, dampingFraction: 0.82), value: slice.end)
                }

                VStack(spacing: 2) {
                    Text(ScreenTimeService.formatDuration(totalSeconds))
                        .font(.system(size: 16.5, weight: .bold, design: .rounded))
                        .monospacedDigit()
                        .foregroundColor(.white)
                        .contentTransition(.numericText())
                    Text("TODAY")
                        .font(.system(size: 8.5, weight: .bold, design: .monospaced))
                        .tracking(1.0)
                        .foregroundColor(Color(red: 0.66, green: 0.88, blue: 1.0).opacity(0.58))
                }
            }
            .frame(width: 130, height: 130)
            .onAppear {
                if reduceMotion {
                    sweepProgress = 1.0
                } else {
                    sweepProgress = 0.0
                    withAnimation(.easeOut(duration: 0.68)) {
                        sweepProgress = 1.0
                    }
                }
            }

            // Compact top-3 category legend
            HStack(spacing: 10) {
                ForEach(categories.prefix(3)) { cat in
                    HStack(spacing: 4) {
                        Circle()
                            .fill(cat.category.color)
                            .frame(width: 6, height: 6)
                        Text(cat.category.rawValue)
                            .font(.system(size: 9.5, weight: .medium))
                            .foregroundColor(.white.opacity(0.75))
                            .lineLimit(1)
                    }
                }
            }
        }
    }

    private var slices: [(start: CGFloat, end: CGFloat, color: Color)] {
        var cursor: CGFloat = 0
        var result: [(CGFloat, CGFloat, Color)] = []
        for cat in categories {
            let span = CGFloat(cat.fraction)
            if span > 0.01 {
                result.append((cursor, min(1.0, cursor + span), cat.category.color))
                cursor += span
            }
        }
        return result
    }
}

private struct WeeklyBarChartView: View {
    let points: [DayChartPoint]
    let totalSeconds: TimeInterval

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var barsRevealed: Bool = false

    var body: some View {
        let maxSecs = max(60, points.map(\.totalSeconds).max() ?? 60)

        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: 1) {
                    Text(ScreenTimeService.formatDuration(totalSeconds))
                        .font(.system(size: 16, weight: .bold, design: .rounded))
                        .foregroundColor(.white)
                        .contentTransition(.numericText())
                    Text("Last 7 Days Total")
                        .font(.system(size: 9.5))
                        .foregroundColor(.white.opacity(0.5))
                }
                Spacer()
                Text("Avg \(ScreenTimeService.formatDuration(totalSeconds / 7.0))/day")
                    .font(.system(size: 10, weight: .semibold, design: .rounded))
                    .foregroundColor(Color.emeraldAccent)
            }

            HStack(alignment: .bottom, spacing: 8) {
                ForEach(Array(points.enumerated()), id: \.element.id) { idx, pt in
                    let heightRatio = max(0.06, min(1.0, pt.totalSeconds / maxSecs))
                    let activeHeight = (reduceMotion || barsRevealed) ? max(8, CGFloat(heightRatio) * 92) : 6
                    VStack(spacing: 4) {
                        Spacer(minLength: 0)
                        RoundedRectangle(cornerRadius: 6, style: .continuous)
                            .fill(
                                pt.isToday
                                    ? LinearGradient(colors: [.cyan, Color.emeraldAccent], startPoint: .top, endPoint: .bottom)
                                    : LinearGradient(colors: [Color.white.opacity(0.32), Color.white.opacity(0.14)], startPoint: .top, endPoint: .bottom)
                            )
                            .frame(height: activeHeight)
                            .shadow(color: pt.isToday ? Color.emeraldAccent.opacity(0.45) : .clear, radius: 6)
                            .animation(
                                .spring(response: 0.48, dampingFraction: 0.78).delay(reduceMotion ? 0 : Double(idx) * 0.04),
                                value: barsRevealed
                            )
                            .animation(.spring(response: 0.45, dampingFraction: 0.78), value: heightRatio)

                        Text(pt.shortWeekday)
                            .font(.system(size: 9.5, weight: pt.isToday ? .bold : .medium))
                            .foregroundColor(pt.isToday ? .white : .white.opacity(0.45))
                    }
                    .frame(maxWidth: .infinity)
                    .help("\(pt.shortWeekday): \(ScreenTimeService.formatDuration(pt.totalSeconds))")
                }
            }
            .frame(height: 112)
            .onAppear {
                if reduceMotion {
                    barsRevealed = true
                } else {
                    barsRevealed = false
                    withAnimation {
                        barsRevealed = true
                    }
                }
            }
        }
    }
}

private struct AppUsageRow: View {
    let entry: AppUsageEntry
    let icon: NSImage
    let ratio: Double

    var body: some View {
        HStack(spacing: 9) {
            Image(nsImage: icon)
                .resizable()
                .aspectRatio(contentMode: .fit)
                .frame(width: 24, height: 24)
                .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))

            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text(entry.appName)
                        .font(.system(size: 11.5, weight: .semibold))
                        .foregroundColor(.white.opacity(0.92))
                        .lineLimit(1)

                    Text(entry.category.rawValue)
                        .font(.system(size: 9, weight: .semibold))
                        .foregroundColor(entry.category.color)
                        .padding(.horizontal, 5)
                        .padding(.vertical, 1)
                        .background(entry.category.color.opacity(0.16))
                        .clipShape(Capsule())

                    Spacer()

                    Text(ScreenTimeService.formatDuration(entry.seconds))
                        .font(.system(size: 10.5, weight: .semibold, design: .monospaced))
                        .foregroundColor(.white.opacity(0.8))
                }

                GeometryReader { geo in
                    ZStack(alignment: .leading) {
                        Capsule()
                            .fill(Color.white.opacity(0.08))
                        Capsule()
                            .fill(entry.category.color.opacity(0.85))
                            .frame(width: max(6, geo.size.width * CGFloat(ratio)))
                            .animation(.spring(response: 0.4, dampingFraction: 0.85), value: ratio)
                    }
                }
                .frame(height: 4)
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background(Color.white.opacity(0.05))
        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
    }
}

private struct CategoryUsageRow: View {
    let breakdown: CategoryBreakdown

    var body: some View {
        HStack(spacing: 10) {
            ZStack {
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(breakdown.category.color.opacity(0.2))
                    .frame(width: 28, height: 28)
                Image(systemName: breakdown.category.icon)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundColor(breakdown.category.color)
            }

            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text(breakdown.category.rawValue)
                        .font(.system(size: 11.5, weight: .semibold))
                        .foregroundColor(.white.opacity(0.92))

                    Text("\(Int(round(breakdown.fraction * 100)))%")
                        .font(.system(size: 10, weight: .semibold, design: .rounded))
                        .foregroundColor(breakdown.category.color)

                    Spacer()

                    Text(ScreenTimeService.formatDuration(breakdown.seconds))
                        .font(.system(size: 10.5, weight: .semibold, design: .monospaced))
                        .foregroundColor(.white.opacity(0.8))
                }

                GeometryReader { geo in
                    ZStack(alignment: .leading) {
                        Capsule()
                            .fill(Color.white.opacity(0.08))
                        Capsule()
                            .fill(breakdown.category.color)
                            .frame(width: max(6, geo.size.width * CGFloat(breakdown.fraction)))
                            .animation(.spring(response: 0.4, dampingFraction: 0.85), value: breakdown.fraction)
                    }
                }
                .frame(height: 5)
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 7)
        .background(Color.white.opacity(0.05))
        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
    }
}

private extension Color {
    static let emeraldAccent = Color(red: 0.22, green: 0.85, blue: 0.56)
}
