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

// MARK: - Futuristic Spatial Reticle Matrix Overlay (Single-Pass GPU Canvas, Static)

struct TechMicroGridOverlay: View {
    var body: some View {
        Canvas { context, size in
            let step: CGFloat = 24
            let crossEvery = 3
            var row = 0
            var y: CGFloat = step
            while y < size.height - 10 {
                var col = 0
                var x: CGFloat = step
                while x < size.width - 10 {
                    if row % crossEvery == 0 && col % crossEvery == 0 {
                        // Precision aerospace micro-crosshair fiducial
                        var cross = Path()
                        cross.move(to: CGPoint(x: x - 2.6, y: y))
                        cross.addLine(to: CGPoint(x: x + 2.6, y: y))
                        cross.move(to: CGPoint(x: x, y: y - 2.6))
                        cross.addLine(to: CGPoint(x: x, y: y + 2.6))
                        context.stroke(
                            cross,
                            with: .color(Color(red: 0.62, green: 0.88, blue: 1.0).opacity(0.11)),
                            style: StrokeStyle(lineWidth: 0.65, lineCap: .round)
                        )
                    } else {
                        let rect = CGRect(x: x - 0.55, y: y - 0.55, width: 1.1, height: 1.1)
                        context.fill(Path(ellipseIn: rect), with: .color(Color.white.opacity(0.045)))
                    }
                    x += step
                    col += 1
                }
                y += step
                row += 1
            }
        }
        .mask(
            RadialGradient(
                colors: [Color.white, Color.white.opacity(0.42), .clear],
                center: .center,
                startRadius: 24,
                endRadius: 360
            )
        )
        .allowsHitTesting(false)
    }
}

// MARK: - Subtle Spatial Corner Telemetry Brackets (Expanded Shell Inner Framing)

struct SpatialCornerReticles: View {
    var accentColor: Color = Color(red: 0.56, green: 0.86, blue: 1.0)
    var opacity: Double = 0.28

    var body: some View {
        Canvas { context, size in
            let insetX: CGFloat = 34
            let insetBottom: CGFloat = 14
            let arm: CGFloat = 9
            let leftX = insetX
            let rightX = size.width - insetX
            let bottomY = size.height - insetBottom

            var path = Path()
            // Bottom-left precision L-bracket
            path.move(to: CGPoint(x: leftX, y: bottomY - arm))
            path.addLine(to: CGPoint(x: leftX, y: bottomY))
            path.addLine(to: CGPoint(x: leftX + arm, y: bottomY))
            // Bottom-right precision L-bracket
            path.move(to: CGPoint(x: rightX - arm, y: bottomY))
            path.addLine(to: CGPoint(x: rightX, y: bottomY))
            path.addLine(to: CGPoint(x: rightX, y: bottomY - arm))

            context.stroke(
                path,
                with: .color(accentColor.opacity(opacity)),
                style: StrokeStyle(lineWidth: 0.9, lineCap: .round, lineJoin: .round)
            )
        }
        .allowsHitTesting(false)
    }
}

// MARK: - Prismatic Spatial Obsidian Glass Surface Modifier (Chromatic Edge Refraction + High Contrast)

struct LiquidGlassSurfaceModifier: ViewModifier {
    var cornerRadius: CGFloat = 16
    var tint: Color = .white
    var tintOpacity: Double = 0.065
    var accentBorder: Color? = nil
    var elevated: Bool = false

