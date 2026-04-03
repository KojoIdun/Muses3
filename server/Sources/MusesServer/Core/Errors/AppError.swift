import Foundation // Needed for UUID metadata and Codable support.
import Vapor // Needed because AppError maps into HTTP status responses.

public enum ServerErrorClassification: String, Codable, Sendable {
    case validation
    case unauthorized
    case forbidden
    case notFound
    case conflict
    case rateLimited
    case infrastructure
    case internalError = "internal"
}

public enum TelemetrySeverity: String, Codable, CaseIterable, Sendable {
    case debug
    case info
    case warning
    case error
    case critical

    var loggerSeverity: LogSeverity {
        switch self {
        case .debug:
            return .debug
        case .info:
            return .info
        case .warning:
            return .warning
        case .error:
            return .error
        case .critical:
            return .critical
        }
    }
}

public enum AppErrorCode: String, Codable, CaseIterable, Sendable {
    case authSessionExpired = "AUTH_SESSION_EXPIRED"
    case authVerificationFailed = "AUTH_VERIFICATION_FAILED"
    case feedLoadFailed = "FEED_LOAD_FAILED"
    case searchQueryInvalid = "SEARCH_QUERY_INVALID"
    case messageSendFailed = "MESSAGE_SEND_FAILED"
    case mediaUploadFailed = "MEDIA_UPLOAD_FAILED"
    case paymentDeclined = "PAYMENT_DECLINED"
    case notificationDeliveryFailed = "NOTIFICATION_DELIVERY_FAILED"
    case moderationBlocked = "MODERATION_BLOCKED"
    case validationFailed = "VALIDATION_FAILED"
    case networkUnavailable = "NETWORK_UNAVAILABLE"
    case persistenceWriteFailed = "PERSISTENCE_WRITE_FAILED"
    case backgroundJobTimedOut = "BACKGROUND_JOB_TIMED_OUT"
    case unknown = "UNKNOWN"
}

public enum ErrorCategory: String, Codable, CaseIterable, Sendable {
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

public enum RetryPolicy: String, Codable, CaseIterable, Sendable {
    case never
    case immediate
    case afterBackoff = "after_backoff"
    case requiresUserAction = "requires_user_action"
}

public enum UserVisibilityPolicy: String, Codable, CaseIterable, Sendable {
    case silent
    case inline
    case banner
    case blocking
}

public struct ValidationErrorDetail: Codable, Sendable {
    public let field: String
    public let reason: String
    public let code: String?

    public init(field: String, reason: String, code: String? = nil) {
        self.field = field
        self.reason = reason
        self.code = code
    }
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

    var status: HTTPResponseStatus {
        HTTPResponseStatus(statusCode: statusCode)
    }
}

public struct APIErrorResponseEnvelope: Content, Sendable {
    public let errorCode: AppErrorCode
    public let errorCategory: ErrorCategory
    public let reason: String
    public let requestId: String?
    public let traceId: String?
    public let retryable: Bool
    public let validationErrors: [ValidationErrorDetail]?

    public init(
        errorCode: AppErrorCode,
        errorCategory: ErrorCategory,
        reason: String,
        requestId: String? = nil,
        traceId: String? = nil,
        retryable: Bool,
        validationErrors: [ValidationErrorDetail]? = nil
    ) {
        self.errorCode = errorCode
        self.errorCategory = errorCategory
        self.reason = reason
        self.requestId = requestId
        self.traceId = traceId
        self.retryable = retryable
        self.validationErrors = validationErrors
    }
}

/// Canonical application error used by middleware and server-side cross-cutting
/// infrastructure.
///
/// Feature code can still throw `Abort`, but central middleware should map
/// arbitrary errors into this stable shape before responding.
public struct AppError: Error, AbortError, Codable, Sendable {
    public let code: AppErrorCode
    public let category: ErrorCategory
    public let severity: TelemetrySeverity
    public let retryPolicy: RetryPolicy
    public let userVisibility: UserVisibilityPolicy
    public let retryable: Bool
    public let correlation: CorrelationContext
    public let message: String
    public let metadata: [String: String]
    public let classification: ServerErrorClassification
    public let status: HTTPResponseStatus
    public let validationErrors: [ValidationErrorDetail]?

    public var errorCode: String {
        code.rawValue
    }

    public var errorCategory: String {
        category.rawValue
    }

    public var requestID: String {
        correlation.requestID
    }

    public var traceID: String {
        correlation.traceID
    }

    public var identifier: String {
        code.rawValue
    }

    public var reason: String {
        message
    }

    public init(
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
