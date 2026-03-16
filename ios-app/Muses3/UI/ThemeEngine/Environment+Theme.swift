import SwiftUI
import Combine

private struct ThemeEnvironmentKey: EnvironmentKey {
    static let defaultValue: any ThemeProtocol = DarkGlassTheme()
}

extension EnvironmentValues {
    var theme: any ThemeProtocol {
        get { self[ThemeEnvironmentKey.self] }
        set { self[ThemeEnvironmentKey.self] = newValue }
    }
}
