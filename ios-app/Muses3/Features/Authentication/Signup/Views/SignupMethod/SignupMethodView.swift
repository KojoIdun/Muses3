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

        VStack(spacing: 24) { // Vertical layout keeps the title, method cards, and button clearly separated.

            Spacer() // Pushes content toward the center on taller screens for better visual balance.

            Text("How would you like to sign up?") // Explains the decision required on this step.
                .font(.title2) // Slightly smaller than the root title but still visually prominent.
                .fontWeight(.semibold) // Adds emphasis because this is the primary instruction on the screen.
                .multilineTextAlignment(.center) // Ensures longer text wraps cleanly on smaller screens.

            VStack(spacing: 16) { // Groups method choices together so they read as one decision set.

                Button { // Email selection button forwards the choice through the presenter instead of mutating business state inside the view.
                    presenter.selectMethod("email") // Presenter normalizes and stores the selected method safely.
                } label: {
                    HStack { // Horizontal row gives the method card a clear label plus selection indicator.
                        Text("Email") // Visible label for the email path.
                            .font(.headline) // Slight emphasis because this is a primary selectable option.
                        Spacer() // Pushes the checkmark to the trailing edge for clearer affordance.
                        if flow.method == "email" { // Only show selection indicator when email is the currently selected method.
                            Image(systemName: "checkmark.circle.fill") // Native icon provides a familiar selected-state affordance.
                        }
                    }
                    .frame(maxWidth: .infinity) // Full-width card makes the choice easy to tap.
                    .padding() // Comfortable tap target sizing improves usability.
                    .background(RoundedRectangle(cornerRadius: 12).strokeBorder(lineWidth: 1)) // Bordered card visually separates this option.
                }

                Button { // Phone selection button forwards the choice through the presenter instead of mutating business state inside the view.
                    presenter.selectMethod("phone") // Presenter normalizes and stores the selected method safely.
                } label: {
                    HStack { // Horizontal row gives the method card a clear label plus selection indicator.
                        Text("Phone") // Visible label for the phone path.
                            .font(.headline) // Slight emphasis because this is a primary selectable option.
                        Spacer() // Pushes the checkmark to the trailing edge for clearer affordance.
                        if flow.method == "phone" { // Only show selection indicator when phone is the currently selected method.
                            Image(systemName: "checkmark.circle.fill") // Native icon provides a familiar selected-state affordance.
                        }
                    }
                    .frame(maxWidth: .infinity) // Full-width card makes the choice easy to tap.
                    .padding() // Comfortable tap target sizing improves usability.
                    .background(RoundedRectangle(cornerRadius: 12).strokeBorder(lineWidth: 1)) // Bordered card visually separates this option.
                }
            }

            if let errorMessage = presenter.errorMessage { // Only show an error label when the presenter has user-safe text to display.
                Text(errorMessage) // Shows the current presenter error message.
                    .font(.footnote) // Smaller text keeps error messaging secondary to the main action.
                    .foregroundStyle(.red) // Red provides conventional error styling and fast recognition.
                    .multilineTextAlignment(.center) // Center alignment keeps wrapped error text visually tidy.
            }

            Button { // Continue button attempts to move from method selection to identifier entry.
                presenter.continueFromMethodSelection() // Presenter validates selection and advances the shared flow state.
            } label: {
                Text("Continue") // Primary action label for progressing to the next step.
                    .frame(maxWidth: .infinity) // Full-width button provides a strong primary action affordance.
                    .padding() // Comfortable tap target improves usability.
                    .background(Color.black) // Dark background differentiates primary action from bordered choice cards.
                    .foregroundStyle(.white) // White text ensures contrast against the dark button background.
                    .cornerRadius(10) // Rounded corners visually match the rest of the flow styling.
            }
            .padding(.horizontal) // Horizontal inset prevents the button from touching screen edges.

            Spacer() // Balances the layout vertically on taller screens.
        }
        .padding() // Adds outer spacing around the entire method selection step.
    }
}
