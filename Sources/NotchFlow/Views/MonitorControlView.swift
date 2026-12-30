import SwiftUI

struct MonitorControlView: View {
    @ObservedObject var monitor: MonitorControlService
    @ObservedObject var utilities: DisplayUtilitiesService
    var onInternalAdjustment: (() -> Void)? = nil

    var body: some View {
        HStack(spacing: 14) {
            // Left: Display Brightness & System Volume sliders
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Label("Displays & Volume", systemImage: "display")
                        .font(.system(size: 11.5, weight: .semibold))
                        .foregroundColor(.white.opacity(0.9))

                    Spacer()

                    Button(action: {
                        monitor.refreshDisplays()
                        monitor.refreshSystemAudio()
                    }) {
                        Image(systemName: "arrow.clockwise")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundColor(.white.opacity(0.65))
                    }
                    .buttonStyle(.plain)
                    .help("Rescan connected displays")
                }

                ScrollView(.vertical, showsIndicators: false) {
                    VStack(spacing: 10) {
                        // Connected displays (Built-in + External monitors)
                        ForEach(monitor.displays) { display in
                            VStack(alignment: .leading, spacing: 5) {
                                HStack(spacing: 6) {
                                    Image(systemName: display.isBuiltIn ? "laptopcomputer" : "display")
                                        .font(.system(size: 10.5))
                                        .foregroundColor(display.isBuiltIn ? .yellow : .cyan)

                                    Text(display.name)
                                        .font(.system(size: 11, weight: .medium))
                                        .foregroundColor(.white.opacity(0.9))
                                        .lineLimit(1)

                                    Spacer()

                                    if !display.isBuiltIn {
                                        Button(action: { monitor.toggleExternalMode(for: display.id) }) {
                                            Text(display.mode.rawValue)
                                                .font(.system(size: 9.5, weight: .semibold))
                                                .padding(.horizontal, 6)
                                                .padding(.vertical, 2)
                                                .background(
                                                    display.mode == .hardwareDDC
                                                        ? Color.cyan.opacity(0.24)
                                                        : Color.purple.opacity(0.26)
                                                )
                                                .foregroundColor(display.mode == .hardwareDDC ? .cyan : .purple.opacity(0.95))
                                                .clipShape(Capsule())
                                        }
                                        .buttonStyle(.plain)
                                        .help(display.supportsDDC ? "Click to switch between Hardware DDC/CI and Software Dimming" : "Software Dimming overlay active")
                                    } else {
                                        Text("Native")
                                            .font(.system(size: 9.5, weight: .medium))
                                            .foregroundColor(.white.opacity(0.42))
                                    }
                                }

                                CustomSliderView(
                                    value: display.brightness,
                                    accentColor: display.isBuiltIn ? .yellow : .cyan,
                                    leadingIcon: "sun.max.fill",
                                    onChange: { val in
                                        onInternalAdjustment?()
                                        monitor.setBrightness(val, for: display.id)
                                    }
                                )
                            }
                            .padding(9)
                            .background(Color.white.opacity(0.06))
                            .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
                        }

                        // System Audio Volume
                        VStack(alignment: .leading, spacing: 5) {
                            HStack {
                                Button(action: {
                                    onInternalAdjustment?()
                                    monitor.toggleMute()
                                }) {
                                    HStack(spacing: 5) {
                                        Image(systemName: monitor.isMuted ? "speaker.slash.fill" : "speaker.wave.2.fill")
                                            .font(.system(size: 10.5))
                                            .foregroundColor(monitor.isMuted ? .red : .green)
                                        Text(monitor.isMuted ? "System Sound (Muted)" : "System Sound")
                                            .font(.system(size: 11, weight: .medium))
                                            .foregroundColor(.white.opacity(0.9))
                                    }
                                }
                                .buttonStyle(.plain)

                                Spacer()
                            }

                            CustomSliderView(
                                value: monitor.isMuted ? 0 : monitor.systemVolume,
                                accentColor: monitor.isMuted ? .gray : .green,
                                leadingIcon: monitor.isMuted ? "speaker.slash.fill" : "speaker.wave.2.fill",
                                onChange: { val in
                                    onInternalAdjustment?()
                                    monitor.setSystemVolume(val)
                                }
                            )
                        }
                        .padding(9)
                        .background(Color.white.opacity(0.06))
                        .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
                    }
                }
            }
            .frame(maxWidth: .infinity)

            Rectangle()
                .fill(Color.white.opacity(0.10))
                .frame(width: 1)
                .padding(.vertical, 6)

            // Right: Quick Display Utilities
            VStack(alignment: .leading, spacing: 10) {
                Text("Quick Utilities")
                    .font(.system(size: 11.5, weight: .semibold))
                    .foregroundColor(.white.opacity(0.9))

                UtilityToggleCard(
                    title: "Keep Awake",
                    subtitle: utilities.isKeepAwakeEnabled ? "Display sleep blocked" : "Allow normal sleep",
                    icon: "cup.and.saucer.fill",
                    accent: .orange,
                    isActive: utilities.isKeepAwakeEnabled,
                    isEnabled: true,
                    action: { utilities.toggleKeepAwake() }
                )

                UtilityToggleCard(
                    title: "Dark Mode",
                    subtitle: utilities.isDarkModeEnabled ? "Dark appearance" : "Light appearance",
                    icon: utilities.isDarkModeEnabled ? "moon.stars.fill" : "sun.max.fill",
                    accent: .indigo,
                    isActive: utilities.isDarkModeEnabled,
                    isEnabled: true,
                    action: { utilities.toggleDarkMode() }
                )

                UtilityToggleCard(
                    title: "Night Shift",
                    subtitle: !utilities.isNightShiftAvailable
                        ? "Unavailable on display"
                        : (utilities.isNightShiftEnabled ? "Warm colors on" : "Standard colors"),
                    icon: "sun.horizon.fill",
                    accent: .yellow,
                    isActive: utilities.isNightShiftEnabled,
                    isEnabled: utilities.isNightShiftAvailable,
                    action: { utilities.toggleNightShift() }
                )

                Spacer(minLength: 0)
            }
            .frame(width: 192)
        }
        .padding(.horizontal, 16)
        .padding(.bottom, 12)
        .padding(.top, 4)
    }
}

private struct UtilityToggleCard: View {
    let title: String
    let subtitle: String
    let icon: String
    let accent: Color
    let isActive: Bool
    let isEnabled: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 10) {
                ZStack {
                    Circle()
                        .fill(isActive ? accent : Color.white.opacity(0.12))
                        .frame(width: 32, height: 32)
                        .shadow(color: isActive ? accent.opacity(0.55) : .clear, radius: 6)
                    Image(systemName: icon)
                        .font(.system(size: 13.5, weight: .semibold))
                        .foregroundColor(isActive ? .black : .white.opacity(0.85))
                        .symbolEffect(.bounce, value: isActive)
                }

                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundColor(.white)
                    Text(subtitle)
                        .font(.system(size: 10))
                        .foregroundColor(.white.opacity(0.55))
                        .lineLimit(1)
                }

                Spacer(minLength: 0)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 8)
            .background(isActive ? accent.opacity(0.18) : Color.white.opacity(0.06))
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .strokeBorder(isActive ? accent.opacity(0.6) : Color.white.opacity(0.08), lineWidth: 1)
            )
            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            .cursorSpecularGlow(cornerRadius: 12, color: accent)
            .opacity(isEnabled ? 1.0 : 0.45)
        }
        .buttonStyle(TactileSpringButtonStyle(scale: 0.95))
        .disabled(!isEnabled)
    }
}
