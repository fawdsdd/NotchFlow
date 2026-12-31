import AppKit
import SwiftUI

// MARK: - Unified Fluid Motion Spring Presets (60–120fps ProMotion Ready)

enum NotchSpring {
    /// Signature Dynamic Island bloom/collapse spring with gentle overshoot
    static let notchMorph = Animation.spring(response: 0.35, dampingFraction: 0.78)
    /// Magnetic hover-peek micro-stretch when cursor approaches the notch
    static let magneticPeek = Animation.spring(response: 0.26, dampingFraction: 0.72)
    /// Crisp interactive button/card press-release physics (scale 0.96)
    static let tactile = Animation.spring(response: 0.22, dampingFraction: 0.68)
    /// Fluid morphing for tabs, sliding pills, and glass drawers
    static let fluid = Animation.spring(response: 0.35, dampingFraction: 0.80)
    /// Snappy micro-state switches (segmented pills, toggles, badges)
    static let snappy = Animation.spring(response: 0.28, dampingFraction: 0.78)
    /// Gentle ambient color and depth shifts
    static let ambient = Animation.easeInOut(duration: 0.50)
}

// MARK: - Native AppKit Frosted Glass Backdrop (NSVisualEffectView)

struct VibrantGlassBackdrop: NSViewRepresentable {
    var material: NSVisualEffectView.Material = .hudWindow
    var blendingMode: NSVisualEffectView.BlendingMode = .behindWindow
    var isEmphasized: Bool = true

    func makeNSView(context: Context) -> NSVisualEffectView {
        let view = NSVisualEffectView()
        view.material = material
        view.blendingMode = blendingMode
        view.state = .active
        view.isEmphasized = isEmphasized
        view.appearance = NSAppearance(named: .darkAqua)
        return view
    }

    func updateNSView(_ nsView: NSVisualEffectView, context: Context) {
        nsView.material = material
        nsView.blendingMode = blendingMode
        nsView.state = .active
        nsView.isEmphasized = isEmphasized
    }
}

// MARK: - Living Ambient Background Orbs (Refracted Through Liquid Glass)

struct LivingAmbientBackdrop: View {
    let primaryColor: Color
    let secondaryColor: Color
    let isActive: Bool

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30.0, paused: !isActive || reduceMotion)) { context in
            let t = reduceMotion ? 0.0 : context.date.timeIntervalSinceReferenceDate
            GeometryReader { geo in
                let w = max(1, geo.size.width)
                let h = max(1, geo.size.height)

                let x1 = w * (0.30 + 0.08 * sin(t * 0.24))
                let y1 = h * (0.42 + 0.08 * cos(t * 0.20))

                let x2 = w * (0.72 + 0.08 * cos(t * 0.19 + 1.4))
                let y2 = h * (0.64 + 0.08 * sin(t * 0.22 + 0.8))

                ZStack {
                    Circle()
                        .fill(
                            RadialGradient(
                                stops: [
                                    .init(color: primaryColor.opacity(0.20), location: 0.0),
                                    .init(color: primaryColor.opacity(0.09), location: 0.36),
                                    .init(color: primaryColor.opacity(0.02), location: 0.72),
                                    .init(color: .clear, location: 1.0)
                                ],
                                center: .center,
                                startRadius: 2,
                                endRadius: 220
                            )
                        )
                        .frame(width: 440, height: 440)
                        .position(x: x1, y: y1)

                    Circle()
                        .fill(
                            RadialGradient(
                                stops: [
                                    .init(color: secondaryColor.opacity(0.15), location: 0.0),
                                    .init(color: secondaryColor.opacity(0.06), location: 0.38),
                                    .init(color: secondaryColor.opacity(0.015), location: 0.72),
                                    .init(color: .clear, location: 1.0)
                                ],
                                center: .center,
                                startRadius: 2,
                                endRadius: 200
                            )
                        )
                        .frame(width: 400, height: 400)
                        .position(x: x2, y: y2)
                }
            }
        }
        .allowsHitTesting(false)
        .animation(NotchSpring.ambient, value: primaryColor)
        .animation(NotchSpring.ambient, value: secondaryColor)
    }
}

// MARK: - Subtle High-Tech Architectural Dot Matrix Overlay (GPU Canvas, Static)

