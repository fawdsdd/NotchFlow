import AppKit
import SwiftUI

// MARK: - Native SwiftUI + Metal Distortion Waves (Inspired by Libraries.dev distortion-waves)

enum DistortionWaveType {
    case horizontal
    case vertical
    case center

    var shaderMode: Float {
        switch self {
        case .horizontal: return 0.0
        case .vertical: return 1.0
        case .center: return 2.0
        }
    }
}

enum DistortionWavePalette {
    case colorful
    case ocean
    case sunset
    case green
    case mono

    var shaderMode: Float {
        switch self {
        case .colorful: return 0.0
        case .ocean: return 1.0
        case .sunset: return 2.0
        case .green: return 3.0
        case .mono: return 4.0
        }
    }

    var crestColors: [Color] {
        switch self {
        case .colorful:
            return [
                Color(red: 0.28, green: 0.86, blue: 1.0),
                Color(red: 0.66, green: 0.46, blue: 1.0),
                Color(red: 1.0, green: 0.38, blue: 0.74),
                Color(red: 1.0, green: 0.76, blue: 0.34),
                Color(red: 0.32, green: 0.94, blue: 0.80)
            ]
        case .ocean:
            return [
                Color(red: 0.32, green: 0.88, blue: 1.0),
                Color(red: 0.40, green: 0.60, blue: 1.0),
                Color(red: 0.52, green: 0.95, blue: 0.95)
            ]
        case .sunset:
            return [
                Color(red: 1.0, green: 0.44, blue: 0.58),
                Color(red: 1.0, green: 0.74, blue: 0.34),
                Color(red: 0.86, green: 0.42, blue: 1.0)
            ]
        case .green:
            return [
                Color(red: 0.26, green: 0.92, blue: 0.74),
                Color(red: 0.44, green: 0.86, blue: 1.0)
            ]
        case .mono:
            return [
                Color.white,
                Color(red: 0.80, green: 0.90, blue: 1.0)
            ]
        }
    }
}

struct DistortionWaveStyle {
    var duration: Double = 0.62
    var amplitude: CGFloat = 15.0
    var lensWidth: CGFloat = 34.0
    var rimStrength: CGFloat = 0.95
    var particleCount: Int = 12

    static let rowCopy = DistortionWaveStyle(
        duration: 0.56,
        amplitude: 13.5,
        lensWidth: 32.0,
        rimStrength: 1.05,
        particleCount: 10
    )

    static let panelSweep = DistortionWaveStyle(
        duration: 0.72,
        amplitude: 16.0,
        lensWidth: 46.0,
        rimStrength: 0.82,
        particleCount: 14
    )
}

/// Runtime check for bundled Metal shader library (`Contents/Resources/default.metallib`).
enum DistortionWaveShaders {
    static let hasMetalLibrary: Bool = {
        Bundle.main.url(forResource: "default", withExtension: "metallib") != nil
    }()

    static var library: ShaderLibrary {
        ShaderLibrary.bundle(.main)
    }
}

/// Native GPU Distortion Wave container mirroring Libraries.dev `<DistortionWave>`:
/// - Sends a colourful refractive wave out from `origin` (normalised `UnitPoint`), physically bending
///   the underlying view pixels via Metal `.distortionEffect` + `.colorEffect` + drifting optical crest particles.
/// - Renders `overlay` strictly ABOVE the wave so active controls (like the `Copied` pill or search bar) remain crisp & unbent.
struct DistortionWaveView<Content: View, OverlayContent: View>: View {
    let trigger: Int
    var origin: UnitPoint = .leading
    var type: DistortionWaveType = .horizontal
    var palette: DistortionWavePalette = .colorful
    var style: DistortionWaveStyle = .rowCopy
    var cornerRadius: CGFloat = 12
    @ViewBuilder let content: () -> Content
    @ViewBuilder let overlay: () -> OverlayContent

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var waveStartDate: Date? = nil
    @State private var waveSeed: Int = 1

