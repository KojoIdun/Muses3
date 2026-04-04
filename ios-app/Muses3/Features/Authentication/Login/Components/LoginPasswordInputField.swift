import SwiftUI
import UIKit

/// UIKit-backed secure password input that blocks oversize input before it appears.
struct LoginPasswordInputField: UIViewRepresentable {

    enum RejectionReason {
        case maximumLengthExceeded
    }

    @Binding var text: String

    let placeholder: String
    let maximumLength: Int
    let enableCredentialAutofill: Bool
    let onRejectedInput: ((RejectionReason) -> Void)?
    let onAcceptedInput: (() -> Void)?

    func makeCoordinator() -> Coordinator {
        Coordinator(
            text: $text,
            maximumLength: maximumLength,
            onRejectedInput: onRejectedInput,
            onAcceptedInput: onAcceptedInput
        )
    }

    func makeUIView(context: Context) -> UITextField {
        let textField = UITextField(frame: .zero)
        textField.delegate = context.coordinator
        textField.placeholder = placeholder
        textField.attributedPlaceholder = NSAttributedString(
            string: placeholder,
            attributes: [.foregroundColor: Self.placeholderColor(for: textField.traitCollection)]
        )
        textField.text = text
        textField.isSecureTextEntry = true
        textField.autocorrectionType = .no
        textField.autocapitalizationType = .none
        textField.spellCheckingType = .no
        textField.keyboardType = .asciiCapable
        textField.textContentType = enableCredentialAutofill ? .password : .none
        textField.borderStyle = .none
        textField.addTarget(context.coordinator, action: #selector(Coordinator.editingChanged(_:)), for: .editingChanged)
        return textField
    }

    private static func placeholderColor(for traits: UITraitCollection) -> UIColor {
        if traits.userInterfaceStyle == .dark {
            return UIColor.white.withAlphaComponent(0.65)
        }

        return UIColor.black.withAlphaComponent(0.55)
    }

    func updateUIView(_ uiView: UITextField, context: Context) {
        uiView.attributedPlaceholder = NSAttributedString(
            string: placeholder,
            attributes: [.foregroundColor: Self.placeholderColor(for: uiView.traitCollection)]
        )
        if uiView.text != text {
            context.coordinator.beginProgrammaticSync()
            uiView.text = text
            context.coordinator.endProgrammaticSync()
        }
    }

    final class Coordinator: NSObject, UITextFieldDelegate {

        @Binding private var text: String
        private let maximumLength: Int
        private let onRejectedInput: ((RejectionReason) -> Void)?
        private let onAcceptedInput: (() -> Void)?

        private var isProgrammaticSyncInFlight = false

        init(
            text: Binding<String>,
            maximumLength: Int,
            onRejectedInput: ((RejectionReason) -> Void)?,
            onAcceptedInput: (() -> Void)?
        ) {
            _text = text
            self.maximumLength = maximumLength
            self.onRejectedInput = onRejectedInput
            self.onAcceptedInput = onAcceptedInput
        }

        func beginProgrammaticSync() { isProgrammaticSyncInFlight = true }
        func endProgrammaticSync() { isProgrammaticSyncInFlight = false }

        func textField(
            _ textField: UITextField,
            shouldChangeCharactersIn range: NSRange,
            replacementString string: String
        ) -> Bool {
            let currentText = textField.text ?? ""

            guard let swiftRange = Range(range, in: currentText) else {
                onRejectedInput?(.maximumLengthExceeded)
                return false
            }

            let proposed = currentText.replacingCharacters(in: swiftRange, with: string)

            guard proposed.count <= maximumLength else {
                onRejectedInput?(.maximumLengthExceeded)
                return false
            }

            return true
        }

        @objc
        func editingChanged(_ textField: UITextField) {
            guard isProgrammaticSyncInFlight == false else { return }
            let latest = textField.text ?? ""

            if text != latest {
                text = latest
                onAcceptedInput?()
            }
        }
    }
}
