//
//  MaskedPhoneTextField.swift
//  Muses3
//
//  Created by Kojo  on 3/9/26.
//  UIKit-backed masked phone input field.
//
//  Why this exists:
//  - SwiftUI TextField is not strict enough for this signup requirement
//  - we need true input rejection, not keyboard suggestion
//  - we need exact US phone formatting while typing
//  - we need a hard stop at 10 digits
//

import SwiftUI // Needed because this wrapper is exposed to SwiftUI screens.
import UIKit // Needed because UITextField delegate gives exact per-character input control.

struct MaskedPhoneTextField: UIViewRepresentable { // UIViewRepresentable bridges UIKit text input into SwiftUI while preserving strict delegate control.

    @Binding var text: String // Bound visible text lets SwiftUI and presenter stay synchronized with the masked field value.
    let placeholder: String // Placeholder is injected so the field can show the expected phone format when empty.
    let isEnabled: Bool // Enabled state is injected so the field can be disabled during network loading.
    let onFocusChanged: ((Bool) -> Void)? // Optional callback relays UIKit focus transitions for parent-owned focus styling.

    init(
        text: Binding<String>,
        placeholder: String,
        isEnabled: Bool,
        onFocusChanged: ((Bool) -> Void)? = nil
    ) {
        self._text = text
        self.placeholder = placeholder
        self.isEnabled = isEnabled
        self.onFocusChanged = onFocusChanged
    }

    func makeCoordinator() -> Coordinator { // Coordinator owns UITextFieldDelegate callbacks and masking logic.
        Coordinator(text: $text, onFocusChanged: onFocusChanged) // Binding is passed into the coordinator so delegate updates flow back into SwiftUI state.
    }

    func makeUIView(context: Context) -> UITextField { // Creates the underlying UIKit text field once.
        let textField = UITextField(frame: .zero) // Standard UITextField gives precise input interception unavailable in plain SwiftUI TextField.
        textField.placeholder = placeholder // Placeholder communicates the required final mask to the user.
        textField.attributedPlaceholder = NSAttributedString(
            string: placeholder,
            attributes: [.foregroundColor: UIColor.black]
        )
        textField.textColor = .black
        textField.tintColor = .black
        textField.keyboardType = .numberPad // Number pad improves mobile UX even though delegate still enforces the real rules.
        textField.autocorrectionType = .no // Autocorrection must never interfere with phone input.
        textField.autocapitalizationType = .none // Phone input must not auto-capitalize under any circumstances.
        textField.borderStyle = .none // Border is rendered by the SwiftUI wrapper.
        textField.backgroundColor = .clear
        textField.delegate = context.coordinator // Delegate interception is what makes true filtering and masking possible.
        textField.addTarget( // Editing changed target keeps SwiftUI binding synchronized even for paste and system edits.
            context.coordinator,
            action: #selector(Coordinator.editingChanged(_:)),
            for: .editingChanged
        )
        return textField // Return the fully configured UIKit field to SwiftUI.
    }

    func updateUIView(_ uiView: UITextField, context: Context) { // Keeps UIKit view synchronized with SwiftUI state on every render pass.
        if uiView.text != text { // Avoid redundant assignment because resetting text unnecessarily can disturb caret behavior.
            uiView.text = text // Push the latest masked text into UIKit when SwiftUI state changes externally.
        }
        uiView.isEnabled = isEnabled // Loading state must disable editing so the field cannot drift during in-flight requests.
        uiView.placeholder = placeholder // Keep placeholder synchronized in case caller changes it across renders.
        uiView.attributedPlaceholder = NSAttributedString(
            string: placeholder,
            attributes: [.foregroundColor: UIColor.black]
        )
    }

    final class Coordinator: NSObject, UITextFieldDelegate { // NSObject subclass is required for UIKit delegate interoperability.

        @Binding private var text: String // Binding back to SwiftUI state keeps the source of truth synchronized with UIKit edits.
        private let onFocusChanged: ((Bool) -> Void)? // Stored callback keeps parent-owned focus chrome synchronized with first-responder state.

        init(text: Binding<String>, onFocusChanged: ((Bool) -> Void)?) { // Binding injection keeps coordinator updates connected to SwiftUI.
            self._text = text // Store the binding because every accepted edit must update SwiftUI state.
            self.onFocusChanged = onFocusChanged // Store callback so begin/end editing can drive parent focus styling.
        }

        func textFieldDidBeginEditing(_: UITextField) {
            onFocusChanged?(true)
        }

        func textFieldDidEndEditing(_: UITextField) {
            onFocusChanged?(false)
        }

