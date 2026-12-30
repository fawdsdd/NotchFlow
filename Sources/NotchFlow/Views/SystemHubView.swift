import SwiftUI

enum SystemSubMode: String, CaseIterable, Identifiable {
    case displays = "Displays & Utilities"
    case stats = "Live Stats & Battery"

    var id: String { rawValue }
}

struct SystemHubView: View {
    @ObservedObject var monitor: MonitorControlService
    @ObservedObject var utilities: DisplayUtilitiesService
    @ObservedObject var stats: SystemStatsService
    @ObservedObject var hud: NotchHUDService
    @Binding var subMode: SystemSubMode

    @Namespace private var modeNS

    var body: some View {
        VStack(spacing: 8) {
            // Sub-mode switcher + Hardware HUD toggle
            HStack {
                HStack(spacing: 2) {
                    ForEach(SystemSubMode.allCases) { mode in
                        Button(action: {
                            withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) {
                                subMode = mode
                            }
                            if mode == .stats {
                                stats.sampleAll()
                            } else {
                                monitor.refreshDisplays()
                                monitor.refreshSystemAudio()
                            }
                        }) {
                            HStack(spacing: 5) {
                                Image(systemName: mode == .displays ? "display" : "gauge.with.dots.needle.67percent")
                                    .font(.system(size: 10, weight: .semibold))
                                Text(mode.rawValue)
                                    .font(.system(size: 10.5, weight: subMode == mode ? .semibold : .medium))
                            }
                            .padding(.horizontal, 11)
                            .padding(.vertical, 4.5)
                            .foregroundColor(subMode == mode ? .white : .white.opacity(0.58))
                            .background {
                                if subMode == mode {
                                    Capsule()
                                        .fill(Color.orange.opacity(0.28))
                                        .overlay(Capsule().strokeBorder(Color.orange.opacity(0.55), lineWidth: 0.8))
                                        .matchedGeometryEffect(id: "sysSubPill", in: modeNS)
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

                Button(action: { hud.isHardwareHUDEnabled.toggle() }) {
                    HStack(spacing: 4) {
                        Image(systemName: hud.isHardwareHUDEnabled ? "sparkles" : "eye.slash")
                            .font(.system(size: 9.5, weight: .semibold))
                        Text(hud.isHardwareHUDEnabled ? "Key HUD On" : "Key HUD Off")
                            .font(.system(size: 10, weight: .semibold))
                    }
                    .padding(.horizontal, 9)
                    .padding(.vertical, 4)
                    .background(hud.isHardwareHUDEnabled ? Color.green.opacity(0.18) : Color.white.opacity(0.07))
                    .foregroundColor(hud.isHardwareHUDEnabled ? .green : .white.opacity(0.55))
                    .clipShape(Capsule())
                }
                .buttonStyle(.plain)
                .help("Show animated Dynamic Island HUD when pressing physical Volume or Brightness keys")
            }
            .padding(.horizontal, 16)
            .padding(.top, 2)

            Group {
                if subMode == .displays {
                    MonitorControlView(
                        monitor: monitor,
                        utilities: utilities,
                        onInternalAdjustment: { hud.suppressExternalHUD() }
                    )
                    .transition(.asymmetric(insertion: .opacity.combined(with: .scale(scale: 0.98)), removal: .opacity))
                } else {
                    LiveSystemStatsView(stats: stats, hud: hud)
                        .transition(.asymmetric(insertion: .opacity.combined(with: .scale(scale: 0.98)), removal: .opacity))
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .animation(.spring(response: 0.30, dampingFraction: 0.84), value: subMode)
        }
    }
}

struct LiveSystemStatsView: View {
    @ObservedObject var stats: SystemStatsService
    @ObservedObject var hud: NotchHUDService

    var body: some View {
        VStack(spacing: 10) {
            // Top 3 live hardware cards: CPU, RAM, Network
            HStack(spacing: 10) {
                // CPU Card
                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Label("CPU", systemImage: "cpu")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundColor(.cyan)
                        Spacer()
                        Text("\(Int(round(stats.cpuUsage * 100)))%")
                            .font(.system(size: 16, weight: .bold, design: .rounded))
                            .foregroundColor(.white)
                            .contentTransition(.numericText())
                    }

                    SparklineBars(values: stats.cpuHistory, maxVal: 1.0, color: cpuColor)
                        .frame(height: 40)

                    Text("Real-time load")
                        .font(.system(size: 9.5))
                        .foregroundColor(.white.opacity(0.45))
                }
                .padding(10)
                .frame(maxWidth: .infinity)
                .background(Color.white.opacity(0.06))
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                .cursorSpecularGlow(cornerRadius: 12, color: cpuColor)
                .staggeredEntrance(index: 0)

                // RAM Card
                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Label("Memory", systemImage: "memorychip")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundColor(.purple)
                        Spacer()
                        Text("\(Int(round(stats.ramUsage * 100)))%")
                            .font(.system(size: 16, weight: .bold, design: .rounded))
                            .foregroundColor(.white)
                            .contentTransition(.numericText())
                    }

                    // Liquid RAM bar
                    GeometryReader { geo in
                        ZStack(alignment: .leading) {
                            RoundedRectangle(cornerRadius: 7, style: .continuous)
                                .fill(Color.white.opacity(0.08))
                            RoundedRectangle(cornerRadius: 7, style: .continuous)
                                .fill(
                                    LinearGradient(
                                        colors: [.purple, ramColor],
                                        startPoint: .leading,
                                        endPoint: .trailing
                                    )
                                )
                                .frame(width: max(10, geo.size.width * CGFloat(stats.ramUsage)))
                                .animation(.spring(response: 0.45, dampingFraction: 0.8), value: stats.ramUsage)
                        }
                    }
                    .frame(height: 16)
                    .padding(.vertical, 12)

                    Text(String(format: "%.1f / %.0f GB used", stats.ramUsedGB, stats.ramTotalGB))
                        .font(.system(size: 9.5, design: .monospaced))
                        .foregroundColor(.white.opacity(0.55))
                }
                .padding(10)
                .frame(maxWidth: .infinity)
                .background(Color.white.opacity(0.06))
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                .cursorSpecularGlow(cornerRadius: 12, color: .purple)
                .staggeredEntrance(index: 1)

                // Network Speed Card
                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Label("Network", systemImage: "network")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundColor(.mint)
                        Spacer()
                    }

                    HStack(spacing: 10) {
                        VStack(alignment: .leading, spacing: 1) {
                            Text("↓ Down")
                                .font(.system(size: 9))
                                .foregroundColor(.white.opacity(0.45))
                            Text(SystemStatsService.formatSpeed(stats.downloadBytesPerSec))
                                .font(.system(size: 11.5, weight: .bold, design: .monospaced))
                                .foregroundColor(.mint)
                                .lineLimit(1)
                        }
                        Spacer()
                        VStack(alignment: .trailing, spacing: 1) {
                            Text("↑ Up")
                                .font(.system(size: 9))
                                .foregroundColor(.white.opacity(0.45))
                            Text(SystemStatsService.formatSpeed(stats.uploadBytesPerSec))
                                .font(.system(size: 11.5, weight: .bold, design: .monospaced))
                                .foregroundColor(.cyan)
                                .lineLimit(1)
                        }
                    }

                    let peakNet = max(50_000, stats.netDownHistory.max() ?? 50_000)
                    SparklineBars(values: stats.netDownHistory, maxVal: peakNet, color: .mint)
                        .frame(height: 28)
                }
                .padding(10)
                .frame(maxWidth: .infinity)
                .background(Color.white.opacity(0.06))
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                .cursorSpecularGlow(cornerRadius: 12, color: .mint)
                .staggeredEntrance(index: 2)
            }

            // Bottom: Rich Battery Health & Power Card
            HStack(spacing: 14) {
                // Animated Battery Glyph + Percentage
                HStack(spacing: 10) {
                    ZStack {
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .fill(batteryColor.opacity(0.18))
                            .frame(width: 44, height: 44)
                        Image(systemName: stats.battery.isCharging ? "battery.100.bolt" : "battery.100")
                            .font(.system(size: 20, weight: .semibold))
                            .foregroundColor(batteryColor)
                    }

                    VStack(alignment: .leading, spacing: 2) {
                        HStack(alignment: .firstTextBaseline, spacing: 6) {
                            Text(stats.battery.hasBattery ? "\(stats.battery.percentage)%" : "AC Power")
                                .font(.system(size: 20, weight: .bold, design: .rounded))
                                .foregroundColor(.white)
                                .contentTransition(.numericText())

                            if stats.battery.watts > 0.5 {
                                Text(String(format: "%.0fW", stats.battery.watts))
                                    .font(.system(size: 10.5, weight: .bold, design: .rounded))
                                    .padding(.horizontal, 6)
                                    .padding(.vertical, 2)
                                    .background(batteryColor.opacity(0.24))
                                    .foregroundColor(batteryColor)
                                    .clipShape(Capsule())
                            }
                        }

                        Text(batterySubtitle)
                            .font(.system(size: 10.5))
                            .foregroundColor(.white.opacity(0.55))
                    }
                }

                Spacer()

                if stats.battery.hasBattery {
                    HStack(spacing: 16) {
                        batteryMetric(title: "Health", value: "\(stats.battery.healthPercent)%", accent: stats.battery.healthPercent >= 85 ? .green : .orange)
                        batteryMetric(title: "Cycles", value: "\(stats.battery.cycleCount)", accent: .cyan)
                        batteryMetric(title: "Remaining", value: stats.battery.formattedTimeRemaining, accent: .white)
                        if let temp = stats.battery.temperatureC {
                            batteryMetric(title: "Temp", value: String(format: "%.1f°C", temp), accent: .orange)
                        }
                    }
                }

                Button(action: {
                    hud.present(
                        .batteryPluggedIn(
                            percent: stats.battery.percentage,
                            watts: max(stats.battery.watts, 67)
                        ),
                        duration: 3.0
                    )
                }) {
                    Image(systemName: "bolt.circle.fill")
                        .font(.system(size: 16))
                        .foregroundColor(.green.opacity(0.85))
                }
                .buttonStyle(.plain)
                .help("Preview Charging Dynamic Island pop-out")
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 11)
            .background(Color.white.opacity(0.06))
            .overlay(
                RoundedRectangle(cornerRadius: 13, style: .continuous)
                    .strokeBorder(batteryColor.opacity(0.28), lineWidth: 1)
            )
            .clipShape(RoundedRectangle(cornerRadius: 13, style: .continuous))

            Spacer(minLength: 0)
        }
        .padding(.horizontal, 16)
        .padding(.bottom, 12)
    }

