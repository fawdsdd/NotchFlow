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

// MARK: - Native SwiftUI BorderBeam Effect (Inspired by Libraries.dev border-beam)

enum BorderBeamSize {
    case md
    case sm
    case line
    case pulseInner
    case pulseOutside

    var coreWidth: CGFloat {
        switch self {
        case .md: return 1.85
        case .sm: return 1.45
        case .line: return 1.15
        case .pulseInner: return 1.6
        case .pulseOutside: return 1.8
        }
    }

    var haloWidth: CGFloat {
        switch self {
        case .md: return 5.8
        case .sm: return 4.0
        case .line: return 2.8
        case .pulseInner: return 5.5
        case .pulseOutside: return 7.0
        }
    }

    var beamFraction: CGFloat {
        switch self {
        case .md: return 0.25
        case .sm: return 0.20
        case .line: return 0.22
        case .pulseInner, .pulseOutside: return 1.0
        }
    }

    var isPulseMode: Bool {
        self == .pulseInner || self == .pulseOutside
    }
}

enum BorderBeamColorVariant {
    case colorful
    case mono
    case ocean
    case sunset

    /// Returns RGB triples for (tail, mid, head) tuned for crisp dark spatial glass
    var palette: (tail: (Double, Double, Double), mid: (Double, Double, Double), head: (Double, Double, Double)) {
        switch self {
        case .colorful:
            return (
                tail: (0.48, 0.42, 1.00),  // Soft Iris Violet
                mid:  (0.38, 0.84, 1.00),  // Glacier Cyan
                head: (1.00, 0.62, 0.82)   // Specular Rose-White
            )
        case .mono:
            return (
                tail: (0.62, 0.68, 0.78),
                mid:  (0.86, 0.90, 0.96),
                head: (1.00, 1.00, 1.00)
            )
        case .ocean:
            return (
                tail: (0.22, 0.50, 0.98),  // Deep Sapphire
                mid:  (0.42, 0.86, 1.00),  // Ice Cyan
                head: (0.94, 0.98, 1.00)   // Pure Glacial White
            )
        case .sunset:
            return (
                tail: (1.00, 0.36, 0.46),  // Apple Coral
                mid:  (1.00, 0.62, 0.44),  // Warm Amber-Coral
                head: (1.00, 0.92, 0.88)   // Rose Gold White
            )
        }
    }

    func interpolatedColor(at p: Double) -> Color {
        let t = max(0.0, min(1.0, p))
        let pal = palette
        let rgb: (Double, Double, Double)
        if t < 0.55 {
            let k = t / 0.55
            rgb = (
                pal.tail.0 + (pal.mid.0 - pal.tail.0) * k,
                pal.tail.1 + (pal.mid.1 - pal.tail.1) * k,
                pal.tail.2 + (pal.mid.2 - pal.tail.2) * k
            )
        } else {
            let k = (t - 0.55) / 0.45
            rgb = (
                pal.mid.0 + (pal.head.0 - pal.mid.0) * k,
                pal.mid.1 + (pal.head.1 - pal.mid.1) * k,
                pal.mid.2 + (pal.head.2 - pal.mid.2) * k
            )
        }
        return Color(red: rgb.0, green: rgb.1, blue: rgb.2)
    }
}

/// Wrapper component mirroring the Libraries.dev `<BorderBeam>` API in 100% native SwiftUI.
struct BorderBeam<Content: View>: View {
    var size: BorderBeamSize = .md
    var colorVariant: BorderBeamColorVariant = .colorful
    var strength: Double = 0.7
    var active: Bool = true
    var cornerRadius: CGFloat = 16
    var isCapsule: Bool = false
    var duration: Double = 4.6
    @ViewBuilder let content: () -> Content

    var body: some View {
        content()
            .borderBeam(
                size: size,
                colorVariant: colorVariant,
                strength: strength,
                active: active,
                cornerRadius: cornerRadius,
                isCapsule: isCapsule,
                duration: duration
            )
    }
}

/// Single-pass GPU Canvas perimeter beam with constant linear velocity around rounded corners.
struct BorderBeamModifier: ViewModifier {
    var size: BorderBeamSize = .md
    var colorVariant: BorderBeamColorVariant = .colorful
    var strength: Double = 0.7
    var active: Bool = true
    var cornerRadius: CGFloat = 16
    var isCapsule: Bool = false
    var duration: Double = 4.6

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        let clampedStrength = max(0.0, min(1.0, strength))
        let isRunning = active && clampedStrength > 0.01 && !reduceMotion

