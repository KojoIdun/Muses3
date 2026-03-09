//
//  SignupAssembly.swift
//  Muses
//
//  Created by Kojo  on 3/8/26.
//

import SwiftUI

enum SignupAssembly {

    static func build(router: any Routing) -> some View {

        let flowState = SignupFlowState()

        return SignupFlowView()
            .environmentObject(flowState)

    }

}
