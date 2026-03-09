//
//  SignupFlowView.swift
//  Muses3
//
//  Created by Kojo  on 3/8/26.
//

import SwiftUI

struct SignupFlowView: View {

    @EnvironmentObject var flow: SignupFlowState

    var body: some View {

        VStack {

            SignupHeader()

            switch flow.step {

            case .birthday:
                SignupBirthdayView()
/*
            case .method:
                SignupMethodView()

            case .identifier:
                SignupIdentifierView()

            case .verifyIdentifier:
                VerifyIdentifierView()

            case .username:
                SignupUsernameView()

            case .password:
                SignupPasswordView()

            case .displayName:
                SignupDisplayNameView()

            case .location:
                SignupLocationView()

            case .role:
                SignupRoleView()

            case .guidelines:
                SignupGuidelinesView()

            case .profilePhoto:
                SignupProfilePhotoView()
*/
            }

        }

    }

}
