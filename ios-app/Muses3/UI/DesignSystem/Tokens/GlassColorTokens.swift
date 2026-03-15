import SwiftUI

enum GlassColor {
    static let backgroundStart = Color.black
    static let backgroundMid = Color(red: 0.08, green: 0.08, blue: 0.12)
    static let backgroundEnd = Color.black

    static let surfaceFill = Color.white.opacity(0.08)
    static let surfaceStroke = Color.white.opacity(0.18)

    static let interactiveFill = Color.white.opacity(0.08)
    static let interactiveSelectedFill = Color.white.opacity(0.92)
    static let interactiveStroke = Color.white.opacity(0.28)

    static let buttonFill = Color.white

    static let textPrimary = Color.white
    static let textSelected = Color.black
    static let textDisabled = Color.white.opacity(0.45)

    static let controlDisabledFill = Color.white.opacity(0.04)
    static let controlDisabledStroke = Color.white.opacity(0.14)
}
