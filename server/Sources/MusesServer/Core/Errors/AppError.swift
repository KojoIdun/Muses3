import Foundation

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
    case backgroundJobTimedOut = "BACKGROUND_JOB_TIMED_OUT"
    case networkUnavailable = "NETWORK_UNAVAILABLE"
    case persistenceWriteFailed = "PERSISTENCE_WRITE_FAILED"
    case validationFailed = "VALIDATION_FAILED"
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

public struct AppError: Codable, Sendable, Error {
    public let code: AppErrorCode
    public let category: ErrorCategory
    public let severity: TelemetrySeverity
    public let retryPolicy: RetryPolicy
    public let userVisibility: UserVisibilityPolicy
    public let retryable: Bool
    public let correlation: CorrelationContext
    public let message: String
    public let metadata: [String: String]

    public init(
        code: AppErrorCode,
        category: ErrorCategory,
        severity: TelemetrySeverity,
        retryPolicy: RetryPolicy,
        userVisibility: UserVisibilityPolicy,
        retryable: Bool,
        correlation: CorrelationContext = CorrelationContext(),
        message: String,
        metadata: [String: String] = [:]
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
    }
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

public struct APIErrorResponseEnvelope: Codable, Sendable {
    public let errorCode: AppErrorCode
    public let errorCategory: ErrorCategory
    public let requestId: String?
    public let traceId: String?
    public let retryable: Bool
    public let validationErrors: [ValidationErrorDetail]?

    public init(
        errorCode: AppErrorCode,
        errorCategory: ErrorCategory,
        requestId: String? = nil,
        traceId: String? = nil,
        retryable: Bool,
        validationErrors: [ValidationErrorDetail]? = nil
    ) {
        self.errorCode = errorCode
        self.errorCategory = errorCategory
        self.requestId = requestId
        self.traceId = traceId
        self.retryable = retryable
        self.validationErrors = validationErrors
    }
}
