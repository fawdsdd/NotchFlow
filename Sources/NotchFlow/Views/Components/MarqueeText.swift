import SwiftUI

struct MarqueeText: View {
    let text: String
    let font: Font
    let color: Color

    @State private var textWidth: CGFloat = 0
    @State private var containerWidth: CGFloat = 0
    @State private var offsetX: CGFloat = 0

    var body: some View {
        GeometryReader { geo in
            let overflow = max(0, textWidth - geo.size.width)
            ZStack(alignment: overflow > 4 ? .leading : .center) {
                Text(text)
                    .font(font)
                    .foregroundColor(color)
                    .fixedSize(horizontal: true, vertical: false)
                    .background(
                        GeometryReader { textGeo in
                            Color.clear
                                .onAppear {
                                    textWidth = textGeo.size.width
                                    containerWidth = geo.size.width
                                    triggerScrollIfNeeded(container: geo.size.width, textW: textGeo.size.width)
                                }
                                .onChange(of: textGeo.size.width) { _, newW in
                                    textWidth = newW
                                    triggerScrollIfNeeded(container: geo.size.width, textW: newW)
                                }
                        }
                    )
                    .offset(x: offsetX)
            }
            .frame(width: geo.size.width, height: geo.size.height, alignment: overflow > 4 ? .leading : .center)
            .clipped()
            .mask(
                HStack(spacing: 0) {
                    if overflow > 4 {
                        LinearGradient(colors: [.clear, .black], startPoint: .leading, endPoint: .trailing)
                            .frame(width: 12)
                        Rectangle().fill(Color.black)
                        LinearGradient(colors: [.black, .clear], startPoint: .leading, endPoint: .trailing)
                            .frame(width: 12)
                    } else {
                        Rectangle().fill(Color.black)
                    }
                }
            )
            .onChange(of: text) { _, _ in
                offsetX = 0
                triggerScrollIfNeeded(container: geo.size.width, textW: textWidth)
            }
            .onChange(of: geo.size.width) { _, newContainer in
                containerWidth = newContainer
                triggerScrollIfNeeded(container: newContainer, textW: textWidth)
            }
        }
    }

    private func triggerScrollIfNeeded(container: CGFloat, textW: CGFloat) {
        offsetX = 0
        let overflow = textW - container
        guard overflow > 4 else { return }

        let duration = max(2.2, Double(overflow) / 38.0)
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.55) {
            withAnimation(.linear(duration: duration)) {
                offsetX = -(overflow + 14)
            }
        }
    }
}