    var body: some View {
        layoutPreservingWaveBody
            .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
            .overlay {
                // Unbent live overlay layer (stays sharp above the wave, matching Libraries.dev `overlay` prop)
                overlay()
            }
            .onChange(of: trigger) { _, newValue in
                guard newValue > 0 else { return }
                fireWave(seed: newValue)
            }
    }

    @ViewBuilder
    private var layoutPreservingWaveBody: some View {
        if let start = waveStartDate, !reduceMotion {
            TimelineView(.animation(minimumInterval: 1.0 / 120.0)) { timeline in
                let elapsed = timeline.date.timeIntervalSince(start)
                let progress = min(1.0, max(0.0, elapsed / max(0.18, style.duration)))
                let isActive = elapsed >= 0 && elapsed < style.duration + 0.04

                content()
                    .modifier(
                        DistortionWaveRenderModifier(
                            origin: origin,
                            progress: isActive ? progress : 0.0,
                            isActive: isActive,
                            type: type,
                            palette: palette,
                            style: style,
                            seed: waveSeed
                        )
                    )
            }
        } else {
            content()
        }
    }

    private func fireWave(seed: Int) {
        guard !reduceMotion else { return }
        let start = Date()
        waveSeed = seed &* 2654435761
        waveStartDate = start

        let cleanupDelay = style.duration + 0.08
        DispatchQueue.main.asyncAfter(deadline: .now() + cleanupDelay) {
            if waveStartDate == start {
                waveStartDate = nil
            }
        }
    }
}

extension DistortionWaveView where OverlayContent == EmptyView {
    init(
        trigger: Int,
        origin: UnitPoint = .leading,
        type: DistortionWaveType = .horizontal,
        palette: DistortionWavePalette = .colorful,
        style: DistortionWaveStyle = .rowCopy,
        cornerRadius: CGFloat = 12,
        @ViewBuilder content: @escaping () -> Content
    ) {
        self.trigger = trigger
        self.origin = origin
        self.type = type
        self.palette = palette
        self.style = style
        self.cornerRadius = cornerRadius
        self.content = content
        self.overlay = { EmptyView() }
    }
}

// MARK: - Metal GPU Shader + Visual Crest Modifier (Layout-Preserving)

private struct DistortionWaveRenderModifier: ViewModifier {
    let origin: UnitPoint
    let progress: Double
    let isActive: Bool
    let type: DistortionWaveType
    let palette: DistortionWavePalette
    let style: DistortionWaveStyle
    let seed: Int

    @State private var measuredSize: CGSize = CGSize(width: 400, height: 52)

    func body(content: Content) -> some View {
        let size = CGSize(width: max(1, measuredSize.width), height: max(1, measuredSize.height))
        let originPt = CGPoint(x: origin.x * size.width, y: origin.y * size.height)
        let useMetal = isActive && DistortionWaveShaders.hasMetalLibrary
        let pFloat = Float(progress)

        let warpShader = DistortionWaveShaders.library.distortionWaveWarp(
            .float2(Float(size.width), Float(size.height)),
            .float2(Float(originPt.x), Float(originPt.y)),
            .float(pFloat),
            .float(type.shaderMode),
            .float(Float(style.amplitude)),
            .float(Float(style.lensWidth))
        )

        let prismShader = DistortionWaveShaders.library.distortionWavePrism(
            .float2(Float(size.width), Float(size.height)),
            .float2(Float(originPt.x), Float(originPt.y)),
            .float(pFloat),
            .float(type.shaderMode),
            .float(Float(style.lensWidth)),
            .float(palette.shaderMode),
            .float(Float(style.rimStrength))
        )

        // Subtle fallback optical scale pulse when running outside bundled `.app` without `.metallib`
        let fallbackScale: CGFloat = (!useMetal && isActive)
            ? (1.0 + sin(progress * .pi) * 0.012)
            : 1.0

        content
            .background(
                GeometryReader { geo in
                    Color.clear
                        .onAppear { measuredSize = geo.size }
                        .onChange(of: geo.size) { _, newSize in measuredSize = newSize }
                }
            )
            .distortionEffect(
                warpShader,
                maxSampleOffset: CGSize(width: 28, height: 28),
                isEnabled: useMetal
            )
            .colorEffect(prismShader, isEnabled: useMetal)
            .scaleEffect(fallbackScale)
            .overlay {
                if isActive {
                    DistortionWaveCrestOverlay(
                        origin: originPt,
                        progress: progress,
                        type: type,
                        palette: palette,
                        lensWidth: style.lensWidth,
                        rimStrength: style.rimStrength,
                        particleCount: style.particleCount,
                        seed: seed
                    )
                    .allowsHitTesting(false)
                }
            }
    }
}

