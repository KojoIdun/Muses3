import SwiftUI

enum TypographyTokens {
    /// Source: `StylingGuide.txt` type scale (all semibold): 20, 17, 14, 12.
    static let heading = Font.system(size: 20, weight: .semibold)
    static let uiControl = Font.system(size: 17, weight: .semibold)
    static let smallLabel = Font.system(size: 14, weight: .semibold)
    static let microLabel = Font.system(size: 12, weight: .semibold)

    // Borderless typography scale
    static let display = Font.system(size: 34, weight: .bold)
    static let title = Font.system(size: 26, weight: .semibold)
    static let subtitle = Font.system(size: 19, weight: .medium)
    static let body = Font.system(size: 16, weight: .regular)
    static let label = Font.system(size: 14, weight: .medium)
    static let micro = Font.system(size: 12, weight: .regular)
    static let metric = Font.system(size: 15, weight: .semibold)
    static let action = Font.system(size: 16, weight: .medium)

}
