import SwiftUI

struct SecondaryTextAction: View {
    @Environment(\.theme) private var theme

    let title: String
    var role: ViewRole = .secondary
    var isEnabled: Bool = true
    var action: () -> Void

    var body: some View {
        let style = RoleStyleResolver.resolve(
            theme: theme,
            role: role,
            state: .init(isEnabled: isEnabled, isSelected: false)
        )

        Button(action: action) {
            Text(title)
                .font(theme.typography.action)
                .foregroundStyle(style.foregroundColor)
                .padding(.vertical, theme.spacing.md)
        }
        .buttonStyle(.plain)
        .opacity(style.opacity)
        .disabled(!isEnabled)
    }
}
