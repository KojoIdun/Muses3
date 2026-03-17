//
//  AuthInputPolicy.swift
//  Muses3
//
//  Shared authentication input policy constants.
//
//  This namespace is the single source of truth for auth-field
//  boundary lengths and protocol-level auth input constraints.
//

import Foundation

enum AuthInputPolicy {

    enum LoginIdentifier {
        static let maximumLength = 254
        static let minimumPhoneDigits = 7
        static let maximumPhoneDigits = 15
    }

    enum Username {
        static let minimumLength = 3
        static let maximumLength = 30
    }

    enum Password {
        static let minimumLength = 8
        static let maximumLength = 32
    }

    enum DisplayName {
        static let maximumLength = 50
    }

    enum Email {
        static let maximumLength = 254
    }

    enum VerificationCode {
        static let length = 6
        static let resendCooldownSeconds: TimeInterval = 30
    }

    enum Phone {
        static let maximumDigits = 10
        static let firstSegmentLength = 3
        static let secondSegmentLength = 3
    }

    enum Location {
        static let maximumTextLength = 80
        static let maximumCountryCodeLength = 3
    }

    enum Role {
        static let maximumLength = 24
    }
}
