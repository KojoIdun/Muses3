import SwiftUI

enum ColorTokens {
    /// Source: `StylingGuide.txt` color system and interactive/surface values.
    static let backgroundGradient = LinearGradient(
        colors: [
            .black,
            Color(red: 0.08, green: 0.08, blue: 0.12),
            .black,
        ],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )

    /// Source: `StylingGuide.txt` glass surface fill/stroke values.
    static let surfaceFill = Color.white.opacity(0.08)
    static let surfaceStroke = Color.white.opacity(0.18)

    /// Source: `StylingGuide.txt` interactive fill/stroke/selected values.
    static let interactiveFill = Color.white.opacity(0.08)
    static let interactiveStroke = Color.white.opacity(0.28)
    static let interactiveSelectedFill = Color.white.opacity(0.92)

    /// Source: `StylingGuide.txt` text primary/selected values.
    static let textPrimary = Color.white
    static let textSelected = Color.black

    // Borderless semantic colors
    static let borderlessBackground = Color.white
    static let borderlessSurface = Color(white: 0.97)
    static let borderlessTextPrimary = Color.black
    static let borderlessTextSecondary = Color.black.opacity(0.58)
    static let borderlessTextMuted = Color.black.opacity(0.74)
    static let borderlessAccent = Color.black
    static let borderlessDividerSubtle = Color.black.opacity(0.08)
    static let borderlessDestructive = Color.red
    static let borderlessSuccess = Color.green
    static let borderlessWarning = Color.orange
    static let borderlessOverlay = Color.black.opacity(0.6)
    static let borderlessInputFill = Color.black.opacity(0.04)
    static let borderlessActiveLine = Color.black
    static let borderlessTrack = Color.black.opacity(0.08)

}
