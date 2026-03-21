import Vapor // Needed because arbitrary server errors are normalized into HTTP responses.

/// Maps arbitrary thrown errors into canonical `AppError` values.
enum ErrorMapper {
    static func map(_ error: Error, requestID: String?) -> AppError {
        if let appError = error as? AppError {
            return AppError(
                errorCode: appError.errorCode,
                errorCategory: appError.errorCategory,
                reason: appError.reason,
                status: appError.status,
                retryable: appError.retryable,
                requestID: requestID ?? appError.requestID
            )
        }

        if let abortError = error as? AbortError {
            return AppError(
                errorCode: "abort.\(abortError.status.code)",
                errorCategory: statusCategory(for: abortError.status),
                reason: abortError.reason,
                status: abortError.status,
                retryable: abortError.status == .tooManyRequests || abortError.status == .serviceUnavailable,
                requestID: requestID
            )
        }

        return AppError(
            errorCode: "internal.unexpected",
            errorCategory: "internal",
            reason: "Something went wrong.",
            status: .internalServerError,
            retryable: false,
            requestID: requestID
        )
    }

    private static func statusCategory(for status: HTTPResponseStatus) -> String {
        switch status.code {
        case 400:
            return "validation"
        case 401:
            return "auth"
        case 403:
            return "permissions"
        case 404:
            return "not_found"
        case 409:
            return "conflict"
        case 429:
            return "rate_limited"
        case 500...599:
            return "internal"
        default:
            return "request"
        }
    }
}
