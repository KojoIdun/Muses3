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

import SwiftUI // Needed because this file exposes a SwiftUI-compatible UIViewRepresentable bridge.
import UIKit // Needed because UITextField and UITextFieldDelegate are UIKit types used for hard input filtering.

struct SignupSecureInputField: UIViewRepresentable { // SwiftUI bridge for a UIKit secure text field with hard input filtering.

    // MARK: - Input Boundary Events

    enum SecureFieldRejection { // Local rejection reason keeps input-boundary feedback explicit without leaking screen business rules into the component.
        case invalidCharacter // Fired when the proposed input contains any character outside the allowed field policy.
        case maximumLengthExceeded // Fired when the proposed input would make the field exceed its hard maximum length.
    }

    // MARK: - Bound State

    @Binding var text: String // Bound text is the single source of truth owned by the presenter and mirrored into UIKit.

    // MARK: - Configuration

    let placeholder: String // Placeholder identifies the purpose of this specific secure field instance.
    let allowedCharacterSet: CharacterSet // Allowed character set defines the exact characters that may be entered.
    let maximumLength: Int // Maximum length defines the hard cap that cannot be exceeded even by paste or autofill.
    let enableCredentialAutofill: Bool // Controls whether system credential/new-password autofill metadata is enabled for this field.
    let onRejectedInput: ((SecureFieldRejection) -> Void)? // Optional callback lets the parent react to blocked input without embedding business logic here.
    let onAcceptedInput: (() -> Void)? // Optional callback lets the parent clear transient blocked-input messaging after a valid edit.
    let onFocusChanged: ((Bool) -> Void)? // Optional callback keeps parent-owned focus UI state synchronized with UIKit first-responder changes.

    init(
        text: Binding<String>,
        placeholder: String,
        allowedCharacterSet: CharacterSet,
        maximumLength: Int,
        enableCredentialAutofill: Bool,
        onRejectedInput: ((SecureFieldRejection) -> Void)?,
        onAcceptedInput: (() -> Void)?,
        onFocusChanged: ((Bool) -> Void)? = nil
    ) {
        self._text = text
        self.placeholder = placeholder
        self.allowedCharacterSet = allowedCharacterSet
        self.maximumLength = maximumLength
        self.enableCredentialAutofill = enableCredentialAutofill
        self.onRejectedInput = onRejectedInput
        self.onAcceptedInput = onAcceptedInput
        self.onFocusChanged = onFocusChanged
    }

    // MARK: - UIViewRepresentable

    func makeCoordinator() -> Coordinator { // Coordinator owns delegate behavior and guarded write-back between UIKit and SwiftUI.
        Coordinator(
            text: $text, // Inject the binding so the coordinator can publish accepted and clamped values back to presenter-owned state.
            allowedCharacterSet: allowedCharacterSet, // Inject the allowed set so filtering decisions are deterministic and local to the component.
            maximumLength: maximumLength, // Inject the hard cap so all edit paths enforce the same length policy.
            onRejectedInput: onRejectedInput, // Inject rejection callback so blocked edits can surface precise parent feedback.
            onAcceptedInput: onAcceptedInput, // Inject accepted callback so valid edits can clear temporary blocked-input UI.
            onFocusChanged: onFocusChanged // Inject focus callback so borderless chrome can react to UIKit first-responder transitions.
        )
    }

    func makeUIView(context: Context) -> UITextField { // Creates the UIKit secure text field that SwiftUI embeds on screen.
        let textField = UITextField(frame: .zero) // UITextField is required because delegate callbacks allow rejecting invalid input before it appears.

        textField.delegate = context.coordinator // Delegate is required so the coordinator can intercept, validate, and control text mutations safely.
        textField.isSecureTextEntry = true // Password input must be visually obscured for privacy and standard secure-entry behavior.
        textField.placeholder = placeholder // Placeholder gives the row a purpose label before any text is entered.
        textField.attributedPlaceholder = NSAttributedString(
            string: placeholder,
            attributes: [.foregroundColor: UIColor.black]
        )
        textField.text = text // Initial UIKit text must match bound presenter state on first render so the field starts in sync.
        textField.textColor = .black
        textField.tintColor = .black
        textField.autocorrectionType = .no // Passwords must never be autocorrected because that changes intended secrets.
        textField.autocapitalizationType = .none // Passwords must never auto-capitalize because case changes alter the secret value.
        textField.spellCheckingType = .no // Spell checking is inappropriate for passwords and can create unwanted text behavior.
        textField.textContentType = enableCredentialAutofill ? .newPassword : .none // Toggle allows performance-focused mode that avoids credential/autofill work during first focus.
        textField.keyboardType = .asciiCapable // ASCII-capable keyboard reduces unsupported or policy-disallowed exotic input.
        textField.borderStyle = .none // Visual border styling is intentionally owned by the surrounding SwiftUI container instead of UIKit chrome.
        textField.clearButtonMode = .never // Clear button is disabled to avoid accidental secret deletion and keep the UI simple.
        textField.returnKeyType = .done // Done key is a sensible default for a password entry row in signup flow.
        textField.setContentHuggingPriority(.defaultLow, for: .horizontal) // Low hugging allows the field to fit flexible row layouts without forcing width growth.
        textField.setContentCompressionResistancePriority(.defaultLow, for: .horizontal) // Low compression resistance lets the field compress inside layouts instead of pushing the row out.
        textField.adjustsFontSizeToFitWidth = false // Font shrinking is disabled because shrinking passwords distorts the intended UI behavior.
        textField.minimumFontSize = 17 // Minimum font size is kept at normal readable size for stable text appearance.
        textField.addTarget( // Target-action provides a direct UIKit editing-changed signal for certain non-delegate/system text mutations.
            context.coordinator, // The coordinator receives the callback because it owns safe synchronization back to SwiftUI state.
            action: #selector(Coordinator.editingChanged(_:)), // Editing-changed callback lets the coordinator observe actual field text after UIKit updates.
            for: .editingChanged // This fires when text changes through UIKit editing flows and helps cover paths beyond delegate approval.
        )

        return textField // Return the fully configured secure field for SwiftUI embedding.
    }

