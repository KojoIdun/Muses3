import SwiftUI

struct BorderlessInputField: View {
    @Binding var text: String

    let label: String
    var placeholder: String = ""

    @Environment(\.theme) private var theme

    var body: some View {
        VStack(alignment: .leading, spacing: theme.spacing.xs) {
            Text(label)
                .font(theme.typography.label)
                .foregroundStyle(theme.colors.textSecondary)

            TextField(placeholder, text: $text)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .padding(.horizontal, theme.spacing.md)
                .padding(.vertical, theme.spacing.sm)
                .background(
                    RoundedRectangle(cornerRadius: RadiiTokens.borderlessInput)
                        .fill(theme.colors.inputFill)
                )
        }
    }
}
