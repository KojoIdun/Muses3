import SwiftUI
import UIKit

/// UIKit-backed username input that blocks invalid characters and oversize input before they appear.
struct LoginUsernameInputField: UIViewRepresentable {

    enum RejectionReason {
        case invalidCharacter
        case maximumLengthExceeded
    }

    @Binding var text: String

    let placeholder: String
    let maximumLength: Int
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
        textField.text = text
        textField.autocorrectionType = .no
        textField.autocapitalizationType = .none
        textField.spellCheckingType = .no
        textField.keyboardType = .asciiCapable
        textField.textContentType = .username
        textField.clearButtonMode = .whileEditing
        textField.borderStyle = .none
        textField.addTarget(context.coordinator, action: #selector(Coordinator.editingChanged(_:)), for: .editingChanged)
        return textField
    }

    func updateUIView(_ uiView: UITextField, context: Context) {
        let normalized = context.coordinator.normalizeUsername(text)
        if normalized != text {
            text = normalized
        }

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
                onRejectedInput?(.invalidCharacter)
                return false
            }

            let proposed = currentText.replacingCharacters(in: swiftRange, with: string)
            let normalized = normalizeUsername(proposed)

            guard normalized == proposed else {
                onRejectedInput?(.invalidCharacter)
                return false
            }

            guard normalized.count <= maximumLength else {
                onRejectedInput?(.maximumLengthExceeded)
                return false
            }

            beginProgrammaticSync()
            textField.text = normalized
            endProgrammaticSync()

            if text != normalized {
                text = normalized
            }

            onAcceptedInput?()
            return false
        }

        @objc
        func editingChanged(_ textField: UITextField) {
            guard isProgrammaticSyncInFlight == false else { return }
            let normalized = normalizeUsername(textField.text ?? "")

            if textField.text != normalized {
                beginProgrammaticSync()
                textField.text = normalized
                endProgrammaticSync()
            }

            if text != normalized {
                text = normalized
            }
        }

        func normalizeUsername(_ raw: String) -> String {
            let stableLocale = Locale(identifier: "en_US_POSIX")
            let lowered = raw.lowercased(with: stableLocale)
            let filteredScalars = lowered.unicodeScalars.filter { scalar in
                if scalar.properties.isJoinControl { return false }
                if CharacterSet.controlCharacters.contains(scalar) { return false }
                if CharacterSet.whitespacesAndNewlines.contains(scalar) { return false }

                let v = scalar.value
                let isLowerAZ = (v >= 97 && v <= 122)
                let isDigit = (v >= 48 && v <= 57)
                let isUnderscore = (v == 95)
                let isPeriod = (v == 46)
                return isLowerAZ || isDigit || isUnderscore || isPeriod
            }

            let cleaned = String(String.UnicodeScalarView(filteredScalars))
            return String(cleaned.prefix(maximumLength))
        }
    }
}
