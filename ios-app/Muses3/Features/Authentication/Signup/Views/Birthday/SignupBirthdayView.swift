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

    /// Local state for the date picker.
    @State private var birthday = Date() // Holds the currently selected birthday in the picker and starts at today's date.

    /// Error shown if the user is too young.
    @State private var errorMessage: String? // Stores the local validation message so the UI can show immediate feedback.

    /// Hardcoded minimum selectable birthday.
    ///
    /// This prevents users from scrolling earlier than January 1, 1950.
    private static let minimumBirthday: Date = Calendar(identifier: .gregorian).date( // Uses a fixed Gregorian calendar so the constructed date is predictable.
        from: DateComponents(year: 1950, month: 1, day: 1) // The earliest birthday allowed by the picker UI.
    )! // Safe because this is a valid hardcoded calendar date.

    /// Hardcoded maximum selectable birthday.
    ///
    /// This prevents users from scrolling later than December 31, 2100.
    private static let maximumBirthday: Date = Calendar(identifier: .gregorian).date( // Uses the same fixed Gregorian calendar for consistency with the minimum bound.
        from: DateComponents(year: 2100, month: 12, day: 31) // The latest birthday allowed by the picker UI.
    )! // Safe because this is a valid hardcoded calendar date.

    var body: some View { // Main UI for the birthday step.

        VStack(spacing: 24) { // Vertical layout for title, picker, error, and continue button.

            Spacer() // Pushes the main content toward the middle of the screen.

            Text("When is your birthday?") // Primary prompt for this signup step.
                .font(.title) // Makes the prompt visually prominent.
                .fontWeight(.semibold) // Gives the prompt stronger emphasis.

            DatePicker( // Native iOS date picker used for birthday selection.
                "", // Empty label because the UI already has a visible prompt above.
                selection: $birthday, // Two-way binding so picker changes update local state.
                in: Self.minimumBirthday...Self.maximumBirthday, // Restricts the wheel to dates between 1950 and 2100.
                displayedComponents: .date // Only date is needed here, not time.
            )
            .datePickerStyle(.wheel) // Uses the wheel style for a birthday picker experience.
            .labelsHidden() // Hides the empty internal label so the layout stays clean.

            if let errorMessage { // Only shows an error message when local validation fails.
                Text(errorMessage) // Displays the current validation message to the user.
                    .foregroundColor(.red) // Makes the error visually clear.
                    .font(.footnote) // Keeps the error secondary to the main form controls.
            }

            Button { // Continue action for advancing the signup flow.

                if validateBirthday(birthday) { // Only proceeds when the selected birthday passes validation.

                    flow.birthday = birthday // Persists the chosen birthday into the shared signup flow state.
                    flow.next() // Advances the signup process to the next screen.

                }

            } label: { // Button label content.

                Text("Continue") // Visible button title.
                    .frame(maxWidth: .infinity) // Expands the button content to full available width.
                    .padding() // Adds tappable space and visual balance.
                    .background(Color.black) // Uses a strong solid background for the primary action.
                    .foregroundColor(.white) // Ensures the text contrasts against the dark background.
                    .cornerRadius(8) // Softens corners to match the rest of the UI style.

            }
            .padding(.horizontal) // Keeps the button from touching the edges of the screen.

            Spacer() // Balances the top spacer and centers the content vertically.

        }
        .padding() // Adds safe breathing room around the whole screen.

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