struct TechMicroGridOverlay: View {
    var body: some View {
        Canvas { context, size in
            let step: CGFloat = 20
            let dotSize: CGFloat = 1.2
            var y: CGFloat = step
            while y < size.height - 10 {
                var x: CGFloat = step
                while x < size.width - 10 {
                    let rect = CGRect(x: x, y: y, width: dotSize, height: dotSize)
                    context.fill(Path(ellipseIn: rect), with: .color(Color.white.opacity(0.048)))
                    x += step
                }
                y += step
            }
        }
        .mask(
            RadialGradient(
                colors: [Color.white, Color.white.opacity(0.45), .clear],
                center: .center,
                startRadius: 30,
                endRadius: 340
            )
        )
        .allowsHitTesting(false)
    }
}

// MARK: - Liquid Glass Card Surface Modifier (1px Directional Specular Refraction + High Contrast)

struct LiquidGlassSurfaceModifier: ViewModifier {
    var cornerRadius: CGFloat = 16
    var tint: Color = .white
    var tintOpacity: Double = 0.065
    var accentBorder: Color? = nil
    var elevated: Bool = false

    func body(content: Content) -> some View {
        let smoothRadius = min(22, cornerRadius + 3.0)
        let shape = RoundedRectangle(cornerRadius: smoothRadius, style: .continuous)
        let topHighlight = accentBorder?.opacity(0.46) ?? Color.white.opacity(0.26)
        let midBorder = accentBorder?.opacity(0.18) ?? Color.white.opacity(0.10)
        let bottomBorder = accentBorder?.opacity(0.14) ?? Color.white.opacity(0.05)

        content
            .background(
                ZStack {
                    // Deep dark backing ensures crisp text legibility against any wallpaper
                    shape.fill(Color.black.opacity(0.36))
                    shape.fill(.ultraThinMaterial)
                    // Subtle overhead glass light sheen
                    shape.fill(
                        LinearGradient(
                            colors: [
                                Color.white.opacity(0.09),
                                tint.opacity(tintOpacity),
                                Color.black.opacity(0.14)
                            ],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
                }
            )
            .overlay(
                // 1px directional light-refraction border (brighter on top edge)
                shape.strokeBorder(
                    LinearGradient(
                        colors: [topHighlight, midBorder, bottomBorder],
                        startPoint: .top,
                        endPoint: .bottom
                    ),
                    lineWidth: 1
                )
            )
            .clipShape(shape)
            .shadow(
                color: Color.black.opacity(elevated ? 0.34 : 0.22),
                radius: elevated ? 12 : 6,
                x: 0,
                y: elevated ? 5 : 2
            )
    }
}

extension View {
    func liquidGlassSurface(
        cornerRadius: CGFloat = 16,
        tint: Color = .white,
        tintOpacity: Double = 0.065,
        accentBorder: Color? = nil,
        elevated: Bool = false
    ) -> some View {
        modifier(
            LiquidGlassSurfaceModifier(
                cornerRadius: cornerRadius,
                tint: tint,
                tintOpacity: tintOpacity,
                accentBorder: accentBorder,
                elevated: elevated
            )
        )
    }
}

// MARK: - Album Artwork Dynamic Color Extractor

enum ArtworkColorExtractor {
    static func extractAccentColor(from image: NSImage?) -> Color {
        guard let image = image,
              let cgImage = image.cgImage(forProposedRect: nil, context: nil, hints: nil) else {
            return .pink
        }

        let sampleSize = 16
        let bytesPerPixel = 4
        let bytesPerRow = sampleSize * bytesPerPixel
        var rawData = [UInt8](repeating: 0, count: sampleSize * sampleSize * bytesPerPixel)

        guard let colorSpace = CGColorSpace(name: CGColorSpace.sRGB),
              let ctx = CGContext(
                data: &rawData,
                width: sampleSize,
                height: sampleSize,
                bitsPerComponent: 8,
                bytesPerRow: bytesPerRow,
                space: colorSpace,
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
              ) else {
            return .pink
        }

        ctx.interpolationQuality = .medium
        ctx.draw(cgImage, in: CGRect(x: 0, y: 0, width: sampleSize, height: sampleSize))

        var bestR: Double = 0.98
        var bestG: Double = 0.28
        var bestB: Double = 0.52
        var bestScore: Double = -1.0

        for i in stride(from: 0, to: rawData.count, by: 4) {
            let r = Double(rawData[i]) / 255.0
            let g = Double(rawData[i + 1]) / 255.0
            let b = Double(rawData[i + 2]) / 255.0
            let a = Double(rawData[i + 3]) / 255.0
            guard a > 0.5 else { continue }

            let maxC = max(r, max(g, b))
            let minC = min(r, min(g, b))
            let delta = maxC - minC
            let saturation = maxC > 0.001 ? (delta / maxC) : 0
            let brightness = maxC

            guard brightness > 0.22 else { continue }
            let score = saturation * 1.45 + (brightness > 0.35 && brightness < 0.95 ? 0.5 : 0.15)
            if score > bestScore {
                bestScore = score
                bestR = r
                bestG = g
                bestB = b
            }
        }

        let nsColor = NSColor(srgbRed: bestR, green: bestG, blue: bestB, alpha: 1.0)
        var hue: CGFloat = 0
        var sat: CGFloat = 0
        var bri: CGFloat = 0
        var alp: CGFloat = 1
        nsColor.getHue(&hue, saturation: &sat, brightness: &bri, alpha: &alp)

        let liftedSat = max(0.45, min(0.92, sat))
        let liftedBri = max(0.68, min(0.98, bri))
        return Color(hue: Double(hue), saturation: Double(liftedSat), brightness: Double(liftedBri))
    }
}

// MARK: - Tactile Spring Press ButtonStyle (scale 0.96 + Reduce Motion)

struct TactileSpringButtonStyle: ButtonStyle {
    var scale: CGFloat = 0.96
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .contentShape(Rectangle())
            .scaleEffect(configuration.isPressed ? (reduceMotion ? 0.99 : scale) : 1.0)
            .brightness(configuration.isPressed ? 0.05 : 0.0)
            .animation(reduceMotion ? .easeOut(duration: 0.1) : NotchSpring.tactile, value: configuration.isPressed)
    }
}

// MARK: - 120fps Pure-GPU Slide + Scale Morph Transition (Zero Offscreen Blur Pass)

private struct SlideScaleModifier: ViewModifier {
    let scale: CGFloat
    let offsetY: CGFloat
    let opacity: Double

