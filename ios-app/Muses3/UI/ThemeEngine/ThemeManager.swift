import SwiftUI
import Combine

@MainActor
final class ThemeManager: ObservableObject {
    @AppStorage("preferredAppearance") private var preferredAppearance: String = "system"

    @Published private(set) var theme: any ThemeProtocol = BorderlessLightTheme()

    #if DEBUG
    let availableThemes: [any ThemeProtocol] = [
        BorderlessLightTheme(),
        BorderlessDarkTheme(),
        DarkGlassTheme(),
        LightGlassTheme(),
        FrostedGlassTheme(),
        BrandTheme()
    ]
    #endif

    init() {
        applyAppearancePreference(preferredAppearance)
    }

    func setTheme(_ theme: any ThemeProtocol) {
        self.theme = theme
    }

    func setAppearancePreference(_ value: String) {
        preferredAppearance = value
        applyAppearancePreference(value)
    }

    func applySystemColorScheme(_ colorScheme: ColorScheme) {
        guard preferredAppearance == "system" else { return }
        theme = colorScheme == .dark ? BorderlessDarkTheme() : BorderlessLightTheme()
    }

    private func applyAppearancePreference(_ value: String) {
        switch value {
        case "dark":
            theme = BorderlessDarkTheme()
        case "light":
            theme = BorderlessLightTheme()
        default:
            theme = BorderlessLightTheme()
        }
    }
}
