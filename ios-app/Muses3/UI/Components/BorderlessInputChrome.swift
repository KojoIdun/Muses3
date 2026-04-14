import SwiftUI

/// Shared borderless input chrome that mirrors the login field visual language.
struct BorderlessInputChrome<Content: View>: View {

    @Environment(\.theme) private var theme

    let placeholder: String
    let textIsEmpty: Bool
    let isFocused: Bool
    let activeUnderlineColor: Color?
    let inactiveUnderlineColor: Color?
    @ViewBuilder let content: () -> Content

    init(
        placeholder: String,
        textIsEmpty: Bool,
        isFocused: Bool,
        activeUnderlineColor: Color? = nil,
        inactiveUnderlineColor: Color? = nil,
        @ViewBuilder content: @escaping () -> Content
    ) {
        self.placeholder = placeholder
        self.textIsEmpty = textIsEmpty
        self.isFocused = isFocused
        self.activeUnderlineColor = activeUnderlineColor
        self.inactiveUnderlineColor = inactiveUnderlineColor
        self.content = content
    }

    private var resolvedActiveUnderlineColor: Color {
        activeUnderlineColor ?? theme.colors.activeLine
    }

    private var resolvedInactiveUnderlineColor: Color {
        inactiveUnderlineColor ?? theme.colors.track
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ZStack(alignment: .leading) {
                if textIsEmpty {
                    Text(placeholder)
                        .foregroundColor(isFocused ? theme.colors.textSecondary : theme.colors.textMuted)
                        .font(.system(size: isFocused ? 17 : 16))
                        .animation(.easeInOut(duration: 0.2), value: isFocused)
                }

                content()
                    .frame(height: 24)
                    .tint(theme.colors.accent)
            }
            .padding(.bottom, 10)

            Rectangle()
                .fill(isFocused ? resolvedActiveUnderlineColor : resolvedInactiveUnderlineColor)
                .frame(height: isFocused ? 2 : 1)
                .animation(.easeInOut(duration: 0.25), value: isFocused)
        }
    }
}
