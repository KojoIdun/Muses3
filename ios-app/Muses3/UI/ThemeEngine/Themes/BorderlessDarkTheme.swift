import SwiftUI
import Combine

struct BorderlessDarkTheme: ThemeProtocol {
    let id = "borderless-dark"
    let displayName = "Borderless Dark"

    let colors = ThemeColors(
        appBackgroundGradient: [Color(white: 0.08), Color(white: 0.08)],
        textPrimary: .white,
        textOnAccent: .black,
        error: Color(red: 1.0, green: 0.36, blue: 0.36),
        glassSurface: Color.white.opacity(0.08),
        glassStroke: Color.white.opacity(0.2),
        tagSelectedFill: Color.white.opacity(0.95),
        tagUnselectedFill: Color.white.opacity(0.1),
        tagStroke: Color.white.opacity(0.25),
        iconButtonFill: Color.white.opacity(0.12),
        iconButtonStroke: Color.white.opacity(0.22),
        primaryActionFill: .white,
        background: Color(white: 0.08),
        surface: Color(white: 0.12),
        textSecondary: Color.white.opacity(0.78),
        textMuted: Color.white.opacity(0.56),
        accent: .white,
        dividerSubtle: Color.white.opacity(0.08),
        destructive: Color(red: 1.0, green: 0.36, blue: 0.36),
        success: .green,
        warning: .orange,
        overlay: Color.black.opacity(0.7),
        inputFill: Color.white.opacity(0.06),
        activeLine: .white,
        track: Color.white.opacity(0.2)
    )

    let typography = BorderlessLightTheme().typography
    let spacing = BorderlessLightTheme().spacing

    let elevation = ThemeElevation(
        sidePanelShadowColor: .clear,
        sidePanelShadowRadius: 0,
        sidePanelShadowYOffset: 0,
        selectedTagShadowColor: .clear,
        selectedTagShadowRadius: 0,
        unselectedTagShadowColor: .clear,
        unselectedTagShadowRadius: 0,
        borderlessNone: .clear,
        borderlessSubtle: Color.white.opacity(0.08)
    )

    let motion = ThemeMotion.default
    let density = ThemeDensity.default
}
