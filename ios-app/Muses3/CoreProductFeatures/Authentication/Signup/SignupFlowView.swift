//
//  SignupFlowView.swift
//  Muses3
//
//  Created by Kojo  on 3/8/26.
//
//  Root view for the signup flow.
//
//  This view:
//  - renders the shared signup header
//  - switches on SignupFlowState.step
//  - shows the correct signup screen for the current step
//
//  Important:
//  - it does not own business logic
//  - it does not call networking directly
//  - it only reflects shared flow state
//

import SwiftUI // Needed because this file defines the SwiftUI root view for the signup flow.

struct SignupFlowView: View { // Root flow view that switches between step screens.

    // MARK: - Dependencies

    @EnvironmentObject private var flow: SignupFlowState // Shared flow state determines which step screen should currently be visible.
    @StateObject private var presenter: SignupPresenter // Shared presenter is owned once at the flow root so all step screens talk to the same object.

    // MARK: - Init

    init(presenter: SignupPresenter) { // Presenter is injected by the assembly so object creation stays out of the view layer.
        _presenter = StateObject(wrappedValue: presenter) // StateObject ensures the shared presenter survives view redraws across the entire signup flow.
    }

    // MARK: - Body

    var body: some View { // Main signup flow container.

        VStack(spacing: 0) { // Vertical stack keeps the header fixed above the active step content.

            SignupHeader() // Shared signup header provides back navigation and step counter for every signup screen.

            switch flow.step { // Switch on the shared current step so the correct screen is rendered from one centralized source of truth.

            case .birthday:
                SignupBirthdayView() // Birthday is the first step and only collects local flow state for now.

            case .method:
                SignupMethodView() // Method selection chooses whether signup continues through email or phone.

            case .identifier:
                SignupIdentifierView() // Identifier entry is the first step that actually calls signup/start on the backend.

            case .verifyIdentifier:
                SignupVerifyIdentifierView() // Draft-bound verification screen confirms the code sent after signup start.

            case .username:
                VStack(spacing: 12) { // Temporary placeholder keeps the flow compiling until the username slice is fully implemented.
                    Spacer()
                    Text("Username") // Placeholder title for the upcoming username slice.
                        .font(.title2)
                        .fontWeight(.semibold)
                    Text("This screen is the next slice.") // Placeholder explanation keeps the current flow testable and communicates what comes next.
                        .font(.body)
                        .multilineTextAlignment(.center)
                    Spacer()
                }
                .padding()

            case .password:
                VStack(spacing: 12) { // Temporary placeholder keeps the flow compiling until the password slice is fully implemented.
                    Spacer()
                    Text("Password") // Placeholder title for the upcoming password slice.
                        .font(.title2)
                        .fontWeight(.semibold)
                    Text("This screen will be added after username.") // Placeholder explanation keeps the flow testable.
                        .font(.body)
                        .multilineTextAlignment(.center)
                    Spacer()
                }
                .padding()

            case .displayName:
                VStack(spacing: 12) { // Temporary placeholder keeps the flow compiling until the display-name slice is fully implemented.
                    Spacer()
                    Text("Display Name") // Placeholder title for the upcoming display-name slice.
                        .font(.title2)
                        .fontWeight(.semibold)
                    Text("This screen will be added in a later slice.") // Placeholder explanation keeps the flow testable.
                        .font(.body)
                        .multilineTextAlignment(.center)
                    Spacer()
                }
                .padding()

            case .location:
                VStack(spacing: 12) { // Temporary placeholder keeps the flow compiling until the location slice is fully implemented.
                    Spacer()
                    Text("Location") // Placeholder title for the upcoming location slice.
                        .font(.title2)
                        .fontWeight(.semibold)
                    Text("This screen will be added in a later slice.") // Placeholder explanation keeps the flow testable.
                        .font(.body)
                        .multilineTextAlignment(.center)
                    Spacer()
                }
                .padding()

            case .role:
                VStack(spacing: 12) { // Temporary placeholder keeps the flow compiling until the role slice is fully implemented.
                    Spacer()
                    Text("Role") // Placeholder title for the upcoming role slice.
                        .font(.title2)
                        .fontWeight(.semibold)
                    Text("This screen will be added in a later slice.") // Placeholder explanation keeps the flow testable.
                        .font(.body)
                        .multilineTextAlignment(.center)
                    Spacer()
                }
                .padding()

            case .guidelines:
                VStack(spacing: 12) { // Temporary placeholder keeps the flow compiling until the guidelines slice is fully implemented.
                    Spacer()
                    Text("Guidelines") // Placeholder title for the upcoming guidelines slice.
                        .font(.title2)
                        .fontWeight(.semibold)
                    Text("This screen will be added in a later slice.") // Placeholder explanation keeps the flow testable.
                        .font(.body)
                        .multilineTextAlignment(.center)
                    Spacer()
                }
                .padding()

            case .profilePhoto:
                VStack(spacing: 12) { // Temporary placeholder keeps the flow compiling until the profile-photo slice is fully implemented.
                    Spacer()
                    Text("Profile Photo") // Placeholder title for the upcoming profile-photo slice.
                        .font(.title2)
                        .fontWeight(.semibold)
                    Text("This screen will be added in a later slice.") // Placeholder explanation keeps the flow testable.
                        .font(.body)
                        .multilineTextAlignment(.center)
                    Spacer()
                }
                .padding()
            }
        }
        .environmentObject(presenter) // Inject the shared presenter once so active signup step views can call into it without reconstructing it.
    }
}
