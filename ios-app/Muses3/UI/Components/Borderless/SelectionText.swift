import SwiftUI

struct SelectionText: View {
    @Environment(\.theme) private var theme

    let title: String
    let isSelected: Bool
    var isEnabled: Bool = true
    var action: () -> Void

    var body: some View {
        let style = RoleStyleResolver.resolve(
            theme: theme,
            role: .selection,
            state: .init(isEnabled: isEnabled, isSelected: isSelected)
        )

        Button(action: action) {
            VStack(spacing: 6) {
                Text(title)
                    .font(isSelected ? theme.typography.selectedCategory : theme.typography.category)
                    .foregroundStyle(style.foregroundColor)
                ActiveLine(isActive: isSelected, color: style.borderColor)
            }
        }
        .buttonStyle(.plain)
        .opacity(style.opacity)
        .scaleEffect(isSelected ? 1.0 : theme.motion.pressScale)
        .animation(.easeOut(duration: theme.motion.activeTransition), value: isSelected)
        .disabled(!isEnabled)
    }
}

#Preview {
    HStack {
        SelectionText(title: "Posts", isSelected: true, action: {})
        SelectionText(title: "Likes", isSelected: false, action: {})
    }
    .padding()
}
