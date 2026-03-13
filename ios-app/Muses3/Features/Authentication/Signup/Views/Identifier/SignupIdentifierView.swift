//
//  SignupIdentifierView.swift
//  Muses3
//
//  Created by Kojo  on 3/9/26.
//
//  Signup identifier entry screen.
//
//  This screen collects the actual email or phone value chosen
//  on the previous step and is the first signup screen that
//  calls the backend to create a signup draft.
//

import SwiftUI // Needed because this file defines a SwiftUI signup step view.

struct SignupIdentifierView: View { // View responsible for collecting email or phone and starting the server-side signup draft.

    @EnvironmentObject private var flow: SignupFlowState // Shared flow state is needed to reflect selected method and store current in-memory values.
    @EnvironmentObject private var presenter: SignupPresenter // Shared presenter is needed to sanitize input, call the backend, and update draft state.

    var body: some View { // Main identifier entry UI.

        VStack(spacing: 24) { // Vertical layout keeps the title, field, error, and button clearly separated.

            Spacer() // Pushes content toward the center on taller screens for better visual balance.

            Text(titleText) // Step title changes depending on whether the user chose email or phone.
                .font(.title2) // Prominent but secondary to the app root title.
                .fontWeight(.semibold) // Adds emphasis because this is the primary instruction on the screen.
                .multilineTextAlignment(.center) // Keeps wrapped text visually tidy on smaller devices.

            if flow.method == "phone" { // Phone path needs a true masked input field instead of a plain SwiftUI TextField.
                MaskedPhoneTextField(
                    text: Binding( // Bind the UIKit-backed masked field directly to presenter-owned identifier state.
                        get: { presenter.identifierInput }, // Reads the current presenter-owned value so SwiftUI stays synchronized.
                        set: { newValue in
                            presenter.updateIdentifierInput(newValue) // Presenter remains the source of truth for shared flow input normalization.
                        }
                    ),
                    placeholder: "123-456-7890", // Exact visible phone format communicates the mask requirement immediately.
                    isEnabled: !presenter.isLoading // Disable editing while the signup-start request is in flight.
                )
                .frame(height: 50)
                .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(lineWidth: 1))
                .padding(.horizontal) // Horizontal inset keeps the UIKit field aligned with the rest of the layout.
            } else { // Email path can continue to use a standard SwiftUI TextField because it does not require hard character masking.
                TextField(
                    "Email",
                    text: Binding( // Custom binding still normalizes email input through the presenter.
                        get: { presenter.identifierInput }, // Read current presenter-owned identifier state so the field stays synchronized.
                        set: {  newValue in
                            presenter.updateIdentifierInput(newValue) // Route edits through presenter normalization for consistent boundary behavior.
                        }
                    )
                )
                .textInputAutocapitalization(.never) // Email should never auto-capitalize because it is machine-sensitive.
                .autocorrectionDisabled(true) // Autocorrection should never alter email input.
                .keyboardType(.emailAddress) // Email keyboard improves mobile UX for the email path.
                .padding(12) // Comfortable internal spacing improves readability and tap behavior.
                .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(lineWidth: 1)) // Bordered field makes the active input visually clear.
                .padding(.horizontal) // Horizontal inset prevents the field from touching screen edges.
                .disabled(presenter.isLoading) // Prevent editing during an in-flight request so UI and payload remain in sync.
            }

            if let errorMessage = presenter.errorMessage { // Only show error text when the presenter has something meaningful to report.
                Text(errorMessage) // Displays validation or server error returned by the presenter.
                    .font(.footnote) // Smaller text keeps errors visible without overpowering primary content.
                    .foregroundStyle(.red) // Red provides conventional error styling and fast recognition.
                    .multilineTextAlignment(.center) // Center alignment keeps wrapped error text tidy.
                    .padding(.horizontal) // Horizontal inset keeps wrapped text away from the screen edges.
            }

            Button { // Continue button starts the backend signup draft using the entered identifier.
                Task { // Async boundary is required because signup start performs a network request.
                    await presenter.submitIdentifier() // Presenter owns validation, network delegation, and shared flow-state updates.
                }
            } label: {
                HStack(spacing: 10) { // Horizontal layout allows spinner and button label to coexist cleanly.
                    if presenter.isLoading { // Only show spinner while request is in flight.
                        ProgressView() // Native progress indicator communicates in-flight work.
                    }
                    Text(presenter.isLoading ? "Continuing..." : "Continue") // Button label reflects current loading state for clearer UX.
                        .bold() // Bold text emphasizes the primary action.
                }
                .frame(maxWidth: .infinity) // Full-width button provides a strong primary action affordance.
                .padding() // Comfortable tap target improves usability.
                .background(presenter.canContinueFromIdentifier && !presenter.isLoading ? Color.black : Color.gray) // Button visually communicates whether the current identifier is complete enough to submit.
                .foregroundStyle(.white) // White text ensures contrast against the button background.
                .cornerRadius(10) // Rounded corners visually match the rest of the flow styling.
            }
            .padding(.horizontal) // Horizontal inset prevents the button from touching screen edges.
            .disabled(!presenter.canContinueFromIdentifier || presenter.isLoading) // Prevent continue unless phone has 10 digits or email is practically valid.

            Spacer() // Balances the layout vertically on taller screens.
        }
        .padding() // Adds outer spacing around the entire identifier step.
        .onAppear { // Initializes the visible input from existing flow state when revisiting the screen.
            if flow.method == "email" { // Email path should restore the previously typed email if one exists.
                presenter.updateIdentifierInput(flow.email ?? "") // Restore through presenter sanitization so visible state stays normalized.
            } else if flow.method == "phone" { // Phone path should restore the previously typed phone if one exists.
                presenter.updateIdentifierInput(flow.phone ?? "") // Restore through presenter sanitization so visible state stays properly masked.
            } else { // Defensive fallback for inconsistent flow state.
                presenter.updateIdentifierInput("") // Clear field when no valid method is selected to avoid showing stale unrelated input.
            }
        }
    }

    // MARK: - Derived UI

    private var titleText: String { // Derived title keeps UI wording aligned with the selected identifier path.
        flow.method == "phone" ? "What’s your phone number?" : "What’s your email?" // Email is the default fallback because those are the only two supported paths.
    }
}
