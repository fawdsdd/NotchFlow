import AppKit
import SwiftUI

struct TodoListView: View {
    @ObservedObject var todo: TodoService
    var isEmbedded: Bool = false

    @State private var draftTitle: String = ""
    @FocusState private var isInputFocused: Bool

    var body: some View {
        ZStack(alignment: .bottom) {
            VStack(spacing: isEmbedded ? 7 : 9) {
                // Quick-Add Bar (press Enter to add immediately)
                HStack(spacing: 7) {
                    HStack(spacing: 6) {
                        Image(systemName: "plus.circle.fill")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundColor(
                                draftTitle.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                                    ? Color(red: 0.62, green: 0.88, blue: 1.0).opacity(0.65)
                                    : Color(red: 0.54, green: 0.92, blue: 1.0)
                            )

                        TextField("Add a task… (Press Enter)", text: $draftTitle)
                            .textFieldStyle(.plain)
                            .font(.system(size: 11.5, weight: .medium, design: .rounded))
                            .foregroundColor(.white)
                            .focused($isInputFocused)
                            .onSubmit { submitDraft() }

                        if !draftTitle.isEmpty {
                            Button(action: { draftTitle = "" }) {
                                Image(systemName: "xmark.circle.fill")
                                    .font(.system(size: 11))
                                    .foregroundColor(.white.opacity(0.46))
                            }
                            .buttonStyle(TactileSpringButtonStyle(scale: 0.90))
                        }
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(Color(red: 0.02, green: 0.035, blue: 0.072).opacity(0.58))
                    .overlay(
                        Capsule()
                            .strokeBorder(
                                LinearGradient(
                                    colors: [
                                        isInputFocused
                                            ? Color(red: 0.64, green: 0.92, blue: 1.0).opacity(0.55)
                                            : Color(red: 0.72, green: 0.92, blue: 1.0).opacity(0.22),
                                        Color.white.opacity(0.08)
                                    ],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                ),
                                lineWidth: 0.85
                            )
                    )
                    .clipShape(Capsule())

                    let canAdd = !draftTitle.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                    Button(action: submitDraft) {
                        HStack(spacing: 4) {
                            Image(systemName: "return")
                                .font(.system(size: 8.5, weight: .bold))
                            Text("Add")
                                .font(.system(size: 10, weight: .bold, design: .rounded))
                        }
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(
                            canAdd
                                ? LinearGradient(
                                    colors: [Color.white.opacity(0.95), Color(red: 0.76, green: 0.94, blue: 1.0)],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                )
                                : LinearGradient(
                                    colors: [Color.white.opacity(0.09), Color.white.opacity(0.07)],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                )
                        )
                        .foregroundColor(canAdd ? .black : .white.opacity(0.40))
                        .clipShape(Capsule())
                        .contentShape(Capsule())
                    }
                    .buttonStyle(TactileSpringButtonStyle(scale: 0.95))
                    .magneticHover(strength: 1.8)
                    .disabled(!canAdd)

                    MetalBadge(
                        text: todo.pendingCount == 0 ? "CLEAR" : "\(todo.pendingCount) OPEN",
                        preset: todo.pendingCount == 0 ? .chromatic : .silver
                    )
                }

                // Task List or Minimalist Empty State
                if todo.items.isEmpty {
                    emptyStateView
                        .transition(.liquidMorph)
                } else {
                    ScrollView(.vertical, showsIndicators: false) {
                        LazyVStack(spacing: 0) {
                            ForEach(todo.items) { item in
                                TodoTaskRowView(
                                    item: item,
                                    onBeginComplete: { todo.beginCompleting(item.id) },
                                    onFinalizeComplete: { todo.finalizeCompletion(item.id) },
                                    onDelete: { todo.deleteTask(item.id) }
                                )
                                .scrollDrivenDepth()
                            }
                        }
                        .padding(.top, 1)
                        .padding(.bottom, todo.activeUndoToast != nil ? 40 : 4)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
            }

            // Subtle Floating Undo Toast Pill
            if let undo = todo.activeUndoToast {
                HStack(spacing: 10) {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.system(size: 11.5, weight: .semibold))
                        .foregroundColor(Color(red: 0.56, green: 0.90, blue: 1.0))

                    Text("Completed “\(undo.item.title)”")
                        .font(.system(size: 10.5, weight: .medium, design: .rounded))
                        .foregroundColor(.white.opacity(0.88))
                        .lineLimit(1)
                        .truncationMode(.tail)
                        .frame(maxWidth: isEmbedded ? 185 : 260, alignment: .leading)

                    Button(action: { todo.undoLastCompletion() }) {
                        Text("Undo")
                            .font(.system(size: 10.5, weight: .bold, design: .rounded))
                            .foregroundColor(Color(red: 0.66, green: 0.93, blue: 1.0))
                            .padding(.horizontal, 9)
                            .padding(.vertical, 3)
                            .background(Color(red: 0.52, green: 0.86, blue: 1.0).opacity(0.18))
                            .overlay(
                                Capsule().strokeBorder(Color(red: 0.68, green: 0.92, blue: 1.0).opacity(0.45), lineWidth: 0.75)
                            )
                            .clipShape(Capsule())
                    }
                    .buttonStyle(TactileSpringButtonStyle(scale: 0.93))

                    Button(action: { todo.dismissUndoToast() }) {
                        Image(systemName: "xmark")
                            .font(.system(size: 8.5, weight: .bold))
                            .foregroundColor(.white.opacity(0.45))
                    }
                    .buttonStyle(.plain)
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 6.5)
                .background(
                    ZStack {
                        Capsule().fill(Color(red: 0.03, green: 0.045, blue: 0.09).opacity(0.92))
                        Capsule().fill(.ultraThinMaterial)
                    }
                )
                .overlay(
                    Capsule()
                        .strokeBorder(
                            LinearGradient(
                                colors: [Color(red: 0.68, green: 0.92, blue: 1.0).opacity(0.45), Color.white.opacity(0.10)],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            ),
                            lineWidth: 0.85
                        )
                )
                .shadow(color: Color.black.opacity(0.45), radius: 14, y: 5)
                .padding(.bottom, 2)
                .transition(.move(edge: .bottom).combined(with: .opacity).combined(with: .scale(scale: 0.94)))
                .id(undo.id)
            }
        }
        .animation(NotchSpring.snappy, value: todo.activeUndoToast?.id)
        .padding(.horizontal, isEmbedded ? 0 : 16)
        .padding(.bottom, isEmbedded ? 0 : 12)
        .padding(.top, isEmbedded ? 0 : 4)
    }

    private var emptyStateView: some View {
        VStack(spacing: 8) {
            ZStack {
                Circle()
                    .stroke(Color(red: 0.58, green: 0.88, blue: 1.0).opacity(0.22), style: StrokeStyle(lineWidth: 0.9, dash: [3, 4]))
                    .frame(width: 52, height: 52)
                Circle()
                    .fill(Color.white.opacity(0.06))
                    .overlay(Circle().strokeBorder(Color(red: 0.74, green: 0.92, blue: 1.0).opacity(0.26), lineWidth: 0.8))
                    .frame(width: 40, height: 40)
                Image(systemName: "checklist")
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundColor(Color(red: 0.68, green: 0.92, blue: 1.0).opacity(0.82))
            }
            Text("All tasks clear")
                .font(.system(size: 12.5, weight: .semibold, design: .rounded))
                .foregroundColor(.white.opacity(0.90))
            Text("Type a quick task above and press Enter. Check items off to trigger the magical dissolve.")
                .font(.system(size: 10.5))
                .foregroundColor(.white.opacity(0.48))
                .multilineTextAlignment(.center)
                .padding(.horizontal, 32)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .liquidGlassSurface(cornerRadius: 15, tint: .cyan, tintOpacity: 0.04)
    }

    private func submitDraft() {
        if todo.addTask(draftTitle) {
            draftTitle = ""
        }
    }
}

// MARK: - 4-Stage Magical Completion Task Row (~650ms Total + 8 Fairy-Dust Sparkles)

private struct TodoTaskRowView: View {
    let item: TodoItem
    let onBeginComplete: () -> Bool
    let onFinalizeComplete: () -> Void
    let onDelete: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var isHovered: Bool = false
    @State private var isCompleting: Bool = false

    // Stage 1 (0–150ms): Tactile checkbox pop, glow & checkmark draw
    @State private var checkScale: CGFloat = 1.0
    @State private var checkFillOpacity: Double = 0.0
    @State private var checkTrim: CGFloat = 0.0

    // Stage 2 (100–350ms): Left-to-right strikethrough sweep + leading-edge shimmer + text dim
    @State private var strikeProgress: CGFloat = 0.0
    @State private var textOpacity: Double = 1.0

    // Stage 3 (300–550ms): Left-to-right directional wipe + subtle blur + upward drift + fairy-dust
    @State private var wipeProgress: CGFloat = 0.0
    @State private var dustStartDate: Date? = nil

    // Stage 4 (500–650ms): Fluid spring height & padding collapse
    @State private var isCollapsed: Bool = false

    private let accentCyan = Color(red: 0.46, green: 0.88, blue: 1.0)
    private let accentIris = Color(red: 0.68, green: 0.56, blue: 1.0)

    var body: some View {
        ZStack {
            // Main task card dissolved by Stage 3 left-to-right directional wipe
            HStack(spacing: 11) {
                // Stage 1: Tactile Luminous Checkbox
                Button(action: triggerCompletion) {
                    ZStack {
                        // Subtle accent glow ring on check
                        Circle()
                            .fill(accentCyan.opacity(0.32 * checkFillOpacity))
                            .frame(width: 24, height: 24)
                            .scaleEffect(checkFillOpacity > 0 ? 1.15 : 0.7)

                        // Unchecked obsidian glass ring
                        Circle()
                            .fill(Color.white.opacity(isHovered ? 0.09 : 0.04))
                            .overlay(
                                Circle()
                                    .strokeBorder(
                                        isHovered
                                            ? accentCyan.opacity(0.65)
                                            : Color.white.opacity(0.28),
                                        lineWidth: 1.25
                                    )
                            )
                            .frame(width: 18, height: 18)

                        // Checked Spatial Prism fill
                        Circle()
                            .fill(
                                LinearGradient(
                                    colors: [accentCyan, accentIris],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                )
                            )
                            .frame(width: 18, height: 18)
                            .opacity(checkFillOpacity)
                            .shadow(color: accentCyan.opacity(0.65 * checkFillOpacity), radius: 5)

                        // Vector checkmark path drawn via `.trim`
                        TodoCheckmarkShape()
                            .trim(from: 0, to: checkTrim)
                            .stroke(
                                Color(red: 0.03, green: 0.05, blue: 0.10),
                                style: StrokeStyle(lineWidth: 2.0, lineCap: .round, lineJoin: .round)
                            )
                            .frame(width: 9, height: 9)
                    }
                    .frame(width: 24, height: 24)
                    .scaleEffect(checkScale)
                    .contentShape(Circle())
                }
                .buttonStyle(.plain)
                .disabled(isCompleting)

                // Task Title + Stage 2 Left-to-Right Strikethrough Sweep & Shimmer Comet
                Text(item.title)
                    .font(.system(size: 12, weight: .medium, design: .rounded))
                    .foregroundColor(.white.opacity(0.94 * textOpacity))
                    .lineLimit(1)
                    .truncationMode(.tail)
                    .overlay(alignment: .leading) {
                        if strikeProgress > 0.001 {
                            GeometryReader { textGeo in
                                let w = max(1, textGeo.size.width)
                                let leadX = w * strikeProgress
                                let shimmerAlpha = sin(Double(strikeProgress) * .pi)

                                ZStack(alignment: .leading) {
                                    // Crisp luminous strikethrough bar scaling from leading edge
                                    Capsule()
                                        .fill(
                                            LinearGradient(
                                                colors: [
                                                    accentCyan.opacity(0.75),
                                                    Color.white.opacity(0.92),
                                                    accentIris.opacity(0.85)
                                                ],
                                                startPoint: .leading,
                                                endPoint: .trailing
                                            )
                                        )
                                        .frame(width: w, height: 1.55)
                                        .scaleEffect(x: strikeProgress, y: 1.0, anchor: .leading)

                                    // Traveling luminous shimmer flare on the leading edge of the strikethrough
                                    Ellipse()
                                        .fill(
                                            RadialGradient(
                                                colors: [
                                                    Color.white.opacity(0.95 * shimmerAlpha),
                                                    accentCyan.opacity(0.65 * shimmerAlpha),
                                                    .clear
                                                ],
                                                center: .center,
                                                startRadius: 0.5,
                                                endRadius: 11
                                            )
                                        )
                                        .frame(width: 22, height: 10)
                                        .position(x: leadX, y: textGeo.size.height / 2)
                                }
                            }
                            .allowsHitTesting(false)
                        }
                    }

                Spacer(minLength: 6)

                // Subtle timestamp or hover delete control
                if isHovered && !isCompleting {
                    Button(action: onDelete) {
                        Image(systemName: "xmark")
                            .font(.system(size: 8.5, weight: .bold))
                            .frame(width: 19, height: 19)
                            .background(Color.white.opacity(0.08))
                            .foregroundColor(.white.opacity(0.65))
                            .clipShape(Circle())
                    }
                    .buttonStyle(TactileSpringButtonStyle(scale: 0.90))
                    .transition(.opacity.combined(with: .scale(scale: 0.85)))
                    .help("Remove task")
                } else if !isCompleting {
                    Text(relativeAgeText)
                        .font(.system(size: 9, weight: .medium, design: .monospaced))
                        .foregroundColor(.white.opacity(0.32))
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8.5)
            .liquidGlassSurface(
                cornerRadius: 12,
                tint: isCompleting ? accentCyan : .white,
                tintOpacity: isCompleting ? 0.085 : (isHovered ? 0.075 : 0.045),
                accentBorder: isCompleting ? accentCyan.opacity(0.65) : nil
            )
            .cursorSpecularGlow(cornerRadius: 12, color: accentCyan)
            // Stage 3: Soft directional left-to-right mask wipe + subtle 4px dissolve blur + gentle upward drift
            .modifier(HorizontalWipeMaskModifier(progress: reduceMotion ? 0 : wipeProgress))
            .blur(radius: reduceMotion ? 0 : wipeProgress * 4.0)
            .offset(y: reduceMotion ? 0 : -wipeProgress * 4.5)
            .opacity(reduceMotion ? (isCompleting ? 0.0 : 1.0) : (isCollapsed ? 0.0 : 1.0))

            // Stage 3 Fairy-Dust Layer: 8 tiny faint glowing particles drifting upward along the wipe front
            if let start = dustStartDate, !reduceMotion {
                FairyDustSparkleLayer(
                    seed: item.id.uuidString.hashValue,
                    startDate: start,
                    duration: 0.34,
                    primaryColor: accentCyan,
                    secondaryColor: accentIris
                )
                .allowsHitTesting(false)
            }
        }
        // Stage 4: Fluid spring height & spacing collapse so rows below glide smoothly upward
        .frame(maxHeight: isCollapsed ? 0 : 44, alignment: .top)
        .padding(.bottom, isCollapsed ? 0 : 6)
        .clipped()
        .onHover { hovering in
            guard !isCompleting else { return }
            withAnimation(.easeOut(duration: 0.14)) {
                isHovered = hovering
            }
        }
    }

    private func triggerCompletion() {
        guard !isCompleting, onBeginComplete() else { return }
        isCompleting = true
        isHovered = false

        NSHapticFeedbackManager.defaultPerformer.perform(.alignment, performanceTime: .default)

        if reduceMotion {
            checkFillOpacity = 1.0
            checkTrim = 1.0
            strikeProgress = 1.0
            textOpacity = 0.50
            withAnimation(.easeOut(duration: 0.20)) {
                isCollapsed = true
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.22) {
                onFinalizeComplete()
            }
            return
        }

        // Stage 1 (0–150ms): Tactile spring checkbox pop (1.0 -> 1.15 -> 1.0) + checkmark draw
        withAnimation(.spring(response: 0.14, dampingFraction: 0.56)) {
            checkScale = 1.15
            checkFillOpacity = 1.0
        }
        withAnimation(.easeOut(duration: 0.14)) {
            checkTrim = 1.0
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.095) {
            withAnimation(.spring(response: 0.18, dampingFraction: 0.72)) {
                checkScale = 1.0
            }
        }

        // Stage 2 (100–350ms): Left-to-right strikethrough sweep + leading-edge shimmer + text dim to 50%
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.10) {
            withAnimation(.timingCurve(0.22, 1.0, 0.36, 1.0, duration: 0.25)) {
                strikeProgress = 1.0
                textOpacity = 0.50
            }
        }

        // Stage 3 (300–550ms): Left-to-right magical gradient wipe + 4px dissolve blur + upward drift + 8 fairy-dust sparkles
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.30) {
            dustStartDate = Date()
            withAnimation(.easeInOut(duration: 0.25)) {
                wipeProgress = 1.0
            }
        }

        // Stage 4 (500–650ms): Fluid spring height & padding collapse
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.50) {
            withAnimation(.spring(response: 0.19, dampingFraction: 0.86)) {
                isCollapsed = true
            }
        }

        // Clean removal from TodoService + Undo toast right after collapse finishes (~665ms)
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.665) {
            onFinalizeComplete()
        }
    }

