//
//  SignupInputPolicy.swift
//  Muses3
//
//  Created by Kojo  on 3/10/26.
//

import Foundation

enum SignupInputPolicy {
    static let minimumUsernameLength = 3
    static let maximumUsernameLength = 30

    static let minimumPasswordLength = 8
    static let maximumPasswordLength = 32

    static let maximumDisplayNameLength = 50
    static let maximumEmailLength = 254

    static let verificationCodeLength = 6

    static let maximumLocationTextLength = 80
    static let maximumCountryCodeLength = 3
}

enum PhoneInputPolicy {
    static let maximumDigits = 10
    static let firstSegmentLength = 3
    static let secondSegmentLength = 3
}

enum VerificationInputPolicy {
    static let resendCooldownSeconds: TimeInterval = 30
    static let phoneType = "phone"
    static let emailType = "email"
}
