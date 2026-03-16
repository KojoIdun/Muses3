//
//  SignupMethodView.swift
//  Muses3
//
//  Created by Kojo  on 3/9/26.
//
//  Signup method selection screen.
//
//  This screen lets the user choose whether signup continues
//  through email or phone before the identifier entry screen.
//

import SwiftUI // Needed because this file defines a SwiftUI signup step view.

struct SignupMethodView: View { // View responsible for selecting the identifier path for signup.

    @EnvironmentObject private var flow: SignupFlowState // Shared flow state is needed to reflect current selection.
    @EnvironmentObject private var presenter: SignupPresenter // Shared presenter is needed to sanitize selection and advance the flow safely.

    var body: some View { // Main method selection UI.
        ScreenContainer {
            CenteredStack(spacing: 24) {
                VerticalSection(alignment: .center, spacing: 24) {
                    Text("How would you like to sign up?") // Explains the decision required on this step.
                        .font(.title2) // Slightly smaller than the root title but still visually prominent.
                        .fontWeight(.semibold) // Adds emphasis because this is the primary instruction on the screen.
                        .multilineTextAlignment(.center) // Ensures longer text wraps cleanly on smaller screens.

                    VerticalSection(spacing: 12) {
                        GlassTag(
                            title: "Email",
                            role: .selection,
                            isSelected: flow.method == "email"
                        ) {
                            presenter.selectMethod("email") // Presenter normalizes and stores the selected method safely.
                        }

                        GlassTag(
                            title: "Phone",
                            role: .selection,
                            isSelected: flow.method == "phone"
                        ) {
                            presenter.selectMethod("phone") // Presenter normalizes and stores the selected method safely.
                        }
                    }

                    if let errorMessage = presenter.errorMessage { // Only show an error label when the presenter has user-safe text to display.
                        Text(errorMessage) // Shows the current presenter error message.
                            .font(.footnote) // Smaller text keeps error messaging secondary to the main action.
                            .foregroundStyle(.red) // Red provides conventional error styling and fast recognition.
                            .multilineTextAlignment(.center) // Center alignment keeps wrapped error text visually tidy.
                    }
                }

                GlassButton(title: "Continue", role: .primary) { // Continue button attempts to move from method selection to identifier entry.
                    presenter.continueFromMethodSelection() // Presenter validates selection and advances the shared flow state.
                }
            }
        }
    }
}
