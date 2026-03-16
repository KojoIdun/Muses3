import SwiftUI

struct GlassButton: View {

    @Environment(\.theme) private var theme

    let title: String
    let role: ViewRole
    let isLoading: Bool
    let isEnabled: Bool
    let action: () -> Void

    init(
        title: String,
        role: ViewRole = .primary,
        isLoading: Bool = false,
        isEnabled: Bool = true,
        action: @escaping () -> Void
    ) {
        self.title = title
        self.role = role
        self.isLoading = isLoading
        self.isEnabled = isEnabled
        self.action = action
    }

    var body: some View {
        let resolvedStyle = RoleStyleResolver.resolve(
            theme: theme,
            role: role,
            state: RoleState(
                isEnabled: isEnabled && !isLoading,
                isSelected: false
            )
        )

        Button(action: action) {
            Text(isLoading ? "Saving..." : title)
                .font(theme.typography.button)
                .foregroundColor(resolvedStyle.foregroundColor)
                .padding(.horizontal, 28)
                .padding(.vertical, 14)
                .background(
                    Capsule()
                        .fill(resolvedStyle.backgroundColor)
                )
                .overlay(
                    Capsule()
                        .stroke(resolvedStyle.borderColor, lineWidth: 1)
                )
                .shadow(
                    color: resolvedStyle.shadowColor,
                    radius: role == .primary ? 12 : 6
                )
        }
        .buttonStyle(.plain)
        .disabled(!isEnabled || isLoading)
        .opacity(resolvedStyle.opacity)
    }
}
