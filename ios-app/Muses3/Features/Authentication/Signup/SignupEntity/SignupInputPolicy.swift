//
//  SignupInputPolicy.swift
//  Muses3
//
//  Created by Kojo  on 3/10/26.
//

import Foundation

enum SignupInputPolicy {
    static let minimumUsernameLength = AuthInputPolicy.Username.minimumLength
    static let maximumUsernameLength = AuthInputPolicy.Username.maximumLength

    static let minimumPasswordLength = AuthInputPolicy.Password.minimumLength
    static let maximumPasswordLength = AuthInputPolicy.Password.maximumLength

    static let maximumDisplayNameLength = AuthInputPolicy.DisplayName.maximumLength
    static let maximumEmailLength = AuthInputPolicy.Email.maximumLength

    static let verificationCodeLength = AuthInputPolicy.VerificationCode.length

    static let maximumLocationTextLength = AuthInputPolicy.Location.maximumTextLength
    static let maximumCountryCodeLength = AuthInputPolicy.Location.maximumCountryCodeLength
    static let maximumRoleLength = AuthInputPolicy.Role.maximumLength
}

enum PhoneInputPolicy {
    static let maximumDigits = AuthInputPolicy.Phone.maximumDigits
    static let firstSegmentLength = AuthInputPolicy.Phone.firstSegmentLength
    static let secondSegmentLength = AuthInputPolicy.Phone.secondSegmentLength
}

enum VerificationInputPolicy {
    static let resendCooldownSeconds: TimeInterval = AuthInputPolicy.VerificationCode.resendCooldownSeconds
    static let phoneType = "phone"
    static let emailType = "email"
}
