//
//  SignupSecureInputField.swift
//  Muses3
//
//  Created by Kojo  on 3/10/26.
//
//  UIKit-backed secure input used by the signup password slice.
//
//  This component exists because:
//  - SwiftUI SecureField is not ideal for hard character rejection at the typing boundary,
//  - UITextFieldDelegate lets us reject invalid characters before they ever appear,
//  - both password rows should share one identical input implementation.
//
//  Important:
//  - this view owns input blocking only,
//  - this view does not own business validation,
//  - presenter still owns validity state, error messages, and flow logic.
//

import SwiftUI // Needed because this UIKit-backed field is bridged into SwiftUI with UIViewRepresentable.
import UIKit // Needed because UITextField and UITextFieldDelegate are used for hard input rejection.

struct SignupSecureInputField: UIViewRepresentable { // SwiftUI bridge for a UIKit secure text field with hard input filtering.

    // MARK: - Input Boundary Events

    enum SecureFieldRejection { // Typed boundary event describes why a keystroke was blocked without pretending to be a global app error model.
        case invalidCharacter // Used when the proposed input contains characters outside the allowed password character policy.
        case maximumLengthExceeded // Used when the proposed input would exceed the configured hard field cap.
    }

    // MARK: - Bound State

    @Binding var text: String // Bound text keeps the UIKit field synchronized with presenter-owned state.

    // MARK: - Configuration

    let placeholder: String // Placeholder tells the user what this specific secure field is for.
    let allowedCharacterSet: CharacterSet // Allowed set defines exactly which characters may be typed into the field.
    let maximumLength: Int // Maximum length prevents additional valid characters from being typed past the configured cap.
    let onRejectedInput: ((SecureFieldRejection) -> Void)? // Optional callback lets the parent notify the presenter exactly why input was blocked.
    let onAcceptedInput: (() -> Void)? // Optional callback lets the parent clear transient blocked-input messaging when valid edits occur.

    // MARK: - UIViewRepresentable

    func makeCoordinator() -> Coordinator { // Coordinator owns UITextFieldDelegate so the field can reject invalid edits before display.
        Coordinator(
            text: $text, // Pass the bound text so delegate decisions and updates can stay synchronized with presenter state.
            allowedCharacterSet: allowedCharacterSet, // Pass allowed characters so blocking logic is fully deterministic.
            maximumLength: maximumLength, // Pass max length so hard cap is enforced before characters appear.
            onRejectedInput: onRejectedInput, // Pass rejection callback so parent can surface blocked-input feedback.
            onAcceptedInput: onAcceptedInput // Pass accepted callback so parent can clear transient blocked-input feedback.
        )
    }

    func makeUIView(context: Context) -> UITextField { // Creates the UIKit secure text field that will be embedded in SwiftUI.
        let textField = UITextField(frame: .zero) // UITextField is used because delegate callbacks allow pre-display rejection of invalid edits.

        textField.delegate = context.coordinator // Delegate is required so we can block invalid characters and over-limit input at the boundary.
        textField.isSecureTextEntry = true // Password content must remain visually obscured while typing.
        textField.placeholder = placeholder // Placeholder provides field purpose without requiring entered text.
        textField.text = text // Initial text must mirror bound state so the field renders correctly on first appearance.
        textField.autocorrectionType = .no // Passwords must never be autocorrected because that would mutate the user’s intended secret.
        textField.autocapitalizationType = .none // Passwords must never auto-capitalize because that changes intended input.
        textField.spellCheckingType = .no // Spell checking has no place in password entry and can cause unwanted behavior.
        textField.textContentType = .newPassword // System content type should reflect that this is a signup password field.
        textField.keyboardType = .asciiCapable // ASCII-capable keyboard reduces the chance of unsupported exotic input for this password policy.
        textField.borderStyle = .none // Outer styling is handled by SwiftUI container styling, not UIKit border chrome.
        textField.clearButtonMode = .never // Clear button is unnecessary for password entry and avoids accidental field clearing.
        textField.returnKeyType = .done // Done key is a sensible default for password-step entry.
        textField.setContentHuggingPriority(.defaultLow, for: .horizontal) // Lower hugging priority so the text field does not try to grow horizontally with its content.
        textField.setContentCompressionResistancePriority(.defaultLow, for: .horizontal) // Lower compression resistance so the text field compresses inside the row instead of pushing the UI off-screen.
        textField.adjustsFontSizeToFitWidth = false // Disable font shrinking because we want clipping or internal scrolling behavior inside the field, not layout distortion.
        textField.minimumFontSize = 17 // Keep normal readable field text size even when content grows.

        return textField // Return fully configured UITextField for SwiftUI embedding.
    }

    func updateUIView(_ uiView: UITextField, context: Context) { // Keeps the UIKit view synchronized with external SwiftUI or presenter state changes.
        if uiView.text != text { // Only assign when needed to avoid fighting live editing state unnecessarily.
            uiView.text = text // Mirror bound text into the UIKit control so UI never drifts from presenter-owned state.
        }
    }

