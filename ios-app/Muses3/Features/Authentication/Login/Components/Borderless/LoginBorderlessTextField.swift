import SwiftUI

// MARK: - LoginBorderlessUsernameField

/// Borderless underlined wrapper around `LoginUsernameInputField` that animates a
/// SwiftUI placeholder and underline based on the parent-owned focus state while
/// preserving every input policy / autofill / rejection behavior of the underlying
/// UIKit-backed text field.
struct LoginBorderlessUsernameField: View {

    @Binding var text: String

    let placeholder: String
    let maximumLength: Int
    let enableCredentialAutofill: Bool
    let isFocused: Bool
    let onFocusChanged: (Bool) -> Void
    let onRejectedInput: ((LoginUsernameInputField.RejectionReason) -> Void)?
    let onAcceptedInput: (() -> Void)?

    var body: some View {
        LoginBorderlessFieldChrome(
            placeholder: placeholder,
            textIsEmpty: text.isEmpty,
            isFocused: isFocused
        ) {
            LoginUsernameInputField(
                text: $text,
                placeholder: placeholder,
                maximumLength: maximumLength,
                enableCredentialAutofill: enableCredentialAutofill,
                showsNativePlaceholder: false,
                fontSize: isFocused ? 17 : 16,
                onRejectedInput: onRejectedInput,
                onAcceptedInput: onAcceptedInput,
                onFocusChanged: onFocusChanged
            )
            // Pin a stable height so the wrapped UIKit text field never collapses
            // inside the ZStack regardless of intrinsic content size quirks.
            .frame(height: 24)
        }
    }
}

// MARK: - LoginBorderlessPasswordField

/// Borderless underlined wrapper around `LoginPasswordInputField` that animates a
/// SwiftUI placeholder and underline based on the parent-owned focus state while
/// preserving secure entry, autofill, and length-rejection behavior.
struct LoginBorderlessPasswordField: View {

    @Binding var text: String

    let placeholder: String
    let maximumLength: Int
    let enableCredentialAutofill: Bool
    let isFocused: Bool
    let onFocusChanged: (Bool) -> Void
    let onRejectedInput: ((LoginPasswordInputField.RejectionReason) -> Void)?
    let onAcceptedInput: (() -> Void)?

    var body: some View {
        LoginBorderlessFieldChrome(
            placeholder: placeholder,
            textIsEmpty: text.isEmpty,
            isFocused: isFocused
        ) {
            LoginPasswordInputField(
                text: $text,
                placeholder: placeholder,
                maximumLength: maximumLength,
                enableCredentialAutofill: enableCredentialAutofill,
                showsNativePlaceholder: false,
                fontSize: isFocused ? 17 : 16,
                onRejectedInput: onRejectedInput,
                onAcceptedInput: onAcceptedInput,
                onFocusChanged: onFocusChanged
            )
            // Pin a stable height so the wrapped UIKit text field never collapses
            // inside the ZStack regardless of intrinsic content size quirks.
            .frame(height: 24)
        }
    }
}

// MARK: - Borderless field chrome

/// Shared layout chrome that draws the animated SwiftUI placeholder and the
/// underline rule beneath the supplied text-field content. Mirrors the visual
/// behavior of the standalone `BorderlessTextField` mockup so the login fields
/// match the borderless design language used elsewhere in the app.
private struct LoginBorderlessFieldChrome<Content: View>: View {

    @Environment(\.theme) private var theme

    let placeholder: String
    let textIsEmpty: Bool
    let isFocused: Bool
    @ViewBuilder let content: () -> Content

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
            }
            .padding(.bottom, 10)

            Rectangle()
                .fill(isFocused ? theme.colors.activeLine : theme.colors.track)
                .frame(height: isFocused ? 2 : 1)
                .animation(.easeInOut(duration: 0.25), value: isFocused)
        }
    }
}
