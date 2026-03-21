import Foundation // Needed for UUID metadata and Codable support.
import Vapor // Needed because AppError maps into HTTP status responses.

/// Canonical application error used by middleware and server-side cross-cutting
/// infrastructure.
///
/// Feature code can still throw `Abort`, but central middleware should map
/// arbitrary errors into this stable shape before responding.
struct AppError: Error, AbortError, Codable, Sendable {
    let errorCode: String
    let errorCategory: String
    let reason: String
    let status: HTTPResponseStatus
    let retryable: Bool
    let requestID: String?

    var identifier: String {
        errorCode
    }

    var reasonPhrase: String {
        reason
    }

    init(
        errorCode: String,
        errorCategory: String,
        reason: String,
        status: HTTPResponseStatus,
        retryable: Bool = false,
        requestID: String? = nil
    ) {
        self.errorCode = errorCode
        self.errorCategory = errorCategory
        self.reason = reason
        self.status = status
        self.retryable = retryable
        self.requestID = requestID
    }
}