// MARK: - Iridescent Wave Crest Ribbon & Micro-Particles (120fps GPU Canvas)

private struct DistortionWaveCrestOverlay: View {
    let origin: CGPoint
    let progress: Double
    let type: DistortionWaveType
    let palette: DistortionWavePalette
    let lensWidth: CGFloat
    let rimStrength: CGFloat
    let particleCount: Int
    let seed: Int

    var body: some View {
        Canvas { context, size in
            let p = max(0.0, min(1.0, progress))
            guard p > 0.002 && p < 0.998 else { return }

            let startFade = min(1.0, p / 0.10)
            let endFade = 1.0 - max(0.0, (p - 0.72) / 0.28)
            let envelope = startFade * endFade * Double(rimStrength)
            guard envelope > 0.01 else { return }

            let travelT = 1.0 - pow(1.0 - p, 2.35)
            let colors = palette.crestColors
            let sigma = max(14.0, lensWidth)

            switch type {
            case .horizontal:
                let maxSpan = max(origin.x, size.width - origin.x) + size.height * 0.28
                let waveDist = -sigma * 0.35 + CGFloat(travelT) * (maxSpan + sigma * 1.8)
                drawHorizontalWave(
                    context: &context,
                    size: size,
                    origin: origin,
                    waveDist: waveDist,
                    sigma: sigma,
                    envelope: envelope,
                    colors: colors
                )

            case .vertical:
                let maxSpan = max(origin.y, size.height - origin.y) + size.width * 0.24
                let waveDist = -sigma * 0.35 + CGFloat(travelT) * (maxSpan + sigma * 1.8)
                drawVerticalWave(
                    context: &context,
                    size: size,
                    origin: origin,
                    waveDist: waveDist,
                    sigma: sigma,
                    envelope: envelope,
                    colors: colors
                )

            case .center:
                let maxR = max(
                    hypot(origin.x, origin.y),
                    max(
                        hypot(size.width - origin.x, origin.y),
                        max(hypot(origin.x, size.height - origin.y), hypot(size.width - origin.x, size.height - origin.y))
                    )
                )
                let radius = max(4.0, CGFloat(travelT) * (maxR + sigma * 1.4))
                drawRadialWave(
                    context: &context,
                    size: size,
                    origin: origin,
                    radius: radius,
                    sigma: sigma,
                    envelope: envelope,
                    colors: colors
                )
            }
        }
    }

