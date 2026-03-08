//
//  PhoneVerificationView.swift
//  Muses3
//
//  Created by Kojo  on 3/7/26.
//
//  SwiftUI view responsible for displaying the phone verification UI.
//

import SwiftUI // Needed for SwiftUI view rendering, state storage, and controls.

// MARK: - PhoneVerificationView

struct PhoneVerificationView: View { // SwiftUI screen for the phone verification step.

    // MARK: - Dependencies

    private let presenter: PhoneVerificationPresenting // Presenter drives all user actions and business-flow communication.

    // MARK: - Local UI State

    @State private var code: String = "" // Local text field state because entered code is purely view-level input.
    @State private var isLoading: Bool = false // Local loading state toggled by presenter callbacks through the view interface.
    @State private var errorMessage: String? // Local error message displayed to the user when verification or resend fails.
    @State private var resendCooldown: Int = 0 // Local cooldown state shown to the user after resend is requested.

    // MARK: - Init

    init(presenter: PhoneVerificationPresenting) { // Inject the presenter so the view stays passive and testable.
        self.presenter = presenter // Store the presenter because all user events are forwarded to it.
    }

    // MARK: - Body

    var body: some View { // Declarative SwiftUI body describing the phone verification screen.
        VStack(spacing: 24) { // Vertical layout keeps the form simple and aligned with the existing email verification screen.

            Text("Verify Your Phone") // Title communicates that this screen is specifically for phone/SMS verification.
                .font(.title) // Larger font makes the screen purpose immediately clear.
                .fontWeight(.bold) // Bold title improves visual hierarchy.

            Text("Enter the 6-digit verification code sent to your phone.") // Instruction copy explains what the user should do next.
                .font(.subheadline) // Subheadline keeps instruction text secondary to the title.
                .foregroundColor(.secondary) // Secondary color visually distinguishes helper text from primary actions.
                .multilineTextAlignment(.center) // Center alignment matches the simple auth-screen layout style.

            TextField("123456", text: $code) // Text field captures the one-time verification code from the user.
                .keyboardType(.numberPad) // Numeric keyboard reduces input friction because OTP codes are digits only.
                .textFieldStyle(.roundedBorder) // Rounded border keeps the field visually consistent with the existing email screen.
                .multilineTextAlignment(.center) // Center alignment makes short code entry easier to scan.
                .font(.title2) // Slightly larger text improves readability for 6-digit codes.
                .padding(.horizontal, 40) // Horizontal padding keeps the field from stretching too wide on larger screens.

            Button { // Verify button triggers presenter-controlled submission logic.
                presenter.submitCode(code) // Forward the raw code string to the presenter so validation remains out of the view.
            } label: { // Button label changes based on loading state.
                if isLoading { // While verification is in progress, show a spinner instead of static text.
                    ProgressView() // Progress view communicates that work is underway.
                } else { // When idle, show the standard action label.
                    Text("Verify") // Primary action label for submitting the code.
                        .fontWeight(.semibold) // Slight emphasis makes the primary action easier to identify.
                }
            }
            .buttonStyle(.borderedProminent) // Prominent bordered style matches the simple auth action style used elsewhere.
            .disabled(isLoading || code.isEmpty) // Disable submit while loading or when no code has been entered.

            if let error = errorMessage { // Show the current error message only when one exists.
                Text(error) // Display the latest presenter/interactor error message to the user.
                    .foregroundColor(.red) // Red styling signals an error state clearly.
                    .font(.footnote) // Footnote size keeps the error visually secondary to the main action controls.
            }

            if resendCooldown > 0 { // While cooldown is active, show time remaining instead of a resend button.
                Text("Resend available in \(resendCooldown)s") // Countdown feedback helps users understand why resend is temporarily unavailable.
                    .font(.footnote) // Small helper text is appropriate for cooldown messaging.
                    .foregroundColor(.secondary) // Secondary color keeps cooldown feedback informative but not overpowering.
            } else { // When cooldown is not active, allow the user to request another code.
                Button("Resend Code") { // Secondary action for requesting a new phone verification code.
                    presenter.resendCode() // Delegate resend behavior to the presenter so view remains passive.
                }
                .font(.footnote) // Smaller font reflects the secondary nature of the action.
            }
        }
        .padding() // Outer padding keeps content comfortably spaced from screen edges.
    }
}

// MARK: - PhoneVerificationViewInterface

extension PhoneVerificationView: PhoneVerificationViewInterface { // View conforms to the presenter-facing interface so presenter can drive UI updates.

    func showLoading() { // Presenter/interactor calls this when backend work begins.
        isLoading = true // Turn on loading so the Verify button reflects in-flight work.
    }

    func hideLoading() { // Presenter/interactor calls this when backend work finishes.
        isLoading = false // Turn off loading so the UI becomes interactive again.
    }

    func showError(_ message: String) { // Presenter/interactor calls this to surface an error or lightweight feedback message.
        errorMessage = message // Persist the message in local state so SwiftUI renders it on screen.
    }

    func showVerificationSuccess() { // Presenter/interactor calls this after successful verification.
        isLoading = false // Ensure loading is off because verification has completed.
        errorMessage = nil // Clear any prior error because success should leave the screen in a clean state.
    }

    func updateResendCooldown(secondsRemaining: Int) { // Presenter/interactor calls this when resend is temporarily blocked by cooldown.
        resendCooldown = secondsRemaining // Persist the remaining seconds so SwiftUI can show countdown feedback.
    }
}
