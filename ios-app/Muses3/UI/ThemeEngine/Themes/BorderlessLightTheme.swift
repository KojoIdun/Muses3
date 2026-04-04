import SwiftUI
import Combine

struct BorderlessLightTheme: ThemeProtocol {
    let id = "borderless-light"
    let displayName = "Borderless Light"

    let colors = ThemeColors(
        appBackgroundGradient: [.white, .white],
        textPrimary: .black,
        textOnAccent: .white,
        error: .red,
        glassSurface: Color.black.opacity(0.05),
        glassStroke: Color.black.opacity(0.12),
        tagSelectedFill: Color.black.opacity(0.9),
        tagUnselectedFill: Color.black.opacity(0.06),
        tagStroke: Color.black.opacity(0.16),
        iconButtonFill: Color.black.opacity(0.08),
        iconButtonStroke: Color.black.opacity(0.16),
        primaryActionFill: .black,
        background: .white,
        surface: Color(white: 0.97),
        textSecondary: Color.black.opacity(0.72),
        textMuted: Color.black.opacity(0.52),
        accent: .black,
        dividerSubtle: Color.black.opacity(0.08),
        destructive: .red,
        success: .green,
        warning: .orange,
        overlay: Color.black.opacity(0.6),
        inputFill: Color.black.opacity(0.04),
        activeLine: .black,
        track: Color.black.opacity(0.16)
    )

    let typography = ThemeTypography(
        title: .system(size: 26, weight: .semibold),
        body: .system(size: 16, weight: .regular),
        button: .system(size: 16, weight: .medium),
        caption: .system(size: 14, weight: .medium),
        category: .system(size: 16, weight: .regular),
        selectedCategory: .system(size: 16, weight: .semibold),
        display: .system(size: 34, weight: .bold),
        subtitle: .system(size: 19, weight: .medium),
        label: .system(size: 14, weight: .medium),
        micro: .system(size: 12, weight: .regular),
        metric: .system(size: 15, weight: .semibold),
        action: .system(size: 16, weight: .medium)
    )

    let spacing = ThemeSpacing(
        screenPadding: 20,
        sectionSpacing: 32,
        contentSpacing: 16,
        sidePanelWidth: 200,
        sidePanelRowSpacing: 16,
        xs: 4,
        sm: 8,
        md: 12,
        lg: 16,
        xl: 24,
        section: 32,
        cluster: 12,
        inset: 16,
        rail: 20
    )

    let elevation = ThemeElevation(
        sidePanelShadowColor: .clear,
        sidePanelShadowRadius: 0,
        sidePanelShadowYOffset: 0,
        selectedTagShadowColor: .clear,
        selectedTagShadowRadius: 0,
        unselectedTagShadowColor: .clear,
        unselectedTagShadowRadius: 0,
        borderlessNone: .clear,
        borderlessSubtle: Color.black.opacity(0.04)
    )

    let motion = ThemeMotion.default
    let density = ThemeDensity.default
}