    private func drawHorizontalWave(
        context: inout GraphicsContext,
        size: CGSize,
        origin: CGPoint,
        waveDist: CGFloat,
        sigma: CGFloat,
        envelope: Double,
        colors: [Color]
    ) {
        // Two symmetric curved fronts propagating left & right from clicked origin
        for dirSign in [-1.0, 1.0] as [CGFloat] {
            let cx = origin.x + dirSign * waveDist
            guard cx > -sigma * 2.2 && cx < size.width + sigma * 2.2 else { continue }

            // Soft wide chromatic ribbon
            var bandPath = Path()
            let bow = dirSign * min(18.0, sigma * 0.42)
            bandPath.move(to: CGPoint(x: cx - bow * 0.35, y: -6))
            bandPath.addQuadCurve(
                to: CGPoint(x: cx - bow * 0.35, y: size.height + 6),
                control: CGPoint(x: cx + bow, y: origin.y)
            )

            // Soft diffused wide chromatic glow band
            let grad = Gradient(colors: colors.map { $0.opacity(0.54 * envelope) })
            context.drawLayer { layerCtx in
                layerCtx.addFilter(.blur(radius: 7))
                layerCtx.stroke(
                    bandPath,
                    with: .linearGradient(grad, startPoint: CGPoint(x: cx, y: 0), endPoint: CGPoint(x: cx, y: size.height)),
                    style: StrokeStyle(lineWidth: sigma * 0.92, lineCap: .round)
                )
            }

            // Crisp specular leading caustic line
            context.stroke(
                bandPath,
                with: .linearGradient(
                    Gradient(colors: [
                        Color.white.opacity(0.08 * envelope),
                        Color.white.opacity(0.76 * envelope),
                        colors.first?.opacity(0.64 * envelope) ?? Color.cyan.opacity(0.64 * envelope),
                        Color.white.opacity(0.10 * envelope)
                    ]),
                    startPoint: CGPoint(x: cx, y: 0),
                    endPoint: CGPoint(x: cx, y: size.height)
                ),
                style: StrokeStyle(lineWidth: 2.0, lineCap: .round)
            )

            drawCrestParticles(
                context: &context,
                size: size,
                colors: colors,
                envelope: envelope,
                count: max(4, particleCount / 2),
                seedOffset: dirSign > 0 ? 11 : 37
            ) { u, jitter in
                let py = u * size.height
                let dyNorm = (py - origin.y) / max(size.height * 0.5, 1.0)
                let curveX = cx + bow * (1.0 - dyNorm * dyNorm) * 0.52 + dirSign * jitter * sigma * 0.32
                return CGPoint(x: curveX, y: py)
            }
        }
    }

    private func drawVerticalWave(
        context: inout GraphicsContext,
        size: CGSize,
        origin: CGPoint,
        waveDist: CGFloat,
        sigma: CGFloat,
        envelope: Double,
        colors: [Color]
    ) {
        for dirSign in [-1.0, 1.0] as [CGFloat] {
            let cy = origin.y + dirSign * waveDist
            guard cy > -sigma * 2.2 && cy < size.height + sigma * 2.2 else { continue }

            var bandPath = Path()
            let bow = dirSign * min(22.0, sigma * 0.45)
            bandPath.move(to: CGPoint(x: -8, y: cy - bow * 0.35))
            bandPath.addQuadCurve(
                to: CGPoint(x: size.width + 8, y: cy - bow * 0.35),
                control: CGPoint(x: origin.x, y: cy + bow)
            )

            let grad = Gradient(colors: colors.map { $0.opacity(0.46 * envelope) })
            context.drawLayer { layerCtx in
                layerCtx.addFilter(.blur(radius: 8))
                layerCtx.stroke(
                    bandPath,
                    with: .linearGradient(grad, startPoint: CGPoint(x: 0, y: cy), endPoint: CGPoint(x: size.width, y: cy)),
                    style: StrokeStyle(lineWidth: sigma * 0.85, lineCap: .round)
                )
            }

            context.stroke(
                bandPath,
                with: .linearGradient(
                    Gradient(colors: colors.map { $0.opacity(0.74 * envelope) }),
                    startPoint: CGPoint(x: 0, y: cy),
                    endPoint: CGPoint(x: size.width, y: cy)
                ),
                style: StrokeStyle(lineWidth: 2.0, lineCap: .round)
            )

            drawCrestParticles(
                context: &context,
                size: size,
                colors: colors,
                envelope: envelope,
                count: particleCount,
                seedOffset: dirSign > 0 ? 73 : 109
            ) { u, jitter in
                let px = u * size.width
                let dxNorm = (px - origin.x) / max(size.width * 0.5, 1.0)
                let curveY = cy + bow * (1.0 - dxNorm * dxNorm) * 0.50 + dirSign * jitter * sigma * 0.28
                return CGPoint(x: px, y: curveY)
            }
        }
    }

