import AppKit
import SwiftUI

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

            // Favor vivid mid-to-bright colors that glow nicely on pure black
            guard brightness > 0.22 else { continue }
            let score = saturation * 1.45 + (brightness > 0.35 && brightness < 0.95 ? 0.5 : 0.15)
            if score > bestScore {
                bestScore = score
                bestR = r
                bestG = g
                bestB = b
            }
        }

        // Lift dark/muted accents slightly so they stay legible against pitch black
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

// MARK: - Tactile Spring Press ButtonStyle (Motion / Anime.js feel)

struct TactileSpringButtonStyle: ButtonStyle {
    var scale: CGFloat = 0.94

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? scale : 1.0)
            .brightness(configuration.isPressed ? 0.06 : 0.0)
            .animation(.spring(response: 0.22, dampingFraction: 0.62), value: configuration.isPressed)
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
            active: BlurScaleModifier(blurRadius: 6, scale: 0.95, opacity: 0),
            identity: BlurScaleModifier(blurRadius: 0, scale: 1.0, opacity: 1)
        )
    }
}

// MARK: - Staggered Entrance Cascade (Anime.js-style stagger)

struct StaggeredEntranceModifier: ViewModifier {
    let index: Int
    @State private var appeared = false

    func body(content: Content) -> some View {
        content
            .opacity(appeared ? 1 : 0)
            .offset(y: appeared ? 0 : 7)
            .scaleEffect(appeared ? 1 : 0.97)
            .onAppear {
                let delay = min(0.28, Double(index) * 0.032)
                withAnimation(.spring(response: 0.36, dampingFraction: 0.80).delay(delay)) {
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

// MARK: - Cursor-Tracking Specular Glass Card Glow (AffectUI / VisionOS feel)

struct CursorSpecularCardModifier: ViewModifier {
    let cornerRadius: CGFloat
    let glowColor: Color

    @State private var hoverLocation: CGPoint = .zero
    @State private var isHovering: Bool = false

    func body(content: Content) -> some View {
        content
            .overlay(
                GeometryReader { _ in
                    if isHovering {
                        RadialGradient(
                            colors: [
                                glowColor.opacity(0.22),
                                Color.white.opacity(0.06),
                                Color.clear
                            ],
                            center: UnitPoint(x: 0.5, y: 0.5),
                            startRadius: 2,
                            endRadius: 85
                        )
                        .frame(width: 170, height: 170)
                        .position(hoverLocation)
                        .allowsHitTesting(false)
                        .transition(.opacity)
                    }
                }
                .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
            )
            .onContinuousHover { phase in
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

// MARK: - Animated Rim Light Shimmer for NotchShape

struct NotchRimShimmer: View {
    let shape: NotchShape
    let accentColor: Color
    let isActive: Bool

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30.0, paused: !isActive)) { context in
            let t = context.date.timeIntervalSinceReferenceDate
            let angle = Angle.degrees((t * 38.0).truncatingRemainder(dividingBy: 360.0))

            shape
                .strokeBorder(
                    AngularGradient(
                        gradient: Gradient(colors: [
                            Color.white.opacity(0.06),
                            accentColor.opacity(isActive ? 0.55 : 0.18),
                            Color.white.opacity(isActive ? 0.28 : 0.10),
                            accentColor.opacity(isActive ? 0.20 : 0.04),
                            Color.white.opacity(0.06)
                        ]),
                        center: .center,
                        angle: angle
                    ),
                    lineWidth: isActive ? 1.25 : 0.9
                )
        }
    }
}
