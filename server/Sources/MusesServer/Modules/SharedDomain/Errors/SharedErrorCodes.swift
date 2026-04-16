import Foundation

extension AppErrorCode {
    var isRetryable: Bool {
        switch self {
        case .networkUnavailable, .persistenceWriteFailed, .backgroundJobTimedOut:
            return true
        case .authSessionExpired, .authVerificationFailed, .validationFailed,
             .moderationBlocked, .paymentDeclined:
            return false
        default:
            return false
        }
    }

    var isUserVisible: Bool {
        switch self {
        case .authSessionExpired, .authVerificationFailed, .validationFailed,
             .networkUnavailable, .moderationBlocked, .paymentDeclined:
            return true
        case .persistenceWriteFailed, .backgroundJobTimedOut, .unknown:
            return false
        default:
            return false
        }
    }
}