    private func batteryMetric(title: String, value: String, accent: Color) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title)
                .font(.system(size: 9.5, weight: .medium))
                .foregroundColor(.white.opacity(0.45))
            Text(value)
                .font(.system(size: 12.5, weight: .bold, design: .rounded))
                .foregroundColor(accent)
        }
    }

    private var cpuColor: Color {
        if stats.cpuUsage > 0.8 { return .red }
        if stats.cpuUsage > 0.55 { return .orange }
        return .cyan
    }

    private var ramColor: Color {
        if stats.ramUsage > 0.85 { return .red }
        if stats.ramUsage > 0.68 { return .orange }
        return .cyan
    }

    private var batteryColor: Color {
        if stats.battery.isCharging || stats.battery.isPluggedIn { return .green }
        if stats.battery.percentage <= 20 { return .red }
        if stats.battery.percentage <= 40 { return .orange }
        return .green
    }

    private var batterySubtitle: String {
        guard stats.battery.hasBattery else { return "Desktop Mac · No internal battery" }
        if stats.battery.isCharging { return "Charging · Pop-out active on plug-in" }
        if stats.battery.isPluggedIn { return "Plugged in · Fully charged" }
        return "Running on battery"
    }
}

private struct SparklineBars: View {
    let values: [Double]
    let maxVal: Double
    let color: Color

