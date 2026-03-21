import Foundation // Needed for UUID metadata and Codable support.
import Vapor // Needed because AppError maps into HTTP status responses.

enum ServerErrorClassification: String, Codable, Sendable {
    case validation
    case unauthorized
    case forbidden
    case notFound
    case conflict
    case rateLimited
    case infrastructure
    case internalError = "internal"
}

typealias TelemetrySeverity = LogSeverity

enum AppErrorCode: String, Codable, CaseIterable, Sendable {
    case authSessionExpired = "AUTH_SESSION_EXPIRED"
    case authVerificationFailed = "AUTH_VERIFICATION_FAILED"
    case validationFailed = "VALIDATION_FAILED"
    case networkUnavailable = "NETWORK_UNAVAILABLE"
    case persistenceWriteFailed = "PERSISTENCE_WRITE_FAILED"
    case backgroundJobTimedOut = "BACKGROUND_JOB_TIMED_OUT"
    case unknown = "UNKNOWN"
}

enum ErrorCategory: String, Codable, CaseIterable, Sendable {
    case authentication
    case authorization
    case validation
    case network
    case persistence
    case dependency
    case businessRule = "business_rule"
    case moderationSafety = "moderation_safety"
    case performance
    case system
}

enum RetryPolicy: String, Codable, CaseIterable, Sendable {
    case never
    case immediate
    case afterBackoff = "after_backoff"
    case requiresUserAction = "requires_user_action"
}

enum UserVisibilityPolicy: String, Codable, CaseIterable, Sendable {
    case silent
    case inline
    case banner
    case blocking
}

struct ValidationErrorDetail: Codable, Sendable {
    let field: String
    let reason: String
    let code: String?
}

struct ServerErrorEnvelope: Content, Sendable {
    let errorID: String
    let fingerprint: String
    let classification: ServerErrorClassification
    let code: AppErrorCode
    let category: ErrorCategory
    let message: String
    let requestID: String
    let traceID: String
    let statusCode: Int
    let retryable: Bool
    let validationErrors: [ValidationErrorDetail]?
}

struct APIErrorResponseEnvelope: Content, Sendable {
    let errorCode: AppErrorCode
    let errorCategory: ErrorCategory
    let requestId: String?
    let traceId: String?
    let retryable: Bool
    let validationErrors: [ValidationErrorDetail]?
}

/// Canonical application error used by middleware and server-side cross-cutting
/// infrastructure.
///
/// Feature code can still throw `Abort`, but central middleware should map
/// arbitrary errors into this stable shape before responding.
struct AppError: Error, AbortError, Codable, Sendable {
    let code: AppErrorCode
    let category: ErrorCategory
    let severity: TelemetrySeverity
    let retryPolicy: RetryPolicy
    let userVisibility: UserVisibilityPolicy
    let retryable: Bool
    let correlation: CorrelationContext
    let message: String
    let metadata: [String: String]
    let classification: ServerErrorClassification
    let status: HTTPResponseStatus
    let validationErrors: [ValidationErrorDetail]?

    var errorCode: String {
        code.rawValue
    }

    var errorCategory: String {
        category.rawValue
    }

    var requestID: String {
        correlation.requestID
    }

    var traceID: String {
        correlation.traceID
    }

    var identifier: String {
        code.rawValue
    }

    var reason: String {
        message
    }

    init(
        code: AppErrorCode,
        category: ErrorCategory,
        severity: TelemetrySeverity,
        retryPolicy: RetryPolicy,
        userVisibility: UserVisibilityPolicy,
        retryable: Bool,
        correlation: CorrelationContext = CorrelationContext(),
        message: String,
        metadata: [String: String] = [:],
        classification: ServerErrorClassification = .internalError,
        status: HTTPResponseStatus = .internalServerError,
        validationErrors: [ValidationErrorDetail]? = nil
    ) {
        self.code = code
        self.category = category
        self.severity = severity
        self.retryPolicy = retryPolicy
        self.userVisibility = userVisibility
        self.retryable = retryable
        self.correlation = correlation
        self.message = message
        self.metadata = metadata
        self.classification = classification
        self.status = status
        self.validationErrors = validationErrors
    }

    init(
        _ classification: ServerErrorClassification,
        reason: String,
        status: HTTPResponseStatus,
        metadata: [String: String] = [:],
        code: AppErrorCode = .unknown,
        category: ErrorCategory? = nil,
        retryPolicy: RetryPolicy = .never,
        userVisibility: UserVisibilityPolicy = .inline,
        retryable: Bool? = nil,
        validationErrors: [ValidationErrorDetail]? = nil,
        correlation: CorrelationContext = CorrelationContext()
    ) {
        self.init(
            code: code,
            category: category ?? AppError.defaultCategory(for: classification),
            severity: AppError.defaultSeverity(for: classification),
            retryPolicy: retryPolicy,
            userVisibility: userVisibility,
            retryable: retryable ?? AppError.defaultRetryable(for: classification),
            correlation: correlation,
            message: reason,
            metadata: metadata,
            classification: classification,
            status: status,
            validationErrors: validationErrors
        )
    }

    private static func defaultCategory(for classification: ServerErrorClassification) -> ErrorCategory {
        switch classification {
        case .validation:
            return .validation
        case .unauthorized:
            return .authentication
        case .forbidden:
            return .authorization
        case .notFound, .conflict:
            return .businessRule
        case .rateLimited, .infrastructure:
            return .dependency
        case .internalError:
            return .system
        }
    }

    private static func defaultSeverity(for classification: ServerErrorClassification) -> TelemetrySeverity {
        switch classification {
        case .validation, .unauthorized, .forbidden, .notFound, .conflict:
            return .warning
        case .rateLimited:
            return .error
        case .infrastructure, .internalError:
            return .critical
        }
    }

    private static func defaultRetryable(for classification: ServerErrorClassification) -> Bool {
        switch classification {
        case .rateLimited, .infrastructure, .internalError:
            return true
        case .validation, .unauthorized, .forbidden, .notFound, .conflict:
            return false
        }
    }
}
