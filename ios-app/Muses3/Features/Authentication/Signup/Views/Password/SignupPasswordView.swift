//
//  SignupPasswordView.swift
//  Muses
//
//  Created by Kojo Idun on 3/10/26.
//
//
//  Password step for the shared signup flow.
//
//  This view:
//  - renders password and confirm-password secure fields
//  - shows live red/green acceptance indicators
//  - shows inline validation and mismatch messages
//  - disables continue until both fields are valid
//
//  Important:
//  - this view owns no business logic
//  - this view only reflects SignupPresenter state
//  - all validation and submission decisions stay in the presenter
//

import SwiftUI // Needed because this file defines the SwiftUI view for the signup password slice.

struct SignupPasswordView: View { // Concrete password screen for the signup flow.

    // MARK: - Dependencies

    @EnvironmentObject private var presenter: SignupPresenter // Shared presenter owns all password state, validation, and submission logic for this slice.

    // MARK: - Body

    var body: some View { // Main password-screen layout.

        ScrollView { // ScrollView prevents keyboard overlap and keeps the screen usable on smaller devices.
            VStack(alignment: .leading, spacing: 20) { // Vertical stack keeps title, fields, messages, and action grouped cleanly.

                Text("Create your password") // Clear step title tells the user exactly what this screen is for.
                    .font(.title2) // Title sizing keeps the password step visually consistent with the rest of the signup flow.
                    .fontWeight(.semibold) // Semibold weight improves hierarchy and readability.

                Text("Your password must meet all requirements before you can continue.") // Supporting copy explains why the continue button may remain disabled.
                    .font(.subheadline) // Supporting text should be lighter than the main step title.
                    .foregroundStyle(.secondary) // Secondary styling keeps this guidance visible without overpowering the form.

                VStack(alignment: .leading, spacing: 8) { // Group the password field with its indicator and inline requirements message.

                    HStack(alignment: .center, spacing: 12) { // Horizontal row keeps the secure field and status indicator aligned on one line.

                        SignupSecureInputField( // UIKit-backed secure field blocks invalid characters before they ever appear in the UI.
                            text: Binding( // Binding bridges presenter-owned state into the reusable UIKit-backed secure field.
                                get: { presenter.passwordInput }, // Read current password state from the presenter so the UI always reflects the source of truth.
                                set: { presenter.updatePasswordInput($0) } // Route accepted input through the presenter so live validation stays centralized.
                            ),
                            placeholder: "Password", // Placeholder identifies the first secure field for the user.
                            allowedCharacterSet: allowedPasswordCharacters, // Allowed character set enforces password input policy at the field boundary.
                            maximumLength: maximumPasswordLength, // Hard cap prevents additional characters from being typed once the configured password length limit is reached.
                            enableCredentialAutofill: AppConfig.enableCredentialAutofillForAuthFields, // Shared toggle allows performance-focused mode that avoids credential autofill overhead on first focus.
                            onRejectedInput: { reason in // Capture the precise input-boundary rejection reason so the presenter can choose the correct message.
                                presenter.handleRejectedPasswordInput(
                                    reason: reason, // Forward the exact rejection reason rather than collapsing all failures into one generic path.
                                    maximumLength: maximumPasswordLength // Pass the active field cap so the presenter can build a correct max-length message.
                                )
                            },
                            onAcceptedInput: { // Accepted keystrokes should clear stale transient boundary messaging when appropriate.
                                presenter.clearPasswordInputBoundaryMessageIfNeeded() // Delegate boundary-message cleanup to the presenter so view logic stays dumb.
                            }
                        )
                        .frame(maxWidth: .infinity) // Force the field to occupy only the available row width instead of expanding with content.
                        .frame(height: 24) // Explicit internal field height keeps the UIKit-backed text field vertically stable inside the styled container.
                        .padding(.horizontal, 14) // Inner horizontal padding improves tap comfort and readability.
                        .padding(.vertical, 14) // Inner vertical padding improves tap comfort and readability.
                        .background( // Rounded field background gives the input a clear visual boundary.
                            RoundedRectangle(cornerRadius: 12) // Rounded rectangle matches the styling already used in the rest of the auth flow.
                                .stroke(passwordBorderColor, lineWidth: 1) // Border color communicates neutral, invalid, or valid state live.
                        )
                        .layoutPriority(1) // Prioritize the field taking available width while still allowing the indicator to remain visible.

                        Circle() // Circular status indicator visually communicates invalid or valid state at a glance.
                            .fill(passwordIndicatorColor) // Fill color maps directly from the presenter-driven password status.
                            .frame(width: 12, height: 12) // Small indicator size keeps the row compact while still readable.
                            .fixedSize() // Prevent the status indicator from stretching or collapsing due to row layout pressure.
                    }

                    if let message = presenter.passwordBoundaryMessage ?? presenter.passwordRequirementsMessage { // Boundary message takes precedence over validation message so blocked-input feedback is shown first when relevant.
                        Text(message) // Show the highest-priority password field message currently provided by the presenter.
                            .font(.footnote) // Footnote sizing keeps inline validation supportive rather than visually heavy.
                            .foregroundStyle(.red) // Red styling matches the invalid-state indicator and communicates action is needed.
                    }
                }

                VStack(alignment: .leading, spacing: 8) { // Group the confirm field with its indicator and inline mismatch message.

                    HStack(alignment: .center, spacing: 12) { // Horizontal row keeps the secure field and status indicator aligned on one line.

                        SignupSecureInputField( // UIKit-backed secure field blocks invalid characters before they ever appear in the UI.
                            text: Binding( // Binding bridges presenter-owned state into the reusable UIKit-backed secure field.
                                get: { presenter.confirmPasswordInput }, // Read current confirm-password state from the presenter so the UI always reflects the source of truth.
                                set: { presenter.updateConfirmPasswordInput($0) } // Route accepted input through the presenter so live matching validation stays centralized.
                            ),
                            placeholder: "Confirm password", // Placeholder identifies the second secure field for the user.
                            allowedCharacterSet: allowedPasswordCharacters, // Confirm field must use the exact same allowed-character policy as the primary password field.
                            maximumLength: maximumPasswordLength, // Confirm field must use the same hard cap as the primary password field so both rows behave identically.
                            enableCredentialAutofill: AppConfig.enableCredentialAutofillForAuthFields, // Shared toggle keeps both secure fields behaviorally identical and performance-tuned.
                            onRejectedInput: { reason in // Capture the precise input-boundary rejection reason so the presenter can choose the correct message.
                                presenter.handleRejectedConfirmPasswordInput(
                                    reason: reason, // Forward the exact rejection reason rather than collapsing all failures into one generic path.
                                    maximumLength: maximumPasswordLength // Pass the active field cap so the presenter can build a correct max-length message.
                                )
                            },
                            onAcceptedInput: { // Accepted keystrokes should clear stale transient boundary messaging when appropriate.
                                presenter.clearConfirmPasswordInputBoundaryMessageIfNeeded() // Delegate boundary-message cleanup to the presenter so view logic stays dumb.
                            }
                        )
                        .frame(maxWidth: .infinity) // Force the field to occupy only the available row width instead of expanding with content.
                        .frame(height: 24) // Explicit internal field height keeps the UIKit-backed text field vertically stable inside the styled container.
                        .padding(.horizontal, 14) // Inner horizontal padding improves tap comfort and readability.
                        .padding(.vertical, 14) // Inner vertical padding improves tap comfort and readability.
                        .background( // Rounded field background gives the input a clear visual boundary.
                            RoundedRectangle(cornerRadius: 12) // Rounded rectangle matches the styling already used in the rest of the auth flow.
                                .stroke(confirmBorderColor, lineWidth: 1) // Border color communicates neutral, invalid, or valid state live.
                        )
                        .layoutPriority(1) // Prioritize the field taking available width while still allowing the indicator to remain visible.

                        Circle() // Circular status indicator visually communicates mismatch or match state at a glance.
                            .fill(confirmIndicatorColor) // Fill color maps directly from the presenter-driven confirm-password status.
                            .frame(width: 12, height: 12) // Small indicator size keeps the row compact while still readable.
                            .fixedSize() // Prevent the status indicator from stretching or collapsing due to row layout pressure.
                    }

                    if let message = presenter.confirmPasswordBoundaryMessage ?? presenter.confirmPasswordMessage { // Boundary message takes precedence over mismatch message so blocked-input feedback is shown first when relevant.
                        Text(message) // Show the highest-priority confirm-password field message currently provided by the presenter.
                            .font(.footnote) // Footnote sizing keeps inline validation supportive rather than visually heavy.
                            .foregroundStyle(.red) // Red styling matches the invalid-state indicator and communicates action is needed.
                    }
                }

                if let errorMessage = presenter.errorMessage { // Screen-level submission errors should render separately from per-field validation errors.
                    Text(errorMessage) // Show the presenter-owned user-safe error string.
                        .font(.footnote) // Footnote sizing keeps the message readable without overpowering the form.
                        .foregroundStyle(.red) // Red styling matches the error semantics used across the flow.
                }

                Button { // Continue button triggers password submission once both fields are fully valid.
                    Task { // Task bridges the async presenter submit method from the synchronous button action.
                        await presenter.submitSignupPassword() // Delegate the full password submission pipeline to the presenter.
                    }
                } label: { // Button label renders either loading state or idle action text.
                    HStack { // Horizontal row keeps label and optional progress indicator aligned.
                        Spacer() // Leading spacer centers the content visually in the button.
                        if presenter.isLoading { // Loading spinner should replace passive idle-only visuals during network submission.
                            ProgressView() // ProgressView communicates that the password request is currently in flight.
                        } else { // Idle label is shown only when the screen is not currently submitting.
                            Text("Continue") // Continue label matches the rest of the signup flow semantics.
                                .fontWeight(.semibold) // Semibold weight improves button readability and tap affordance.
                        }
                        Spacer() // Trailing spacer centers the content visually in the button.
                    }
                    .padding(.vertical, 14) // Vertical padding creates a clear tap target.
                }
                .buttonStyle(.borderedProminent) // Prominent style makes the primary action obvious.
                .disabled(presenter.canContinueFromPassword == false) // Button remains disabled until both fields are valid and no request is in flight.

                Spacer(minLength: 0) // Bottom spacer allows the form to breathe without forcing rigid layout.
            }
            .frame(maxWidth: .infinity, alignment: .leading) // Keep the whole form bounded to the visible screen width.
            .padding(20) // Outer padding keeps the screen content comfortably inset from the display edges.
        }
    }

