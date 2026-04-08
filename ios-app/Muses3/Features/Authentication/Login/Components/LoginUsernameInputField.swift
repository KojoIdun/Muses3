import SwiftUI
import UIKit

/// UIKit-backed login identifier input that enforces only length boundaries while preserving user-entered casing until normalization.
struct LoginUsernameInputField: UIViewRepresentable {

    enum RejectionReason {
        case maximumLengthExceeded
    }

    @Binding var text: String

    let placeholder: String
    let maximumLength: Int
    let enableCredentialAutofill: Bool
    let showsNativePlaceholder: Bool
    let fontSize: CGFloat
    let onRejectedInput: ((RejectionReason) -> Void)?
    let onAcceptedInput: (() -> Void)?
    let onFocusChanged: ((Bool) -> Void)?

    init(
        text: Binding<String>,
        placeholder: String,
        maximumLength: Int,
        enableCredentialAutofill: Bool,
        showsNativePlaceholder: Bool = true,
        fontSize: CGFloat = 16,
        onRejectedInput: ((RejectionReason) -> Void)?,
        onAcceptedInput: (() -> Void)?,
        onFocusChanged: ((Bool) -> Void)? = nil
    ) {
        _text = text
        self.placeholder = placeholder
        self.maximumLength = maximumLength
        self.enableCredentialAutofill = enableCredentialAutofill
        self.showsNativePlaceholder = showsNativePlaceholder
        self.fontSize = fontSize
        self.onRejectedInput = onRejectedInput
        self.onAcceptedInput = onAcceptedInput
        self.onFocusChanged = onFocusChanged
    }

    func makeCoordinator() -> Coordinator {
        Coordinator(
            text: $text,
            maximumLength: maximumLength,
            onRejectedInput: onRejectedInput,
            onAcceptedInput: onAcceptedInput,
            onFocusChanged: onFocusChanged
        )
    }

    func makeUIView(context: Context) -> UITextField {
        let textField = UITextField(frame: .zero)
        textField.delegate = context.coordinator
        applyPlaceholder(to: textField)
        textField.text = text
        textField.textColor = .black
        textField.tintColor = .black
        textField.font = .systemFont(ofSize: fontSize)
        textField.autocorrectionType = .no
        textField.autocapitalizationType = .sentences
        textField.spellCheckingType = .no
        textField.keyboardType = .emailAddress
        textField.textContentType = enableCredentialAutofill ? .username : .none
        textField.clearButtonMode = .whileEditing
        textField.borderStyle = .none
        textField.setContentHuggingPriority(.defaultLow, for: .horizontal)
        textField.setContentHuggingPriority(.defaultHigh, for: .vertical)
        textField.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        textField.setContentCompressionResistancePriority(.defaultHigh, for: .vertical)
        textField.addTarget(context.coordinator, action: #selector(Coordinator.editingChanged(_:)), for: .editingChanged)
        return textField
    }

    private static func placeholderColor(for _: UITraitCollection) -> UIColor {
        UIColor.black
    }

    private func applyPlaceholder(to textField: UITextField) {
        let effectivePlaceholder = showsNativePlaceholder ? placeholder : ""
        textField.placeholder = effectivePlaceholder
        textField.attributedPlaceholder = NSAttributedString(
            string: effectivePlaceholder,
            attributes: [.foregroundColor: Self.placeholderColor(for: textField.traitCollection)]
        )
    }

    func updateUIView(_ uiView: UITextField, context: Context) {
        applyPlaceholder(to: uiView)
        if uiView.font?.pointSize != fontSize {
            uiView.font = .systemFont(ofSize: fontSize)
        }
        let normalized = context.coordinator.normalizeIdentifier(text)
        if uiView.text != normalized {
            context.coordinator.beginProgrammaticSync()
            uiView.text = normalized
            context.coordinator.endProgrammaticSync()
        }
    }

    final class Coordinator: NSObject, UITextFieldDelegate {

        @Binding private var text: String
        private let maximumLength: Int
        private let onRejectedInput: ((RejectionReason) -> Void)?
        private let onAcceptedInput: (() -> Void)?
        private let onFocusChanged: ((Bool) -> Void)?

        private var isProgrammaticSyncInFlight = false

        init(
            text: Binding<String>,
            maximumLength: Int,
            onRejectedInput: ((RejectionReason) -> Void)?,
            onAcceptedInput: (() -> Void)?,
            onFocusChanged: ((Bool) -> Void)?
        ) {
            _text = text
            self.maximumLength = maximumLength
            self.onRejectedInput = onRejectedInput
            self.onAcceptedInput = onAcceptedInput
            self.onFocusChanged = onFocusChanged
        }

        func beginProgrammaticSync() { isProgrammaticSyncInFlight = true }
        func endProgrammaticSync() { isProgrammaticSyncInFlight = false }

        func textFieldDidBeginEditing(_: UITextField) {
            onFocusChanged?(true)
        }

        func textFieldDidEndEditing(_: UITextField) {
            onFocusChanged?(false)
        }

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
            let normalized = normalizeIdentifier(proposed)

            guard normalized.count <= maximumLength else {
                onRejectedInput?(.maximumLengthExceeded)
                return false
            }

            return true
        }

        @objc
        func editingChanged(_ textField: UITextField) {
            guard isProgrammaticSyncInFlight == false else { return }
            let normalized = normalizeIdentifier(textField.text ?? "")

            if textField.text != normalized {
                beginProgrammaticSync()
                textField.text = normalized
                endProgrammaticSync()
            }

            if text != normalized {
                text = normalized
                onAcceptedInput?()
            }
        }

        func normalizeIdentifier(_ raw: String) -> String {
            let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
            let filteredScalars = trimmed.unicodeScalars.filter { scalar in
                if scalar.properties.isJoinControl { return false }
                if CharacterSet.controlCharacters.contains(scalar) { return false }
                if CharacterSet.whitespacesAndNewlines.contains(scalar) { return false }
                return true
            }

            let cleaned = String(String.UnicodeScalarView(filteredScalars))
            return String(cleaned.prefix(maximumLength))
        }
    }
}
