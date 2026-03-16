import SwiftUI
import Combine

@MainActor
final class ThemeManager: ObservableObject {
    @Published private(set) var theme: any ThemeProtocol = DarkGlassTheme()

    #if DEBUG
    let availableThemes: [any ThemeProtocol] = [
        DarkGlassTheme(),
        LightGlassTheme(),
        FrostedGlassTheme(),
        BrandTheme()
    ]
    #endif

    func setTheme(_ theme: any ThemeProtocol) {
        self.theme = theme
    }
}
