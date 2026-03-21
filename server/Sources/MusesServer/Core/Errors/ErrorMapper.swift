<<<<<<< codex/audit-subsystems-for-duplicates-in-architecture
import Foundation // Needed for UUID generation used in server error envelopes.
import Vapor // Needed because arbitrary server errors are normalized into HTTP responses.

/// Maps arbitrary thrown errors into canonical `AppError` values and stable
/// response envelopes.
struct ErrorMapper: Sendable {
    static func map(_ error: Error, requestID: String? = nil, traceID: String? = nil) -> AppError {
        let correlation: CorrelationContext? =
            requestID == nil && traceID == nil
            ? nil
            : CorrelationContext(requestID: requestID, traceID: traceID)
        return Self().map(error, correlation: correlation)
    }

    func map(_ error: Error, correlation: CorrelationContext? = nil) -> AppError {
        if let appError = error as? AppError {
            return AppError(
                code: appError.code,
                category: appError.category,
                severity: appError.severity,
                retryPolicy: appError.retryPolicy,
                userVisibility: appError.userVisibility,
                retryable: appError.retryable,
                correlation: correlation ?? appError.correlation,
                message: appError.reason,
                metadata: appError.metadata,
                classification: appError.classification,
                status: appError.status,
                validationErrors: appError.validationErrors
            )
        }

        if let abort = error as? AbortError {
            return AppError(
                classify(status: abort.status),
                reason: abort.reason,
                status: abort.status,
                code: abort.status == .badRequest ? .validationFailed : .unknown,
                correlation: correlation ?? CorrelationContext()
            )
        }

        return AppError(
            .internalError,
            reason: "An unexpected server error occurred.",
            status: .internalServerError,
            code: .unknown,
            correlation: correlation ?? CorrelationContext()
        )
    }

    func envelope(for error: Error, correlation: CorrelationContext) -> ServerErrorEnvelope {
        let mapped = map(error, correlation: correlation)
=======
import Foundation
import Vapor

struct ErrorMapper: Sendable {
    func map(_ error: any Error) -> AppError {
        if let appError = error as? AppError { return appError }
        if let abort = error as? any AbortError {
            return AppError(classify(status: abort.status), reason: abort.reason, status: abort.status)
        }
        return AppError(.internalError, reason: "An unexpected server error occurred.", status: .internalServerError)
    }

    func envelope(for error: any Error, correlation: CorrelationContext) -> ServerErrorEnvelope {
        let mapped = map(error)
>>>>>>> ArchitectureRestructuring
        return .init(
            errorID: UUID().uuidString.lowercased(),
            fingerprint: fingerprint(for: mapped),
            classification: mapped.classification,
            code: mapped.code,
            category: mapped.category,
            message: mapped.reason,
<<<<<<< codex/audit-subsystems-for-duplicates-in-architecture
            requestID: mapped.correlation.requestID,
            traceID: mapped.correlation.traceID,
            statusCode: Int(mapped.status.code),
            retryable: mapped.retryable,
            validationErrors: mapped.validationErrors
        )
    }

    func apiEnvelope(for error: Error, correlation: CorrelationContext) -> APIErrorResponseEnvelope {
        let mapped = map(error, correlation: correlation)
        return .init(
            errorCode: mapped.code,
            errorCategory: mapped.category,
            requestId: mapped.correlation.requestID,
            traceId: mapped.correlation.traceID,
=======
            requestID: correlation.requestID,
            traceID: correlation.traceID,
            status: mapped.status,
>>>>>>> ArchitectureRestructuring
            retryable: mapped.retryable,
            validationErrors: mapped.validationErrors
        )
    }

    func fingerprint(for error: AppError) -> String {
<<<<<<< codex/audit-subsystems-for-duplicates-in-architecture
        [
            error.classification.rawValue,
            error.code.rawValue,
            error.category.rawValue,
            String(error.status.code)
        ].joined(separator: ":")
    }

    private func classify(status: HTTPResponseStatus) -> ServerErrorClassification {
        switch status.code {
        case 400: return .validation
        case 401: return .unauthorized
        case 403: return .forbidden
        case 404: return .notFound
        case 409: return .conflict
        case 429: return .rateLimited
        case 500...599: return .infrastructure
        default: return .internalError
=======
        TriageFingerprinting.apiErrorFingerprint(for: error)
    }

    private func classify(status: HTTPStatus) -> ServerErrorClassification {
        switch status.code {
        case 400: .validation
        case 401: .unauthorized
        case 403: .forbidden
        case 404: .notFound
        case 409: .conflict
        case 429: .rateLimited
        case 500...599: .infrastructure
        default: .internalError
>>>>>>> ArchitectureRestructuring
        }
    }
}
