import SwiftUI

struct NotchShape: InsettableShape {
    var topCornerRadius: CGFloat
    var bottomCornerRadius: CGFloat
    var insetAmount: CGFloat = 0

    var animatableData: AnimatablePair<CGFloat, CGFloat> {
        get { AnimatablePair(topCornerRadius, bottomCornerRadius) }
        set {
            topCornerRadius = newValue.first
            bottomCornerRadius = newValue.second
        }
    }

    func inset(by amount: CGFloat) -> NotchShape {
        var copy = self
        copy.insetAmount += amount
        return copy
    }

    func path(in originalRect: CGRect) -> Path {
        let rect = originalRect.insetBy(dx: insetAmount, dy: insetAmount)
        var path = Path()

        let effectiveTopR = max(0, topCornerRadius - insetAmount * 0.5)
        let effectiveBotR = max(0, bottomCornerRadius - insetAmount)

        let topR = max(0, min(effectiveTopR, rect.width / 4.2, rect.height / 2.2))
        let maxBotHorizontal = max(0, (rect.width / 2.0) - topR - 2)
        let maxBotVertical = max(0, rect.height - topR - 1)
        let botLead = max(0, min(effectiveBotR * 1.12, maxBotHorizontal, maxBotVertical))

        let leftX = rect.minX + topR
        let rightX = rect.maxX - topR

        // Start at top-left outer ear flush with screen bezel
        path.move(to: CGPoint(x: rect.minX, y: rect.minY))

        // Fluid cubic Bezier concave left ear (horizontal bezel tangent -> vertical side tangent)
        path.addCurve(
            to: CGPoint(x: leftX, y: rect.minY + topR),
            control1: CGPoint(x: rect.minX + topR * 0.58, y: rect.minY),
            control2: CGPoint(x: leftX, y: rect.minY + topR * 0.42)
        )

        // Left vertical edge
        path.addLine(to: CGPoint(x: leftX, y: rect.maxY - botLead))

        // Smooth Apple-style continuous bottom-left corner
        path.addCurve(
            to: CGPoint(x: leftX + botLead, y: rect.maxY),
            control1: CGPoint(x: leftX, y: rect.maxY - botLead * 0.40),
            control2: CGPoint(x: leftX + botLead * 0.40, y: rect.maxY)
        )

        // Bottom horizontal edge
        path.addLine(to: CGPoint(x: rightX - botLead, y: rect.maxY))

        // Smooth Apple-style continuous bottom-right corner
        path.addCurve(
            to: CGPoint(x: rightX, y: rect.maxY - botLead),
            control1: CGPoint(x: rightX - botLead * 0.40, y: rect.maxY),
            control2: CGPoint(x: rightX, y: rect.maxY - botLead * 0.40)
        )

        // Right vertical edge up to concave right ear
        path.addLine(to: CGPoint(x: rightX, y: rect.minY + topR))

        // Fluid cubic Bezier concave right ear
        path.addCurve(
            to: CGPoint(x: rect.maxX, y: rect.minY),
            control1: CGPoint(x: rightX, y: rect.minY + topR * 0.42),
            control2: CGPoint(x: rect.maxX - topR * 0.58, y: rect.minY)
        )

        path.closeSubpath()
        return path
    }
}