    private var relativeAgeText: String {
        let secs = Int(Date().timeIntervalSince(item.createdAt))
        if secs < 60 { return "now" }
        let mins = secs / 60
        if mins < 60 { return "\(mins)m" }
        let hrs = mins / 60
        if hrs < 24 { return "\(hrs)h" }
        return "\(hrs / 24)d"
    }
}

// MARK: - Vector Checkmark Path

private struct TodoCheckmarkShape: Shape {
    func path(in rect: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: rect.width * 0.12, y: rect.height * 0.54))
        p.addLine(to: CGPoint(x: rect.width * 0.42, y: rect.height * 0.84))
        p.addLine(to: CGPoint(x: rect.width * 0.90, y: rect.height * 0.18))
        return p
    }
}

// MARK: - Frame-Interpolated Left-to-Right Directional Wipe Mask (120fps GPU)

private struct HorizontalWipeMaskModifier: ViewModifier, Animatable {
    var progress: CGFloat

    var animatableData: CGFloat {
        get { progress }
        set { progress = newValue }
    }

    func body(content: Content) -> some View {
        let clamped = max(0.0, min(1.0, progress))
        let feather: CGFloat = 0.28
        let head = clamped * (1.0 + feather)
        let tail = head - feather

        // Exact continuous ramp from tail (opacity 0) to head (opacity 1) with monotonic stops in [0, 1]
        let clearStop = max(0.0, min(1.0, tail))
        let solidStop = max(clearStop, min(1.0, head))
        let leftOpacity = Double(max(0.0, min(1.0, (0.0 - tail) / feather)))
        let rightOpacity = Double(max(0.0, min(1.0, (1.0 - tail) / feather)))

        content
            .mask(
                LinearGradient(
                    stops: [
                        .init(color: .white.opacity(leftOpacity), location: 0.0),
                        .init(color: .white.opacity(leftOpacity), location: clearStop),
                        .init(color: .white.opacity(rightOpacity), location: solidStop),
                        .init(color: .white.opacity(rightOpacity), location: 1.0)
                    ],
                    startPoint: .leading,
                    endPoint: .trailing
                )
            )
    }
}