    func updateUIView(_ uiView: UITextField, context: Context) { // Synchronizes presenter-owned SwiftUI state down into the UIKit control when external state changes.
        guard uiView.text != text else { // Do nothing when UIKit is already in sync so we avoid unnecessary programmatic churn.
            return // Early return keeps updates minimal and reduces the chance of feedback loops.
        }

        context.coordinator.beginProgrammaticSync() // Mark the upcoming UIKit mutation as programmatic so callbacks do not publish back into SwiftUI.
        uiView.text = text // Push the bound presenter value into the UIKit field so screen state stays visually correct.
        context.coordinator.endProgrammaticSync() // Clear the guard after sync so later true user edits can flow normally.
        uiView.attributedPlaceholder = NSAttributedString(
            string: placeholder,
            attributes: [.foregroundColor: UIColor.black]
        )
    }

    // MARK: - Coordinator

    final class Coordinator: NSObject, UITextFieldDelegate { // Delegate object owns guarded text synchronization and input filtering for the UIKit bridge.

        @Binding private var text: String // Bound text lets the coordinator publish accepted values back to the presenter-owned source of truth.
        private let allowedCharacterSet: CharacterSet // Allowed set is stored so all proposed edits can be validated consistently.
        private let maximumLength: Int // Maximum length is stored so every mutation path enforces the same hard cap.
        private let onRejectedInput: ((SecureFieldRejection) -> Void)? // Rejection callback is stored so blocked edits can notify the parent precisely.
        private let onAcceptedInput: (() -> Void)? // Accepted callback is stored so valid edits can clear transient blocked-input UI.
        private let onFocusChanged: ((Bool) -> Void)? // Focus callback is stored so parent focus visuals can follow UIKit begin/end editing events.
        private var isProgrammaticSyncInFlight = false // Guard flag prevents programmatic UIKit updates from recursively publishing back into SwiftUI.

        init(
            text: Binding<String>, // Binding is injected so accepted or clamped values can be written back to presenter state.
            allowedCharacterSet: CharacterSet, // Allowed set is injected so the component remains reusable with configurable policies.
            maximumLength: Int, // Maximum length is injected so the component remains reusable with configurable hard caps.
            onRejectedInput: ((SecureFieldRejection) -> Void)?, // Optional rejection callback is injected so the component stays UI-focused instead of screen-logic-focused.
            onAcceptedInput: (() -> Void)?, // Optional accepted callback is injected so valid edits can clear parent-level blocked-input messaging.
            onFocusChanged: ((Bool) -> Void)? // Optional focus callback is injected so parent visual chrome can track first-responder state.
        ) {
            self._text = text // Store the binding so the coordinator can safely write accepted field values back to SwiftUI state.
            self.allowedCharacterSet = allowedCharacterSet // Store the allowed set because delegate validation depends on it for every proposed edit.
            self.maximumLength = maximumLength // Store the hard cap because every text mutation path must share one consistent maximum.
            self.onRejectedInput = onRejectedInput // Store rejection callback so blocked edits can produce immediate parent feedback.
            self.onAcceptedInput = onAcceptedInput // Store accepted callback so valid edits can clear transient error or info state.
            self.onFocusChanged = onFocusChanged // Store focus callback so parent borderless chrome can animate from true first-responder events.
        }

        func beginProgrammaticSync() { // Small helper centralizes the start of guarded UIKit mutation windows.
            isProgrammaticSyncInFlight = true // Mark sync as programmatic so callbacks triggered by our own UI assignments do not republish state.
        }

        func endProgrammaticSync() { // Small helper centralizes the end of guarded UIKit mutation windows.
            isProgrammaticSyncInFlight = false // Clear the guard so future true user-driven edits can synchronize normally.
        }


