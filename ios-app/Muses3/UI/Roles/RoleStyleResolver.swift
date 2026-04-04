import SwiftUI
import Combine

struct ResolvedRoleStyle {
    let foregroundColor: Color
    let backgroundColor: Color
    let borderColor: Color
    let shadowColor: Color
    let opacity: Double
}

enum RoleStyleResolver {
    static func resolve(
        theme: any ThemeProtocol,
        role: ViewRole,
        state: RoleState
    ) -> ResolvedRoleStyle {
        let opacity = state.isEnabled ? 1.0 : 0.4

        switch role {
        case .primary:
            return .init(
                foregroundColor: theme.colors.textPrimary,
                backgroundColor: state.isSelected ? theme.colors.surface : .clear,
                borderColor: .clear,
                shadowColor: theme.elevation.borderlessSubtle,
                opacity: opacity
            )

        case .secondary:
            return .init(
                foregroundColor: state.isSelected ? theme.colors.textPrimary : theme.colors.textSecondary,
                backgroundColor: .clear,
                borderColor: state.isSelected ? theme.colors.activeLine : .clear,
                shadowColor: .clear,
                opacity: opacity
            )

        case .navigation:
            return .init(
                foregroundColor: theme.colors.textPrimary,
                backgroundColor: .clear,
                borderColor: .clear,
                shadowColor: .clear,
                opacity: opacity
            )

        case .destructive:
            return .init(
                foregroundColor: theme.colors.destructive,
                backgroundColor: .clear,
                borderColor: .clear,
                shadowColor: .clear,
                opacity: opacity
            )

        case .selection:
            return .init(
                foregroundColor: state.isSelected ? theme.colors.accent : theme.colors.textPrimary,
                backgroundColor: .clear,
                borderColor: state.isSelected ? theme.colors.activeLine : .clear,
                shadowColor: .clear,
                opacity: opacity
            )

        case .inline:
            return .init(
                foregroundColor: state.isSelected ? theme.colors.accent : theme.colors.textSecondary,
                backgroundColor: .clear,
                borderColor: .clear,
                shadowColor: .clear,
                opacity: opacity
            )
        }
    }
}
