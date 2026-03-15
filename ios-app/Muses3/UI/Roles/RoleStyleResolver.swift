import SwiftUI

struct ResolvedRoleStyle {
    let foregroundColor: Color
    let backgroundColor: Color
    let borderColor: Color
    let borderWidth: CGFloat
    let shadowColor: Color
    let shadowRadius: CGFloat
}

enum RoleStyleResolver {
    static func resolve(role: ViewRole, state: RoleState) -> ResolvedRoleStyle {
        switch role {
        case .primary:
            return primaryStyle(state: state)
        case .secondary:
            return secondaryStyle(state: state)
        case .navigation:
            return navigationStyle(state: state)
        case .destructive:
            return destructiveStyle(state: state)
        case .selection:
            return selectionStyle(state: state)
        case .inline:
            return inlineStyle(state: state)
        }
    }

    private static func primaryStyle(state: RoleState) -> ResolvedRoleStyle {
        switch state {
        case .enabled:
            return .init(foregroundColor: .black, backgroundColor: Color.white, borderColor: .clear, borderWidth: 0, shadowColor: Color.white.opacity(0.08), shadowRadius: 10)
        case .disabled:
            return .init(foregroundColor: .black.opacity(0.55), backgroundColor: Color.white.opacity(0.45), borderColor: .clear, borderWidth: 0, shadowColor: .clear, shadowRadius: 0)
        case .selected:
            return .init(foregroundColor: .black, backgroundColor: Color.white, borderColor: Color.white.opacity(0.3), borderWidth: 1, shadowColor: Color.white.opacity(0.15), shadowRadius: 14)
        }
    }

    private static func secondaryStyle(state: RoleState) -> ResolvedRoleStyle {
        switch state {
        case .enabled:
            return .init(foregroundColor: .white, backgroundColor: Color.white.opacity(0.12), borderColor: Color.white.opacity(0.28), borderWidth: 1, shadowColor: .clear, shadowRadius: 0)
        case .disabled:
            return .init(foregroundColor: .white.opacity(0.55), backgroundColor: Color.white.opacity(0.08), borderColor: Color.white.opacity(0.12), borderWidth: 1, shadowColor: .clear, shadowRadius: 0)
        case .selected:
            return .init(foregroundColor: .white, backgroundColor: Color.white.opacity(0.2), borderColor: Color.white.opacity(0.35), borderWidth: 1, shadowColor: Color.white.opacity(0.08), shadowRadius: 8)
        }
    }

    private static func navigationStyle(state: RoleState) -> ResolvedRoleStyle {
        switch state {
        case .enabled:
            return .init(foregroundColor: .white, backgroundColor: Color.white.opacity(0.12), borderColor: Color.white.opacity(0.25), borderWidth: 1, shadowColor: .clear, shadowRadius: 0)
        case .disabled:
            return .init(foregroundColor: .white.opacity(0.55), backgroundColor: Color.white.opacity(0.07), borderColor: Color.white.opacity(0.12), borderWidth: 1, shadowColor: .clear, shadowRadius: 0)
        case .selected:
            return .init(foregroundColor: .white, backgroundColor: Color.white.opacity(0.18), borderColor: Color.white.opacity(0.3), borderWidth: 1, shadowColor: Color.white.opacity(0.06), shadowRadius: 6)
        }
    }

    private static func destructiveStyle(state: RoleState) -> ResolvedRoleStyle {
        switch state {
        case .enabled:
            return .init(foregroundColor: .white, backgroundColor: Color.red.opacity(0.82), borderColor: Color.red.opacity(0.9), borderWidth: 1, shadowColor: Color.red.opacity(0.22), shadowRadius: 10)
        case .disabled:
            return .init(foregroundColor: .white.opacity(0.55), backgroundColor: Color.red.opacity(0.35), borderColor: Color.red.opacity(0.3), borderWidth: 1, shadowColor: .clear, shadowRadius: 0)
        case .selected:
            return .init(foregroundColor: .white, backgroundColor: Color.red.opacity(0.9), borderColor: Color.red, borderWidth: 1, shadowColor: Color.red.opacity(0.3), shadowRadius: 12)
        }
    }

    private static func selectionStyle(state: RoleState) -> ResolvedRoleStyle {
        switch state {
        case .enabled:
            return .init(foregroundColor: .white, backgroundColor: Color.white.opacity(0.08), borderColor: Color.white.opacity(0.28), borderWidth: 1, shadowColor: Color.white.opacity(0.05), shadowRadius: 6)
        case .disabled:
            return .init(foregroundColor: .white.opacity(0.55), backgroundColor: Color.white.opacity(0.05), borderColor: Color.white.opacity(0.12), borderWidth: 1, shadowColor: .clear, shadowRadius: 0)
        case .selected:
            return .init(foregroundColor: .black, backgroundColor: Color.white.opacity(0.92), borderColor: Color.white.opacity(0.28), borderWidth: 1, shadowColor: Color.white.opacity(0.2), shadowRadius: 14)
        }
    }

    private static func inlineStyle(state: RoleState) -> ResolvedRoleStyle {
        switch state {
        case .enabled:
            return .init(foregroundColor: .white, backgroundColor: .clear, borderColor: .clear, borderWidth: 0, shadowColor: .clear, shadowRadius: 0)
        case .disabled:
            return .init(foregroundColor: .white.opacity(0.55), backgroundColor: .clear, borderColor: .clear, borderWidth: 0, shadowColor: .clear, shadowRadius: 0)
        case .selected:
            return .init(foregroundColor: .white, backgroundColor: Color.white.opacity(0.12), borderColor: Color.white.opacity(0.25), borderWidth: 1, shadowColor: .clear, shadowRadius: 0)
        }
    }
}
