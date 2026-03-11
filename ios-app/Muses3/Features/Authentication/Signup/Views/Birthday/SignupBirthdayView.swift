//
//  SignupBirthdayView.swift
//  Muses3
//
//  Created by Kojo  on 3/9/26.
//

import SwiftUI

/// First screen of the signup flow.
///
/// Collects the user's birthday before allowing them
/// to proceed with account creation.
///
/// The backend enforces minimum age requirements,
/// but we validate locally as well to provide faster UX feedback.
struct SignupBirthdayView: View {

    @EnvironmentObject var flow: SignupFlowState

    /// Local state for the date picker.
    @State private var birthday = Date()

    /// Error shown if the user is too young.
    @State private var errorMessage: String?

    var body: some View {

        VStack(spacing: 24) {

            Spacer()

            Text("When is your birthday?")
                .font(.title)
                .fontWeight(.semibold)

            DatePicker(
                "",
                selection: $birthday,
                displayedComponents: .date
            )
            .datePickerStyle(.wheel)
            .labelsHidden()

            if let errorMessage {
                Text(errorMessage)
                    .foregroundColor(.red)
                    .font(.footnote)
            }

            Button {

                if validateBirthday(birthday) {

                    flow.birthday = birthday
                    flow.next()

                }

            } label: {

                Text("Continue")
                    .frame(maxWidth: .infinity)
                    .padding()
                    .background(Color.black)
                    .foregroundColor(.white)
                    .cornerRadius(8)

            }
            .padding(.horizontal)

            Spacer()

        }
        .padding()

    }

    // MARK: - Validation

    private func validateBirthday(_ date: Date) -> Bool {

        let calendar = Calendar(identifier: .gregorian)

        guard let age = calendar.dateComponents(
            [.year],
            from: date,
            to: Date()
        ).year else {
            return false
        }

        if age < 13 {
            errorMessage = "You must be at least 13 to create an account."
            return false
        }

        errorMessage = nil
        return true

    }

}