        content
            .overlay {
                if active && clampedStrength > 0.01 {
                    TimelineView(.animation(minimumInterval: 1.0 / 60.0, paused: !isRunning)) { timeline in
                        let t = isRunning ? timeline.date.timeIntervalSinceReferenceDate : 0.0
                        Canvas { context, canvasSize in
                            guard canvasSize.width > 4, canvasSize.height > 4 else { return }
                            let inset: CGFloat = (size == .pulseOutside) ? 0.5 : 0.75
                            let rect = CGRect(origin: .zero, size: canvasSize).insetBy(dx: inset, dy: inset)
                            let basePath: Path = isCapsule
                                ? Capsule(style: .continuous).path(in: rect)
                                : RoundedRectangle(cornerRadius: cornerRadius, style: .continuous).path(in: rect)

                            if size.isPulseMode || reduceMotion {
                                let wave = reduceMotion ? 0.75 : (0.35 + 0.65 * (0.5 + 0.5 * sin(t * 2.4)))
                                let midColor = colorVariant.interpolatedColor(at: 0.55)
                                let headColor = colorVariant.interpolatedColor(at: 0.92)
                                context.stroke(
                                    basePath,
                                    with: .color(midColor.opacity(0.24 * clampedStrength * wave)),
                                    style: StrokeStyle(lineWidth: size.haloWidth, lineCap: .round, lineJoin: .round)
                                )
                                context.stroke(
                                    basePath,
                                    with: .color(headColor.opacity(0.62 * clampedStrength * wave)),
                                    style: StrokeStyle(lineWidth: size.coreWidth, lineCap: .round, lineJoin: .round)
                                )
                            } else {
                                let safeDuration = max(1.2, duration)
                                let head = CGFloat((t / safeDuration).truncatingRemainder(dividingBy: 1.0))
                                let totalSpan = size.beamFraction
                                let steps = 14
                                let segSpan = totalSpan / CGFloat(steps)

                                for idx in 0..<steps {
                                    let p = Double(idx + 1) / Double(steps) // 0 -> tail, 1 -> blazing head
                                    let segStart = head - totalSpan + CGFloat(idx) * segSpan
                                    let segEnd = segStart + segSpan * 1.18 // slight overlap for seamless continuity
                                    let fade = pow(p, 1.45) * clampedStrength
                                    let segColor = colorVariant.interpolatedColor(at: p)

                                    // Soft outer luminous halo
                                    strokeWrappedSegment(
                                        context: &context,
                                        basePath: basePath,
                                        start: segStart,
                                        end: segEnd,
                                        color: segColor.opacity(0.24 * fade),
                                        lineWidth: size.haloWidth * (0.55 + 0.45 * CGFloat(p))
                                    )

                                    // Crisp inner beam filament
                                    strokeWrappedSegment(
                                        context: &context,
                                        basePath: basePath,
                                        start: segStart,
                                        end: segEnd,
                                        color: segColor.opacity(0.92 * fade),
                                        lineWidth: size.coreWidth * (0.65 + 0.35 * CGFloat(p))
                                    )
                                }

                                // Specular pinpoint glint at the leading beam tip
                                let tipStart = head - 0.008
                                strokeWrappedSegment(
                                    context: &context,
                                    basePath: basePath,
                                    start: tipStart,
                                    end: head,
                                    color: Color.white.opacity(0.95 * clampedStrength),
                                    lineWidth: size.coreWidth * 1.15
                                )
                            }
                        }
                    }
                    .allowsHitTesting(false)
                    .transition(.opacity)
                }
            }
            .animation(.easeOut(duration: 0.25), value: active)
    }

    private func strokeWrappedSegment(
        context: inout GraphicsContext,
        basePath: Path,
        start: CGFloat,
        end: CGFloat,
        color: Color,
        lineWidth: CGFloat
    ) {
        let normStart = start - floor(start)
        let normEnd = end - floor(end)
        let style = StrokeStyle(lineWidth: lineWidth, lineCap: .round, lineJoin: .round)

        if end - start >= 0.999 {
            context.stroke(basePath, with: .color(color), style: style)
        } else if normStart < normEnd {
            let s = max(0, min(1, normStart))
            let e = max(0, min(1, normEnd))
            if e - s > 0.0005 {
                context.stroke(basePath.trimmedPath(from: s, to: e), with: .color(color), style: style)
            }
        } else {
            if normStart < 0.999 {
                let s = max(0, min(1, normStart))
                context.stroke(basePath.trimmedPath(from: s, to: 1.0), with: .color(color), style: style)
            }
            if normEnd > 0.001 {
                let e = max(0, min(1, normEnd))
                context.stroke(basePath.trimmedPath(from: 0.0, to: e), with: .color(color), style: style)
            }
        }
    }
}

