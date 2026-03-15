import Foundation

enum AuthPolicy {
    enum Signup {
        static let minimumAllowedAgeYears = 13

        static let draftLifetime: TimeInterval = 60 * 20
        static let usernameReservationLifetime: TimeInterval = 60 * 15

        static let minimumUsernameLength = 3
        static let maximumUsernameLength = 30

        static let minimumPasswordLength = 8
        static let maximumPasswordLength = 32

        static let minimumDisplayNameLength = 1
        static let maximumDisplayNameLength = 50

        static let maximumLocationFieldLength = 80
        static let maximumCountryCodeLength = 3
        static let maximumFashionInterests = 10
    }

    enum Verification {
        static let codeLength = 6
        static let resendCooldown: TimeInterval = 30
        static let maxAttempts = 5
    }
}
