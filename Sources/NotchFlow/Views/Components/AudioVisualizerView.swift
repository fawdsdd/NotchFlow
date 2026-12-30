import SwiftUI

struct AudioVisualizerView: View {
    let isPlaying: Bool
    var barColor: Color = .pink

    var body: some View {
        TimelineView(.animation(paused: !isPlaying)) { context in
            let t = context.date.timeIntervalSinceReferenceDate
            HStack(spacing: 2) {
                ForEach(0..<5, id: \.self) { index in
                    let height = barHeight(for: index, time: t)
                    Capsule()
                        .fill(
                            LinearGradient(
                                colors: [barColor, barColor.opacity(0.65)],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        )
                        .opacity(isPlaying ? 0.96 : 0.35)
                        .frame(width: 2.3, height: height)
                        .shadow(color: isPlaying ? barColor.opacity(0.55) : .clear, radius: 2.5)
                }
            }
            .frame(height: 15, alignment: .center)
        }
    }

    private func barHeight(for index: Int, time: TimeInterval) -> CGFloat {
        guard isPlaying else { return 3.2 }
        // Multi-harmonic organic wave running at native display refresh rate (up to 120Hz ProMotion)
        let f1 = 4.8 + Double(index) * 1.15
        let f2 = 7.9 - Double(index) * 0.72
        let p1 = Double(index) * 1.25
        let p2 = Double(index) * 2.1
        let combined = (sin(time * f1 + p1) * 0.65 + cos(time * f2 + p2) * 0.35 + 1.0) / 2.0
        let centerBoost = 1.0 - abs(Double(index) - 2.0) * 0.14
        return CGFloat(3.5 + combined * 11.5 * centerBoost)
    }
}
