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
                        let isSelected = (subMode == mode)
                        Button(action: {
                            withAnimation(NotchSpring.snappy) {
                                subMode = mode
                            }
                            if mode == .stats {
                                stats.sampleAll(forceDeviceScan: true)
                            } else {
                                monitor.refreshDisplays()
                                monitor.refreshSystemAudio()
                            }
                        }) {
                            HStack(spacing: 5) {
                                Image(systemName: mode == .displays ? "display" : "gauge.with.dots.needle.67percent")
                                    .font(.system(size: 10, weight: .semibold))
                                    .foregroundColor(isSelected ? Color(red: 0.78, green: 0.94, blue: 1.0) : .white.opacity(0.55))
                                Text(mode.rawValue)
                                    .font(.system(size: 10.5, weight: isSelected ? .semibold : .medium, design: .rounded))
                            }
                            .padding(.horizontal, 11)
                            .padding(.vertical, 4.5)
                            .foregroundColor(isSelected ? .white : .white.opacity(0.58))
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
                                        .matchedGeometryEffect(id: "sysSubPill", in: modeNS)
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
                .overlay(
                    Capsule()
                        .strokeBorder(Color(red: 0.70, green: 0.90, blue: 1.0).opacity(0.18), lineWidth: 0.75)
                )

                Spacer()

                Button(action: { hud.isHardwareHUDEnabled.toggle() }) {
                    HStack(spacing: 5) {
                        Circle()
                            .fill(hud.isHardwareHUDEnabled ? Color(red: 0.58, green: 0.90, blue: 1.0) : Color.white.opacity(0.35))
                            .frame(width: 5.5, height: 5.5)
                            .shadow(color: hud.isHardwareHUDEnabled ? Color(red: 0.56, green: 0.88, blue: 1.0).opacity(0.85) : .clear, radius: 4)
                        Text(hud.isHardwareHUDEnabled ? "Key HUD On" : "Key HUD Off")
                            .font(.system(size: 10, weight: .semibold, design: .rounded))
                    }
                    .padding(.horizontal, 9.5)
                    .padding(.vertical, 4.5)
                    .background(hud.isHardwareHUDEnabled ? Color(red: 0.45, green: 0.84, blue: 1.0).opacity(0.14) : Color.white.opacity(0.06))
                    .overlay(
                        Capsule()
                            .strokeBorder(
                                hud.isHardwareHUDEnabled
                                    ? Color(red: 0.68, green: 0.92, blue: 1.0).opacity(0.34)
                                    : Color.white.opacity(0.09),
                                lineWidth: 0.75
                            )
                    )
                    .foregroundColor(hud.isHardwareHUDEnabled ? .white.opacity(0.94) : .white.opacity(0.55))
                    .clipShape(Capsule())
                    .contentShape(Capsule())
                }
                .buttonStyle(TactileSpringButtonStyle(scale: 0.95))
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
                    .transition(.liquidMorph)
                } else {
                    PullToRefreshContainer(
                        isRefreshing: stats.isScanningDevices,
                        dots: 6,
                        spinSpeed: 55,
                        accentColor: Color(red: 0.62, green: 0.88, blue: 1.0),
                        onRefresh: { stats.sampleAll(forceDeviceScan: true) }
                    ) {
                        LiveSystemStatsView(stats: stats, hud: hud)
                    }
                    .transition(.liquidMorph)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .animation(NotchSpring.fluid, value: subMode)
        }
    }
}

struct LiveSystemStatsView: View {
    @ObservedObject var stats: SystemStatsService
    @ObservedObject var hud: NotchHUDService

    private let deviceColumns = [
        GridItem(.flexible(), spacing: 8),
        GridItem(.flexible(), spacing: 8)
    ]

