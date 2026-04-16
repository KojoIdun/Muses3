//
//  APIErrorMapper.swift
//  Muses3
//
//  Created by Kojo  on 3/8/26.
//

import Foundation

// Centralizes mapping from network/API errors to user-visible AppError instances.
// Use this instead of duplicating switch statements in each presenter.
struct APIErrorMapper {

    // Maps any thrown error into a normalized AppError suitable for UI presentation.
    static func map(_ error: Error) -> AppError {
        if let appError = error as? AppError {
            return appError
        }

        if let apiError = error as? APIClientError {
            return apiError.asAppError(correlation: CorrelationContext())
        }

        return AppError(
            code: .unknown,
            category: .system,
            severity: .error,
            retryPolicy: .never,
            userVisibility: .banner,
            retryable: false,
            message: "An unexpected error occurred."
        )
    }

    // Maps any thrown error to a user-facing message string.
    static func userMessage(for error: Error) -> String {
        if let appError = error as? AppError {
            return userMessage(for: appError)
        }
        if let apiError = error as? APIClientError {
            return userMessage(for: apiError.asAppError(correlation: CorrelationContext()))
        }
        return "Something went wrong. Please try again."
    }

    private static func userMessage(for appError: AppError) -> String {
        switch appError.code {
        case .networkUnavailable:
            return "No internet connection. Check your network and try again."
        case .authSessionExpired:
            return "Your session has expired. Please sign in again."
        case .authVerificationFailed:
            return "Verification failed. Please check your code and try again."
        case .validationFailed:
            return appError.message.isEmpty ? "Please check your input." : appError.message
        case .moderationBlocked:
            return "This action is not allowed at this time."
        case .paymentDeclined:
            return "Your payment was declined. Please check your payment method."
        case .notificationDeliveryFailed:
            return "We couldn't send the notification. Please try again."
        case .searchQueryInvalid:
            return "Please refine your search and try again."
        case .mediaUploadFailed:
            return "Media upload failed. Please try again."
        case .messageSendFailed:
            return "Message could not be sent. Please try again."
        default:
            return "Something went wrong. Please try again."
        }
    }
}