// MARK: - Fairy-Dust Sparkle Trail (8 Tiny Glowing Particles Drifting Upward Along Wipe)

private struct FairyDustSparkleLayer: View {
    let seed: Int
    let startDate: Date
    let duration: Double
    let primaryColor: Color
    let secondaryColor: Color

    private struct Particle {
        let spawnX: CGFloat       // 0.08 ... 0.90 along row width
        let spawnY: CGFloat       // 0.42 ... 0.78 along row height
        let spawnDelay: Double    // follows the left-to-right wipe front!
        let radius: CGFloat       // 1.1 ... 2.2pt core
        let liftY: CGFloat        // upward drift 7 ... 14pt (stays unclipped inside row)
        let driftX: CGFloat       // subtle rightward breeze 4 ... 12pt
        let usesSecondary: Bool
    }

    private var particles: [Particle] {
        var state = UInt64(bitPattern: Int64(seed)) ^ 0x9E37_79B9_7F4A_7C15
        func nextUnit() -> Double {
            state = state &* 6364136223846793005 &+ 1442695040888963407
            return Double((state >> 33) & 0xFFFF) / 65535.0
        }

        let count = 8
        return (0..<count).map { idx in
            let baseFrac = (Double(idx) + 0.5) / Double(count)
            let jitterX = (nextUnit() - 0.5) * 0.08
            let x = CGFloat(max(0.06, min(0.94, baseFrac + jitterX)))
            let y = CGFloat(0.42 + nextUnit() * 0.36)
            // Spawn smoothly synced to the left-to-right wipe front (0.0 -> 0.17s)
            let delay = Double(x) * 0.17
            let rad = CGFloat(1.1 + nextUnit() * 1.15)
            let lift = CGFloat(7.0 + nextUnit() * 7.0)
            let dx = CGFloat(4.0 + nextUnit() * 8.0)
            return Particle(
                spawnX: x,
                spawnY: y,
                spawnDelay: delay,
                radius: rad,
                liftY: lift,
                driftX: dx,
                usesSecondary: idx % 3 == 1
            )
        }
    }

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 60.0)) { timeline in
            let elapsed = timeline.date.timeIntervalSince(startDate)
            let list = particles

            Canvas { context, size in
                guard elapsed >= 0, elapsed <= duration + 0.15 else { return }

                for p in list {
                    let localT = elapsed - p.spawnDelay
                    let life = 0.24
                    guard localT > 0, localT < life else { continue }

                    let norm = localT / life
                    // Crisp ease-out float upward + soft twinkle envelope
                    let easeOut = 1.0 - pow(1.0 - norm, 2.4)
                    let alpha = sin(norm * .pi) * 0.85

                    let cx = p.spawnX * size.width + CGFloat(easeOut) * p.driftX
                    let cy = p.spawnY * size.height - CGFloat(easeOut) * p.liftY
                    let color = p.usesSecondary ? secondaryColor : primaryColor

                    // Faint soft outer glow halo
                    let haloR = p.radius * 3.1
                    let haloRect = CGRect(x: cx - haloR, y: cy - haloR, width: haloR * 2, height: haloR * 2)
                    context.fill(Path(ellipseIn: haloRect), with: .color(color.opacity(0.32 * alpha)))

                    // Tiny 4-point sparkle glint
                    let arm = p.radius * 1.9
                    var glint = Path()
                    glint.move(to: CGPoint(x: cx - arm, y: cy))
                    glint.addLine(to: CGPoint(x: cx + arm, y: cy))
                    glint.move(to: CGPoint(x: cx, y: cy - arm))
                    glint.addLine(to: CGPoint(x: cx, y: cy + arm))
                    context.stroke(
                        glint,
                        with: .color(Color.white.opacity(0.70 * alpha)),
                        style: StrokeStyle(lineWidth: 0.75, lineCap: .round)
                    )

                    // Bright pearl-white sparkle core
                    let coreRect = CGRect(x: cx - p.radius, y: cy - p.radius, width: p.radius * 2, height: p.radius * 2)
                    context.fill(Path(ellipseIn: coreRect), with: .color(Color.white.opacity(0.95 * alpha)))
                }
            }
        }
    }
}