    func body(content: Content) -> some View {
        content
            .scaleEffect(scale, anchor: .top)
            .offset(y: offsetY)
            .opacity(opacity)
    }
}

extension AnyTransition {
    static var liquidMorph: AnyTransition {
        .modifier(
            active: SlideScaleModifier(scale: 0.975, offsetY: 6, opacity: 0),
            identity: SlideScaleModifier(scale: 1.0, offsetY: 0, opacity: 1)
        )
    }
}

// MARK: - Staggered Entrance Cascade (120fps GPU Transform + Opacity, Respects Reduce Motion)

struct StaggeredEntranceModifier: ViewModifier {
    let index: Int
    @State private var appeared = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        content
            .opacity(appeared || reduceMotion ? 1 : 0)
            .offset(y: (appeared || reduceMotion) ? 0 : 7)
            .scaleEffect((appeared || reduceMotion) ? 1 : 0.98)
            .onAppear {
                guard !reduceMotion else {
                    appeared = true
                    return
                }
                let delay = min(0.18, Double(index) * 0.024)
                withAnimation(NotchSpring.fluid.delay(delay)) {
                    appeared = true
                }
            }
    }
}

extension View {
    func staggeredEntrance(index: Int) -> some View {
        modifier(StaggeredEntranceModifier(index: index))
    }
}

// MARK: - Cursor-Tracking Specular Glass Card Glow

struct CursorSpecularCardModifier: ViewModifier {
    let cornerRadius: CGFloat
    let glowColor: Color

    @State private var hoverLocation: CGPoint = .zero
    @State private var isHovering: Bool = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        content
            .overlay(
                GeometryReader { _ in
                    if isHovering && !reduceMotion {
                        RadialGradient(
                            colors: [
                                glowColor.opacity(0.20),
                                Color.white.opacity(0.08),
                                Color.clear
                            ],
                            center: .center,
                            startRadius: 2,
                            endRadius: 90
                        )
                        .frame(width: 180, height: 180)
                        .position(hoverLocation)
                        .allowsHitTesting(false)
                        .transition(.opacity)
                    }
                }
                .clipShape(RoundedRectangle(cornerRadius: min(22, cornerRadius + 3.0), style: .continuous))
            )
            .onContinuousHover { phase in
                guard !reduceMotion else { return }
                switch phase {
                case .active(let location):
                    hoverLocation = location
                    if !isHovering {
                        withAnimation(.easeOut(duration: 0.16)) { isHovering = true }
                    }
                case .ended:
                    withAnimation(.easeOut(duration: 0.22)) { isHovering = false }
                }
            }
    }
}

