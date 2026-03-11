//  SignupDisplayNameView.swift
//  Muses3
//
//  Created by Kojo on 3/10/26.
//
//  Display-name step for signup.
//

import SwiftUI // Needed because this file defines the SwiftUI view for the display-name signup step.

struct SignupDisplayNameView: View { // View renders the display-name signup field and continue action.

    @EnvironmentObject private var presenter: SignupPresenter // Shared presenter owns all UI-facing display-name state and submit behavior.

    var body: some View { // Main display-name step container.
        VStack(alignment: .leading, spacing: 16) { // Vertical layout keeps copy, field, validation, and action grouped clearly.

            Text("Choose a display name") // Step title explains the user-facing purpose of the field.
                .font(.title2) // Larger title styling distinguishes the step heading from helper text.
                .fontWeight(.semibold) // Semibold weight improves hierarchy and readability.

            Text("This is the name shown on your profile. It does not need to be unique.") // Helper copy clarifies the product rule so users do not expect username-style uniqueness.
                .font(.body) // Body styling keeps helper text readable without overpowering the title.
                .foregroundStyle(.secondary) // Secondary styling visually distinguishes helper copy from primary content.

            TextField("Display name", text: Binding( // Bound text field reflects and mutates shared presenter state instead of owning local business logic.
                get: { presenter.displayNameInput }, // Read the current shared display-name value from the presenter so the field stays in sync with flow state.
                set: { presenter.updateDisplayNameInput($0) } // Route every user edit through presenter sanitization and validation so illegal state never persists in the view.
            ))
            .textInputAutocapitalization(.words) // Word capitalization fits natural display-name entry better than username-style lowercase behavior.
            .autocorrectionDisabled(false) // Display names are natural-language facing text, so autocorrection can remain available.
            .textFieldStyle(.roundedBorder) // Rounded border keeps the field visually consistent with other signup inputs.

            if let message = presenter.displayNameMessage { // Inline validation should appear only when the presenter has an actionable field message.
                Text(message) // Render the exact presenter-controlled validation message so field behavior stays centralized.
                    .font(.footnote) // Smaller text fits inline validation styling conventions.
                    .foregroundStyle(.red) // Red styling communicates invalid state clearly.
            }

            if let boundaryMessage = presenter.displayNameBoundaryMessage { // Boundary message appears only when blocked input needs explanation.
                Text(boundaryMessage) // Render transient boundary feedback so the user understands why certain input was rejected.
                    .font(.footnote) // Smaller text fits inline helper-message styling conventions.
                    .foregroundStyle(.secondary) // Secondary styling distinguishes boundary guidance from hard validation failure.
            }

            Button { // Continue button triggers submit through the presenter so the view remains logic-free.
                Task { // Async task is required because submit performs network-bound work.
                    await presenter.submitDisplayName() // Delegate display-name submission and next-step handling to the presenter.
                }
            } label: {
                if presenter.isLoading { // Loading branch shows activity-specific copy while the submit request is in flight.
                    ProgressView() // Progress indicator prevents duplicate taps and communicates active work.
                } else {
                    Text("Continue") // Idle branch shows the normal primary action title.
                }
            }
            .buttonStyle(.borderedProminent) // Prominent style keeps the primary signup action visually obvious.
            .disabled(presenter.canContinueFromDisplayName == false) // Button stays disabled until the display name is valid and no request is in flight.

            if let errorMessage = presenter.errorMessage { // Screen-level error should appear only when submit or broader async work fails.
                Text(errorMessage) // Render the user-safe presenter-controlled error message.
                    .font(.footnote) // Smaller text keeps the error readable without dominating the layout.
                    .foregroundStyle(.red) // Red styling communicates failure clearly.
            }

            Spacer() // Spacer pushes content toward the top so the step layout matches the other signup screens.
        }
        .padding() // Outer padding gives the step consistent spacing from screen edges.
    }
}
