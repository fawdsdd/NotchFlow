import SwiftUI

struct CustomSliderView: View {
    let value: Double
    let accentColor: Color
    let leadingIcon: String
    let onChange: (Double) -> Void

    @State private var isDragging = false

    var body: some View {
        GeometryReader { geo in
            let width = max(1, geo.size.width)
            let clamped = max(0, min(1, value))
            let fillWidth = max(24, width * clamped)

            ZStack(alignment: .leading) {
                Capsule()
                    .fill(Color.white.opacity(0.12))

                Capsule()
                    .fill(
                        LinearGradient(
                            colors: [accentColor.opacity(0.85), accentColor],
                            startPoint: .leading,
                            endPoint: .trailing
                        )
                    )
                    .frame(width: fillWidth)

                HStack {
                    Image(systemName: leadingIcon)
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundColor(clamped > 0.16 ? .black.opacity(0.85) : .white.opacity(0.85))
                        .padding(.leading, 8)
                    Spacer()
                    Text("\(Int(round(clamped * 100)))%")
                        .font(.system(size: 10, weight: .semibold, design: .rounded))
                        .monospacedDigit()
                        .foregroundColor(clamped > 0.82 ? .black.opacity(0.8) : .white.opacity(0.75))
                        .padding(.trailing, 8)
                }
            }
            .contentShape(Capsule())
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { gesture in
                        isDragging = true
                        let ratio = max(0, min(1, gesture.location.x / width))
                        onChange(Double(ratio))
                    }
                    .onEnded { _ in
                        isDragging = false
                    }
            )
            .scaleEffect(y: isDragging ? 1.06 : 1.0)
            .animation(.easeOut(duration: 0.12), value: isDragging)
        }
        .frame(height: 24)
    }
}