extension View {
    func cursorSpecularGlow(cornerRadius: CGFloat = 12, color: Color = .white) -> some View {
        modifier(CursorSpecularCardModifier(cornerRadius: cornerRadius, glowColor: color))
    }
}

// MARK: - Steady Liquid Glass Specular Rim for NotchShape (With One-Shot Bloom Highlight)

struct NotchRimShimmer: View {
    let shape: NotchShape
    let accentColor: Color
    let isHighlighted: Bool
    let isExpanded: Bool
    var isPeeking: Bool = false
    var bloomPulse: Double = 0.0

    var body: some View {
        let pulseBoost = max(0, min(1, bloomPulse))
        shape
            .strokeBorder(
                LinearGradient(
                    stops: [
                        // Invisible at the very top edge so it melts seamlessly into the physical bezel
                        .init(color: Color.clear, location: 0.0),
                        .init(
                            color: isHighlighted
                                ? accentColor.opacity(0.45)
                                : Color.white.opacity((isExpanded ? 0.18 : (isPeeking ? 0.22 : 0.08)) + pulseBoost * 0.28),
                            location: 0.16
                        ),
                        .init(
                            color: isHighlighted
                                ? accentColor.opacity(0.28)
                                : (pulseBoost > 0.02
                                    ? Color(red: 0.56, green: 0.84, blue: 1.0).opacity(0.14 + pulseBoost * 0.26)
                                    : Color.white.opacity(isExpanded ? 0.11 : (isPeeking ? 0.14 : 0.05))),
                            location: 0.60
                        ),
                        .init(
                            color: isHighlighted
                                ? accentColor.opacity(0.32)
                                : Color.white.opacity((isExpanded ? 0.08 : (isPeeking ? 0.10 : 0.04)) + pulseBoost * 0.16),
                            location: 1.0
                        )
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                ),
                lineWidth: 1.0 + pulseBoost * 0.35
            )
            .allowsHitTesting(false)
    }
}

// MARK: - Damped Micro-Vibration Effect (Audio Stop Tactile Feedback)

struct VibrationShakeEffect: GeometryEffect {
    var shakes: CGFloat
    var amplitude: CGFloat = 5.5

    var animatableData: CGFloat {
        get { shakes }
        set { shakes = newValue }
    }

    func effectValue(size: CGSize) -> ProjectionTransform {
        let progress = shakes - floor(shakes)
        guard progress > 0.001 && progress < 0.999 else {
            return ProjectionTransform(.identity)
        }
        // 3 damped harmonic oscillations for a realistic subtle vibration feel
        let decay = max(0, 1.0 - progress)
        let offsetX = sin(progress * .pi * 6.0) * amplitude * decay
        return ProjectionTransform(CGAffineTransform(translationX: offsetX, y: 0))
    }
}

// MARK: - Moving "Playing" Symbol Orb for External Audio Sources

struct PlayingSymbolOrb: View {
    let icon: String
    let color: Color
    let isPlaying: Bool
    var size: CGFloat = 21

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ZStack {
            Circle()
                .fill(color.opacity(isPlaying ? 0.24 : 0.12))
                .overlay(
                    Circle()
                        .strokeBorder(color.opacity(isPlaying ? 0.65 : 0.25), lineWidth: 1)
                )
                .shadow(color: isPlaying ? color.opacity(0.65) : .clear, radius: 5)

            if isPlaying && !reduceMotion {
                Image(systemName: "waveform")
                    .font(.system(size: size * 0.48, weight: .bold))
                    .foregroundColor(color)
                    .symbolEffect(.variableColor.iterative)
            } else {
                Image(systemName: isPlaying ? icon : "pause.fill")
                    .font(.system(size: size * 0.44, weight: .bold))
                    .foregroundColor(isPlaying ? color : .white.opacity(0.55))
            }
        }
        .frame(width: size, height: size)
        .scaleEffect(isPlaying ? 1.0 : 0.9)
        .animation(NotchSpring.snappy, value: isPlaying)
    }
}