    var body: some View {
        Canvas { context, size in
            guard values.count >= 2, size.width > 4, size.height > 4 else { return }
            let denom = max(0.001, maxVal)
            let stepX = size.width / CGFloat(values.count - 1)
            let padY: CGFloat = 3

            let points: [CGPoint] = values.enumerated().map { idx, val in
                let norm = max(0.04, min(1.0, val / denom))
                let x = CGFloat(idx) * stepX
                let y = size.height - padY - (size.height - padY * 2) * CGFloat(norm)
                return CGPoint(x: x, y: y)
            }

            var linePath = Path()
            linePath.move(to: points[0])
            for i in 1..<points.count {
                let prev = points[i - 1]
                let curr = points[i]
                let mid = CGPoint(x: (prev.x + curr.x) / 2, y: (prev.y + curr.y) / 2)
                linePath.addQuadCurve(to: mid, control: prev)
            }
            if let last = points.last {
                linePath.addLine(to: last)
            }

            var areaPath = linePath
            if let last = points.last, let first = points.first {
                areaPath.addLine(to: CGPoint(x: last.x, y: size.height))
                areaPath.addLine(to: CGPoint(x: first.x, y: size.height))
                areaPath.closeSubpath()
            }

            context.fill(
                areaPath,
                with: .linearGradient(
                    Gradient(colors: [color.opacity(0.38), color.opacity(0.02)]),
                    startPoint: CGPoint(x: 0, y: 0),
                    endPoint: CGPoint(x: 0, y: size.height)
                )
            )

            context.stroke(
                linePath,
                with: .color(color),
                style: StrokeStyle(lineWidth: 2.0, lineCap: .round, lineJoin: .round)
            )

            if let last = points.last {
                let dotRect = CGRect(x: last.x - 3, y: last.y - 3, width: 6, height: 6)
                context.fill(Path(ellipseIn: dotRect), with: .color(color))
            }
        }
    }
}