    private func drawRadialWave(
        context: inout GraphicsContext,
        size: CGSize,
        origin: CGPoint,
        radius: CGFloat,
        sigma: CGFloat,
        envelope: Double,
        colors: [Color]
    ) {
        let ringRect = CGRect(x: origin.x - radius, y: origin.y - radius, width: radius * 2, height: radius * 2)
        let ringPath = Path(ellipseIn: ringRect)

        // Soft diffused colourful optical refraction ring
        context.drawLayer { layerCtx in
            layerCtx.addFilter(.blur(radius: 7))
            layerCtx.stroke(
                ringPath,
                with: .conicGradient(
                    Gradient(colors: (colors + [colors.first ?? .cyan]).map { $0.opacity(0.52 * envelope) }),
                    center: origin,
                    angle: .degrees(progress * 140.0)
                ),
                style: StrokeStyle(lineWidth: sigma * 0.78)
            )
        }

        // Crisp luminous prism rim
        context.stroke(
            ringPath,
            with: .conicGradient(
                Gradient(colors: (colors + [Color.white, colors.first ?? .cyan]).map { $0.opacity(0.80 * envelope) }),
                center: origin,
                angle: .degrees(progress * 180.0 + 35.0)
            ),
            style: StrokeStyle(lineWidth: 1.9)
        )

        drawCrestParticles(
            context: &context,
            size: size,
            colors: colors,
            envelope: envelope,
            count: particleCount,
            seedOffset: 151
        ) { u, jitter in
            let angle = u * .pi * 2.0 + CGFloat(progress) * 0.9
            let r = radius + jitter * sigma * 0.28
            return CGPoint(x: origin.x + cos(angle) * r, y: origin.y + sin(angle) * r)
        }
    }

    private func drawCrestParticles(
        context: inout GraphicsContext,
        size: CGSize,
        colors: [Color],
        envelope: Double,
        count: Int,
        seedOffset: Int,
        positionFor: (CGFloat, CGFloat) -> CGPoint
    ) {
        var state = UInt64(bitPattern: Int64(seed ^ seedOffset)) ^ 0x9E37_79B9_7F4A_7C15
        func nextUnit() -> Double {
            state = state &* 6364136223846793005 &+ 1442695040888963407
            return Double((state >> 33) & 0xFFFF) / 65535.0
        }

        for i in 0..<count {
            let u = CGFloat((Double(i) + 0.35 + nextUnit() * 0.30) / Double(max(1, count)))
            let jitter = CGFloat((nextUnit() - 0.5) * 2.0)
            let pt = positionFor(u, jitter)
            guard pt.x >= -10 && pt.x <= size.width + 10 && pt.y >= -10 && pt.y <= size.height + 10 else {
                continue
            }

            let twinkle = 0.45 + 0.55 * sin(progress * 9.0 + Double(i) * 1.4)
            let alpha = envelope * twinkle * 0.85
            let rad = CGFloat(1.0 + nextUnit() * 1.35)
            let c = colors[i % colors.count]

            let haloR = rad * 3.0
            context.fill(
                Path(ellipseIn: CGRect(x: pt.x - haloR, y: pt.y - haloR, width: haloR * 2, height: haloR * 2)),
                with: .color(c.opacity(0.32 * alpha))
            )
            context.fill(
                Path(ellipseIn: CGRect(x: pt.x - rad, y: pt.y - rad, width: rad * 2, height: rad * 2)),
                with: .color(Color.white.opacity(0.92 * alpha))
            )
        }
    }
}
