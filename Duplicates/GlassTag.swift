import SwiftUI

struct GlassTag: View {

    @Environment(\.theme) private var theme

    let title: String
    let role: ViewRole
    let isSelected: Bool
    let isEnabled: Bool
    let action: () -> Void

    init(
        title: String,
        role: ViewRole = .selection,
        isSelected: Bool = false,
        isEnabled: Bool = true,
        action: @escaping () -> Void
    ) {
        self.title = title
        self.role = role
        self.isSelected = isSelected
        self.isEnabled = isEnabled
        self.action = action
    }

    var body: some View {
        let resolvedStyle = RoleStyleResolver.resolve(
            theme: theme,
            role: role,
            state: RoleState(
                isEnabled: isEnabled,
                isSelected: isSelected
            )
        )

        Button(action: action) {
            Text(title)
                .font(theme.typography.caption)
                .foregroundColor(resolvedStyle.foregroundColor)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 16)
                .padding(.horizontal, 18)
                .background(
                    RoundedRectangle(cornerRadius: 999)
                        .fill(resolvedStyle.backgroundColor)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 999)
                        .stroke(resolvedStyle.borderColor, lineWidth: 1)
                )
                .shadow(
                    color: resolvedStyle.shadowColor,
                    radius: isSelected ? theme.elevation.selectedTagShadowRadius : theme.elevation.unselectedTagShadowRadius
                )
        }
        .buttonStyle(.plain)
        .disabled(!isEnabled)
        .opacity(resolvedStyle.opacity)
    }
}