extension View {
    func borderBeam(
        size: BorderBeamSize = .md,
        colorVariant: BorderBeamColorVariant = .colorful,
        strength: Double = 0.7,
        active: Bool = true,
        cornerRadius: CGFloat = 16,
        isCapsule: Bool = false,
        duration: Double = 4.6
    ) -> some View {
        modifier(
            BorderBeamModifier(
                size: size,
                colorVariant: colorVariant,
                strength: strength,
                active: active,
                cornerRadius: cornerRadius,
                isCapsule: isCapsule,
                duration: duration
            )
        )
    }
}

// MARK: - Native SwiftUI MetalFx Liquid-Metal System (Inspired by Libraries.dev metal-fx)

enum MetalFxPreset {
    case chromatic
    case silver
    case gold

    var surfaceStops: [Gradient.Stop] {
        switch self {
        case .chromatic:
            return [
                .init(color: Color(red: 0.92, green: 0.96, blue: 1.00), location: 0.00),
                .init(color: Color(red: 0.68, green: 0.88, blue: 1.00), location: 0.24),
                .init(color: Color(red: 0.78, green: 0.74, blue: 0.96), location: 0.54),
                .init(color: Color(red: 0.96, green: 0.82, blue: 0.92), location: 0.78),
                .init(color: Color(red: 0.84, green: 0.92, blue: 1.00), location: 1.00)
            ]
        case .silver:
            return [
                .init(color: Color(red: 0.97, green: 0.98, blue: 1.00), location: 0.00),
                .init(color: Color(red: 0.78, green: 0.82, blue: 0.88), location: 0.42),
                .init(color: Color(red: 0.92, green: 0.94, blue: 0.98), location: 0.72),
                .init(color: Color(red: 0.70, green: 0.75, blue: 0.82), location: 1.00)
            ]
        case .gold:
            return [
                .init(color: Color(red: 1.00, green: 0.94, blue: 0.84), location: 0.00),
                .init(color: Color(red: 0.96, green: 0.76, blue: 0.58), location: 0.42),
                .init(color: Color(red: 1.00, green: 0.88, blue: 0.76), location: 0.74),
                .init(color: Color(red: 0.86, green: 0.62, blue: 0.48), location: 1.00)
            ]
        }
    }

    var darkSurfaceStops: [Gradient.Stop] {
        switch self {
        case .chromatic:
            return [
                .init(color: Color(red: 0.16, green: 0.22, blue: 0.34).opacity(0.92), location: 0.00),
                .init(color: Color(red: 0.08, green: 0.11, blue: 0.19).opacity(0.95), location: 0.48),
                .init(color: Color(red: 0.18, green: 0.14, blue: 0.28).opacity(0.92), location: 1.00)
            ]
        case .silver:
            return [
                .init(color: Color(red: 0.20, green: 0.22, blue: 0.27).opacity(0.92), location: 0.00),
                .init(color: Color(red: 0.09, green: 0.10, blue: 0.13).opacity(0.96), location: 0.52),
                .init(color: Color(red: 0.17, green: 0.19, blue: 0.24).opacity(0.92), location: 1.00)
            ]
        case .gold:
            return [
                .init(color: Color(red: 0.28, green: 0.20, blue: 0.14).opacity(0.92), location: 0.00),
                .init(color: Color(red: 0.13, green: 0.09, blue: 0.08).opacity(0.96), location: 0.50),
                .init(color: Color(red: 0.26, green: 0.17, blue: 0.14).opacity(0.92), location: 1.00)
            ]
        }
    }

    var haloColor: Color {
        switch self {
        case .chromatic: return Color(red: 0.58, green: 0.86, blue: 1.00)
        case .silver:    return Color(red: 0.84, green: 0.90, blue: 0.98)
        case .gold:      return Color(red: 1.00, green: 0.74, blue: 0.52)
        }
    }

    var rimSecondaryColor: Color {
        switch self {
        case .chromatic: return Color(red: 0.78, green: 0.56, blue: 1.00)
        case .silver:    return Color(red: 0.58, green: 0.64, blue: 0.74)
        case .gold:      return Color(red: 0.98, green: 0.54, blue: 0.48)
        }
    }
}

enum MetalFxVariant {
    case button
    case circle
}

/// Native SwiftUI liquid-metal container mirroring Libraries.dev `<MetalFx>`
/// with chromatic/silver/gold machined finishes, cursor-reactive 3D bend, and a wandering specular halo.
struct MetalFx<Content: View>: View {
    var preset: MetalFxPreset = .chromatic
    var variant: MetalFxVariant = .button
    var strength: Double = 0.85
    var innerShadow: Bool = true
    var darkCore: Bool = false
    var disableGlow: Bool = false
    var paused: Bool = false
    @ViewBuilder let content: () -> Content

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var hoverNormX: Double = 0
    @State private var hoverNormY: Double = 0
    @State private var isHovering: Bool = false

