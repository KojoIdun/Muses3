import Foundation
import Vapor

struct ErrorMapper: Sendable {
    func map(_ error: Error) -> AppError {
        if let appError = error as? AppError { return appError }
        if let abort = error as? AbortError {
            return AppError(classify(status: abort.status), reason: abort.reason, status: abort.status)
        }
        return AppError(.internal, reason: "An unexpected server error occurred.", status: .internalServerError)
    }

    func envelope(for error: Error, correlation: CorrelationContext) -> ServerErrorEnvelope {
        let mapped = map(error)
        return .init(
            errorID: UUID().uuidString.lowercased(),
            fingerprint: fingerprint(for: mapped),
            classification: mapped.classification,
            code: mapped.code,
            category: mapped.category,
            message: mapped.reason,
            requestID: correlation.requestID,
            traceID: correlation.traceID,
            status: mapped.status,
            retryable: mapped.retryable,
            validationErrors: mapped.validationErrors
        )
    }

    func fingerprint(for error: AppError) -> String {
        let basis = "\(error.classification.rawValue)|\(error.status.code)|\(error.reason)"
        String(abs(basis.hashValue), radix: 16)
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
        default: .internal
        }
    }
}
