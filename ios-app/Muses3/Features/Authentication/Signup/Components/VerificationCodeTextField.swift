//
//  VerificationCodeTextField.swift
//  Muses3
//
//  Created by Kojo  on 3/10/26.
//

import SwiftUI // Needed so the UIKit text field can be bridged back into SwiftUI.
import UIKit // Needed because UITextField delegate blocking happens in UIKit, not pure SwiftUI.

struct VerificationCodeTextField: UIViewRepresentable { // UIKit bridge gives us pre-insertion blocking instead of post-insertion cleanup.

    @Binding var text: String // Bound text stays synced with presenter-owned state so the rest of the flow remains unchanged.
    let placeholder: String // Placeholder is still configurable from the SwiftUI parent view.
    let onFocusChanged: ((Bool) -> Void)? = nil // Optional callback relays UIKit focus transitions for parent-owned focus styling.
<<<<<<< codex/locate-and-analyze-loginview-text-fields

    init(
        text: Binding<String>,
        placeholder: String,
        onFocusChanged: ((Bool) -> Void)? = nil
    ) {
        self._text = text
        self.placeholder = placeholder
        self.onFocusChanged = onFocusChanged
    }
=======
>>>>>>> ArchitectureRestructuring

    func makeCoordinator() -> Coordinator { // Coordinator owns the UITextFieldDelegate methods that can reject invalid edits before they appear.
        Coordinator(text: $text, onFocusChanged: onFocusChanged) // Pass binding down so delegate changes still update presenter state.
    }

    func makeUIView(context: Context) -> UITextField { // Build the UIKit text field once.
        let textField = UITextField(frame: .zero) // Plain UITextField is the control that supports shouldChangeCharactersIn rejection.
        textField.delegate = context.coordinator // Delegate is required so invalid characters and overflow can be blocked before insertion.
        textField.placeholder = placeholder // Placeholder keeps the same UX as the old SwiftUI TextField.
        textField.attributedPlaceholder = NSAttributedString(
            string: placeholder,
            attributes: [.foregroundColor: UIColor.black]
        )
        textField.textColor = .black
        textField.keyboardType = .numberPad // Number pad improves mobile UX even though hardware keyboards still need delegate enforcement.
        textField.textAlignment = .center // Centered OTP entry usually looks cleaner and matches code-entry UI expectations.
        textField.borderStyle = .none // Border is handled by SwiftUI container styling outside this UIKit view.
        textField.textContentType = .oneTimeCode // Lets iOS OTP autofill work naturally for verification codes.
        textField.autocorrectionType = .no // Autocorrection must never touch verification codes.
        textField.spellCheckingType = .no // Spell checking must never touch verification codes.
        textField.autocapitalizationType = .none // Capitalization must never alter verification codes.
        textField.font = UIFont.systemFont(ofSize: 20, weight: .regular) // Slightly larger text improves readability for 6-digit codes.
        textField.addTarget( // Keep binding updated for accepted edits and OTP autofill events.
            context.coordinator, // Coordinator receives editingChanged events.
            action: #selector(Coordinator.editingChanged(_:)), // Selector updates the binding when accepted text changes.
            for: .editingChanged // Fires whenever the text actually changes.
        )
        return textField // Return fully configured UIKit field to SwiftUI.
    }

    func updateUIView(_ uiView: UITextField, context: Context) { // Keep UIKit field aligned with SwiftUI/presenter state.
        if uiView.text != text { // Avoid redundant assignments that can move the cursor unnecessarily.
            uiView.text = text // Push presenter-owned verification text back into the UIKit control.
        }
        uiView.attributedPlaceholder = NSAttributedString(
            string: placeholder,
            attributes: [.foregroundColor: UIColor.black]
        )
    }

    final class Coordinator: NSObject, UITextFieldDelegate { // Delegate blocks invalid edits before they ever appear in the field.

        @Binding var text: String // Binding lets delegate-approved edits propagate back to presenter state.
        private let onFocusChanged: ((Bool) -> Void)? // Stored callback keeps parent-owned focus chrome synchronized with first-responder state.

        init(text: Binding<String>, onFocusChanged: ((Bool) -> Void)?) { // Store binding for later delegate callbacks.
            self._text = text // Persist binding so UIKit edits stay synced with SwiftUI state.
            self.onFocusChanged = onFocusChanged // Store callback so begin/end editing can drive parent focus styling.
        }

        func textFieldDidBeginEditing(_: UITextField) {
            onFocusChanged?(true)
        }

        func textFieldDidEndEditing(_: UITextField) {
            onFocusChanged?(false)
        }

        @objc func editingChanged(_ textField: UITextField) { // Handles accepted edits and OTP autofill after UITextField changes.
            let current = textField.text ?? "" // Read current UIKit value safely.
            if text != current { // Avoid redundant state writes.
                text = current // Mirror accepted content back to presenter-owned state.
            }
        }

        func textField(
            _ textField: UITextField, // Active UIKit field receiving the input attempt.
            shouldChangeCharactersIn range: NSRange, // Target replacement range inside the existing text.
            replacementString string: String // The newly typed, pasted, or autofilled characters attempting to enter the field.
        ) -> Bool { // Return false to reject invalid edits before they appear visually.

            let currentText = textField.text ?? "" // Read existing field contents safely.
            guard let textRange = Range(range, in: currentText) else { // Ensure UIKit range can be converted into Swift String indexing.
                return false // Reject impossible range conversions safely.
            }

            let proposedText = currentText.replacingCharacters(in: textRange, with: string) // Compute what the field would become if UIKit accepted the edit.

            let digitsOnly = proposedText.allSatisfy { character in // Every character in the proposed value must be numeric.
                character.isNumber // Reject letters, punctuation, spaces, and emoji before insertion.
            }

            guard digitsOnly else { // If any non-digit exists, reject the edit entirely.
                return false // This gives the “no response at all” behavior you want.
            }

            guard proposedText.count <= SignupInputPolicy.verificationCodeLength else { // Hard-cap the field at configured verification code length.
                return false // Reject the 7th character or oversized paste before it appears.
            }

            return true // Accept only digit-only edits that keep total length at 6 or below.
        }
    }
}
