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
        let opacity = state.isEnabled ? 1.0 : 0.5

        switch role {
        case .primary:
            return .init(
                foregroundColor: theme.colors.textOnAccent,
                backgroundColor: theme.colors.primaryActionFill,
                borderColor: theme.colors.primaryActionFill,
                shadowColor: theme.elevation.selectedTagShadowColor,
                opacity: opacity
            )

        case .secondary:
            return .init(
                foregroundColor: theme.colors.textPrimary,
                backgroundColor: theme.colors.tagUnselectedFill,
                borderColor: theme.colors.tagStroke,
                shadowColor: theme.elevation.unselectedTagShadowColor,
                opacity: opacity
            )

        case .navigation:
            return .init(
                foregroundColor: theme.colors.textPrimary,
                backgroundColor: theme.colors.iconButtonFill,
                borderColor: theme.colors.iconButtonStroke,
                shadowColor: theme.elevation.unselectedTagShadowColor,
                opacity: opacity
            )

        case .destructive:
            return .init(
                foregroundColor: .white,
                backgroundColor: Color.red.opacity(0.88),
                borderColor: Color.red.opacity(0.95),
                shadowColor: Color.red.opacity(0.22),
                opacity: opacity
            )

        case .selection:
            return .init(
                foregroundColor: state.isSelected ? theme.colors.textOnAccent : theme.colors.textPrimary,
                backgroundColor: state.isSelected ? theme.colors.tagSelectedFill : theme.colors.tagUnselectedFill,
                borderColor: theme.colors.tagStroke,
                shadowColor: state.isSelected ? theme.elevation.selectedTagShadowColor : theme.elevation.unselectedTagShadowColor,
                opacity: opacity
            )

        case .inline:
            return .init(
                foregroundColor: theme.colors.textPrimary,
                backgroundColor: .clear,
                borderColor: .clear,
                shadowColor: .clear,
                opacity: opacity
            )
        }
    }
}