    var body: some View {
        let clamped = max(0.0, min(1.0, strength))
        let animateHalo = !paused && !reduceMotion && clamped > 0.01

        content()
            .background {
                metalBackdrop(strength: clamped, animateHalo: animateHalo)
            }
            .overlay {
                metalRimOverlay(strength: clamped, animateHalo: animateHalo)
            }
            .clipShape(variant == .circle ? AnyShape(Circle()) : AnyShape(Capsule(style: .continuous)))
            .shadow(
                color: disableGlow ? .clear : preset.haloColor.opacity((isHovering ? 0.34 : 0.20) * clamped),
                radius: isHovering ? 10 : 6,
                x: 0,
                y: 2
            )
            .rotation3DEffect(.degrees(reduceMotion ? 0 : -hoverNormY * (variant == .circle ? 7.5 : 4.5)), axis: (x: 1, y: 0, z: 0))
            .rotation3DEffect(.degrees(reduceMotion ? 0 : hoverNormX * (variant == .circle ? 7.5 : 4.5)), axis: (x: 0, y: 1, z: 0))
            .animation(NotchSpring.tactile, value: hoverNormX)
            .animation(NotchSpring.tactile, value: hoverNormY)
            .animation(NotchSpring.snappy, value: isHovering)
            .background(
                GeometryReader { geo in
                    Color.clear
                        .onContinuousHover { phase in
                            guard !reduceMotion else { return }
                            switch phase {
                            case .active(let pt):
                                let w = max(1, geo.size.width)
                                let h = max(1, geo.size.height)
                                hoverNormX = max(-1, min(1, (pt.x / w) * 2.0 - 1.0))
                                hoverNormY = max(-1, min(1, (pt.y / h) * 2.0 - 1.0))
                                isHovering = true
                            case .ended:
                                hoverNormX = 0
                                hoverNormY = 0
                                isHovering = false
                            }
                        }
                }
            )
    }

    @ViewBuilder
    private func metalBackdrop(strength: Double, animateHalo: Bool) -> some View {
        let stops = darkCore ? preset.darkSurfaceStops : preset.surfaceStops
        ZStack {
            LinearGradient(
                gradient: Gradient(stops: stops),
                startPoint: UnitPoint(x: 0.15 + hoverNormX * 0.22, y: 0.05 + hoverNormY * 0.22),
                endPoint: UnitPoint(x: 0.85 - hoverNormX * 0.22, y: 0.95 - hoverNormY * 0.22)
            )

            // Wandering liquid-metal specular mercury sheen
            TimelineView(.animation(minimumInterval: 1.0 / 30.0, paused: !animateHalo)) { timeline in
                let t = animateHalo ? timeline.date.timeIntervalSinceReferenceDate : 0.0
                let wanderX = isHovering ? (0.5 + hoverNormX * 0.32) : (0.5 + 0.36 * sin(t * 0.95))
                let wanderY = isHovering ? (0.5 + hoverNormY * 0.32) : (0.35 + 0.22 * cos(t * 0.72))

                RadialGradient(
                    stops: [
                        .init(color: Color.white.opacity((darkCore ? 0.28 : 0.62) * strength), location: 0.0),
                        .init(color: preset.haloColor.opacity((darkCore ? 0.18 : 0.26) * strength), location: 0.38),
                        .init(color: .clear, location: 1.0)
                    ],
                    center: UnitPoint(x: wanderX, y: wanderY),
                    startRadius: 1,
                    endRadius: variant == .circle ? 26 : 58
                )
            }
            .allowsHitTesting(false)
        }
    }

