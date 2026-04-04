import SwiftUI

enum ElevationTokens {
    /// Source: `StylingGuide.txt` glass surface shadow: black.opacity(0.35), radius 18, y 10.
    static let surfaceShadowColor = Color.black.opacity(0.35)
    static let surfaceShadowRadius: CGFloat = 18
    static let surfaceShadowYOffset: CGFloat = 10

    /// Source: `StylingGuide.txt` interactive shadow values.
    static let interactiveShadowRadius: CGFloat = 6
    static let interactiveSelectedShadowColor = Color.white.opacity(0.2)
    static let interactiveSelectedShadowRadius: CGFloat = 14

    // Borderless elevation
    static let borderlessNone: Color = .clear
    static let borderlessSubtle: Color = Color.black.opacity(0.04)

}
