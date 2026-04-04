import SwiftUI

struct PrimaryTextAction: View {
    @Environment(\.theme) private var theme

    let title: String
    var isLoading: Bool = false
    var isEnabled: Bool = true
    var action: () -> Void

    var body: some View {
        let style = RoleStyleResolver.resolve(
            theme: theme,
            role: .primary,
            state: .init(isEnabled: isEnabled, isSelected: false)
        )

        Button(action: action) {
            HStack {
                Spacer()
                if isLoading {
                    ProgressView()
                } else {
                    Text(title)
                        .font(theme.typography.action)
                        .fontWeight(.semibold)
                }
                Spacer()
            }
            .foregroundStyle(style.foregroundColor)
            .padding(.vertical, theme.spacing.lg)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .opacity(style.opacity)
        .scaleEffect(isEnabled ? 1.0 : theme.motion.pressScale)
        .disabled(!isEnabled || isLoading)
    }
}