    // MARK: - Coordinator

    final class Coordinator: NSObject, UITextFieldDelegate { // Delegate object performs hard keystroke filtering before invalid input can appear.

        @Binding private var text: String // Bound text keeps delegate-approved edits synchronized with presenter state.
        private let allowedCharacterSet: CharacterSet // Allowed characters define which inputs may be inserted at all.
        private let maximumLength: Int // Maximum length defines the hard cap for accepted field content.
        private let onRejectedInput: ((SecureFieldRejection) -> Void)? // Rejection callback lets parent show the correct transient blocked-input feedback.
        private let onAcceptedInput: (() -> Void)? // Accepted callback lets parent clear transient blocked-input feedback.

        init(
            text: Binding<String>, // Binding is injected so the coordinator can mutate SwiftUI state after delegate-approved changes.
            allowedCharacterSet: CharacterSet, // Allowed characters are injected so both password fields can share the same reusable component.
            maximumLength: Int, // Maximum length is injected so the same component can be reused with consistent hard caps.
            onRejectedInput: ((SecureFieldRejection) -> Void)?, // Optional rejection callback allows parent-level feedback without coupling business logic into this component.
            onAcceptedInput: (() -> Void)? // Optional accepted callback allows parent-level message clearing on valid edits.
        ) {
            self._text = text // Store binding so coordinator can publish approved text changes back to SwiftUI.
            self.allowedCharacterSet = allowedCharacterSet // Store allowed set so each proposed edit can be checked before display.
            self.maximumLength = maximumLength // Store hard cap so oversized edits can be blocked before appearing.
            self.onRejectedInput = onRejectedInput // Store rejection callback for blocked-input feedback.
            self.onAcceptedInput = onAcceptedInput // Store accepted callback for clearing transient blocked-input feedback.
        }

        func textField(
            _ textField: UITextField, // Active field whose proposed edit must be evaluated before display.
            shouldChangeCharactersIn range: NSRange, // Range describes which existing characters are being replaced by the proposed input.
            replacementString string: String // Proposed input may be insertion, deletion, paste, or replacement.
        ) -> Bool {

            let currentText = textField.text ?? "" // Current field text is needed to compute the exact proposed next value.

            guard let swiftRange = Range(range, in: currentText) else { // If the proposed range cannot be resolved safely, reject to avoid inconsistent state.
                onRejectedInput?(.invalidCharacter) // Treat malformed range handling as a rejected invalid edit path so the parent can fail safely.
                return false // Reject because a malformed range should never mutate field content.
            }

            if string.isEmpty { // Empty replacement string means deletion or backspace, which should always be allowed.
                let updatedText = currentText.replacingCharacters(in: swiftRange, with: string) // Compute new value after deletion so state stays synchronized.
                text = updatedText // Publish deletion result back to bound state so presenter sees the current field content.
                onAcceptedInput?() // Valid deletion should clear any transient blocked-input messaging.
                return true // Allow deletion to proceed visually and behaviorally.
            }

            let typedCharacterSet = CharacterSet(charactersIn: string) // Convert the proposed inserted text into a character set for fast allowed-set testing.

            guard allowedCharacterSet.isSuperset(of: typedCharacterSet) else { // Any proposed character outside the allowed set must be blocked before display.
                onRejectedInput?(.invalidCharacter) // Notify parent that the attempted edit was blocked because it used a disallowed character.
                return false // Reject because invalid characters must never appear in the field.
            }

            let proposedText = currentText.replacingCharacters(in: swiftRange, with: string) // Compute the exact next text if the edit were accepted.

            guard proposedText.count <= maximumLength else { // Hard cap must reject additional characters before they ever appear.
                onRejectedInput?(.maximumLengthExceeded) // Notify parent that the attempted edit was blocked because it exceeded the configured hard length cap.
                return false // Reject because the field must stop accepting input past the configured cap.
            }

            text = proposedText // Publish approved next value so presenter state stays synchronized with the visible field content.
            onAcceptedInput?() // Valid accepted input should clear any transient blocked-input messaging.
            return true // Allow valid, in-range input to appear in the field.
        }

        func textFieldDidChangeSelection(_ textField: UITextField) { // Keeps state aligned during system-driven text changes such as password autofill scenarios.

            let latestText = textField.text ?? "" // Read current UIKit value so bound state stays synchronized with any non-delegate change paths.
            let clampedText = String(latestText.prefix(maximumLength)) // Hard clamp length here too so autofill or other indirect changes can never exceed the configured maximum.

            if textField.text != clampedText { // Only rewrite UIKit text when clamping is actually needed.
                textField.text = clampedText // Push clamped text back into the visible field so the UI matches the enforced length limit.
            }

            if text != clampedText { // Only assign when changed to avoid unnecessary SwiftUI update churn.
                text = clampedText // Mirror the final clamped text into bound presenter state so validation remains accurate.
            }
        }
    }
}