        func textFieldDidBeginEditing(_: UITextField) { // Relay first-responder acquisition so parent focus chrome can animate consistently with UIKit state.
            onFocusChanged?(true)
        }

        func textFieldDidEndEditing(_: UITextField) { // Relay first-responder loss so parent focus chrome can return to unfocused style.
            onFocusChanged?(false)
        }

        func textField(
            _ textField: UITextField, // Active field whose proposed edit is being evaluated before any visual mutation occurs.
            shouldChangeCharactersIn range: NSRange, // Range identifies the slice of existing text that UIKit wants to replace.
            replacementString string: String // Replacement string contains the inserted, pasted, or deleted content for this edit attempt.
        ) -> Bool {

            let currentText = textField.text ?? "" // Current visible UIKit text is needed to compute the exact proposed next value.

            guard let swiftRange = Range(range, in: currentText) else { // Safely convert the NSRange into a Swift String range before editing.
                onRejectedInput?(.invalidCharacter) // Treat malformed range resolution as a rejected edit so state stays safe and deterministic.
                return false // Reject because unresolved ranges should never mutate secure field content.
            }

            let proposedText = currentText.replacingCharacters(in: swiftRange, with: string) // Compute the exact next text that would exist if this edit were accepted.

            if string.isEmpty == false { // Only inserted or pasted content needs character-policy validation because deletion should remain freely allowed.
                let typedCharacterSet = CharacterSet(charactersIn: string) // Convert proposed inserted text into a set so policy testing is fast and explicit.

                guard allowedCharacterSet.isSuperset(of: typedCharacterSet) else { // Reject the edit if any proposed character falls outside the allowed field policy.
                    onRejectedInput?(.invalidCharacter) // Notify parent precisely that the block happened because of a disallowed character.
                    return false // Reject because invalid characters must never appear even briefly in the field.
                }
            }

            guard proposedText.count <= maximumLength else { // Reject if the resulting text would exceed the configured hard maximum length.
                onRejectedInput?(.maximumLengthExceeded) // Notify parent precisely that the block happened because the field would exceed its cap.
                return false // Reject because oversize input must never appear even transiently.
            }

            beginProgrammaticSync() // Start guarded mode because we are about to mutate UIKit text ourselves inside a delegate cycle.
            textField.text = proposedText // Apply the approved text directly so there is only one accepted-edit path instead of delegate plus UIKit double-processing.
            endProgrammaticSync() // End guarded mode immediately after our controlled UIKit mutation is complete.

            if text != proposedText { // Only publish when presenter state truly differs so we avoid redundant SwiftUI update churn.
                text = proposedText // Publish the single approved next value back to SwiftUI so presenter validation stays in sync.
            }

            onAcceptedInput?() // Valid accepted edit should clear any transient blocked-input messaging in the parent UI.
            return false // Return false because we already applied the accepted change manually and do not want UIKit to apply it a second time.
        }

        @objc
        func editingChanged(_ textField: UITextField) { // Target-action catches actual UIKit text changes from flows that may bypass normal delegate assumptions.
            guard isProgrammaticSyncInFlight == false else { // Ignore callbacks produced by our own programmatic sync so we do not create feedback loops.
                return // Early return prevents recursive write-back during representable updates or manual text assignments.
            }

            synchronizeFromUIKit(textField) // Funnel all non-programmatic UIKit-originated text changes through one shared synchronization path.
        }

        func textFieldDidChangeSelection(_ textField: UITextField) { // Selection-change callback remains as a guarded fallback for some system-driven secure field behaviors.
            guard isProgrammaticSyncInFlight == false else { // Ignore selection events caused by our own programmatic assignments.
                return // Early return prevents selection callbacks from publishing during representable-driven updates.
            }

            synchronizeFromUIKit(textField) // Reuse the same normalization path so system/autofill changes stay consistent with the main editing-changed flow.
        }

        private func synchronizeFromUIKit(_ textField: UITextField) { // Shared normalization path keeps all UIKit-originated text changes consistent and guarded.
            let latestText = textField.text ?? "" // Read the actual current UIKit value so SwiftUI can reflect whatever the control now contains.
            let clampedText = String(latestText.prefix(maximumLength)) // Clamp length defensively so paste, autofill, or system behavior can never exceed the hard cap.

            if latestText != clampedText { // Only rewrite UIKit when clamping is actually needed so we avoid unnecessary text resets.
                beginProgrammaticSync() // Guard the programmatic correction because rewriting the control may trigger additional callbacks.
                textField.text = clampedText // Push the clamped value into the field so the visible UI matches the enforced maximum-length policy.
                endProgrammaticSync() // End guarded mode after the corrective UIKit mutation completes.
            }

            if text != clampedText { // Only publish when presenter-owned SwiftUI state differs from the final UIKit value.
                text = clampedText // Mirror the final normalized value into presenter state so validation and UI stay consistent.
            }
        }
    }
}