    @ViewBuilder
    private func metalRimOverlay(strength: Double, animateHalo: Bool) -> some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30.0, paused: !animateHalo)) { timeline in
            let t = animateHalo ? timeline.date.timeIntervalSinceReferenceDate : 0.0
            let angleDeg = isHovering
                ? (atan2(hoverNormY, hoverNormX) * 180.0 / .pi)
                : (t * 42.0).truncatingRemainder(dividingBy: 360.0)

            let rimGrad = AngularGradient(
                gradient: Gradient(stops: [
                    .init(color: Color.white.opacity(0.90 * strength), location: 0.00),
                    .init(color: preset.haloColor.opacity(0.65 * strength), location: 0.22),
                    .init(color: Color.white.opacity(0.18 * strength), location: 0.48),
                    .init(color: preset.rimSecondaryColor.opacity(0.55 * strength), location: 0.74),
                    .init(color: Color.white.opacity(0.90 * strength), location: 1.00)
                ]),
                center: .center,
                angle: .degrees(angleDeg)
            )

            ZStack {
                if variant == .circle {
                    Circle()
                        .strokeBorder(rimGrad, lineWidth: 1.25)
                    if innerShadow {
                        Circle()
                            .inset(by: 1.2)
                            .strokeBorder(
                                LinearGradient(
                                    colors: [Color.white.opacity(0.55 * strength), Color.clear, Color.black.opacity(0.22)],
                                    startPoint: .top,
                                    endPoint: .bottom
                                ),
                                lineWidth: 0.85
                            )
                    }
                } else {
                    Capsule(style: .continuous)
                        .strokeBorder(rimGrad, lineWidth: 1.15)
                    if innerShadow {
                        Capsule(style: .continuous)
                            .inset(by: 1.1)
                            .strokeBorder(
                                LinearGradient(
                                    colors: [Color.white.opacity(0.50 * strength), Color.clear, Color.black.opacity(0.20)],
                                    startPoint: .top,
                                    endPoint: .bottom
                                ),
                                lineWidth: 0.75
                            )
                    }
                }
            }
            .allowsHitTesting(false)
        }
    }
}

/// Brushed metallic foil display text mirroring Libraries.dev `<MetalText>`.
struct MetalText: View {
    let text: String
    var preset: MetalFxPreset = .chromatic
    var size: CGFloat = 11
    var weight: Font.Weight = .bold
    var design: Font.Design = .rounded
    var tracking: CGFloat = 1.2

    var body: some View {
        Text(text)
            .font(.system(size: size, weight: weight, design: design))
            .tracking(tracking)
            .foregroundStyle(
                LinearGradient(
                    gradient: Gradient(stops: preset.surfaceStops),
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
            )
            .shadow(color: preset.haloColor.opacity(0.32), radius: 4, x: 0, y: 0)
    }
}

/// Machined liquid-metal micro badge mirroring Libraries.dev `<MetalBadge>`.
struct MetalBadge: View {
    let text: String
    var preset: MetalFxPreset = .silver
    var dotColor: Color? = nil

