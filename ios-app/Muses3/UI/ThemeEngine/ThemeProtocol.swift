import SwiftUI
import Combine

protocol ThemeProtocol {
    var id: String { get }
    var displayName: String { get }
    var colors: ThemeColors { get }
    var typography: ThemeTypography { get }
    var spacing: ThemeSpacing { get }
    var elevation: ThemeElevation { get }
    var motion: ThemeMotion { get }
    var density: ThemeDensity { get }
}

extension ThemeProtocol {
    var motion: ThemeMotion { .default }
    var density: ThemeDensity { .default }
}
