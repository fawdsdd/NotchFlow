import SwiftUI

struct AudioVisualizerView: View {
    let isPlaying: Bool
    var barColor: Color = .white

    var body: some View {
        TimelineView(.animation(minimumInterval: 0.12, paused: !isPlaying)) { context in
            let t = context.date.timeIntervalSinceReferenceDate
            HStack(spacing: 2) {
                ForEach(0..<4, id: \.self) { index in
                    let height = barHeight(for: index, time: t)
                    Capsule()
                        .fill(barColor.opacity(isPlaying ? 0.92 : 0.35))
                        .frame(width: 2.5, height: height)
                        .animation(.easeInOut(duration: 0.14), value: height)
                }
            }
            .frame(height: 14, alignment: .center)
        }
    }

    private func barHeight(for index: Int, time: TimeInterval) -> CGFloat {
        guard isPlaying else { return 3.5 }
        let speed = 5.2 + Double(index) * 1.35
        let phase = Double(index) * 1.15
        let wave = (sin(time * speed + phase) + 1.0) / 2.0
        return CGFloat(4.0 + wave * 10.0)
    }
}