    // MARK: - Derived Colors

    private var passwordIndicatorColor: Color { // Derived color maps presenter password state to an at-a-glance indicator.
        switch presenter.passwordStatus { // Use the single password state source of truth so the view stays deterministic.
        case .idle: return .gray // Neutral empty state should not imply success or hard failure yet.
        case .invalid: return .red // Invalid password should show the requested red indicator.
        case .valid: return .green // Valid password should show the requested green acceptance indicator.
        }
    }

    private var confirmIndicatorColor: Color { // Derived color maps presenter confirm-password state to an at-a-glance indicator.
        switch presenter.confirmPasswordStatus { // Use the single confirm-password state source of truth so the view stays deterministic.
        case .idle: return .gray // Neutral empty state should not imply success or hard failure yet.
        case .invalid: return .red // Mismatched confirm-password should show the requested red indicator.
        case .valid: return .green // Matching confirm-password should show the requested green acceptance indicator.
        }
    }

    private var passwordBorderColor: Color { // Derived border color mirrors the password indicator so the field itself visually reflects current status.
        switch presenter.passwordStatus { // Use the single password state source of truth so field styling stays deterministic.
        case .idle: return .gray.opacity(0.4) // Neutral border should stay subtle before meaningful validation occurs.
        case .invalid: return .red // Invalid password should tint the field red.
        case .valid: return .green // Valid password should tint the field green.
        }
    }

    private var confirmBorderColor: Color { // Derived border color mirrors the confirm indicator so the field itself visually reflects current status.
        switch presenter.confirmPasswordStatus { // Use the single confirm-password state source of truth so field styling stays deterministic.
        case .idle: return .gray.opacity(0.4) // Neutral border should stay subtle before meaningful validation occurs.
        case .invalid: return .red // Mismatched confirm-password should tint the field red.
        case .valid: return .green // Matching confirm-password should tint the field green.
        }
    }

    // MARK: - Input Policy

    private let maximumPasswordLength: Int = SignupInputPolicy.maximumPasswordLength // Shared hard password length cap keeps both fields behaviorally identical and aligned with the configured password limit.

    private let allowedPasswordCharacters: CharacterSet = { // Explicit allowed set prevents drift and makes blocked-input behavior deterministic.
        var allowed = CharacterSet.alphanumerics // Start with letters and numbers because those are core password characters.
        allowed.insert(charactersIn: "!@#$%^&*()-_=+[]?~|") // Add only the special characters this password policy should permit while intentionally excluding spaces and slashes.
        return allowed // Return final allowed set for both password fields to share.
    }()
}
