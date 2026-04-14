import SwiftUI

/// Shared borderless input chrome that mirrors the login field visual language.
struct BorderlessInputChrome<Content: View>: View {

    @Environment(\.theme) private var theme

    let placeholder: String
    let textIsEmpty: Bool
    let isFocused: Bool
    @ViewBuilder let content: () -> Content

    init(
        placeholder: String,
        textIsEmpty: Bool,
        isFocused: Bool,
        @ViewBuilder content: @escaping () -> Content
    ) {
        self.placeholder = placeholder
        self.textIsEmpty = textIsEmpty
        self.isFocused = isFocused
        self.content = content
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ZStack(alignment: .leading) {
                if textIsEmpty {
                    Text(placeholder)
                        .foregroundColor(isFocused ? theme.colors.textSecondary : theme.colors.textSecondary.opacity(0.55))
                        .font(.system(size: isFocused ? 17 : 16))
                        .animation(.easeInOut(duration: 0.2), value: isFocused)
                }

                content()
                    .frame(height: 24)
                    .tint(theme.colors.accent)
            }
            .padding(.bottom, 10)

            Rectangle()
                .fill(isFocused ? theme.colors.activeLine : theme.colors.track)
                .frame(height: isFocused ? 2 : 1)
                .animation(.easeInOut(duration: 0.25), value: isFocused)
        }
    }
}
