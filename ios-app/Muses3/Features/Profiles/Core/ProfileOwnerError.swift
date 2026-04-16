//
//  ProfileOwnerError.swift
//  Muses3
//
//  User-visible error states for the profile owner view.
//  Kept shallow — the interactor maps AppError into one of these
//  so the presenter/view stay free from networking error details.
//

import Foundation

/// User-facing error states for the ProfileOwner feature.
enum ProfileOwnerError: Error, Equatable {

    /// Network was unavailable when the fetch was attempted.
    case offline

    /// Server returned an authentication failure (token expired / invalid).
    case unauthorized

    /// Server returned a non-retryable error (e.g. 404, 422).
    case serverError(message: String)

    /// Catch-all for unexpected failures.
    case unknown(message: String)

    // MARK: - User-visible message

    var userMessage: String {
        switch self {
        case .offline:
            return "You're offline. Pull down to try again when you have a connection."
        case .unauthorized:
            return "Your session has expired. Please log in again."
        case .serverError(let message):
            return message.isEmpty ? "Something went wrong. Please try again." : message
        case .unknown:
            return "Something went wrong. Please try again."
        }
    }

    // MARK: - Retry eligibility

    var isRetryable: Bool {
        switch self {
        case .offline, .unknown:  return true
        case .serverError:        return true
        case .unauthorized:       return false
        }
    }

    // MARK: - AppError mapping

    static func from(_ appError: AppError) -> ProfileOwnerError {
        switch appError.category {
        case .network:
            return .offline
        case .authentication, .authorization:
            return .unauthorized
        case .dependency, .businessRule:
            return .serverError(message: appError.message)
        default:
            return .unknown(message: appError.message)
        }
    }
}