    var body: some View {
        ScrollView(.vertical, showsIndicators: false) {
            VStack(spacing: 9) {
                // Top 3 live hardware cards: CPU, RAM, Network
                HStack(spacing: 9) {
                    // CPU Card
                    VStack(alignment: .leading, spacing: 5) {
                        HStack {
                            Label("CPU", systemImage: "cpu")
                                .font(.system(size: 10.5, weight: .semibold, design: .rounded))
                                .foregroundColor(Color(red: 0.56, green: 0.88, blue: 1.0))
                            Spacer()
                            Text("\(Int(round(stats.cpuUsage * 100)))%")
                                .font(.system(size: 15, weight: .bold, design: .rounded))
                                .monospacedDigit()
                                .foregroundColor(.white)
                                .contentTransition(.numericText())
                        }

                        SparklineBars(values: stats.cpuHistory, maxVal: 1.0, color: cpuColor)
                            .frame(height: 30)

                        Text("REAL-TIME LOAD")
                            .font(.system(size: 8, weight: .bold, design: .monospaced))
                            .tracking(0.8)
                            .foregroundColor(Color(red: 0.66, green: 0.88, blue: 1.0).opacity(0.48))
                    }
                    .padding(9)
                    .frame(maxWidth: .infinity)
                    .liquidGlassSurface(cornerRadius: 13, tint: cpuColor, tintOpacity: 0.07)
                    .cursorSpecularGlow(cornerRadius: 13, color: cpuColor)
                    .staggeredEntrance(index: 0)

                    // RAM Card
                    VStack(alignment: .leading, spacing: 5) {
                        HStack {
                            Label("Memory", systemImage: "memorychip")
                                .font(.system(size: 10.5, weight: .semibold, design: .rounded))
                                .foregroundColor(Color(red: 0.72, green: 0.60, blue: 1.0))
                            Spacer()
                            Text("\(Int(round(stats.ramUsage * 100)))%")
                                .font(.system(size: 15, weight: .bold, design: .rounded))
                                .monospacedDigit()
                                .foregroundColor(.white)
                                .contentTransition(.numericText())
                        }

                        // Futuristic Optical RAM Gauge
                        GeometryReader { geo in
                            let fillW = max(12, geo.size.width * CGFloat(stats.ramUsage))
                            ZStack(alignment: .leading) {
                                Capsule()
                                    .fill(Color(red: 0.02, green: 0.035, blue: 0.07).opacity(0.68))
                                    .overlay(Capsule().strokeBorder(Color.white.opacity(0.11), lineWidth: 0.65))
                                Capsule()
                                    .fill(
                                        LinearGradient(
                                            colors: [Color(red: 0.64, green: 0.48, blue: 1.0), ramColor, Color.white.opacity(0.92)],
                                            startPoint: .leading,
                                            endPoint: .trailing
                                        )
                                    )
                                    .frame(width: fillW)
                                    .shadow(color: ramColor.opacity(0.45), radius: 5)
                                    .animation(.spring(response: 0.45, dampingFraction: 0.8), value: stats.ramUsage)
                            }
                        }
                        .frame(height: 10)
                        .padding(.vertical, 10)

                        Text(String(format: "%.1f / %.0f GB USED", stats.ramUsedGB, stats.ramTotalGB))
                            .font(.system(size: 9, design: .monospaced))
                            .foregroundColor(.white.opacity(0.62))
                    }
                    .padding(9)
                    .frame(maxWidth: .infinity)
                    .liquidGlassSurface(cornerRadius: 13, tint: .purple, tintOpacity: 0.07)
                    .cursorSpecularGlow(cornerRadius: 13, color: .purple)
                    .staggeredEntrance(index: 1)

                    // Network Speed Card
                    VStack(alignment: .leading, spacing: 5) {
                        HStack {
                            Label("Network", systemImage: "network")
                                .font(.system(size: 10.5, weight: .semibold))
                                .foregroundColor(.mint)
                            Spacer()
                        }

                        HStack(spacing: 8) {
                            VStack(alignment: .leading, spacing: 1) {
                                Text("↓ Down")
                                    .font(.system(size: 8.5))
                                    .foregroundColor(.white.opacity(0.5))
                                Text(SystemStatsService.formatSpeed(stats.downloadBytesPerSec))
                                    .font(.system(size: 11, weight: .bold, design: .monospaced))
                                    .foregroundColor(.mint)
                                    .lineLimit(1)
                            }
                            Spacer()
                            VStack(alignment: .trailing, spacing: 1) {
                                Text("↑ Up")
                                    .font(.system(size: 8.5))
                                    .foregroundColor(.white.opacity(0.5))
                                Text(SystemStatsService.formatSpeed(stats.uploadBytesPerSec))
                                    .font(.system(size: 11, weight: .bold, design: .monospaced))
                                    .foregroundColor(.cyan)
                                    .lineLimit(1)
                            }
                        }

                        let peakNet = max(50_000, stats.netDownHistory.max() ?? 50_000)
                        SparklineBars(values: stats.netDownHistory, maxVal: peakNet, color: .mint)
                            .frame(height: 20)
                    }
                    .padding(9)
                    .frame(maxWidth: .infinity)
                    .liquidGlassSurface(cornerRadius: 13, tint: .mint, tintOpacity: 0.07)
                    .cursorSpecularGlow(cornerRadius: 13, color: .mint)
                    .staggeredEntrance(index: 2)
                }

                // Middle: MacBook Battery Health & Power Card
                HStack(spacing: 12) {
                    HStack(spacing: 9) {
                        ZStack {
                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                .fill(batteryColor.opacity(0.16))
                                .frame(width: 38, height: 38)
                            Image(systemName: stats.battery.isCharging ? "battery.100.bolt" : "laptopcomputer")
                                .font(.system(size: 17, weight: .semibold))
                                .foregroundColor(batteryColor)
                        }

                        VStack(alignment: .leading, spacing: 1.5) {
                            HStack(alignment: .firstTextBaseline, spacing: 6) {
                                Text(stats.battery.hasBattery ? "\(stats.battery.percentage)%" : "AC Power")
                                    .font(.system(size: 18, weight: .bold, design: .rounded))
                                    .monospacedDigit()
                                    .foregroundColor(.white)
                                    .contentTransition(.numericText())

                                if stats.battery.watts > 0.5 {
                                    Text(String(format: "%.0fW", stats.battery.watts))
                                        .font(.system(size: 10, weight: .bold, design: .rounded))
                                        .padding(.horizontal, 6)
                                        .padding(.vertical, 1.5)
                                        .background(batteryColor.opacity(0.20))
                                        .foregroundColor(batteryColor)
                                        .clipShape(Capsule())
                                }
                            }

                            Text(batterySubtitle)
                                .font(.system(size: 10))
                                .foregroundColor(.white.opacity(0.60))
                        }
                    }

                    Spacer()

                    if stats.battery.hasBattery {
                        HStack(spacing: 14) {
                            batteryMetric(title: "Health", value: "\(stats.battery.healthPercent)%", accent: stats.battery.healthPercent >= 85 ? Color(red: 0.56, green: 0.90, blue: 1.0) : .orange)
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
                            .font(.system(size: 15))
                            .foregroundColor(batteryColor.opacity(0.92))
                    }
                    .buttonStyle(TactileSpringButtonStyle(scale: 0.92))
                    .magneticHover(strength: 1.8)
                    .help("Preview Charging Dynamic Island pop-out")
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 9)
                .liquidGlassSurface(cornerRadius: 13, tint: batteryColor, tintOpacity: 0.06, accentBorder: batteryColor, elevated: true)
                .cursorSpecularGlow(cornerRadius: 13, color: batteryColor)
                .staggeredEntrance(index: 3)

                // Bottom: Connected Wireless Devices Batteries (AirPods, Mouse, Keyboard, Trackpad, Headphones)
                VStack(alignment: .leading, spacing: 6) {
                    HStack(spacing: 7) {
                        Image(systemName: "dot.radiowaves.left.and.right")
                            .font(.system(size: 9.5, weight: .semibold))
                            .foregroundColor(Color(red: 0.60, green: 0.90, blue: 1.0))

                        Text("CONNECTED DEVICES")
                            .font(.system(size: 8.5, weight: .bold, design: .monospaced))
                            .tracking(1.1)
                            .foregroundColor(Color(red: 0.72, green: 0.90, blue: 1.0).opacity(0.70))

                        if !stats.connectedDevices.isEmpty {
                            MetalBadge(
                                text: "\(stats.connectedDevices.count) ACTIVE",
                                preset: .silver
                            )
                        }

                        Spacer()

                        Button(action: { stats.refreshExternalDevices(force: true) }) {
                            HStack(spacing: 4) {
                                Image(systemName: "arrow.clockwise")
                                    .font(.system(size: 9, weight: .semibold))
                                    .rotationEffect(.degrees(stats.isScanningDevices ? 360 : 0))
                                    .animation(
                                        stats.isScanningDevices
                                            ? .linear(duration: 0.85).repeatForever(autoreverses: false)
                                            : .default,
                                        value: stats.isScanningDevices
                                    )
                                Text(stats.isScanningDevices ? "Scanning…" : "Scan")
                                    .font(.system(size: 9.5, weight: .semibold, design: .rounded))
                            }
                            .padding(.horizontal, 8)
                            .padding(.vertical, 3)
                            .background(Color.white.opacity(0.07))
                            .overlay(Capsule().strokeBorder(Color(red: 0.70, green: 0.90, blue: 1.0).opacity(0.18), lineWidth: 0.7))
                            .foregroundColor(.white.opacity(0.78))
                            .clipShape(Capsule())
                        }
                        .buttonStyle(TactileSpringButtonStyle(scale: 0.94))
                        .help("Scan Bluetooth & HID accessories for live battery levels")
                    }

                    if stats.connectedDevices.isEmpty {
                        HStack(spacing: 9) {
                            Image(systemName: "airpodspro")
                                .font(.system(size: 13))
                                .foregroundColor(Color(red: 0.62, green: 0.88, blue: 1.0).opacity(0.65))
                            Image(systemName: "magicmouse.fill")
                                .font(.system(size: 12))
                                .foregroundColor(Color(red: 0.70, green: 0.60, blue: 1.0).opacity(0.65))
                            Text(stats.isScanningDevices
                                 ? "Scanning connected Bluetooth & HID devices…"
                                 : "No wireless devices reporting battery — connect AirPods, Mouse, or Keyboard")
                                .font(.system(size: 10.5, weight: .medium, design: .rounded))
                                .foregroundColor(.white.opacity(0.55))
                                .lineLimit(1)
                            Spacer()
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 10)
                        .liquidGlassSurface(cornerRadius: 12, tint: .cyan, tintOpacity: 0.04)
                    } else {
                        LazyVGrid(columns: deviceColumns, spacing: 8) {
                            ForEach(Array(stats.connectedDevices.enumerated()), id: \.element.id) { idx, device in
                                ConnectedDeviceBatteryCard(device: device)
                                    .staggeredEntrance(index: idx)
                                    .transition(.autoAnimateItem)
                                    .scrollDrivenDepth()
                            }
                        }
                        .autoAnimateList(value: stats.connectedDevices.map(\.id))
                    }
                }
                .staggeredEntrance(index: 4)
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 12)
        }
    }

    private func batteryMetric(title: String, value: String, accent: Color) -> some View {
        VStack(alignment: .leading, spacing: 1.5) {
            Text(title)
                .font(.system(size: 9, weight: .medium))
                .foregroundColor(.white.opacity(0.45))
            Text(value)
                .font(.system(size: 12, weight: .bold, design: .rounded))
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
        if stats.battery.percentage <= 20 && !stats.battery.isPluggedIn {
            return Color(red: 1.0, green: 0.42, blue: 0.46)
        }
        if stats.battery.percentage <= 40 && !stats.battery.isPluggedIn {
            return Color(red: 1.0, green: 0.72, blue: 0.34)
        }
        return Color(red: 0.46, green: 0.88, blue: 0.96)
    }

    private var batterySubtitle: String {
        guard stats.battery.hasBattery else { return "Desktop Mac · No internal battery" }
        if stats.battery.isCharging { return "Charging · MacBook Pro" }
        if stats.battery.isPluggedIn { return "Plugged in · Fully charged" }
        return "Running on battery"
    }
}

// MARK: - Futuristic Connected Device Battery Card (AirPods, Mouse, Keyboard, Headphones)

private struct ConnectedDeviceBatteryCard: View {
    let device: ExternalDeviceBattery

    @State private var isHovered = false

    private var accent: Color {
        if device.primaryPercent <= 20 {
            return Color(red: 1.0, green: 0.42, blue: 0.46)
        }
        if device.primaryPercent <= 40 {
            return Color(red: 1.0, green: 0.74, blue: 0.36)
        }
        return Color(red: 0.54, green: 0.90, blue: 1.0)
    }

    var body: some View {
        HStack(spacing: 10) {
            // Orbital radial battery ring around the device SF Symbol
            ZStack {
                Circle()
                    .stroke(Color.white.opacity(0.10), lineWidth: 2.6)
                Circle()
                    .trim(from: 0, to: max(0.04, CGFloat(device.primaryPercent) / 100.0))
                    .stroke(
                        LinearGradient(
                            colors: [accent, Color.white.opacity(0.90)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        style: StrokeStyle(lineWidth: 2.6, lineCap: .round)
                    )
                    .rotationEffect(.degrees(-90))
                    .shadow(color: accent.opacity(0.55), radius: 3.5)
                    .animation(.spring(response: 0.5, dampingFraction: 0.82), value: device.primaryPercent)

                Image(systemName: device.kind.sfSymbol)
                    .font(.system(size: 12.5, weight: .semibold))
                    .foregroundColor(.white.opacity(0.92))
            }
            .frame(width: 34, height: 34)

            // Device Name + AirPods L/R/Case breakdown or status caption
            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 4) {
                    Text(device.name)
                        .font(.system(size: 11.5, weight: .semibold, design: .rounded))
                        .foregroundColor(.white.opacity(0.94))
                        .lineLimit(1)

                    if device.isCharging {
                        Image(systemName: "bolt.fill")
                            .font(.system(size: 8.5, weight: .bold))
                            .foregroundColor(accent)
                    }
                }

                if device.hasEarbudBreakdown {
                    HStack(spacing: 4) {
                        if let l = device.leftPercent {
                            miniPill(label: "L", value: l)
                        }
                        if let r = device.rightPercent {
                            miniPill(label: "R", value: r)
                        }
                        if let c = device.casePercent {
                            miniPill(label: "Case", value: c)
                        }
                    }
                } else {
                    Text(device.isCharging ? "Charging · Connected" : "Connected · Wireless")
                        .font(.system(size: 9.5, weight: .medium))
                        .foregroundColor(.white.opacity(0.48))
                        .lineLimit(1)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            // Right: Primary Battery % Readout + micro charge bar
            VStack(alignment: .trailing, spacing: 3) {
                Text("\(device.primaryPercent)%")
                    .font(.system(size: 13.5, weight: .bold, design: .monospaced))
                    .foregroundColor(accent)
                    .contentTransition(.numericText())

                GeometryReader { geo in
                    ZStack(alignment: .leading) {
                        Capsule().fill(Color.white.opacity(0.10))
                        Capsule()
                            .fill(accent)
                            .frame(width: max(4, geo.size.width * CGFloat(device.primaryPercent) / 100.0))
                            .animation(.spring(response: 0.45, dampingFraction: 0.8), value: device.primaryPercent)
                    }
                }
                .frame(width: 34, height: 3.5)
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
        .liquidGlassSurface(
            cornerRadius: 12,
            tint: accent,
            tintOpacity: isHovered ? 0.08 : 0.045,
            accentBorder: device.primaryPercent <= 20 ? accent : nil
        )
        .cursorSpecularGlow(cornerRadius: 12, color: accent)
        .onHover { hovering in
            withAnimation(.easeOut(duration: 0.14)) {
                isHovered = hovering
            }
        }
    }

    private func miniPill(label: String, value: Int) -> some View {
        let tint: Color = value <= 20
            ? Color(red: 1.0, green: 0.45, blue: 0.48)
            : Color(red: 0.68, green: 0.90, blue: 1.0)
        return HStack(spacing: 2) {
            Text(label)
                .font(.system(size: 8.5, weight: .bold, design: .rounded))
                .foregroundColor(.white.opacity(0.55))
            Text("\(value)%")
                .font(.system(size: 8.5, weight: .bold, design: .monospaced))
                .foregroundColor(tint)
        }
        .padding(.horizontal, 5)
        .padding(.vertical, 1.5)
        .background(Color.white.opacity(0.07))
        .clipShape(Capsule())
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
