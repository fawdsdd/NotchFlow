import CoreGraphics
import Foundation

enum BrightnessControlMode: String, Equatable {
    case nativeBuiltIn = "Built-in"
    case hardwareDDC = "DDC/CI"
    case softwareDimming = "Software Dim"
}

struct DisplayDevice: Identifiable, Equatable {
    let id: CGDirectDisplayID
    let name: String
    let isBuiltIn: Bool
    var brightness: Double // 0.0 ... 1.0
    var mode: BrightnessControlMode
    var supportsDDC: Bool
}