        @objc func editingChanged(_ textField: UITextField) { // Handles cases like paste or system edits that still change the field.
            let raw = textField.text ?? "" // Read current field value defensively because UITextField text is optional.
            let digits = Self.extractDigits(from: raw) // Strip everything except digits so letters and punctuation never survive.
            let masked = Self.applyMask(to: digits) // Rebuild the field using the exact 123-456-7890 mask from the canonical digits.
            if textField.text != masked { // Only reassign when needed to reduce unnecessary caret churn.
                textField.text = masked // Force UIKit visible text to the strictly masked form.
            }
            text = masked // Push the same masked value back into SwiftUI state so both layers remain aligned.
        }

        func textField(
            _ textField: UITextField,
            shouldChangeCharactersIn range: NSRange,
            replacementString string: String
        ) -> Bool { // This delegate is the critical gate that decides which edits are allowed before they appear.

            let currentText = textField.text ?? "" // Read the current visible value because the new edit must be applied relative to it.
            guard let textRange = Range(range, in: currentText) else { // Validate UIKit range conversion so malformed edit ranges fail safely.
                return false // Reject invalid range edits because applying them would corrupt field state.
            }

            let proposedText = currentText.replacingCharacters(in: textRange, with: string) // Build the raw proposed field value from the user edit.
            let proposedDigits = Self.extractDigits(from: proposedText) // Keep only digits so letters never enter the canonical phone state.

            let currentDigits = Self.extractDigits(from: currentText) // Read current canonical digits so we can detect no-op invalid edits.
            let limitedDigits = String(proposedDigits.prefix(PhoneInputPolicy.maximumDigits)) // Hard-cap to configured max digits because this field is explicitly US-phone-only right now.
            let masked = Self.applyMask(to: limitedDigits) // Convert the canonical 0...10 digits into the exact visible phone mask.

            if limitedDigits == currentDigits && proposedDigits != currentDigits { // If the edit added only invalid extra input beyond the cap, do nothing visually.
                return false // Reject the change so attempts past 10 digits cause no visible mutation at all.
            }

            textField.text = masked // Manually set the masked text so the field always shows the canonical format immediately.
            text = masked // Push the same masked value into SwiftUI state so both layers stay synchronized.

            return false // Returning false prevents UIKit from also applying the raw user edit after our masked replacement.
        }

        private static func extractDigits(from value: String) -> String { // Canonical digit extraction ensures every input path shares identical filtering.
            let digitsOnly = value.filter { character in // Filtering at the character level is the strictest way to reject letters and punctuation.
                character.isNumber // Keep only numeric characters because this field accepts digits only.
            }
            return String(digitsOnly.prefix(PhoneInputPolicy.maximumDigits)) // Hard-cap to configured max digits so the field never exceeds a US phone number.
        }

        private static func applyMask(to digits: String) -> String { // Converts the canonical 0...10 digits into the exact 123-456-7890 visible format.
            let characters = Array(digits) // Array conversion simplifies deterministic segment slicing.

            if characters.isEmpty { // Empty digits should produce an empty visible field so deletion behaves naturally.
                return "" // Clean empty state for a cleared field.
            }

            if characters.count <= PhoneInputPolicy.firstSegmentLength { // First segment remains plain digits until the user exceeds three numbers.
                return String(characters) // No dash yet because the first segment is still in progress.
            }

            if characters.count <= (PhoneInputPolicy.firstSegmentLength + PhoneInputPolicy.secondSegmentLength) { // Second segment begins after the first three digits.
                let firstGroup = String(characters[0..<PhoneInputPolicy.firstSegmentLength]) // First three digits become the area-code-style segment.
                let secondGroup = String(characters[PhoneInputPolicy.firstSegmentLength..<characters.count]) // Remaining digits become the middle segment while in progress.
                return "\(firstGroup)-\(secondGroup)" // Insert the first dash automatically after the third digit.
            }

            let firstGroup = String(characters[0..<PhoneInputPolicy.firstSegmentLength]) // First three digits remain the first segment.
            let secondGroup = String(characters[PhoneInputPolicy.firstSegmentLength..<(PhoneInputPolicy.firstSegmentLength + PhoneInputPolicy.secondSegmentLength)]) // Next three digits become the middle segment.
            let thirdGroup = String(characters[(PhoneInputPolicy.firstSegmentLength + PhoneInputPolicy.secondSegmentLength)..<characters.count]) // Remaining digits become the final segment.
            return "\(firstGroup)-\(secondGroup)-\(thirdGroup)" // Insert both dashes for the completed US-style phone mask.
        }
    }
}
