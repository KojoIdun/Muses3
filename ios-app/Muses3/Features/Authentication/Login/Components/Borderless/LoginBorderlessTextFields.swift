import SwiftUI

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
            .font(.system(size: isFocused ? 17 : 16))
            .foregroundStyle(.black)
            .tint(.black)
            .animation(.easeInOut(duration: 0.2), value: isFocused)
        }
    }
}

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
            .font(.system(size: isFocused ? 17 : 16))
            .foregroundStyle(.black)
            .tint(.black)
            .animation(.easeInOut(duration: 0.2), value: isFocused)
        }
    }
}

private struct LoginBorderlessFieldChrome<Content: View>: View {
    let placeholder: String
    let textIsEmpty: Bool
    let isFocused: Bool
    @ViewBuilder let content: () -> Content

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ZStack(alignment: .leading) {
                if textIsEmpty {
                    Text(placeholder)
                        .foregroundStyle(isFocused ? Color(white: 0.6) : Color(white: 0.75))
                        .font(.system(size: isFocused ? 17 : 16))
                        .animation(.easeInOut(duration: 0.2), value: isFocused)
                }

                content()
            }
            .padding(.bottom, 10)

            Rectangle()
                .fill(isFocused ? Color.black : Color(white: 0.82))
                .frame(height: isFocused ? 2 : 1)
                .animation(.easeInOut(duration: 0.25), value: isFocused)
        }
    }
}