    func body(content: Content) -> some View {
        let smoothRadius = min(22, cornerRadius + 3.0)
        let shape = RoundedRectangle(cornerRadius: smoothRadius, style: .continuous)
        let topPrism = accentBorder?.opacity(0.55) ?? Color(red: 0.78, green: 0.93, blue: 1.0).opacity(0.32)
        let midPrism = accentBorder?.opacity(0.22) ?? Color.white.opacity(0.11)
        let bottomPrism = accentBorder?.opacity(0.24) ?? Color(red: 0.68, green: 0.56, blue: 1.0).opacity(0.16)

        content
            .background(
                ZStack {
                    // Deep obsidian-sapphire backing preserves razor-sharp contrast
                    shape.fill(Color(red: 0.025, green: 0.035, blue: 0.065).opacity(0.52))
                    shape.fill(.ultraThinMaterial)
                    // Subtle overhead optical reflection + forward-looking cool chromatic depth
                    shape.fill(
                        LinearGradient(
                            stops: [
                                .init(color: Color.white.opacity(0.105), location: 0.0),
                                .init(color: tint.opacity(tintOpacity), location: 0.28),
                                .init(color: Color(red: 0.10, green: 0.16, blue: 0.30).opacity(0.10), location: 0.72),
                                .init(color: Color.black.opacity(0.20), location: 1.0)
                            ],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                }
            )
            .overlay(
                ZStack {
                    // Outer 1px prismatic spatial edge refraction (ice-cyan top-left -> iris bottom-right)
                    shape.strokeBorder(
                        LinearGradient(
                            stops: [
                                .init(color: topPrism, location: 0.0),
                                .init(color: midPrism, location: 0.46),
                                .init(color: bottomPrism, location: 1.0)
                            ],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        lineWidth: 1.0
                    )
                    // Razor-thin top specular optical catch
                    shape.inset(by: 1.0)
                        .strokeBorder(
                            LinearGradient(
                                colors: [Color.white.opacity(0.14), Color.clear, Color.clear],
                                startPoint: .top,
                                endPoint: .bottom
                            ),
                            lineWidth: 0.55
                        )
                }
            )
            .clipShape(shape)
            .shadow(
                color: Color.black.opacity(elevated ? 0.40 : 0.26),
                radius: elevated ? 14 : 7,
                x: 0,
                y: elevated ? 6 : 2.5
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

// MARK: - Cursor-Tracking Prismatic Glass Card Glow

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
                            stops: [
                                .init(color: Color.white.opacity(0.18), location: 0.0),
                                .init(color: Color(red: 0.56, green: 0.88, blue: 1.0).opacity(0.14), location: 0.34),
                                .init(color: glowColor.opacity(0.08), location: 0.62),
                                .init(color: Color.clear, location: 1.0)
                            ],
                            center: .center,
                            startRadius: 2,
                            endRadius: 96
                        )
                        .frame(width: 192, height: 192)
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

// MARK: - Steady Titanium-Prism Specular Rim for NotchShape (Zero Flicker + One-Shot Bloom Pulse)

struct NotchRimShimmer: View {
    let shape: NotchShape
    let accentColor: Color
    let isHighlighted: Bool
    let isExpanded: Bool
    var isPeeking: Bool = false
    var bloomPulse: Double = 0.0

    var body: some View {
        let pulseBoost = max(0, min(1, bloomPulse))
        let icePrism = Color(red: 0.62, green: 0.89, blue: 1.0)
        let irisPrism = Color(red: 0.68, green: 0.56, blue: 1.0)

        shape
            .strokeBorder(
                LinearGradient(
                    stops: [
                        // Invisible at the very top edge so it melts seamlessly into the physical bezel
                        .init(color: Color.clear, location: 0.0),
                        .init(
                            color: isHighlighted
                                ? accentColor.opacity(0.54)
                                : icePrism.opacity((isExpanded ? 0.28 : (isPeeking ? 0.34 : 0.11)) + pulseBoost * 0.34),
                            location: 0.16
                        ),
                        .init(
                            color: isHighlighted
                                ? accentColor.opacity(0.32)
                                : Color.white.opacity((isExpanded ? 0.18 : (isPeeking ? 0.20 : 0.07)) + pulseBoost * 0.24),
                            location: 0.52
                        ),
                        .init(
                            color: isHighlighted
                                ? accentColor.opacity(0.36)
                                : irisPrism.opacity((isExpanded ? 0.22 : (isPeeking ? 0.18 : 0.06)) + pulseBoost * 0.22),
                            location: 1.0
                        )
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                ),
                lineWidth: 1.05 + pulseBoost * 0.40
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

