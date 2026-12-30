import AppKit
import SwiftUI

// MARK: - Unified Fluid Motion Spring Presets

enum NotchSpring {
    /// Crisp interactive button/card press-release physics
    static let tactile = Animation.spring(response: 0.24, dampingFraction: 0.70)
    /// Fluid morphing for Dynamic Island expansion, tabs, and glass drawers
    static let fluid = Animation.spring(response: 0.38, dampingFraction: 0.82)
    /// Snappy micro-state switches (segmented pills, toggles, badges)
    static let snappy = Animation.spring(response: 0.30, dampingFraction: 0.80)
    /// Gentle ambient color and depth shifts
    static let ambient = Animation.easeInOut(duration: 0.55)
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

                let x1 = w * (0.28 + 0.14 * sin(t * 0.32))
                let y1 = h * (0.24 + 0.12 * cos(t * 0.27))

                let x2 = w * (0.74 + 0.12 * cos(t * 0.25 + 1.4))
                let y2 = h * (0.68 + 0.14 * sin(t * 0.29 + 0.8))

                let x3 = w * (0.50 + 0.10 * sin(t * 0.19 + 2.6))
                let y3 = h * (0.14 + 0.06 * cos(t * 0.23))

                ZStack {
                    Circle()
                        .fill(
                            RadialGradient(
                                colors: [primaryColor.opacity(0.32), primaryColor.opacity(0.08), .clear],
                                center: .center,
                                startRadius: 6,
                                endRadius: 190
                            )
                        )
                        .frame(width: 380, height: 380)
                        .position(x: x1, y: y1)

                    Circle()
                        .fill(
                            RadialGradient(
                                colors: [secondaryColor.opacity(0.24), secondaryColor.opacity(0.05), .clear],
                                center: .center,
                                startRadius: 6,
                                endRadius: 170
                            )
                        )
                        .frame(width: 340, height: 340)
                        .position(x: x2, y: y2)

                    Circle()
                        .fill(
                            RadialGradient(
                                colors: [Color.white.opacity(0.09), .clear],
                                center: .center,
                                startRadius: 4,
                                endRadius: 130
                            )
                        )
                        .frame(width: 260, height: 260)
                        .position(x: x3, y: y3)
                }
                .blur(radius: 34)
                .drawingGroup()
            }
        }
        .allowsHitTesting(false)
        .animation(NotchSpring.ambient, value: primaryColor)
        .animation(NotchSpring.ambient, value: secondaryColor)
    }
}

// MARK: - Liquid Glass Card Surface Modifier (1px Directional Specular Refraction + High Contrast)

struct LiquidGlassSurfaceModifier: ViewModifier {
    var cornerRadius: CGFloat = 13
    var tint: Color = .white
    var tintOpacity: Double = 0.065
    var accentBorder: Color? = nil
    var elevated: Bool = false

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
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
        cornerRadius: CGFloat = 13,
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

// MARK: - Tactile Spring Press ButtonStyle (scale 0.97 + Reduce Motion)

struct TactileSpringButtonStyle: ButtonStyle {
    var scale: CGFloat = 0.97
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? (reduceMotion ? 0.99 : scale) : 1.0)
            .brightness(configuration.isPressed ? 0.05 : 0.0)
            .animation(reduceMotion ? .easeOut(duration: 0.1) : NotchSpring.tactile, value: configuration.isPressed)
    }
}

// MARK: - Liquid Dynamic Island Blur + Scale Morph Transition

private struct BlurScaleModifier: ViewModifier {
    let blurRadius: CGFloat
    let scale: CGFloat
    let opacity: Double

    func body(content: Content) -> some View {
        content
            .scaleEffect(scale, anchor: .top)
            .blur(radius: blurRadius)
            .opacity(opacity)
    }
}

extension AnyTransition {
    static var liquidMorph: AnyTransition {
        .modifier(
            active: BlurScaleModifier(blurRadius: 5, scale: 0.96, opacity: 0),
            identity: BlurScaleModifier(blurRadius: 0, scale: 1.0, opacity: 1)
        )
    }
}

// MARK: - Staggered Entrance Cascade (GPU Transform + Opacity, Respects Reduce Motion)

struct StaggeredEntranceModifier: ViewModifier {
    let index: Int
    @State private var appeared = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        content
            .opacity(appeared || reduceMotion ? 1 : 0)
            .offset(y: (appeared || reduceMotion) ? 0 : 7)
            .scaleEffect((appeared || reduceMotion) ? 1 : 0.975)
            .onAppear {
                guard !reduceMotion else {
                    appeared = true
                    return
                }
                let delay = min(0.24, Double(index) * 0.03)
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
                .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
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

// MARK: - Animated Liquid Glass Specular Rim for NotchShape

struct NotchRimShimmer: View {
    let shape: NotchShape
    let accentColor: Color
    let isActive: Bool
    let isExpanded: Bool

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ZStack {
            // Static top-bright glass refraction border (crisp even when Reduce Motion is on)
            shape
                .strokeBorder(
                    LinearGradient(
                        colors: [
                            Color.white.opacity(isExpanded ? 0.26 : 0.10),
                            accentColor.opacity(isExpanded ? 0.22 : 0.06),
                            Color.white.opacity(isExpanded ? 0.10 : 0.04)
                        ],
                        startPoint: .top,
                        endPoint: .bottom
                    ),
                    lineWidth: 1.0
                )

            // Subtle rotating specular shimmer when active
            if isActive && !reduceMotion {
                TimelineView(.animation(minimumInterval: 1.0 / 30.0)) { context in
                    let t = context.date.timeIntervalSinceReferenceDate
                    let angle = Angle.degrees((t * 34.0).truncatingRemainder(dividingBy: 360.0))

                    shape
                        .strokeBorder(
                            AngularGradient(
                                gradient: Gradient(colors: [
                                    .clear,
                                    accentColor.opacity(0.55),
                                    Color.white.opacity(0.32),
                                    .clear,
                                    .clear
                                ]),
                                center: .center,
                                angle: angle
                            ),
                            lineWidth: 1.2
                        )
                }
            }
        }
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

