import SwiftUI

struct LEDMarqueeStrip: View {
    let message: String
    let color: Color
    let pointsPerSecond: Double
    var fontSize: CGFloat = 12.5

    @State private var singleWidth: CGFloat = 180

    private var formattedSegment: String {
        let trimmed = message.trimmingCharacters(in: .whitespacesAndNewlines)
        return (trimmed.isEmpty ? "NotchFlow" : trimmed) + "   •   "
    }

    var body: some View {
        TimelineView(.animation) { context in
            let elapsed = context.date.timeIntervalSinceReferenceDate
            let strideWidth = max(40, singleWidth)
            let rawOffset = (elapsed * pointsPerSecond).truncatingRemainder(dividingBy: Double(strideWidth))

            GeometryReader { geo in
                HStack(spacing: 0) {
                    ForEach(0..<4, id: \.self) { _ in
                        Text(formattedSegment)
                            .font(.system(size: fontSize, weight: .bold, design: .monospaced))
                            .foregroundColor(color)
                            .shadow(color: color.opacity(0.85), radius: 5, x: 0, y: 0)
                            .shadow(color: color.opacity(0.45), radius: 10, x: 0, y: 0)
                            .fixedSize(horizontal: true, vertical: false)
                    }
                }
                .offset(x: -CGFloat(rawOffset))
                .frame(width: geo.size.width, height: geo.size.height, alignment: .leading)
                .clipped()
                .background(
                    Text(formattedSegment)
                        .font(.system(size: fontSize, weight: .bold, design: .monospaced))
                        .fixedSize(horizontal: true, vertical: false)
                        .opacity(0)
                        .background(
                            GeometryReader { mGeo in
                                Color.clear
                                    .onAppear { singleWidth = max(40, mGeo.size.width) }
                                    .onChange(of: mGeo.size.width) { _, w in
                                        singleWidth = max(40, w)
                                    }
                            }
                        )
                )
            }
            .mask(
                HStack(spacing: 0) {
                    LinearGradient(colors: [.clear, .black], startPoint: .leading, endPoint: .trailing)
                        .frame(width: 18)
                    Rectangle().fill(Color.black)
                    LinearGradient(colors: [.black, .clear], startPoint: .leading, endPoint: .trailing)
                        .frame(width: 18)
                }
            )
        }
    }
}
