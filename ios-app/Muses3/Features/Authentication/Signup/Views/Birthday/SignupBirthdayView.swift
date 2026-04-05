//
//  SignupBirthdayView.swift
//  Muses3
//
//  Created by Kojo  on 3/9/26.
//

import SwiftUI // Needed for the SwiftUI view system, layout, and DatePicker.

/// First screen of the signup flow.
///
/// Collects the user's birthday before allowing them
/// to proceed with account creation.
///
/// The backend enforces minimum age requirements,
/// but we validate locally as well to provide faster UX feedback.
struct SignupBirthdayView: View {

    @EnvironmentObject var flow: SignupFlowState // Shared signup flow state used to persist the chosen birthday and move to the next step.
    @Environment(\.theme) private var theme

    /// Local state for the date picker.
    @State private var birthday = Date() // Holds the currently selected birthday in the picker and starts at today's date.

    /// Error shown if the user is too young.
    @State private var errorMessage: String? // Stores the local validation message so the UI can show immediate feedback.

    private static let minimumYear: Int = 1950 // Year wheel starts here so out-of-range years never appear at all.
    private static let maximumYear: Int = 2100 // Year wheel ends here so out-of-range years never appear at all.

    var body: some View { // Main UI for the birthday step.
        ScreenContainer {
            CenteredStack(spacing: 24) {
                VerticalSection(alignment: .center, spacing: 24) {
                    Text("When is your birthday?") // Primary prompt for this signup step.
                        .font(theme.typography.title) // Borderless title token.
                        .foregroundStyle(theme.colors.textPrimary) // High-contrast text on canvas background.

                    ContentSection {
                        SignupDateOfBirthPicker(
                            date: $birthday,
                            minimumYear: Self.minimumYear,
                            maximumYear: Self.maximumYear
                        )
                        .frame(height: 220) // Fixed height keeps the three-wheel DOB picker stable across devices.
                    }

                    if let errorMessage { // Only shows an error message when local validation fails.
                        Text(errorMessage) // Displays the current validation message to the user.
                            .foregroundColor(theme.colors.destructive) // Semantic destructive color.
                            .font(theme.typography.micro) // Keeps the error secondary to the main form controls.
                    }
                }

                PrimaryTextAction(title: "Continue") { // Continue action for advancing the signup flow.

                    if validateBirthday(birthday) { // Only proceeds when the selected birthday passes validation.

                        flow.birthday = birthday // Persists the chosen birthday into the shared signup flow state.
                        flow.next() // Advances the signup process to the next screen.

                    }

                }
            }
        }
        .onAppear {
            if let existingBirthday = flow.birthday {
                birthday = existingBirthday
            }
        }

    }

    // MARK: - Validation

    private func validateBirthday(_ date: Date) -> Bool { // Local birthday validation used before moving forward.

        let calendar = Calendar(identifier: .gregorian) // Uses a stable Gregorian calendar so age calculations are consistent.

        guard let age = calendar.dateComponents( // Computes age in full years between the selected birthday and today.
            [.year], // Only the year component matters for the age gate.
            from: date, // Starting point is the selected birthday.
            to: Date() // End point is the current date.
        ).year else { // Safely unwraps the computed year difference.
            return false // If age cannot be computed, we fail safely and do not continue.
        }

        if age < 13 { // Enforces the minimum age requirement on the client side.
            errorMessage = "You must be at least 13 to create an account." // Shows immediate feedback so the user knows why they cannot continue.
            return false // Blocks navigation to the next signup step.
        }

        errorMessage = nil // Clears any previous validation message once the selected birthday is valid.
        return true // Allows the flow to proceed.

    }

}