    var body: some View {
        HStack(spacing: 4) {
            if let dot = dotColor {
                Circle()
                    .fill(dot)
                    .frame(width: 4.5, height: 4.5)
                    .shadow(color: dot.opacity(0.85), radius: 3)
            }
            Text(text)
                .font(.system(size: 8.5, weight: .bold, design: .monospaced))
                .tracking(0.8)
                .foregroundStyle(
                    LinearGradient(
                        gradient: Gradient(stops: preset.surfaceStops),
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
        }
        .padding(.horizontal, 6.5)
        .padding(.vertical, 2)
        .background(
            Capsule(style: .continuous)
                .fill(
                    LinearGradient(
                        gradient: Gradient(stops: preset.darkSurfaceStops),
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
        )
        .overlay(
            Capsule(style: .continuous)
                .strokeBorder(
                    LinearGradient(
                        colors: [
                            Color.white.opacity(0.45),
                            preset.haloColor.opacity(0.26),
                            preset.rimSecondaryColor.opacity(0.22)
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    lineWidth: 0.75
                )
        )
        .clipShape(Capsule(style: .continuous))
    }
}

// MARK: - Elastic Pull-to-Refresh Stretchy Card (Inspired by bencho.dev/blocks/pull)

/// Precision orbiting dot-ring loader with pull-progress wind-up and smooth constant spin.
struct OrbitalDotsWheel: View {
    var dots: Int = 6
    var spinSpeed: Double = 50 // 0...100
    var pullProgress: Double = 1.0 // 0...1
    var isSpinning: Bool = false
    var accentColor: Color = Color(red: 0.56, green: 0.88, blue: 1.0)

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let dotCount = max(3, min(10, dots))
        let rps = 0.45 + (max(0, min(100, spinSpeed)) / 100.0) * 1.15 // revolutions per second
        let activeSpin = isSpinning && !reduceMotion

        TimelineView(.animation(minimumInterval: 1.0 / 60.0, paused: !activeSpin)) { timeline in
            let t = activeSpin ? timeline.date.timeIntervalSinceReferenceDate : 0.0
            Canvas { context, size in
                let center = CGPoint(x: size.width / 2, y: size.height / 2)
                let orbitR = min(size.width, size.height) * 0.36
                let baseAngle = isSpinning
                    ? (t * rps * 2.0 * .pi)
                    : (pullProgress * 2.2) // mechanical wind-up rotation while pulling

                for i in 0..<dotCount {
                    let frac = Double(i) / Double(dotCount)
                    let angle = baseAngle + frac * 2.0 * .pi - (.pi / 2.0)

                    let visible: Double
                    if isSpinning {
                        // Trailing comet opacity across the orbital dots
                        let tail = Double(i + 1) / Double(dotCount)
                        visible = 0.25 + 0.75 * pow(tail, 1.35)
                    } else {
                        let threshold = Double(i) / Double(dotCount)
                        let local = max(0.0, min(1.0, (pullProgress - threshold * 0.78) / 0.28))
                        visible = local * (pullProgress >= 1.0 ? 1.0 : 0.82)
                    }

                    guard visible > 0.02 else { continue }
                    let r = orbitR * (isSpinning ? 1.0 : (0.68 + 0.32 * min(1.0, pullProgress)))
                    let x = center.x + CGFloat(cos(angle)) * r
                    let y = center.y + CGFloat(sin(angle)) * r
                    let dotDia: CGFloat = (pullProgress >= 1.0 || isSpinning) ? 3.6 : 3.0

                    // Soft glow halo when ready or spinning
                    if pullProgress >= 1.0 || isSpinning {
                        let haloRect = CGRect(x: x - dotDia, y: y - dotDia, width: dotDia * 2, height: dotDia * 2)
                        context.fill(
                            Path(ellipseIn: haloRect),
                            with: .color(accentColor.opacity(0.28 * visible))
                        )
                    }

                    let dotRect = CGRect(x: x - dotDia / 2, y: y - dotDia / 2, width: dotDia, height: dotDia)
                    let dotColor: Color = (pullProgress >= 1.0 || isSpinning)
                        ? (i == dotCount - 1 ? .white : accentColor)
                        : .white
                    context.fill(Path(ellipseIn: dotRect), with: .color(dotColor.opacity(visible)))
                }
            }
        }
        .frame(width: 22, height: 22)
        .allowsHitTesting(false)
    }
}

/// Elastic pull-down wrapper that stretches the child content downward with rubber-band physics,
/// reveals a spinning orbital-dot ring past the threshold with a Force Touch haptic tick, and triggers refresh on release.
struct PullToRefreshContainer<Content: View>: View {
    let isRefreshing: Bool
    var dots: Int = 6
    var spinSpeed: Double = 55
    var accentColor: Color = Color(red: 0.56, green: 0.88, blue: 1.0)
    let onRefresh: () -> Void
    @ViewBuilder let content: () -> Content

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var dampedPull: CGFloat = 0
    @State private var isPulling: Bool = false
    @State private var didTriggerThresholdHaptic: Bool = false
    @State private var holdSpinning: Bool = false

    private let triggerThreshold: CGFloat = 40
    private let refreshHoldHeight: CGFloat = 34

    private var activeSpinning: Bool {
        isRefreshing || holdSpinning
    }

    private var pullProgress: Double {
        min(1.0, Double(dampedPull / triggerThreshold))
    }

    private var effectiveOffsetY: CGFloat {
        if isPulling {
            return dampedPull
        }
        return activeSpinning ? refreshHoldHeight : 0
    }

    var body: some View {
        ZStack(alignment: .top) {
            // Revealed orbital ring & telemetry pill above the stretched card
            if effectiveOffsetY > 3 || activeSpinning {
                HStack(spacing: 7) {
                    OrbitalDotsWheel(
                        dots: dots,
                        spinSpeed: spinSpeed,
                        pullProgress: activeSpinning ? 1.0 : pullProgress,
                        isSpinning: activeSpinning,
                        accentColor: accentColor
                    )

                    Text(statusCaption)
                        .font(.system(size: 8.5, weight: .bold, design: .monospaced))
                        .tracking(0.9)
                        .foregroundColor(
                            (activeSpinning || pullProgress >= 1.0)
                                ? accentColor.opacity(0.95)
                                : Color.white.opacity(0.54)
                        )
                }
                .padding(.horizontal, 11)
                .padding(.vertical, 4)
                .background(Color(red: 0.02, green: 0.035, blue: 0.07).opacity(0.72))
                .overlay(
                    Capsule()
                        .strokeBorder(
                            (activeSpinning || pullProgress >= 1.0)
                                ? accentColor.opacity(0.45)
                                : Color.white.opacity(0.14),
                            lineWidth: 0.75
                        )
                )
                .clipShape(Capsule())
                .opacity(activeSpinning ? 1.0 : min(1.0, Double(effectiveOffsetY / 20.0)))
                .scaleEffect(activeSpinning ? 1.0 : CGFloat(0.84 + 0.16 * pullProgress))
                .padding(.top, 3)
                .allowsHitTesting(false)
            }

            // Stretchy rubber-band content deck
            VStack(spacing: 0) {
                // Subtle pull-grip indicator
                Capsule()
                    .fill(
                        (isPulling || activeSpinning)
                            ? accentColor.opacity(0.75)
                            : Color.white.opacity(0.16)
                    )
                    .frame(width: isPulling ? 42 : 28, height: 2.5)
                    .padding(.bottom, 5)
                    .animation(NotchSpring.snappy, value: isPulling)

                content()
            }
            .offset(y: effectiveOffsetY)
            .scaleEffect(
                x: reduceMotion ? 1.0 : (1.0 - CGFloat(pullProgress) * 0.012),
                y: reduceMotion ? 1.0 : (1.0 + CGFloat(pullProgress) * 0.016),
                anchor: .top
            )
            .animation(isPulling ? nil : NotchSpring.notchMorph, value: effectiveOffsetY)
            .animation(isPulling ? nil : NotchSpring.notchMorph, value: activeSpinning)
            .simultaneousGesture(
                DragGesture(minimumDistance: 12)
                    .onChanged { value in
                        let dy = value.translation.height
                        let dx = abs(value.translation.width)
                        // Strictly engage on intentional downward pulls so clicks & horizontal drags stay crisp
                        guard dy > 10 && dy > dx * 1.25 else { return }

                        isPulling = true
                        let raw = max(0, dy - 10)
                        // Silky logarithmic rubber-band resistance
                        let damped = 64.0 * (1.0 - exp(-raw / 74.0))
                        dampedPull = damped

                        if damped >= triggerThreshold && !didTriggerThresholdHaptic {
                            didTriggerThresholdHaptic = true
                            NSHapticFeedbackManager.defaultPerformer.perform(.alignment, performanceTime: .default)
                        } else if damped < triggerThreshold * 0.82 && didTriggerThresholdHaptic {
                            didTriggerThresholdHaptic = false
                        }
                    }
                    .onEnded { _ in
                        guard isPulling else { return }
                        let shouldFire = dampedPull >= triggerThreshold
                        withAnimation(NotchSpring.notchMorph) {
                            isPulling = false
                            dampedPull = 0
                        }
                        didTriggerThresholdHaptic = false

                        if shouldFire {
                            holdSpinning = true
                            onRefresh()
                            DispatchQueue.main.asyncAfter(deadline: .now() + 0.72) {
                                withAnimation(NotchSpring.notchMorph) {
                                    holdSpinning = false
                                }
                            }
                        }
                    }
            )
        }
    }

    private var statusCaption: String {
        if activeSpinning { return "SYNCING LIVE DATA" }
        if pullProgress >= 1.0 { return "RELEASE TO REFRESH" }
        return "PULL TO REFRESH"
    }
}

// MARK: - 1. Motion (Framer Motion) — Directional Shared-Axis Transition & Magnetic Hover

extension AnyTransition {
    /// Spatial directional transition for horizontal tab / mode switches (like Motion AnimatePresence).
    static func directionalSlide(forward: Bool) -> AnyTransition {
        let enterOffset: CGFloat = forward ? 22 : -22
        let exitOffset: CGFloat = forward ? -18 : 18
        return .asymmetric(
            insertion: .opacity
                .combined(with: .offset(x: enterOffset, y: 0))
                .combined(with: .scale(scale: 0.978, anchor: .center)),
            removal: .opacity
                .combined(with: .offset(x: exitOffset, y: 0))
                .combined(with: .scale(scale: 0.985, anchor: .center))
        )
    }

    /// AutoAnimate-style item insertion/removal transition for dynamic lists and grids.
    static var autoAnimateItem: AnyTransition {
        .asymmetric(
            insertion: .opacity
                .combined(with: .scale(scale: 0.94, anchor: .top))
                .combined(with: .offset(y: -6)),
            removal: .opacity
                .combined(with: .scale(scale: 0.92, anchor: .center))
        )
    }
}

/// Cursor-attracted magnetic micro-pull on hover (Framer Motion / Apple spatial feel).
struct MagneticHoverModifier: ViewModifier {
    var strength: CGFloat = 2.4

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var offset: CGSize = .zero
    @State private var isHovered: Bool = false

    func body(content: Content) -> some View {
        content
            .offset(reduceMotion ? .zero : offset)
            .scaleEffect(reduceMotion ? 1.0 : (isHovered ? 1.03 : 1.0))
            .background(
                GeometryReader { geo in
                    Color.clear
                        .onContinuousHover { phase in
                            guard !reduceMotion else { return }
                            switch phase {
                            case .active(let loc):
                                let w = max(1, geo.size.width)
                                let h = max(1, geo.size.height)
                                let nx = ((loc.x / w) - 0.5) * 2.0
                                let ny = ((loc.y / h) - 0.5) * 2.0
                                let clampedX = max(-1, min(1, nx)) * strength
                                let clampedY = max(-1, min(1, ny)) * (strength * 0.8)
                                withAnimation(NotchSpring.magneticPeek) {
                                    isHovered = true
                                    offset = CGSize(width: clampedX, height: clampedY)
                                }
                            case .ended:
                                withAnimation(NotchSpring.tactile) {
                                    isHovered = false
                                    offset = .zero
                                }
                            }
                        }
                }
            )
    }
}

// MARK: - 2. AutoAnimate (@formkit/auto-animate) — Zero-Config List Reflow

/// Single-line list/grid reflow animator for sorting, filtering, pinning, insertion, and deletion.
struct AutoAnimateListModifier<Value: Equatable>: ViewModifier {
    let value: Value
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        content
            .animation(reduceMotion ? .easeOut(duration: 0.14) : NotchSpring.fluid, value: value)
    }
}

// MARK: - 3. GSAP (GreenSock) — Scroll-Driven Depth & Choreographed Stage Timelines

/// macOS 14+ GPU scroll-driven card depth, scale, and gentle parallax inside ScrollViews.
struct ScrollDrivenDepthModifier: ViewModifier {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        if reduceMotion {
            content
        } else {
            content
                .scrollTransition(.interactive.threshold(.visible(0.10)), axis: .vertical) { view, phase in
                    view
                        .opacity(phase.isIdentity ? 1.0 : 0.62)
                        .scaleEffect(phase.isIdentity ? 1.0 : 0.962)
                        .offset(y: phase.isIdentity ? 0 : (phase.value > 0 ? 5 : -5))
                }
        }
    }
}

/// Multi-stage choreographed entrance timeline (GSAP stagger/timeline feel).
struct ChoreographedStageModifier: ViewModifier {
    let stage: Int
    var step: Double = 0.055

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var revealed: Bool = false

    func body(content: Content) -> some View {
        content
            .opacity(reduceMotion || revealed ? 1.0 : 0.0)
            .offset(y: (reduceMotion || revealed) ? 0 : 9)
            .scaleEffect((reduceMotion || revealed) ? 1.0 : 0.985)
            .onAppear {
                if reduceMotion {
                    revealed = true
                    return
                }
                let delay = Double(max(0, min(stage, 8))) * step
                withAnimation(.spring(response: 0.36, dampingFraction: 0.84).delay(delay)) {
                    revealed = true
                }
            }
    }
}

// MARK: - 4. Anime.js — Vector Path Shape for Smooth `.trim` Stroke-Drawing

/// Smooth quadratic-curve vector path for Anime.js-style left-to-right sparkline stroke drawing.
struct SparklineCurveShape: Shape {
    let values: [Double]

    func path(in rect: CGRect) -> Path {
        guard values.count >= 2 else {
            var flat = Path()
            flat.move(to: CGPoint(x: 0, y: rect.midY))
            flat.addLine(to: CGPoint(x: rect.width, y: rect.midY))
            return flat
        }

        let minV = values.min() ?? 0
        let maxV = values.max() ?? 1
        let span = max(maxV - minV, max(abs(minV) * 0.001, 0.000001))
        let stepX = rect.width / CGFloat(values.count - 1)
        let padY: CGFloat = 2.5
        let usableH = max(1, rect.height - padY * 2)

        let points: [CGPoint] = values.enumerated().map { idx, val in
            let x = CGFloat(idx) * stepX
            let norm = CGFloat((val - minV) / span)
            let y = rect.height - padY - norm * usableH
            return CGPoint(x: x, y: y)
        }

        var line = Path()
        line.move(to: points[0])
        for i in 1..<points.count {
            let prev = points[i - 1]
            let curr = points[i]
            let mid = CGPoint(x: (prev.x + curr.x) / 2, y: (prev.y + curr.y) / 2)
            line.addQuadCurve(to: mid, control: prev)
        }
        if let last = points.last {
            line.addLine(to: last)
        }
        return line
    }
}

extension View {
    func magneticHover(strength: CGFloat = 2.4) -> some View {
        modifier(MagneticHoverModifier(strength: strength))
    }

    func autoAnimateList<V: Equatable>(value: V) -> some View {
        modifier(AutoAnimateListModifier(value: value))
    }

    func scrollDrivenDepth() -> some View {
        modifier(ScrollDrivenDepthModifier())
    }

    func choreographedStage(_ stage: Int, step: Double = 0.055) -> some View {
        modifier(ChoreographedStageModifier(stage: stage, step: step))
    }
}




