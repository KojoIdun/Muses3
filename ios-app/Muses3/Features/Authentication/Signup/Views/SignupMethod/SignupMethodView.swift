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
    @Environment(\.theme) private var theme // Theme access keeps this screen visually consistent with the rest of signup.

    var body: some View { // Main method selection UI.
        ScreenContainer {
            CenteredStack(spacing: 24) {
                topBar // Consistent signup chrome helps users understand they are progressing through a guided flow.

                VerticalSection(alignment: .center, spacing: 24) {
                    Text("How would you like to sign up?") // Explains the decision required on this step.
                        .font(.title2) // Slightly smaller than the root title but still visually prominent.
                        .fontWeight(.semibold) // Adds emphasis because this is the primary instruction on the screen.
                        .multilineTextAlignment(.center) // Ensures longer text wraps cleanly on smaller screens.

                    Text("Choose one method for verification. You can change this later in settings.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)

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
                    .disabled(presenter.isLoading) // Prevent method changes while any async submission is in flight.

                    if let errorMessage = presenter.errorMessage { // Only show an error label when the presenter has user-safe text to display.
                        Text(errorMessage) // Shows the current presenter error message.
                            .font(.footnote) // Smaller text keeps error messaging secondary to the main action.
                            .foregroundStyle(.red) // Red provides conventional error styling and fast recognition.
                            .multilineTextAlignment(.center) // Center alignment keeps wrapped error text visually tidy.
                    }
                }

                GlassButton(
                    title: presenter.isLoading ? "Continuing..." : "Continue",
                    role: .primary,
                    isLoading: presenter.isLoading,
                    isEnabled: presenter.canContinueFromMethodSelection
                ) { // Continue button attempts to move from method selection to identifier entry.
                    presenter.continueFromMethodSelection() // Presenter validates selection and advances the shared flow state.
                }
            }
        }
    }

    private var topBar: some View {
        HStack {
            Button {
                flow.back() // Method step can safely go back to birthday without backend side-effects.
            } label: {
                Image(systemName: "chevron.left")
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundColor(theme.colors.textPrimary)
                    .padding(12)
                    .background(Circle().fill(theme.colors.iconButtonFill))
                    .overlay(Circle().stroke(theme.colors.iconButtonStroke, lineWidth: 1))
            }
            .buttonStyle(.plain)
            .disabled(presenter.isLoading)

            Spacer()

            GlassStepIndicator(currentStep: flow.stepIndex, totalSteps: flow.totalSteps)
        }
    }
}
