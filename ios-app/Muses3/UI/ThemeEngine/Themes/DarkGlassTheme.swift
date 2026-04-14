import SwiftUI
import Combine

struct DarkGlassTheme: ThemeProtocol {
    let id = "dark-glass"
    let displayName = "Dark Glass"

    let colors = ThemeColors(
        appBackgroundGradient: [
            .black,
            Color(red: 0.08, green: 0.08, blue: 0.12),
            .black
        ],
        textPrimary: .white,
        textOnAccent: .black,
        error: .red,
        glassSurface: Color.white.opacity(0.08),
        glassStroke: Color.white.opacity(0.18),
        tagSelectedFill: Color.white.opacity(0.92),
        tagUnselectedFill: Color.white.opacity(0.08),
        tagStroke: Color.white.opacity(0.28),
        iconButtonFill: Color.white.opacity(0.12),
        iconButtonStroke: Color.white.opacity(0.25),
        primaryActionFill: .white,
        background: .black,
        surface: Color(white: 0.12),
        textSecondary: Color.white.opacity(0.78),
        textMuted: Color.white.opacity(0.56),
        accent: .white,
        dividerSubtle: Color.white.opacity(0.08),
        success: .green,
        warning: .orange,
        overlay: Color.black.opacity(0.7),
        inputFill: Color.white.opacity(0.06),
        activeLine: .white,
        track: Color.white.opacity(0.2)
    )

    let typography = ThemeTypography(
        title: .system(size: 20, weight: .semibold),
        body: .system(size: 17, weight: .regular),
        button: .system(size: 17, weight: .semibold),
        caption: .system(size: 14, weight: .semibold),
        category: .system(size: 17, weight: .regular),
        selectedCategory: .system(size: 17, weight: .semibold)
    )

    let spacing = ThemeSpacing(
        screenPadding: 24,
        sectionSpacing: 22,
        contentSpacing: 24,
        sidePanelWidth: 200,
        sidePanelRowSpacing: 20
    )

    let elevation = ThemeElevation(
        sidePanelShadowColor: Color.black.opacity(0.35),
        sidePanelShadowRadius: 18,
        sidePanelShadowYOffset: 10,
        selectedTagShadowColor: Color.white.opacity(0.2),
        selectedTagShadowRadius: 14,
        unselectedTagShadowColor: Color.white.opacity(0.05),
        unselectedTagShadowRadius: 6
    )
}

#if DEBUG
struct LightGlassTheme: ThemeProtocol {
    let id = "light-glass"
    let displayName = "Light Glass"
    let colors = ThemeColors(
        appBackgroundGradient: [Color.white, Color(red: 0.93, green: 0.95, blue: 1.0), Color.white],
        textPrimary: Color.black.opacity(0.9),
        textOnAccent: .white,
        error: .red,
        glassSurface: Color.black.opacity(0.05),
        glassStroke: Color.black.opacity(0.12),
        tagSelectedFill: Color.black.opacity(0.85),
        tagUnselectedFill: Color.black.opacity(0.06),
        tagStroke: Color.black.opacity(0.16),
        iconButtonFill: Color.black.opacity(0.08),
        iconButtonStroke: Color.black.opacity(0.16),
        primaryActionFill: Color.black.opacity(0.9),
        background: .white,
        surface: Color(white: 0.97),
        textSecondary: Color.black.opacity(0.58),
        textMuted: Color.black.opacity(0.74),
        accent: .black,
        dividerSubtle: Color.black.opacity(0.08),
        success: .green,
        warning: .orange,
        overlay: Color.black.opacity(0.6),
        inputFill: Color.black.opacity(0.04),
        activeLine: .black,
        track: Color.black.opacity(0.16)
    )
    let typography = DarkGlassTheme().typography
    let spacing = DarkGlassTheme().spacing
    let elevation = DarkGlassTheme().elevation
}

struct FrostedGlassTheme: ThemeProtocol {
    let id = "frosted-glass"
    let displayName = "Frosted Glass"
    let colors = ThemeColors(
        appBackgroundGradient: [Color(red: 0.04, green: 0.07, blue: 0.12), Color(red: 0.12, green: 0.2, blue: 0.28), Color(red: 0.04, green: 0.07, blue: 0.12)],
        textPrimary: .white,
        textOnAccent: Color(red: 0.04, green: 0.07, blue: 0.12),
        error: Color(red: 1.0, green: 0.45, blue: 0.45),
        glassSurface: Color.white.opacity(0.12),
        glassStroke: Color.white.opacity(0.24),
        tagSelectedFill: Color.white.opacity(0.88),
        tagUnselectedFill: Color.white.opacity(0.1),
        tagStroke: Color.white.opacity(0.32),
        iconButtonFill: Color.white.opacity(0.16),
        iconButtonStroke: Color.white.opacity(0.3),
        primaryActionFill: Color.white.opacity(0.95),
        background: Color(red: 0.04, green: 0.07, blue: 0.12),
        surface: Color(red: 0.08, green: 0.12, blue: 0.18),
        textSecondary: Color.white.opacity(0.78),
        textMuted: Color.white.opacity(0.56),
        accent: .white,
        dividerSubtle: Color.white.opacity(0.08),
        success: .green,
        warning: .orange,
        overlay: Color.black.opacity(0.7),
        inputFill: Color.white.opacity(0.06),
        activeLine: .white,
        track: Color.white.opacity(0.2)
    )
    let typography = DarkGlassTheme().typography
    let spacing = DarkGlassTheme().spacing
    let elevation = DarkGlassTheme().elevation
}

struct BrandTheme: ThemeProtocol {
    let id = "brand"
    let displayName = "Brand"
    let colors = ThemeColors(
        appBackgroundGradient: [Color(red: 0.07, green: 0.02, blue: 0.16), Color(red: 0.18, green: 0.05, blue: 0.34), Color(red: 0.07, green: 0.02, blue: 0.16)],
        textPrimary: .white,
        textOnAccent: .white,
        error: Color(red: 1.0, green: 0.36, blue: 0.47),
        glassSurface: Color.white.opacity(0.12),
        glassStroke: Color(red: 1.0, green: 0.5, blue: 0.92).opacity(0.45),
        tagSelectedFill: Color(red: 1.0, green: 0.35, blue: 0.78),
        tagUnselectedFill: Color.white.opacity(0.08),
        tagStroke: Color(red: 1.0, green: 0.55, blue: 0.95).opacity(0.5),
        iconButtonFill: Color.white.opacity(0.12),
        iconButtonStroke: Color.white.opacity(0.24),
        primaryActionFill: Color(red: 1.0, green: 0.32, blue: 0.76),
        background: Color(red: 0.07, green: 0.02, blue: 0.16),
        surface: Color(red: 0.12, green: 0.05, blue: 0.24),
        textSecondary: Color.white.opacity(0.78),
        textMuted: Color.white.opacity(0.56),
        accent: Color(red: 1.0, green: 0.32, blue: 0.76),
        dividerSubtle: Color.white.opacity(0.08),
        success: .green,
        warning: .orange,
        overlay: Color.black.opacity(0.7),
        inputFill: Color.white.opacity(0.06),
        activeLine: Color(red: 1.0, green: 0.32, blue: 0.76),
        track: Color.white.opacity(0.2)
    )
    let typography = DarkGlassTheme().typography
    let spacing = DarkGlassTheme().spacing
    let elevation = DarkGlassTheme().elevation
}
#endif
