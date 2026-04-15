import SwiftUI
import Combine

// MARK: - Sidebar + Nav Bar tokens
//
// These are computed extensions derived from existing stored tokens,
// so no existing theme init call sites require any change.
// Override by subclassing or by adding stored properties to ThemeColors
// when a theme needs divergent sidebar/nav bar colours.

extension ThemeColors {
    var sidebarBackground: Color      { background }
    var sidebarText: Color            { textPrimary }
    var sidebarLogoutText: Color      { textSecondary }
    var navBarBackground: Color       { background }
    var navBarIcon: Color             { textPrimary }
    var navBarCreateFill: Color       { primaryActionFill }
    var navBarCreateIcon: Color       { textOnAccent }
    /// Three-stop gradient rendered above the nav bar to fade content into the bar.
    var navBarGradientColors: [Color] {
        [background.opacity(0), background.opacity(0.85), background]
    }
}

struct ThemeColors {
    let appBackgroundGradient: [Color]
    let textPrimary: Color
    let textOnAccent: Color
    let error: Color

    let glassSurface: Color
    let glassStroke: Color

    let tagSelectedFill: Color
    let tagUnselectedFill: Color
    let tagStroke: Color

    let iconButtonFill: Color
    let iconButtonStroke: Color

    let primaryActionFill: Color

    // Borderless semantic colors
    let background: Color
    let surface: Color
    let textSecondary: Color
    let textMuted: Color
    let accent: Color
    let dividerSubtle: Color
    let destructive: Color
    let success: Color
    let warning: Color
    let overlay: Color
    let inputFill: Color
    let activeLine: Color
    let track: Color

    init(
        appBackgroundGradient: [Color],
        textPrimary: Color,
        textOnAccent: Color,
        error: Color,
        glassSurface: Color,
        glassStroke: Color,
        tagSelectedFill: Color,
        tagUnselectedFill: Color,
        tagStroke: Color,
        iconButtonFill: Color,
        iconButtonStroke: Color,
        primaryActionFill: Color,
        background: Color = .white,
        surface: Color = Color(white: 0.97),
        textSecondary: Color = .black.opacity(0.58),
        textMuted: Color = .black.opacity(0.74),
        accent: Color = .black,
        dividerSubtle: Color = .black.opacity(0.08),
        destructive: Color? = nil,
        success: Color = .green,
        warning: Color = .orange,
        overlay: Color = .black.opacity(0.6),
        inputFill: Color = .black.opacity(0.04),
        activeLine: Color = .black,
        track: Color = .black.opacity(0.16)
    ) {
        self.appBackgroundGradient = appBackgroundGradient
        self.textPrimary = textPrimary
        self.textOnAccent = textOnAccent
        self.error = error
        self.glassSurface = glassSurface
        self.glassStroke = glassStroke
        self.tagSelectedFill = tagSelectedFill
        self.tagUnselectedFill = tagUnselectedFill
        self.tagStroke = tagStroke
        self.iconButtonFill = iconButtonFill
        self.iconButtonStroke = iconButtonStroke
        self.primaryActionFill = primaryActionFill

        self.background = background
        self.surface = surface
        self.textSecondary = textSecondary
        self.textMuted = textMuted
        self.accent = accent
        self.dividerSubtle = dividerSubtle
        self.destructive = destructive ?? error
        self.success = success
        self.warning = warning
        self.overlay = overlay
        self.inputFill = inputFill
        self.activeLine = activeLine
        self.track = track
    }
}
