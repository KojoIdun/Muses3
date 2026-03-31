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
        static let maximumLength = 30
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

enum VerificationOperationSignal: String {
    case confirmCode = "confirm_code"
    case resendCode = "resend_code"
}

enum VerificationFailureDomainSignal: String {
    case inputValidation = "input_validation"
    case verification = "verification"
    case authorization = "authorization"
    case transport = "transport"
    case dependency = "dependency"
    case unknown = "unknown"
}

enum VerificationFailureLeafSignal: String {
    case invalidCode = "invalid_code"
    case tooManyAttempts = "too_many_attempts"
    case codeExpired = "code_expired"
    case unauthorizedEndpointCall = "unauthorized_endpoint_call"
    case networkUnavailable = "network_unavailable"
    case serviceFailure = "service_failure"
    case contractMismatch = "contract_mismatch"
    case unknownFailure = "unknown_failure"
}

struct VerificationFailureSignal: Sendable {
    let operation: VerificationOperationSignal
    let domain: VerificationFailureDomainSignal
    let leaf: VerificationFailureLeafSignal
    let telemetryReason: String
    let userMessage: String
}

enum VerificationFailureSignalClassifier {
    static func classify(_ error: Error, operation: VerificationOperationSignal) -> VerificationFailureSignal {
        if let appError = error as? AppError {
            return classifyAppError(appError, operation: operation)
        }

        if let apiError = error as? APIClientError {
            return classifyAPIClientError(apiError, operation: operation)
        }

        if error is URLError {
            return signal(operation: operation, domain: .transport, leaf: .networkUnavailable, telemetryReason: "network_unavailable", userMessage: "Network unavailable. Check your connection and try again.")
        }

        if error is DecodingError || error is EncodingError {
            return signal(operation: operation, domain: .dependency, leaf: .contractMismatch, telemetryReason: "contract_mismatch", userMessage: "App and server are out of sync. Please try again.")
        }

        return signal(operation: operation, domain: .unknown, leaf: .unknownFailure, telemetryReason: "unknown_failure", userMessage: "Unable to verify right now. Please try again.")
    }

    private static func classifyAppError(_ error: AppError, operation: VerificationOperationSignal) -> VerificationFailureSignal {
        switch error.code {
        case .authVerificationFailed:
            return signal(operation: operation, domain: .verification, leaf: .invalidCode, telemetryReason: "invalid_code", userMessage: "Incorrect verification code. Please try again.")
        case .networkUnavailable:
            return signal(operation: operation, domain: .transport, leaf: .networkUnavailable, telemetryReason: "network_unavailable", userMessage: "Network unavailable. Check your connection and try again.")
        case .authSessionExpired:
            if looksLikeInvalidVerificationCode(error.message) {
                return signal(operation: operation, domain: .verification, leaf: .invalidCode, telemetryReason: "invalid_code", userMessage: "Incorrect verification code. Please try again.")
            }
            let normalizedMessage = error.message.trimmingCharacters(in: .whitespacesAndNewlines)
            if normalizedMessage.isEmpty == false, normalizedMessage.lowercased() != "unauthorized." && normalizedMessage.lowercased() != "unauthorized" {
                return signal(operation: operation, domain: .authorization, leaf: .unauthorizedEndpointCall, telemetryReason: "unauthorized_request", userMessage: normalizedMessage)
            }
            return signal(operation: operation, domain: .authorization, leaf: .unauthorizedEndpointCall, telemetryReason: "unauthorized_request", userMessage: "Unauthorized request. Please sign in and try again.")
        default:
            if looksLikeTooManyAttempts(error.message) {
                return signal(operation: operation, domain: .verification, leaf: .tooManyAttempts, telemetryReason: "too_many_attempts", userMessage: "Too many attempts. Request a new verification code and try again.")
            }
            if looksLikeExpiredCode(error.message) {
                return signal(operation: operation, domain: .verification, leaf: .codeExpired, telemetryReason: "code_expired", userMessage: "That verification code expired. Request a new code and try again.")
            }
            return signal(operation: operation, domain: .dependency, leaf: .serviceFailure, telemetryReason: "service_failure", userMessage: error.message)
        }
    }

    private static func classifyAPIClientError(_ error: APIClientError, operation: VerificationOperationSignal) -> VerificationFailureSignal {
        switch error {
        case .invalidInput(let reason):
            return signal(operation: operation, domain: .inputValidation, leaf: .invalidCode, telemetryReason: "invalid_input", userMessage: reason)
        case .transport:
            return signal(operation: operation, domain: .transport, leaf: .networkUnavailable, telemetryReason: "network_unavailable", userMessage: "Network unavailable. Check your connection and try again.")
        case .decoding:
            return signal(operation: operation, domain: .dependency, leaf: .contractMismatch, telemetryReason: "contract_mismatch", userMessage: "App and server are out of sync. Please try again.")
        case .unauthorized(let reason):
            if looksLikeInvalidVerificationCode(reason) {
                return signal(operation: operation, domain: .verification, leaf: .invalidCode, telemetryReason: "invalid_code", userMessage: "Incorrect verification code. Please try again.")
            }
            return signal(operation: operation, domain: .authorization, leaf: .unauthorizedEndpointCall, telemetryReason: "unauthorized_request", userMessage: reason)
        case .server(let statusCode, let reason):
            if statusCode == 429 || looksLikeTooManyAttempts(reason) {
                return signal(operation: operation, domain: .verification, leaf: .tooManyAttempts, telemetryReason: "too_many_attempts", userMessage: "Too many attempts. Request a new verification code and try again.")
            }
            if looksLikeExpiredCode(reason) {
                return signal(operation: operation, domain: .verification, leaf: .codeExpired, telemetryReason: "code_expired", userMessage: "That verification code expired. Request a new code and try again.")
            }
            if looksLikeInvalidVerificationCode(reason) {
                return signal(operation: operation, domain: .verification, leaf: .invalidCode, telemetryReason: "invalid_code", userMessage: "Incorrect verification code. Please try again.")
            }
            if statusCode == 401 || statusCode == 403 {
                return signal(operation: operation, domain: .authorization, leaf: .unauthorizedEndpointCall, telemetryReason: "unauthorized_request", userMessage: "Unauthorized request. Please sign in and try again.")
            }
            if statusCode >= 500 {
                return signal(operation: operation, domain: .dependency, leaf: .serviceFailure, telemetryReason: "service_failure", userMessage: "Verification service is unavailable. Please try again.")
            }
            return signal(operation: operation, domain: .dependency, leaf: .serviceFailure, telemetryReason: "service_failure", userMessage: reason)
        }
    }

    private static func signal(
        operation: VerificationOperationSignal,
        domain: VerificationFailureDomainSignal,
        leaf: VerificationFailureLeafSignal,
        telemetryReason: String,
        userMessage: String
    ) -> VerificationFailureSignal {
        VerificationFailureSignal(
            operation: operation,
            domain: domain,
            leaf: leaf,
            telemetryReason: telemetryReason,
            userMessage: userMessage
        )
    }

    private static func looksLikeInvalidVerificationCode(_ reason: String) -> Bool {
        let normalized = reason.lowercased()
        return normalized.contains("invalid verification code") || normalized.contains("incorrect verification code") || normalized.contains("verification code is incorrect")
    }

    private static func looksLikeTooManyAttempts(_ reason: String) -> Bool {
        reason.lowercased().contains("too many verification attempts")
    }

    private static func looksLikeExpiredCode(_ reason: String) -> Bool {
        let normalized = reason.lowercased()
        return normalized.contains("verification code expired") || normalized.contains("expired")
    }
}
